// Request handlers for the PTW Edge Functions. Pure TypeScript: database access
// comes in through [Db], so the same code runs in Supabase (supabase-js) and in
// Node tests (PGlite with the real migrations).

import {
  type Actor, type Json, type PermitJson, type Role, ROLES,
  checkChange, isEnrCurrent, permitNumber, pmOf, randomToken, serverCode, setAtPath, sha256Hex, stampTimes, stripServerFields, tapScope,
} from './policy.ts';

export const LINK_TTL_MS = 7 * 24 * 3600 * 1000;
const MAX_BATCH = 5;
const MAX_SIGNATURE_CHARS = 400_000; // ~300 KB PNG as base64
const DECISIONS = ['Approved', 'Approved with conditions', 'Rejected'];

export interface PermitRow {
  id: string;
  project: string;
  type: string;
  status: string;
  number: string | null;
  version: number;
  data: PermitJson;
}

export interface LinkRow {
  permit_id: string;
  stage: number;
  expires_at: string;
  used_at: string | null;
  revoked_at: string | null;
}

export interface Db {
  userIdForToken(jwt: string): Promise<string | null>;
  profile(userId: string): Promise<{ full_name: string; active: boolean } | null>;
  hasMembership(userId: string, project: string, role: string): Promise<boolean>;
  permits(ids: string[]): Promise<PermitRow[]>;
  /** Approved ENR notices of a TAP. */
  approvedEnrsFor(tapId: string): Promise<PermitJson[]>;
  nextNumber(project: string, type: string): Promise<string>;
  codeSecret(): Promise<string>;
  linkLookup(tokenHash: string): Promise<LinkRow | null>;
  linkCurrent(permitId: string, stage: number): Promise<{ token: string; expires_at: string } | null>;
  rateLimit(bucket: string, limit: number, windowSeconds: number): Promise<boolean>;
  apply(batch: Batch): Promise<Record<string, number>>;
  codes(code: string): Promise<Json[]>;
  /** Which of [hashes] are stored for [project]. */
  imageHashes(project: string, hashes: string[]): Promise<Set<string>>;
  /** The stored data URLs for [hashes] in [project]. */
  images(project: string, hashes: string[]): Promise<Record<string, string>>;
  /** Stores images (existing project+hash rows are kept). */
  putImages(rows: ImageRow[]): Promise<void>;
}

export interface ImageRow {
  project: string;
  hash: string;
  data: string;
  created_by: string | null;
}

export interface Batch {
  permits: Json[];
  codes: Json[];
  links: Json[];
  used: Json[];
  audit: Json[];
}

export interface Req {
  method: string;
  url: string;
  header(name: string): string | null;
  body: Json;
}

export interface Res {
  status: number;
  body: Json;
}

export class HttpError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

const ok = (body: Json): Res => ({ status: 200, body });

// ------------------------------------------------------------- images
// Large data URLs (photos, signature drawings) are stored once in
// permit_images and the permit holds `ptwimg:<sha256>`, the same reference the
// app uses for its own on-device store.
export const IMAGE_REF = 'ptwimg:';
const MIN_IMAGE_CHARS = 1024;
const IMAGE_REF_RE = /^ptwimg:[0-9a-f]{64}$/;

/** Replaces large data-URL strings in [node] with references. New images go
 *  to [found]; references already in [node] go to [refs]. */
export async function externalizeImages(node: Json, found: Map<string, string>, refs: Set<string>): Promise<Json> {
  if (typeof node === 'string') {
    if (node.length >= MIN_IMAGE_CHARS && node.startsWith('data:image/')) {
      const hash = await sha256Hex(node);
      found.set(hash, node);
      return IMAGE_REF + hash;
    }
    if (node.startsWith(IMAGE_REF)) {
      if (!IMAGE_REF_RE.test(node)) throw new HttpError(400, 'malformed image reference');
      refs.add(node.slice(IMAGE_REF.length));
    }
    return node;
  }
  if (Array.isArray(node)) {
    const out = [];
    for (const v of node) out.push(await externalizeImages(v, found, refs));
    return out;
  }
  if (node && typeof node === 'object') {
    const out: Record<string, Json> = {};
    for (const [k, v] of Object.entries(node)) out[k] = await externalizeImages(v, found, refs);
    return out;
  }
  return node;
}

