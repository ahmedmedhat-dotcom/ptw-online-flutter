// Server-side workflow + role rules for PTW Online.
// Pure TypeScript (no Deno/Node APIs) so the same file runs in Supabase Edge
// Functions and in Node tests. Mirrors lib/domain/access_policy.dart and
// PtwEngine.pmOf / needsEnr; the server is the authority.

export type Role = 'REQ' | 'PIC' | 'EHS' | 'HOST' | 'PMA' | 'PMP';
export const ROLES: readonly Role[] = ['REQ', 'PIC', 'EHS', 'HOST', 'PMA', 'PMP'];

// deno-lint-ignore no-explicit-any
export type Json = any;

export interface PermitJson {
  id: string;
  project: string;
  type: 'TAP' | 'GWP' | 'SWAP' | 'ENR';
  status: string;
  number?: string;
  tapId?: string;
  ref?: string;
  f: Record<string, Json>;
  [k: string]: Json;
}

export interface Actor {
  role: Role;
  name: string;
}

/** Fields owned by the server (ENR link state) and never accepted from clients. */
export const SERVER_FIELD_KEYS = [
  'stage1Token', 'stage2Token', 'portalToken',
  'stage1ExpiresAt', 'stage2ExpiresAt', 'stage1UsedAt', 'stage2UsedAt',
];

const str = (v: Json) => (v == null ? '' : String(v));

function side(company: string, workFor: string): Role {
  return company === 'ALSTOM' || (company === 'Subcontractor' && workFor === 'ALSTOM')
    ? 'PMA'
    : 'PMP';
}

/** Permit Manager responsible for a permit (PtwEngine.pmOf). */
export function pmOf(p: PermitJson): Role {
  if (p.type === 'ENR' || p.type === 'TAP') {
    // Stays with the PM who issued the TAP / sent the notice.
    const signed = p.sig?.pm?.r;
    if (signed === 'PMA' || signed === 'PMP') return signed;
    if (p.type === 'ENR') return 'PMP';
  }
  if (p.type === 'SWAP') return side(str(p.f?.host), str(p.f?.workFor));
  return side(str(p.f?.company), str(p.f?.workFor));
}

export function needsEnr(p: PermitJson): boolean {
  const req = str(p.f?.enrReq);
  return p.type === 'TAP' && req !== '' && req !== 'None';
}

/** TAP fields the ENR engineers sign for. Mirrors PtwEngine.enrScopeKeys. */
export const ENR_SCOPE_KEYS = [
  'company', 'subName', 'workFor', 'pic', 'picPhone', 'line', 'station', 'track', 'kpFrom', 'kpTo',
  'zone', 'zone_o', 'dist', 'activity', 'activity_o', 'desc', 'enrReq',
  'dateFrom', 'dateTo', 'timeFrom', 'timeTo', 'workDays', 'excludedDates',
];

/** Snapshot kept on the ENR notice as `f.tapScope` (PtwEngine.tapScope). */
export function tapScope(tap: PermitJson): Record<string, string> {
  const out: Record<string, string> = {};
  for (const k of ENR_SCOPE_KEYS) {
    const v = tap.f?.[k];
    const s = Array.isArray(v) ? v.map(String).sort().join(', ') : str(v).trim();
    if (s !== '') out[k] = s;
  }
  return out;
}

/** False when the TAP changed after the notice (PtwEngine.isEnrCurrent). */
export function isEnrCurrent(enr: PermitJson, tap: PermitJson): boolean {
  if (enr.f?.tapScope && typeof enr.f.tapScope === 'object') {
    return stable(enr.f.tapScope) === stable(tapScope(tap));
  }
  const submitted = tap.sig?.req?.t;
  const prepared = enr.sig?.pm?.t;
  return typeof submitted !== 'number' || typeof prepared !== 'number' || submitted <= prepared;
}

export function closerOf(p: PermitJson): Role {
  return p.type === 'SWAP' ? 'HOST' : pmOf(p);
}

type RoleRule = (p: PermitJson) => Role[];
const pm: RoleRule = (p) => [pmOf(p)];
const fixed = (...r: Role[]): RoleRule => () => r;

