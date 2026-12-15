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
  if (p.type === 'ENR' || p.type === 'TAP') return 'PMP';
  if (p.type === 'SWAP') return side(str(p.f?.host), str(p.f?.workFor));
  return side(str(p.f?.company), str(p.f?.workFor));
}

export function needsEnr(p: PermitJson): boolean {
  const req = str(p.f?.enrReq);
  return p.type === 'TAP' && req !== '' && req !== 'None';
}

export function closerOf(p: PermitJson): Role {
  return p.type === 'SWAP' ? 'HOST' : pmOf(p);
}

type RoleRule = (p: PermitJson) => Role[];
const pm: RoleRule = (p) => [pmOf(p)];
const fixed = (...r: Role[]): RoleRule => () => r;

/** Allowed status transitions for TAP / GWP / SWAP, keyed `old>new`. */
const TRANSITIONS: Record<string, RoleRule> = {
  'pic>ehs': fixed('PIC'),
  'pic>rejected': fixed('PIC'),
  'ehs>pm': fixed('EHS'),
  'ehs>host': fixed('EHS'),
  'ehs>rejected': fixed('EHS'),
  'host>pm': fixed('HOST'),
  'host>rejected': fixed('HOST'),
  'pm>open': pm,
  'pm>rejected': pm,
  'rejected>pic': fixed('REQ'),
  'open>closing': fixed('PIC'),
  'open>suspended': (p) => ['EHS', 'HOST', pmOf(p)],
  'open>cancelled': (p) => ['PIC', 'EHS', 'HOST', pmOf(p)],
  'suspended>open': pm,
  'suspended>cancelled': pm,
  'closing>closed': (p) => [closerOf(p)],
  // Updates without a status change (book-in/out, daily windows, renewals, logs).
  'open>open': (p) => ['PIC', 'EHS', 'HOST', pmOf(p)],
  'pm>pm': pm,
};

/** ENR notices: PM records paper responses; QR links go through enr-link. */
const ENR_TRANSITIONS: Record<string, RoleRule> = {
  'enr-sent>enr-endorsed': pm,
  'enr-sent>returned': pm,
  'enr-sent>approved': pm,
  'enr-sent>enr-rejected': pm,
  'enr-endorsed>approved': pm,
  'enr-endorsed>enr-rejected': pm,
  'returned>enr-rejected': pm,
  'enr-sent>enr-sent': pm,
  'enr-endorsed>enr-endorsed': pm,
};

/**
 * Which role may add a signature at each path. Transitions such as `open>open`
 * admit several roles; this keeps each act with its owner (a PIC cannot add a
 * PM confirmation). Paths not listed are governed by the transition rule.
 */
const PATH_ROLES: Array<[RegExp, RoleRule]> = [
  [/^sig\.req$/, fixed('REQ')],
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
 * ENR notices; [enrApproved] tells whether a TAP's Master ENR is approved.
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
      if (actor.role !== 'REQ') return deny('only the Requester can submit');
      if (next.status !== 'pic') return deny('new permit must start at PIC check');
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
    if (!rule(old).includes(actor.role)) {
      return deny(`${actor.role} may not move ${old.status} -> ${next.status}`);
    }
    if (old.type !== 'ENR' && old.status === 'pm' && next.status === 'open') {
      if (needsEnr(old) && !args.enrApproved) return deny('Master ENR must be approved before issue');
      assignNumber = true;
    } else if (str(old.number) !== str(next.number)) {
      return deny('number cannot change');
    }

    // Form fields: editable only when the Requester resubmits; closure may
    // update area conditions (`cond`).
    const changed = new Set<string>();
    for (const k of new Set([...Object.keys(old.f), ...Object.keys(next.f)])) {
      if (stable(old.f[k]) !== stable(next.f[k])) changed.add(k);
    }
    const resubmit = old.status === 'rejected' && next.status === 'pic';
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
    if (old.status === 'rejected' && next.status === 'pic') return /^sig\.(req|pic|ehs|host)$/.test(path);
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