function inlineImages(node: Json, images: Record<string, string>): Json {
  if (typeof node === 'string') {
    return node.startsWith(IMAGE_REF) ? (images[node.slice(IMAGE_REF.length)] ?? node) : node;
  }
  if (Array.isArray(node)) return node.map((v) => inlineImages(v, images));
  if (node && typeof node === 'object') {
    return Object.fromEntries(Object.entries(node).map(([k, v]) => [k, inlineImages(v, images)]));
  }
  return node;
}

/** Puts back the images of [node] (for viewers without table access). */
async function withImages(db: Db, project: string, node: Json): Promise<Json> {
  const refs = new Set<string>();
  await externalizeImages(node, new Map(), refs);
  if (refs.size === 0) return node;
  return inlineImages(node, await db.images(project, [...refs]));
}
const str = (v: Json) => (v == null ? '' : String(v));
const clean = (v: Json, max: number) => str(v).replace(/[\u0000-\u001f\u007f]/g, ' ').trim().slice(0, max);

export async function run(fn: () => Promise<Res>): Promise<Res> {
  try {
    return await fn();
  } catch (e) {
    if (e instanceof HttpError) return { status: e.status, body: { error: e.message } };
    const msg = e instanceof Error ? e.message : String(e);
    if (msg.includes('ptw_conflict')) return { status: 409, body: { error: 'conflict: permit changed, reload' } };
    if (msg.includes('ptw_link_used')) return { status: 409, body: { error: 'link already used' } };
    console.error('ptw handler error', msg);
    return { status: 500, body: { error: 'server error' } };
  }
}

function clientIp(req: Req): string {
  return (req.header('x-forwarded-for') ?? '').split(',')[0].trim() || 'unknown';
}

async function limit(db: Db, bucket: string, n: number, seconds: number) {
  if (!(await db.rateLimit(bucket, n, seconds))) throw new HttpError(429, 'too many requests, try later');
}

async function requireActor(db: Db, req: Req, project: string, role: string) {
  const jwt = (req.header('authorization') ?? '').replace(/^Bearer\s+/i, '');
  if (!jwt) throw new HttpError(401, 'sign in required');
  const userId = await db.userIdForToken(jwt);
  if (!userId) throw new HttpError(401, 'session expired, sign in again');
  if (!ROLES.includes(role as Role)) throw new HttpError(400, 'unknown role');
  const profile = await db.profile(userId);
  if (!profile || !profile.active) throw new HttpError(403, 'account not active');
  if (!(await db.hasMembership(userId, project, role))) {
    throw new HttpError(403, `no ${role} role on ${project}`);
  }
  return { userId, actor: { role: role as Role, name: profile.full_name } as Actor };
}

function linkFields(stage: number) {
  return { expires: `stage${stage}ExpiresAt`, used: `stage${stage}UsedAt` };
}

async function newLink(batch: Batch, data: PermitJson, stage: number, now: number, createdBy: string | null, revoke: boolean) {
  const token = randomToken();
  batch.links.push({
    token_hash: await sha256Hex(token),
    token,
    permit_id: data.id,
    stage,
    expires_at_ms: now + LINK_TTL_MS,
    created_by: createdBy,
    revoke_stage: revoke ? stage : null,
  });
  const k = linkFields(stage);
  data.f[k.expires] = now + LINK_TTL_MS;
  delete data.f[k.used];
  return token;
}

/** Copies the non-secret link metadata the server keeps on the permit. */
function keepServerMeta(from: PermitJson | null, to: PermitJson) {
  if (!from) return;
  for (const s of [1, 2]) {
    const k = linkFields(s);
    if (from.f?.[k.expires] != null) to.f[k.expires] = from.f[k.expires];
    if (from.f?.[k.used] != null) to.f[k.used] = from.f[k.used];
  }
}