/** Allowed status transitions for TAP / GWP / SWAP, keyed `old>new`. */
const TRANSITIONS: Record<string, RoleRule> = {
  // `pic`: requests sent before the PIC became the requester.
  'pic>ehs': fixed('PIC'),
  'pic>rejected': fixed('PIC'),
  'ehs>pm': fixed('EHS'),
  'ehs>host': fixed('EHS'),
  'ehs>rejected': fixed('EHS'),
  'host>pm': fixed('HOST'),
  'host>rejected': fixed('HOST'),
  'pm>open': pm,
  'pm>rejected': pm,
  'rejected>ehs': fixed('PIC'),
  'open>closing': fixed('PIC'),
  'open>suspended': (p) => ['EHS', 'HOST', pmOf(p)],
  'open>cancelled': (p) => ['PIC', 'EHS', 'HOST', pmOf(p)],
  'suspended>open': pm,
  'suspended>cancelled': pm,
  'closing>closed': (p) => [closerOf(p)],
  // Updates without a status change (book-in/out, daily windows, renewals, logs).
  'open>open': (p) => ['PIC', 'EHS', 'HOST', pmOf(p)],
  'pm>pm': pm,
  // Only to finish a book-out (see checkField): people may still be inside.
  'suspended>suspended': (p) => ['PIC', pmOf(p)],
  'closing>closing': (p) => ['PIC', pmOf(p)],
  'cancelled>cancelled': (p) => ['PIC', pmOf(p)],
};

/** Signature each step must add. */
const REQUIRED_SIGS: Record<string, string[]> = {
  'pic>ehs': ['sig.pic'],
  'ehs>pm': ['sig.ehs'],
  'ehs>host': ['sig.ehs'],
  'host>pm': ['sig.host'],
  'pm>open': ['sig.pm'],
  'pic>rejected': ['rej'],
  'ehs>rejected': ['rej'],
  'host>rejected': ['rej'],
  'pm>rejected': ['rej'],
  'rejected>ehs': ['sig.req', 'sig.pic'],
  'open>closing': ['closure'],
  'open>suspended': ['susp'],
  'open>cancelled': ['sig.closed', 'closure'],
  'suspended>cancelled': ['sig.closed', 'closure'],
  'closing>closed': ['sig.closed'],
};

/** Steps that need a drawing made for them (PtwEngine.freshSignActs). */
const FRESH_SIGS: Record<string, string> = {
  'pm>open': 'sig.pm',
  'closing>closed': 'sig.closed',
  'open>cancelled': 'sig.closed',
  'suspended>cancelled': 'sig.closed',
};

/** Permit parts each step may change, besides status / log / updated / sig. */
const PARTS: Record<string, string[]> = {
  'ehs>pm': ['ehsNotes'],
  'ehs>host': ['ehsNotes'],
  'host>pm': ['host'],
  'pm>open': ['number', 'openedAt', 'dailyWindows'],
  'pic>rejected': ['rej'],
  'ehs>rejected': ['rej'],
  'host>rejected': ['rej'],
  'pm>rejected': ['rej'],
  'rejected>ehs': ['f', 'ehsNotes'],
  'open>closing': ['f', 'closure'],
  'open>suspended': ['susp'],
  'open>cancelled': ['closure', 'closedAt'],
  'suspended>cancelled': ['closure', 'closedAt'],
  'closing>closed': ['closedAt', 'dailyWindows'],
  'open>open': ['bookins', 'dailyWindows', 'renewals'],
  'suspended>suspended': ['bookins', 'dailyWindows'],
  'closing>closing': ['bookins', 'dailyWindows'],
  'cancelled>cancelled': ['bookins', 'dailyWindows'],
};
const ALWAYS = ['status', 'log', 'updated', 'sig'];
const MAX_DAYS = 30;
const MAX_SHIFT_MIN = 12 * 60;
const MAX_WORKERS_PHOTOS = 6;
const MAX_EHS_PHOTOS = 3;
const MAX_RENEWALS = 4;

/** ENR notices: PM records paper responses; QR links go through enr-link. */
const ENR_TRANSITIONS: Record<string, RoleRule> = {
  'enr-sent>enr-endorsed': pm,
  'enr-sent>returned': pm,
  'enr-sent>approved': pm,
  'enr-sent>enr-rejected': pm,
  'enr-endorsed>approved': pm,
  'enr-endorsed>enr-rejected': pm,
  'returned>enr-rejected': pm,
  'approved>enr-rejected': pm, // only when the TAP changed (see checkContent)
  'enr-sent>enr-sent': pm,
  'enr-endorsed>enr-endorsed': pm,
};

/**
 * Which role may add a signature at each path. Transitions such as `open>open`
 * admit several roles; this keeps each act with its owner (a PIC cannot add a
 * PM confirmation). Paths not listed are governed by the transition rule.
 */
