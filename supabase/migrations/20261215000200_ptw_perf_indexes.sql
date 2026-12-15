-- Speed audit: index the signature_codes FK. Used when a permit's codes are
-- read for the register/verify and by the on-delete-cascade from permits.
create index if not exists signature_codes_permit_idx
  on public.signature_codes (permit_id);