// ------------------------------------------------------------- ptw-commit

/**
 * POST { project, role, op: 'save', permits: [{ permit, version }] }
 * POST { project, role, op: 'enr-link', permitId, stage, reissue }
 */
export function handleCommit(db: Db, req: Req, now = Date.now()): Promise<Res> {
  return run(async () => {
    if (req.method !== 'POST') throw new HttpError(405, 'POST only');
    const body = req.body ?? {};
    const project = str(body.project);
    const { userId, actor } = await requireActor(db, req, project, str(body.role));
    if (body.op === 'save') return await save(db, userId, actor, project, body.permits, now);
    if (body.op === 'enr-link') return await enrLinkForPm(db, userId, actor, project, body, now);
    throw new HttpError(400, 'unknown op');
  });
}

async function save(db: Db, userId: string, actor: Actor, project: string, items: Json, now: number): Promise<Res> {
  if (!Array.isArray(items) || items.length === 0 || items.length > MAX_BATCH) {
    throw new HttpError(400, `send 1-${MAX_BATCH} permits`);
  }
  const ids = items.map((i) => str(i?.permit?.id));
  if (new Set(ids).size !== ids.length) throw new HttpError(400, 'duplicate permit in batch');
  const existing = new Map((await db.permits(ids)).map((r) => [r.id, r]));
  const secret = await db.codeSecret();
  const batch: Batch = { permits: [], codes: [], links: [], used: [], audit: [] };
  const newImages = new Map<string, string>();
  const refs = new Set<string>();

  for (const item of items) {
    if (!item?.permit || typeof item.permit !== 'object') throw new HttpError(400, 'malformed permit');
    const next = await externalizeImages(stripServerFields(item.permit as PermitJson), newImages, refs) as PermitJson;
    if (next.project !== project) throw new HttpError(400, 'permit belongs to another project');
    const row = existing.get(next.id) ?? null;
    if (row && row.project !== project) throw new HttpError(403, 'permit belongs to another project');
    const old = row ? row.data : null;

    let tap: PermitJson | null = null;
    if (next.type === 'ENR' && next.tapId) {
      tap = (await db.permits([str(next.tapId)]))[0]?.data ?? null;
    }
    // What the engineers sign for is recorded by the server.
    if (!old && next.type === 'ENR' && tap) next.f.tapScope = tapScope(tap);
    const clockOff = stampTimes(old, next, now);
    let enrApproved = false;
    if (old?.type === 'TAP' && old.status === 'pm' && next.status === 'open') {
      enrApproved = (await db.approvedEnrsFor(old.id)).some((e) => isEnrCurrent(e, old));
    }

    const check = checkChange({ old, next, actor, tap, enrApproved });
    if (!check.ok) throw new HttpError(403, check.error ?? 'not allowed');

    const data: PermitJson = structuredClone(next);
    keepServerMeta(old, data);
    if (check.assignNumber) {
      data.number = permitNumber(data, await db.nextNumber(project, data.type));
    } else if (old?.number) {
      data.number = old.number;
    } else {
      delete data.number;
    }
    data.updated = now;

    for (const s of check.newSignatures ?? []) {
      const code = await serverCode(secret, data.id, s);
      setAtPath(data, s.path, 'v', code);
      batch.codes.push({
        code, permit_id: data.id, act: s.path, signer_name: str(s.sig.n),
        signer_role: str(s.sig.r || actor.role), signed_at_ms: s.sig.t, user_id: userId,
      });
    }

    if (data.type === 'ENR') {
      if (!old) await newLink(batch, data, 1, now, userId, false);
      if (old?.status === 'enr-sent' && data.status === 'enr-endorsed') {
        await newLink(batch, data, 2, now, userId, false);
      }
    }

    batch.permits.push({
      id: data.id, project, type: data.type, status: data.status, number: data.number ?? null,
      tap_id: data.tapId ?? null, data,
      expected_version: row ? (Number.isInteger(item.version) ? item.version : row.version) : null,
      user_id: userId,
    });
    batch.audit.push({
      user_id: userId, actor_name: actor.name, actor_role: actor.role,
      action: old ? `${old.status}->${data.status}` : 'create',
      permit_id: data.id, old_status: old?.status ?? null, new_status: data.status,
      detail: { number: data.number ?? null, signatures: (check.newSignatures ?? []).map((s) => s.path), ...(clockOff.length ? { clockOff } : {}) },
    });
  }

  // A reference must point at an image this project already has.
  const known = [...refs].filter((h) => !newImages.has(h));
  if (known.length) {
    const have = await db.imageHashes(project, known);
    if (known.some((h) => !have.has(h))) throw new HttpError(409, 'a photo or signature is missing on the server; reload and try again');
  }
  if (newImages.size) {
    await db.putImages([...newImages].map(([hash, data]) => ({ project, hash, data, created_by: userId })));
  }

  const versions = await db.apply(batch);
  return ok({
    permits: batch.permits.map((p) => ({ permit: p.data, version: versions[p.id] })),
  });
}