const PATH_ROLES: Array<[RegExp, RoleRule]> = [
  [/^sig\.req$/, fixed('PIC')],
  [/^sig\.pic$/, fixed('PIC')],
  [/^sig\.ehs$/, fixed('EHS')],
  [/^sig\.host$/, fixed('HOST')],
  [/^sig\.pm$/, pm],
  [/^dailyWindows\[\d+\]\.(rb|hp)$/, fixed('PIC')],
  [/^dailyWindows\[\d+\]\.(cb|hpm)$/, pm],
  [/^bookins\[\d+\]\.(go|pmOut)$/, pm],
  [/^renewals\[\d+\]\.pic$/, fixed('PIC')],
  [/^renewals\[\d+\]\.ehs$/, fixed('EHS')],
  [/^renewals\[\d+\]\.pm$/, pm],
];

export interface SignatureRef {
  path: string;
  sig: Record<string, Json>;
}

/**
 * Finds signed records: objects with a name `n` and timestamp `t`.
 * Log entries (`log[...]`) are included so they cannot be forged either.
 */
export function collectSignatures(node: Json, path = ''): SignatureRef[] {
  const out: SignatureRef[] = [];
  if (Array.isArray(node)) {
    node.forEach((x, i) => out.push(...collectSignatures(x, `${path}[${i}]`)));
  } else if (node && typeof node === 'object') {
    if (typeof node.n === 'string' && typeof node.t === 'number' && path !== '') {
      out.push({ path, sig: node });
    }
    for (const [k, v] of Object.entries(node)) {
      if (k === 'f') continue; // form fields hold no signatures
      if (v && typeof v === 'object') out.push(...collectSignatures(v, path ? `${path}.${k}` : k));
    }
  }
  return out;
}

const sigKey = (s: SignatureRef) => `${s.path.replace(/\[\d+\]/g, '[]')}@${s.sig.t}@${s.sig.n}`;

function stable(v: Json): string {
  if (Array.isArray(v)) return `[${v.map(stable).join(',')}]`;
  if (v && typeof v === 'object') {
    return `{${Object.keys(v).sort().map((k) => `${JSON.stringify(k)}:${stable(v[k])}`).join(',')}}`;
  }
  return JSON.stringify(v);
}

/** Equal for the workflow: empty and missing are the same, #CODEs ignored. */
function same(a: Json, b: Json): boolean {
  const bare = (v: Json): Json => {
    if (Array.isArray(v)) return v.map(bare);
    if (v && typeof v === 'object') {
      return Object.fromEntries(Object.entries(v)
        .filter(([k, x]) => k !== 'v' && x != null && x !== '')
        .map(([k, x]) => [k, bare(x)]));
    }
    return v;
  };
  const e = (v: Json) => (v == null || v === '' || (Array.isArray(v) && v.length === 0) ? null : bare(v));
  return stable(e(a)) === stable(e(b));
}

/** Keys that differ between two records. */
function diffKeys(a: Json, b: Json): string[] {
  return [...new Set([...Object.keys(a ?? {}), ...Object.keys(b ?? {})])].filter((k) => !same(a?.[k], b?.[k]));
}

const only = (keys: string[], allowed: string[]) => keys.every((k) => allowed.includes(k));
const list = (v: Json): Json[] => (Array.isArray(v) ? v : []);

/** KP as metres: `12+300`, `12`, `KP 12.5`, Arabic-Indic digits (PtwFormatters). */
export function parseKp(raw: Json): number | null {
  const s = str(raw).trim()
    .replace(/[\u0660-\u0669]/g, (c) => String(c.charCodeAt(0) - 0x660))
    .replace(/[\u06f0-\u06f9]/g, (c) => String(c.charCodeAt(0) - 0x6f0))
    .replace(/^(?:kp|km)\s*[:\-]?\s*/i, '').trim();
  const m = /(\d+)\s*\+\s*(\d+)/.exec(s);
  if (m) return Number(m[1]) * 1000 + Number(m[2]);
  return /^\d+(?:\.\d+)?$/.test(s) ? Number(s) * 1000 : null;
}

function isoDay(v: Json): number | null {
  const s = str(v).trim();
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s)) return null;
  const t = Date.parse(`${s}T00:00:00Z`);
  return Number.isNaN(t) || new Date(t).toISOString().slice(0, 10) !== s ? null : t / 86400000;
}

/** Form rules for a new or resubmitted request. */
/** `HH:MM` as minutes of the day. */
function minutes(v: Json): number | null {
  const m = /^(\d{1,2}):(\d{2})$/.exec(str(v).trim());
  return m && Number(m[1]) < 24 && Number(m[2]) < 60 ? Number(m[1]) * 60 + Number(m[2]) : null;
}

