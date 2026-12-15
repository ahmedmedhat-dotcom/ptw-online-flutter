#!/usr/bin/env bash
# Weekly backup of the PTW server data, no Docker needed (read-only query
# through the Supabase CLI). Writes backups/ptw-backup-YYYY-MM-DD.json.
# Keep the file somewhere safe and encrypted: it holds names and signatures.
# Not included: private.* (code secret, ENR link tokens) - a restored server
# gets a new secret; stored #CODEs stay verifiable from signature_codes.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p backups
out="backups/ptw-backup-$(date +%F).json"

npx --yes supabase@latest db query --remote --read-only "
select json_build_object(
  'taken_at', now(),
  'companies',        (select coalesce(json_agg(t), '[]') from public.companies t),
  'projects',         (select coalesce(json_agg(t), '[]') from public.projects t),
  'profiles',         (select coalesce(json_agg(t), '[]') from public.profiles t),
  'memberships',      (select coalesce(json_agg(t), '[]') from public.memberships t),
  'permits',          (select coalesce(json_agg(t), '[]') from public.permits t),
  'permit_counters',  (select coalesce(json_agg(t), '[]') from public.permit_counters t),
  'permit_images',    (select coalesce(json_agg(t), '[]') from public.permit_images t),
  'signature_codes',  (select coalesce(json_agg(t), '[]') from public.signature_codes t),
  'audit_log',        (select coalesce(json_agg(t), '[]') from public.audit_log t)
) as backup" 2>/dev/null \
  | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const b=JSON.parse(s).rows[0].backup;process.stdout.write(JSON.stringify(b));const n=Object.entries(b).filter(([k])=>k!=="taken_at").map(([k,v])=>k+"="+v.length).join(" ");console.error(n);})' \
  > "$out"

echo "Saved $out ($(wc -c < "$out" | tr -d ' ') bytes)"