/** PM gets (or re-issues) the current external link token for an ENR stage. */
async function enrLinkForPm(db: Db, userId: string, actor: Actor, project: string, body: Json, now: number): Promise<Res> {
  const row = (await db.permits([str(body.permitId)]))[0];
  if (!row || row.project !== project || row.type !== 'ENR') throw new HttpError(404, 'ENR not found');
  if (actor.role !== pmOf(row.data)) throw new HttpError(403, 'only the permit manager shares ENR links');
  const stage = Number(body.stage);
  const wanted = stage === 1 ? 'enr-sent' : stage === 2 ? 'enr-endorsed' : '';
  if (!wanted || row.status !== wanted) throw new HttpError(409, `Link #${stage} is not open at status ${row.status}`);

  if (!body.reissue) {
    const cur = await db.linkCurrent(row.id, stage);
    if (cur) return ok({ token: cur.token, expiresAt: Date.parse(cur.expires_at), number: row.number, stage });
  }
  const data: PermitJson = structuredClone(row.data);
  const batch: Batch = { permits: [], codes: [], links: [], used: [], audit: [] };
  const token = await newLink(batch, data, stage, now, userId, true);
  data.updated = now;
  data.log = [...(data.log ?? []), { t: now, r: actor.role, n: actor.name, w: `ENR Link #${stage} re-issued` }];
  batch.permits.push({
    id: row.id, project, type: row.type, status: row.status, number: row.number, tap_id: data.tapId ?? null,
    data, expected_version: row.version, user_id: userId,
  });
  batch.audit.push({
    user_id: userId, actor_name: actor.name, actor_role: actor.role, action: `reissue-link-${stage}`,
    permit_id: row.id, old_status: row.status, new_status: row.status, detail: {},
  });
  const versions = await db.apply(batch);
  return ok({ token, expiresAt: now + LINK_TTL_MS, number: row.number, stage, permit: data, version: versions[row.id] });
}

// ------------------------------------------------------------- enr-link (public)

type LinkState = 'valid' | 'completed';