/** Photos attached to the request: PtwEngine.attachedPhotos. */
function checkPhotos(p: PermitJson): string | null {
  const bad = (v: Json, max: number) => v != null && (!Array.isArray(v) || v.length > max ||
    v.some((x) => typeof x !== 'string' || !/^(data:image\/|ptwimg:)/.test(x)));
  const ehs = p.f.ehsPhotos;
  if (bad(p.f.workersPhotos, MAX_WORKERS_PHOTOS)) return `workers list: up to ${MAX_WORKERS_PHOTOS} photos`;
  if (ehs != null && (typeof ehs !== 'object' || Array.isArray(ehs) ||
    Object.keys(ehs).length > 10 || Object.values(ehs).some((v) => bad(v, MAX_EHS_PHOTOS)))) {
    return `EHS permits: up to ${MAX_EHS_PHOTOS} photos each`;
  }
  return null;
}

/** TAP and GWP: at least one EHS permit, each with its photo. PtwEngine.validateEhsPermits. */
function checkEhsPermits(p: PermitJson): string | null {
  if (p.type !== 'TAP' && p.type !== 'GWP') return null;
  const raw = p.f.ehsP;
  const chosen = raw && typeof raw === 'object' && !Array.isArray(raw) ? Object.entries(raw) : [];
  if (chosen.length === 0) return 'select the EHS permits of the work';
  for (const [k, v] of chosen) {
    const photos = p.f.ehsPhotos?.[k];
    if (!Array.isArray(photos) || photos.length === 0) return `EHS permit photo is required: ${k}`;
    if (k === 'Other' && !str(v).trim()) return 'EHS permit "Other": write which one';
  }
  return null;
}

/** LOT 1 numbers name the sector (TAP) or the building (GWP, SWAP). Mirrors PtwEngine.numberCode. */
const NUM_CODE: Record<string, RegExp> = {
  TAP: /^Sec\d{2}$/, GWP: /^(EIS\d{2}|SER\d{2}|L\d{3})$/, SWAP: /^(EIS\d{2}|SER\d{2}|L\d{3})$/,
};

/** The number to print from the one the server counter gave (`CL1-TAP-0001`). */
export function permitNumber(p: PermitJson, issued: string): string {
  const code = str(p.f?.numCode);
  if (p.project !== 'CL1' || !NUM_CODE[p.type]?.test(code)) return issued;
  return `ALS-LT1-${code}-OPC-${p.type}-FRM-${issued.slice(issued.lastIndexOf('-') + 1)}`;
}

function checkForm(p: PermitJson): string | null {
  const from = isoDay(p.f.dateFrom);
  const to = isoDay(p.f.dateTo);
  if (from === null || to === null) return 'Date from and Date to are required';
  if (to < from) return 'Date to is before Date from';
  if (to - from > MAX_DAYS) return `maximum permit duration is ${MAX_DAYS} days`;
  if (p.type === 'TAP' && (parseKp(p.f.kpFrom) === null || parseKp(p.f.kpTo) === null)) {
    return 'KP not understood, write it like 12+300';
  }
  if (p.project === 'CL1' && NUM_CODE[p.type] && !NUM_CODE[p.type].test(str(p.f.numCode))) {
    return p.type === 'TAP' ? 'sector code is required, like Sec01' : 'building code is required, like EIS01';
  }
  const start = minutes(p.f.timeFrom);
  const end = minutes(p.f.timeTo);
  if (start === null || end === null) return 'Time from and Time to are required';
  // Past midnight counts into the next day; equal times mean a full day.
  if (((end - start + 1440) % 1440 || 1440) > MAX_SHIFT_MIN) return 'maximum daily working time is 12 hours';
  return checkPhotos(p) ?? checkEhsPermits(p);
}

/** Book-ins, daily ENR windows and renewals move one allowed step at a time. */
function checkField(old: PermitJson, next: PermitJson, actor: Actor): string | null {
  const step = `${old.status}>${next.status}`;
  const isPm = actor.role === pmOf(old);
  const isPic = actor.role === 'PIC';
  const live = step === 'open>open';
  // PtwEngine.bookOwnerBlock: the PIC who requested the permit.
  const owner = str(old.sig?.pic?.n).trim();
  const isOwner = owner === '' || owner === actor.name.trim();

  // ---- book-ins
  const oldB = list(old.bookins);
  const newB = list(next.bookins);
  if (newB.length < oldB.length) return 'a book-in cannot be removed';
  let went = false; // a go-ahead is part of this change
  let recorded = false; // a book-out record is part of this change
  const dropped = new Set<string>(); // windows whose waiting book-in was closed
  for (let i = 0; i < newB.length; i++) {
    const b = newB[i];
    const o = oldB[i];
    if (!o) {
      if (!live || old.type !== 'TAP') return 'book-in needs an open TAP';
      if (!isPic || b?.state !== 'requested' || b.go || b.pmOut || b.outAt) return 'only the PIC can ask to book in';
      if (!isOwner) return `only the PIC who requested the permit (${owner}) can book in`;
      if (oldB.some((x) => x.state !== 'done') || newB.length > oldB.length + 1) {
        return 'the previous book-in is not finished yet';
      }
      if (list(old.dailyWindows).length > 0 &&
        !list(next.dailyWindows).some((w) => w.id === b.dwId && w.st === 'confirmed')) {
        return 'book-in needs a confirmed daily ENR window';
      }
      continue;
    }
    if (str(o.id) !== str(b?.id)) return 'book-ins cannot be reordered';
    const keys = diffKeys(o, b);
    if (keys.length === 0) continue;
    const move = `${o.state}>${b.state}`;
    if (move === 'requested>in' && live && isPm && b.go && only(keys, ['state', 'go'])) went = true;
    else if (move === 'in>out' && isPic && typeof b.outAt === 'number' &&
      only(keys, ['state', 'outAt', 'clear', 'late'])) {
      if (!isOwner && str(o.pic).trim() !== actor.name.trim()) {
        return `only the PIC who requested the permit (${owner}) can book out`;
      }
    }
    else if (move === 'out>done' && isPm && b.pmOut && only(keys, ['state', 'pmOut'])) recorded = true;
    else if (move === 'requested>done' && live && only(keys, ['state'])) dropped.add(str(o.dwId));
    else return `${actor.role} may not change this book-in (${move})`;
  }

  // ---- daily ENR windows
  const oldW = list(old.dailyWindows);
  const newW = list(next.dailyWindows);
  if (newW.length !== oldW.length) return 'daily windows cannot be added or removed';
  let activated = false;
  for (let i = 0; i < newW.length; i++) {
    const o = oldW[i];
    const w = newW[i];
    if (str(o.id) !== str(w?.id)) return 'daily windows cannot be reordered';
    const keys = diffKeys(o, w);
    if (keys.length === 0) continue;
    const from = str(o.st);
    const to = str(w.st);
    const early = ['planned', 'requested', 'confirmed'].includes(from);
    if (step === 'closing>closed') {
      if (!early || to !== 'not-used' || !only(keys, ['st', 'cr'])) return 'daily window cannot change on closure';
      continue;
    }
    if (live && isPic && from === 'planned' && to === 'requested' && w.rb && only(keys, ['st', 'ps', 'pe', 'ra', 'rb'])) continue;
    if (live && isPm && (from === 'planned' || from === 'requested') && to === 'confirmed' && w.cb &&
      only(keys, ['st', 'cs', 'ce', 'bp', 'bn', 'bph', 'ca', 'cb'])) continue;
    if (live && early && only(keys, ['st', 'cr']) &&
      ((to === 'cancelled-enr' && isPm) || (to === 'not-used' && (isPm || isPic)))) {
      dropped.delete(str(o.id));
      continue;
    }
    if (live && isPm && from === 'confirmed' && to === 'active' && went && only(keys, ['st'])) {
      activated = true;
      continue;
    }
    if (isPic && from === 'active' && to === 'active' && only(keys, ['ht', 'hn'])) continue;
    if (isPm && from === 'active' && to === 'handed-back' && w.hpm && recorded &&
      only(keys, ['st', 'ha', 'ht', 'hpm'])) continue;
    return `${actor.role} may not change this daily window (${from} -> ${to})`;
  }
  if (dropped.size > 0) return 'a waiting book-in is closed only with its daily window';
  if (went && oldW.length > 0 && !activated) return 'go-ahead needs a confirmed daily ENR window';

  // ---- weekly renewals
  const oldR = list(old.renewals);
  const newR = list(next.renewals);
  if (newR.length < oldR.length) return 'a renewal cannot be removed';
  if (newR.length > oldR.length + 1 || newR.length > Math.max(MAX_RENEWALS, oldR.length)) {
    return `at most ${MAX_RENEWALS} renewals, one at a time`;
  }
  for (let i = 0; i < newR.length; i++) {
    const o = oldR[i] ?? {};
    const r = newR[i] ?? {};
    const keys = diffKeys(o, r);
    if (keys.length === 0 && oldR[i]) continue;
    const turn = !o.pic ? 'pic' : !o.ehs ? 'ehs' : 'pm';
    if (o.pm || !r[turn] || !only(keys, turn === 'pic' ? ['pic', 'workers'] : [turn])) {
      return 'renewals are signed in order: PIC, EHS, PM';
    }
    if (oldR.slice(0, i).some((x) => !x.pm)) return 'the previous renewal is not finished yet';
  }
  return null;
}