async function resolveLink(db: Db, no: string, stage: number, token: string, now: number) {
  if (!/^[0-9a-f]{64}$/.test(token) || ![1, 2].includes(stage)) throw new HttpError(404, 'invalid link');
  const link = await db.linkLookup(await sha256Hex(token));
  if (!link || link.stage !== stage) throw new HttpError(404, 'invalid link');
  const row = (await db.permits([link.permit_id]))[0];
  if (!row || row.number !== no || row.type !== 'ENR') throw new HttpError(404, 'invalid link');
  if (link.revoked_at) throw new HttpError(410, 'this link was replaced; ask the permit manager for the new one');
  const open = stage === 1 ? row.status === 'enr-sent' : row.status === 'enr-endorsed';
  const tap = row.data.tapId ? (await db.permits([row.data.tapId]))[0]?.data ?? null : null;
  if (link.used_at || !open) return { row, tap, state: 'completed' as LinkState };
  if (tap && !isEnrCurrent(row.data, tap)) {
    throw new HttpError(410, 'the request was changed after this link was sent; ask the permit manager for the new one');
  }
  if (Date.parse(link.expires_at) <= now) throw new HttpError(410, 'link expired; ask the permit manager to re-issue it');
  if (stage === 2 && row.status === 'enr-sent') throw new HttpError(409, 'waiting for the resident engineer');
  return { row, tap, state: 'valid' as LinkState };
}

/** What an external engineer may see: the notice, no logs or internal data. */
function publicView(p: PermitJson) {
  const f = { ...p.f };
  for (const s of [1, 2]) {
    delete f[`stage${s}ExpiresAt`];
    delete f[`stage${s}UsedAt`];
  }
  return {
    id: p.id, number: p.number, type: p.type, project: p.project, status: p.status, tapId: p.tapId, f,
    sig: p.sig?.pm ? { pm: p.sig.pm } : {},
    endorse: p.endorse ?? null,
    approval: p.approval ?? null,
  };
}

/** The TAP location and work the engineer signs for, nothing else of the TAP. */
function publicTap(enr: PermitJson, tap: PermitJson | null) {
  if (!tap) return null;
  return {
    id: tap.id, project: tap.project, type: 'TAP', status: tap.status,
    ...(tap.number ? { number: tap.number } : {}), ...(tap.ref ? { ref: tap.ref } : {}),
    updated: 0, f: enr.f.tapScope ?? tapScope(tap), sig: {},
  };
}

function fmtDmy(iso: string): string {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(iso.trim());
  return m ? `${m[3]}/${m[2]}/${m[1]}` : '';
}

/**
 * GET  ?no=&stage=&token=           -> { state, stage, enr }
 * POST { no, stage, token, action, name, date, comments, reason, decision, conditions, enrRefNo, signature }
 */