/** Rules on the content of a step, after its role and signers are checked. */
function checkContent(
  old: PermitJson | null, next: PermitJson, actor: Actor, added: SignatureRef[], enrStale: boolean,
): string | null {
  const signed = new Set(added.map((s) => s.path));
  if (!old) {
    if (next.type === 'ENR') return signed.has('sig.pm') ? null : 'signature missing: sig.pm';
    // The PIC's one act fills the Requester and the PIC box of the form.
    for (const k of ['sig.req', 'sig.pic']) if (!signed.has(k)) return `signature missing: ${k}`;
    if (list(next.bookins).length || list(next.dailyWindows).length || list(next.renewals).length) {
      return 'a new request has no field records';
    }
    return checkForm(next);
  }
  const step = `${old.status}>${next.status}`;

  if (old.type === 'ENR') {
    if (diffKeys(old, next).some((k) => ![...ALWAYS, 'endorse', 'approval'].includes(k))) return 'ENR notice cannot change here';
    if ((next.status === 'enr-endorsed' || next.status === 'returned') && step !== 'enr-endorsed>enr-endorsed') {
      return same(old.endorse, next.endorse) ? 'the resident engineer response is missing' : null;
    }
    if (next.status === 'approved' || next.status === 'enr-rejected') {
      if (old.status !== 'approved' && signed.has('approval.rec')) return null;
      const replaced = next.status === 'enr-rejected' && (old.status === 'returned' || enrStale);
      return replaced ? null : 'signature missing: approval.rec';
    }
    return null;
  }

  for (const path of REQUIRED_SIGS[step] ?? []) {
    if (!signed.has(path)) return `signature missing: ${path}`;
  }
  const fresh = FRESH_SIGS[step];
  if (fresh) {
    const s = added.find((x) => x.path === fresh)!.sig;
    if (s.hand !== true || !str(s.img)) return `a new signature drawing is required: ${fresh}`;
  }
  const extra = diffKeys(old, next).filter((k) => ![...ALWAYS, ...(PARTS[step] ?? [])].includes(k));
  if (extra.length) return `cannot change here: ${extra.join(', ')}`;
  if (old.type === 'SWAP' ? step === 'ehs>pm' : step === 'ehs>host') {
    return old.type === 'SWAP' ? 'a SWAP needs the Host approval' : 'only a SWAP goes to the Host';
  }
  if (step === 'rejected>ehs') return checkForm(next);
  if (step === 'pm>open') {
    const days = list(next.dailyWindows);
    if (!needsEnr(old)) return days.length ? 'daily windows need an ENR TAP' : null;
    if (days.length === 0) return 'an ENR TAP needs its daily windows';
    const bad = days.some((w) => w?.st !== 'planned' || w.rb || w.cb || w.hp || w.hpm ||
      str(w.date) < str(old.f.dateFrom) || str(w.date) > str(old.f.dateTo));
    return bad ? 'daily windows must start as planned, inside the permit dates' : null;
  }
  if (step === 'open>closing' || step === 'closing>closed') {
    if (list(old.bookins).some((b) => b.state === 'in' || b.state === 'out')) return 'book out before closing the permit';
    if (list(old.dailyWindows).some((w) => w.st === 'active')) return 'record the line handback before closing the permit';
  }
  if ((PARTS[step] ?? []).some((k) => k === 'bookins' || k === 'dailyWindows')) return checkField(old, next, actor);
  return null;
}

/** Records made without a connection may be this old; others get server time. */
const MAX_FIELD_AGE_MS = 72 * 3600 * 1000;
const CLOCK_SLACK_MS = 2 * 60 * 1000;

/**
 * Puts server facts on [next] before it is checked: known signatures get their
 * stored #CODE back, and new records get the server time. Book-in / book-out
 * may have waited offline, so their own time is kept when it is plausible.
 * Returns the new records whose device time was off, for the audit log.
 */
export function stampTimes(old: PermitJson | null, next: PermitJson, now: number): Array<{ path: string; device: number }> {
  const before = new Map((old ? collectSignatures(old) : []).map((s) => [sigKey(s), s]));
  const field = !!old && old.type !== 'ENR' && !same(old.bookins, next.bookins);
  const plausible = (t: number) => field && t <= now + CLOCK_SLACK_MS && t >= now - MAX_FIELD_AGE_MS;
  const off: Array<{ path: string; device: number }> = [];
  let logs = 0;
  for (const s of collectSignatures(next)) {
    const prev = before.get(sigKey(s));
    if (prev) {
      if (prev.sig.v == null) delete s.sig.v;
      else s.sig.v = prev.sig.v;
      continue;
    }
    const device = s.sig.t as number;
    if (Math.abs(now - device) > CLOCK_SLACK_MS) off.push({ path: s.path, device });
    if (plausible(device)) continue;
    // Log lines keep distinct times, so none is taken for another.
    s.sig.t = s.path.startsWith('log[') ? now + logs++ : now;
  }
  for (const b of list(next.bookins)) {
    const o = list(old?.bookins).find((x) => x.id === b?.id);
    if (!b || typeof b !== 'object') continue;
    if (!o && !plausible(b.inAt)) b.inAt = now;
    if (b.outAt != null && o?.outAt == null && !plausible(b.outAt)) b.outAt = now;
  }
  list(next.dailyWindows).forEach((w, i) => {
    const o = list(old?.dailyWindows)[i];
    if (w?.rb && !o?.rb) w.ra = w.rb.t;
    if (w?.cb && !o?.cb) w.ca = w.cb.t;
    if (w?.hpm && !o?.hpm) w.ha = w.hpm.t;
  });
  if (old?.status !== next.status) {
    if (next.status === 'open' && old?.status === 'pm') next.openedAt = now;
    if (next.status === 'closed' || next.status === 'cancelled') next.closedAt = now;
  }
  return off;
}

export function stripServerFields(p: PermitJson): PermitJson {
  const f = { ...(p.f ?? {}) };
  for (const k of SERVER_FIELD_KEYS) delete f[k];
  return { ...p, f };
}

export interface ChangeCheck {
  ok: boolean;
  error?: string;
  /** Server must assign a new permit number. */
  assignNumber?: boolean;
  /** Signatures added by this change (to stamp with a server #CODE). */
  newSignatures?: SignatureRef[];
}

const deny = (error: string): ChangeCheck => ({ ok: false, error });

/**
 * Validates one permit change by [actor].
 * [old] is the stored permit (null for a create). [tap] is the linked TAP for
 * ENR notices; [enrApproved] tells whether a TAP's Master ENR is approved
 * for the TAP as it is now.
 */