export function handleEnrLink(db: Db, req: Req, now = Date.now()): Promise<Res> {
  return run(async () => {
    const ip = clientIp(req);
    if (req.method === 'GET') {
      await limit(db, `enr-get:${ip}`, 60, 600);
      const u = new URL(req.url);
      const stage = Number(u.searchParams.get('stage'));
      const { row, tap, state } = await resolveLink(db, str(u.searchParams.get('no')), stage, str(u.searchParams.get('token')), now);
      return ok({ state, stage, enr: await withImages(db, row.project, publicView(row.data)), tap: publicTap(row.data, tap) });
    }
    if (req.method !== 'POST') throw new HttpError(405, 'GET or POST');
    await limit(db, `enr-post:${ip}`, 20, 600);
    const b = req.body ?? {};
    const stage = Number(b.stage);
    const token = str(b.token);
    const { row, tap, state } = await resolveLink(db, str(b.no), stage, token, now);
    if (state !== 'valid') throw new HttpError(409, 'this step is already completed');

    const name = clean(b.name, 80);
    if (name.length < 2) throw new HttpError(400, 'name required');
    // The app sends a PNG data URI; plain base64 is accepted too.
    const signature = str(b.signature);
    const b64 = signature.replace(/^data:image\/png;base64,/, '');
    if (!/^[A-Za-z0-9+/=]+$/.test(b64) || b64.length < 100 || signature.length > MAX_SIGNATURE_CHARS) {
      throw new HttpError(400, 'signature drawing required');
    }
    const comments = clean(b.comments, 2000);
    const date = fmtDmy(str(b.date)) || fmtDmy(new Date(now).toISOString().slice(0, 10));

    const data: PermitJson = structuredClone(row.data);
    const batch: Batch = { permits: [], codes: [], links: [], used: [], audit: [] };
    const secret = await db.codeSecret();
    batch.used.push({ token_hash: await sha256Hex(token) });
    let path: 'endorse' | 'approval';
    let what: string;

    if (stage === 1) {
      const isReturn = b.action === 'return';
      if (!isReturn && b.action !== 'endorse') throw new HttpError(400, 'action must be endorse or return');
      const reason = clean(b.reason, 1000);
      if (isReturn && !reason) throw new HttpError(400, 'reason required to return');
      path = 'endorse';
      data.endorse = {
        n: name, d: date, t: now, why: reason, comments,
        res: isReturn ? 'Returned' : 'Recommended', sig: signature, ch: 'qr-portal',
      };
      data.status = isReturn ? 'returned' : 'enr-endorsed';
      what = isReturn
        ? 'ENR Notice returned by resident engineer (QR Portal)'
        : 'ENR Notice endorsed by resident engineer (QR Portal)';
      if (!isReturn) await newLink(batch, data, 2, now, null, false);
    } else {
      const decision = str(b.decision);
      if (!DECISIONS.includes(decision)) throw new HttpError(400, 'invalid decision');
      if (name.toLowerCase() === str(data.endorse?.n).trim().toLowerCase()) {
        throw new HttpError(400, 'track engineer must be a different person from the resident engineer');
      }
      path = 'approval';
      data.approval = {
        n: name, d: date, t: now, dec: decision, cond: clean(b.conditions, 2000),
        sig: signature, ch: 'qr-portal',
        ...(clean(b.enrRefNo, 60) ? { ref: clean(b.enrRefNo, 60) } : {}),
      };
      data.status = decision === 'Rejected' ? 'enr-rejected' : 'approved';
      what = `ENR Notice ${decision.toLowerCase()} by track engineering (QR Portal)`;
    }

    data.f[linkFields(stage).used] = now;
    const code = await serverCode(secret, data.id, { path, sig: { n: name, r: 'ENR', t: now } });
    (data[path] as Json).v = code;
    data.updated = now;
    data.log = [...(data.log ?? []), { t: now, r: 'ENR', n: name, w: `${what} #${code}` }];

    batch.codes.push({
      code, permit_id: data.id, act: path, signer_name: name, signer_role: 'ENR', signed_at_ms: now, user_id: null,
    });
    const view = await withImages(db, row.project, publicView(data));
    const drawn = new Map<string, string>();
    const stored = await externalizeImages(data, drawn, new Set()) as PermitJson;
    if (drawn.size) {
      await db.putImages([...drawn].map(([hash, d]) => ({ project: row.project, hash, data: d, created_by: null })));
    }
    batch.permits.push({
      id: row.id, project: row.project, type: row.type, status: data.status, number: row.number,
      tap_id: data.tapId ?? null, data: stored, expected_version: row.version, user_id: null,
    });
    batch.audit.push({
      user_id: null, actor_name: name, actor_role: 'ENR', action: `enr-link-${stage}:${b.action ?? b.decision}`,
      permit_id: row.id, old_status: row.status, new_status: data.status, detail: { ip },
    });
    await db.apply(batch);
    return ok({ state: 'completed', code, enr: view, tap: publicTap(row.data, tap) });
  });
}

// ------------------------------------------------------------- verify-code (public)

/** GET ?code=XXXXXXXX -> signatures carrying that server #CODE. */
export function handleVerify(db: Db, req: Req): Promise<Res> {
  return run(async () => {
    if (req.method !== 'GET') throw new HttpError(405, 'GET only');
    await limit(db, `verify:${clientIp(req)}`, 30, 600);
    const code = str(new URL(req.url).searchParams.get('code')).replace(/^#/, '').trim().toUpperCase();
    if (!/^[0-9A-F]{8}$/.test(code)) throw new HttpError(400, 'a server #CODE has 8 characters (0-9, A-F)');
    const rows = await db.codes(code);
    return ok({ code, valid: rows.length > 0, matches: rows });
  });
}