export function checkChange(args: {
  old: PermitJson | null;
  next: PermitJson;
  actor: Actor;
  tap?: PermitJson | null;
  enrApproved?: boolean;
}): ChangeCheck {
  const { actor } = args;
  const next = stripServerFields(args.next);
  const old = args.old ? stripServerFields(args.old) : null;

  if (!ROLES.includes(actor.role)) return deny('unknown role');
  if (!next || typeof next !== 'object' || typeof next.f !== 'object') return deny('malformed permit');
  if (!/^[a-z0-9]{6,40}$/.test(str(next.id))) return deny('invalid id');

  let assignNumber = false;

  if (old === null) {
    // ---- create
    if (next.type === 'ENR') {
      const tap = args.tap;
      if (!tap || tap.id !== next.tapId) return deny('ENR must reference its TAP');
      if (tap.project !== next.project) return deny('project mismatch');
      if (tap.status !== 'pm' || !needsEnr(tap)) return deny('TAP is not waiting for an ENR notice');
      if (actor.role !== pmOf(tap)) return deny(`${actor.role} may not create ENR notices`);
      if (next.status !== 'enr-sent') return deny('new ENR must be enr-sent');
      assignNumber = true;
    } else {
      if (!['TAP', 'GWP', 'SWAP'].includes(next.type)) return deny('invalid type');
      if (actor.role !== 'PIC') return deny('only the PIC can submit a request');
      if (next.status !== 'ehs') return deny('new permit must start at EHS validation');
      if (next.number) return deny('number is assigned by the server');
    }
  } else {
    // ---- update
    for (const k of ['id', 'project', 'type', 'tapId', 'ref'] as const) {
      if (str(old[k]) !== str(next[k])) return deny(`${k} cannot change`);
    }
    const table = old.type === 'ENR' ? ENR_TRANSITIONS : TRANSITIONS;
    const rule = table[`${old.status}>${next.status}`];
    if (!rule) return deny(`transition ${old.status} -> ${next.status} not allowed`);
    // A resubmitted TAP may now belong to the other PM, who replaces the notice.
    const replaces = old.type === 'ENR' && next.status === 'enr-rejected' && !!args.tap &&
      !isEnrCurrent(old, args.tap) && actor.role === pmOf(args.tap);
    if (!rule(old).includes(actor.role) && !replaces) {
      return deny(`${actor.role} may not move ${old.status} -> ${next.status}`);
    }
    if (old.type !== 'ENR' && old.status === 'pm' && next.status === 'open') {
      if (needsEnr(old) && !args.enrApproved) return deny('Master ENR must be approved before issue');
      assignNumber = true;
    } else if (str(old.number) !== str(next.number)) {
      return deny('number cannot change');
    }

    // Form fields: editable only when the PIC resubmits; closure may
    // update area conditions (`cond`).
    const changed = new Set<string>();
    for (const k of new Set([...Object.keys(old.f), ...Object.keys(next.f)])) {
      if (stable(old.f[k]) !== stable(next.f[k])) changed.add(k);
    }
    const resubmit = old.status === 'rejected' && next.status === 'ehs';
    const closing = old.status === 'open' && next.status === 'closing';
    if (changed.size > 0 && !resubmit && !(closing && [...changed].every((k) => k === 'cond'))) {
      return deny(`form fields cannot change here: ${[...changed].join(', ')}`);
    }
  }

  // Signatures: existing ones are immutable; new ones must be the actor's own.
  const before = new Map((old ? collectSignatures(old) : []).map((s) => [sigKey(s), s]));
  const after = collectSignatures(next);
  const afterKeys = new Set(after.map(sigKey));
  // Records the workflow legitimately replaces: a resubmit restarts the
  // approval chain; a new return / suspension replaces the previous one.
  const replaceable = (path: string): boolean => {
    if (!old) return false;
    if (old.status === 'rejected' && next.status === 'ehs') return /^sig\.(req|pic|ehs|host)$/.test(path);
    if (next.status === 'rejected') return path === 'rej';
    if (next.status === 'suspended') return path === 'susp';
    return false;
  };
  for (const [k, s] of before) {
    if (!afterKeys.has(k) && !replaceable(s.path)) {
      return deny(`existing signature removed: ${s.path}`);
    }
  }
  const newSignatures: SignatureRef[] = [];
  for (const s of after) {
    const prev = before.get(sigKey(s));
    if (prev) {
      if (stable(prev.sig) !== stable(s.sig)) return deny(`existing signature changed: ${s.path}`);
      continue;
    }
    // A PM recording a paper ENR response types the engineer's name; the
    // PM's own receipt is the nested `rec` signature.
    const paperEnr = old?.type === 'ENR' && (s.path === 'endorse' || s.path === 'approval');
    if (paperEnr) {
      if (s.sig.ch === 'qr-portal') return deny('portal responses come only from the ENR link');
      continue;
    }
    if (s.sig.r !== actor.role || str(s.sig.n).trim() !== actor.name.trim()) {
      return deny(`signature ${s.path} must be signed by ${actor.role} ${actor.name}`);
    }
    const owner = PATH_ROLES.find(([re]) => re.test(s.path));
    if (owner && !owner[1](old ?? next).includes(actor.role)) {
      return deny(`${actor.role} may not sign ${s.path}`);
    }
    if (!s.path.startsWith('log')) newSignatures.push(s);
  }

  const enrStale = old?.type === 'ENR' && !!args.tap && !isEnrCurrent(old, args.tap);
  const bad = checkContent(old, next, actor, newSignatures, enrStale);
  if (bad) return deny(bad);
  return { ok: true, assignNumber, newSignatures };
}

// ------------------------------------------------------------------ #CODE

const enc = new TextEncoder();

export async function hmacHex(secretHex: string, message: string): Promise<string> {
  const keyBytes = new Uint8Array(secretHex.match(/../g)!.map((h) => parseInt(h, 16)));
  const key = await crypto.subtle.importKey('raw', keyBytes, { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  const mac = new Uint8Array(await crypto.subtle.sign('HMAC', key, enc.encode(message)));
  return [...mac].map((b) => b.toString(16).padStart(2, '0')).join('');
}

/** 8-hex-char server #CODE bound to permit, act, signer and time. */
export async function serverCode(secretHex: string, permitId: string, s: SignatureRef): Promise<string> {
  const mac = await hmacHex(secretHex, `${permitId}|${s.path}|${s.sig.n}|${s.sig.r ?? ''}|${s.sig.t}`);
  return mac.slice(0, 8).toUpperCase();
}

export async function sha256Hex(text: string): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest('SHA-256', enc.encode(text)));
  return [...d].map((b) => b.toString(16).padStart(2, '0')).join('');
}

export function randomToken(bytes = 32): string {
  const b = new Uint8Array(bytes);
  crypto.getRandomValues(b);
  return [...b].map((x) => x.toString(16).padStart(2, '0')).join('');
}

/** Sets `v` on a signature record found at [path] inside [root]. */
export function setAtPath(root: Json, path: string, key: string, value: Json): void {
  const parts = path.match(/[^.[\]]+/g) ?? [];
  let node = root;
  for (const p of parts) node = node?.[/^\d+$/.test(p) ? Number(p) : p];
  if (node && typeof node === 'object') node[key] = value;
}
