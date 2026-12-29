# ALSTOM PTW Online — Claude Code Testing & Engineering Guide

## 1. Environment & Commands

Flutter SDK is installed at `~/development/flutter/bin` (not always in default shell `$PATH`). Always export it first when running CLI commands:

```bash
export PATH="$HOME/development/flutter/bin:$PATH"
```

### Verification & Run Commands (run from this folder)
```bash
# Static analysis
flutter analyze --no-fatal-infos

# All unit, PDF, and widget tests
flutter test

# Single test file
flutter test test/ptw_engine_test.dart

# Run locally on Chrome / web-server (for live UI or Playwright smoke tests)
flutter run -d chrome
# or headless web-server:
flutter run -d web-server --web-port 8080

# Production builds (only when asked)
flutter build web --release --no-web-resources-cdn --base-href "/ptw-online-flutter/"
flutter build apk --release
```

- **Live Deployed Web App:** https://ahmedmedhat-dotcom.github.io/ptw-online-flutter/
- **Shared demo (invented permits, no sign-in, no server):** https://ahmedmedhat-dotcom.github.io/ptw-online-flutter/demo/ — built by the same workflow with `--dart-define=PTW_DEMO=true`; same web address as the live site, so it must keep its own browser storage (`BackendConfig.isSharedDemo`)
- **Optional Browser MCP:** `claude mcp add playwright -- npx @playwright/mcp@latest` (useful for visual/DOM smoke checks on the live site or local `localhost:8080`; remember Flutter Web renders on canvas, so use `flutter test` for form/logic assertions).

---

## 2. Architecture & Code Map

- **Entry & Navigation:**
  - [lib/main.dart](lib/main.dart) — App bootstrap, global error handlers, external `#/enr-approve?stage=&no=&token=` deep link (opens ONLY the portal via `EnrDeepLinkGate`)
  - [lib/ui/screens/home_shell.dart](lib/ui/screens/home_shell.dart) — Main shell, role switcher (`PIC`, `EHS`, `HOST`, `PMA`, `PMP`), navigation
- **Core Config & Utilities:**
  - [lib/core/config/ptw_config.dart](lib/core/config/ptw_config.dart) — `ProjectCode` (`CL1`, `CL2`, `CL3`, `B10`), partners (`RME`, `CP`, `RME & CP`), `PtwRole`, `PermitType` (`TAP`, `GWP`, `SWAP`, `ENR`), `Discipline` presets (`Civil`, `Track`, `Signalling`, `Telecom`, `Power`, `E&M`, `Survey`)
  - [lib/core/utils/kp_parser.dart](lib/core/utils/kp_parser.dart) — `PtwFormatters.parseKpMeters` / `parseKpMetersOrNull` (handles `12+300`, plain km `12`, `KP 12.5`, and Arabic-Indic numerals)
  - [lib/core/utils/csv_exporter.dart](lib/core/utils/csv_exporter.dart) — Register CSV export (screen table and copy)
  - [lib/core/utils/excel_register.dart](lib/core/utils/excel_register.dart) — Excel register export: fills the official workbook of each project (`assets/register/`, as issued, never with data in it). Requirement and status must be the exact dropdown words, because the "Summary & Guide" formulas count them; the ENR Notice has no line of its own
  - [lib/core/utils/site_brief_formatter.dart](lib/core/utils/site_brief_formatter.dart) — Daily WhatsApp brief formatter
- **Domain, State & Models:**
  - [lib/domain/ptw_engine.dart](lib/domain/ptw_engine.dart) — `PtwEngine`: workflow routing (`pmOf`), sequential numbering (`nextPermitNumber`), clash detection (`findClashes`), 30-day max duration, Cut line + Slackness 8 km/h pairing, 500 m warning for 30 km/h, Master + Daily ENR Windows, two-stage external ENR approval, weekly renewals, signature rules (`signActs`, `freshSignActs`)
  - [lib/state/ptw_controller.dart](lib/state/ptw_controller.dart) — Application state & persistence orchestration
  - [lib/data/models/permit_models.dart](lib/data/models/permit_models.dart) — `Permit`, `SignatureRecord`, `RenewalRecord`, `DailyEnrWindow`, etc.
  - [lib/data/repositories/local_permit_repository.dart](lib/data/repositories/local_permit_repository.dart) — Local persistence + sample seed data ([lib/data/seed/sample_permits.dart](lib/data/seed/sample_permits.dart))
- **Arabic / English screens:** `lib/core/i18n/` — button in the header and on sign-in (`PtwController.setArabic`, remembered per device). Translation happens only when a text is shown (`tr`), keyed by the English text; stored data, register, CSV, WhatsApp brief and PDF forms stay in English. UI files import `material.dart` with `hide Text, TextField` and use `tr_widgets.dart`. Every new screen text needs an entry in `arabic.dart` (`test/arabic_test.dart` fails without it); show what users typed with `Text(..., typed: true)`. Arabic typed by users is printed as typed through `lib/pdf/arabic_pdf.dart`; form pages use `PdfFormShared.sheet` so long texts never disappear.
- **UI & Theme:**
  - [lib/theme/alstom_brand_theme.dart](lib/theme/alstom_brand_theme.dart) — Single-source ALSTOM visual identity tokens (Light Mode default matching `alstom.com`)
  - [lib/ui/screens/new_request_screen.dart](lib/ui/screens/new_request_screen.dart) — Create / edit returned permits before resubmit + Continue as new permit
  - [lib/ui/screens/permit_detail_screen.dart](lib/ui/screens/permit_detail_screen.dart) — Permit review, EHS optional validator notes, Daily ENR Window request/confirm/handback, book-in/out, suspend/resume, close, cancel, View form PDF
  - [lib/ui/screens/enr_external_portal_screen.dart](lib/ui/screens/enr_external_portal_screen.dart) — Zero-PIN two-stage external ENR approval (`Link #1` Resident Eng. -> auto-generated `Link #2` Track Eng.); every view/action is checked by `EnrLinkPolicy`
  - [lib/ui/widgets/live_block_countdown_banner.dart](lib/ui/widgets/live_block_countdown_banner.dart) — Live daily block countdown banner
  - [lib/ui/widgets/signature_dialog.dart](lib/ui/widgets/signature_dialog.dart) — Draw once + 4-digit PIN (PBKDF2 + lockout); fresh drawing required for `issue`, `close`, `cancel-open`
- **ENR Notice (Ifada) is part of its TAP:** it keeps its own record, number and two-link approval underneath, but the app never lists it on its own; it is shown and handled inside the TAP detail screen (a task on it shows on the TAP), and it is printed as the last page of the TAP form (attached photos come after it).
- **Official A4 PDF Builders (keep official paper-form layout, NOT app theme):**
  - [lib/pdf/ptw_pdf_service.dart](lib/pdf/ptw_pdf_service.dart), [lib/pdf/tap_pdf_builder.dart](lib/pdf/tap_pdf_builder.dart), [lib/pdf/gwp_pdf_builder.dart](lib/pdf/gwp_pdf_builder.dart), [lib/pdf/swap_pdf_builder.dart](lib/pdf/swap_pdf_builder.dart), [lib/pdf/enr_pdf_builder.dart](lib/pdf/enr_pdf_builder.dart), [lib/pdf/official_form_styles.dart](lib/pdf/official_form_styles.dart)
- **Security & Reliability:**
  - [lib/domain/access_policy.dart](lib/domain/access_policy.dart) — `PtwAccessPolicy`: who may perform each action; enforced in `PtwController` (`_ensure` throws `PtwAccessDenied`)
  - [lib/domain/enr_link_policy.dart](lib/domain/enr_link_policy.dart) — 256-bit ENR link tokens, 7-day expiry, single use, deep-link parsing
  - [lib/core/security/pin_hasher.dart](lib/core/security/pin_hasher.dart), [lib/core/security/pin_lockout.dart](lib/core/security/pin_lockout.dart) — salted PBKDF2-HMAC-SHA256 (legacy `h53` hashes upgraded on next correct PIN); 5 wrong PINs -> escalating lock
  - [lib/core/logging/error_log.dart](lib/core/logging/error_log.dart) — structured local error log (`ptw.errors`), `remoteSink` hook for Sentry/Crashlytics
  - Storage: versioned envelope `{"schema":3,"permits":[...]}`; photos/signature images (data URLs ≥ 1 KB) are kept out of it as `ptwimg:<sha256>` in [lib/data/storage/image_store.dart](lib/data/storage/image_store.dart) (IndexedDB on web, own prefs keys elsewhere) and put back on load, so models/UI/PDF/`#CODE` see full permits; a full browser store raises `PermitStoreFull` ("Not saved") and the screen reverts; unreadable data is preserved in `ptw.v2.corrupt` (never re-seeded silently); reset/import keep `ptw.v2.backup`; JSON export/import in the header menu
- **Existing Tests:**
  - [test/ptw_engine_test.dart](test/ptw_engine_test.dart)
  - [test/pdf_generation_test.dart](test/pdf_generation_test.dart)
  - [test/app_smoke_test.dart](test/app_smoke_test.dart)
  - [test/review_fixes_test.dart](test/review_fixes_test.dart), [test/server_contract_test.dart](test/server_contract_test.dart) (needs node + `npm install` in `supabase/`)

---

## 3. Non-Negotiable Domain Invariants (Verify in Tests, Never Change Silently)

1. **Permit Duration Limit:** Exact `30` days maximum (`Date to - Date from > 30 days` must block submission across all permit types including TAP+ENR). Returned permits can be edited before resubmit, and `Continue as new permit` copies details into a new numbered permit.
2. **Cut Line + Slackness 8 km/h Coupling:** Selecting `Cut line` on a track automatically applies `Slackness 8 km/h` on the opposite track (UP <-> DOWN) across UI chips, Appendix 4 count, cross-track clash checks, TAP/ENR PDFs, and CSV Register. Standalone `Slackness 8 km/h` remains selectable independently.
3. **30 km/h Appendix 4 Warning:** Trigger a warning when a `30 km/h` slackness zone exceeds `500 m` per direction (UP / DOWN), in addition to the max-2-locations rule.
4. **KP Length Calculation:** Plain integers like `12` to `14` mean `KP 12+000` to `KP 14+000` (`2000 m` / `2.0 km`), never `2 m`.
5. **Two-Layer ENR & PIC Daily Requests:**
   - Master ENR Notice covers the full TAP period and must be approved before issuing a TAP requiring ENR.
   - Daily ENR Windows (`Planned -> Requested -> Confirmed -> Handed back / Cancelled`) are generated at D-1, requested by the **PIC**, confirmed by **PM**, and require handback before Go-ahead / Book-in completes safely.
6. **Two-Stage External ENR Signing:** Resident Engineer signs `Link #1` (zero PIN) -> system auto-generates `Link #2` for the Track Engineer -> Master ENR approves only after both sign.
7. **EHS Optional Validator Notes:** EHS validator can attach optional instructions/notes on approval without rejecting the permit.
8. **Signatures & Official PDFs:** Draw once + 4-digit PIN for routine acts; mandatory fresh drawing for `issue`, `close`, and `cancel-open` + verification `#CODE`. Printed PDFs keep the official paper layout with automatic `Page X of Y` and weekly renewal mini-signature + `#CODE`.
9. **Sample Data Only:** Never introduce real project/person data.
10. **Security guards:** Role checks live in `PtwAccessPolicy` and must stay enforced inside `PtwController`, not only in the UI. External ENR actions require a valid `EnrLinkPolicy` token. Never re-seed or overwrite stored permits on a read error. CSV cells go through `CsvRegisterExporter.neutralizeFormula`.
11. **ENR notice scope:** an ENR approval covers the TAP only as it was signed (`f.tapScope`, `PtwEngine.isEnrCurrent` / `policy.ts isEnrCurrent`). If the TAP's KPs, dates, track or work change, a new notice is needed.
12. **Issuer:** a TAP and its ENR Notice / daily windows belong to the Permit Manager of the company doing the work (`ALSTOM` or a subcontractor for ALSTOM -> `PMA`, otherwise `PMP`), like a GWP; SWAP stays with the Host's PM. Once a PM has signed, it stays with that PM (`PtwEngine.pmOf` / `policy.ts pmOf`).
13. **The PIC requests:** a permit starts at `ehs`, submitted by the PIC (also for a subcontractor: `company: Subcontractor` + `subName` + `workFor`); one act signs both `sig.req` and `sig.pic`. The forms are approved by PIC, EHS and Permit Manager (`PdfFormShared.approvalRows`); a Requester box is printed only on older permits a separate Requester signed (`hasSeparateRequester`). Only that PIC (`sig.pic` name) books in and out (`bookOwnerBlock` / `checkField`). `REQ` and the status `pic` stay only for permits made before this.
14. **Daily time:** `timeFrom` / `timeTo` are required on every type, 12 hours at most (`validateDailyTime` / `checkForm`); past midnight is allowed, equal times are 24 hours. PIC name and phone are `pic` + `picPhone` (`PtwEngine.picLabel`; older permits keep both in `pic`).
15. **Attached photos:** `workersPhotos` (all types, max 6) and `ehsPhotos` (type -> max 3), sent once with the request; printed after the form, one per page (`PtwEngine.attachedPhotos`), never shown in the external ENR link. On a TAP or GWP at least one EHS permit is required (`validateEhsPermits` / `checkEhsPermits`); the EHS validator is warned on requests sent before this rule without one. A ticked EHS permit needs its photo (`Other` also its name); there is no number field, and the form prints `No. (attached)`. Numbers in `ehsP` are from older permits.
16. **People first:** a book-out can always be recorded (also suspended, closing or cancelled); no closure while someone is booked in. The server checks each step's signature, field changes and time itself (`checkContent` / `checkField` / `stampTimes` in `policy.ts`): change those together with `PtwController`, and run `test/server_contract_test.dart` (app against the real handlers).
17. **LOT 1 numbers** follow section 13 of its procedure: `ALS-LT1-<code>-OPC-TAP-FRM-0001`. The PIC gives the code (`numCode`: `Secxx` for TAP; `EISxx`, `SERxx` or `Lxxx` for GWP and SWAP); one running number per type for the whole LOT (`PtwEngine.numberPrefix` / `policy.ts permitNumber`, counter in `next_permit_number`). Other projects keep `CL2-TAP-0001`; the ENR Notice keeps `CL1-ENR-0001`; requests sent before the code keep the old format. On screen a project is shown by its name (`CATLDP-LOT 1`), never by its prefix.
18. **Printed forms follow the issued ones:** `formCode` / `formRev` in `ptw_config.dart` give the code and revision at the top of each page (LOT 1 `ALS-LT1-Secxx-OPC-TAP-FRM`, others `CL2-PMG-FRM-TAP`; Rev B, SWAP outside LOT 1 Rev A). Change a revision only together with the contents. TAP: page 1 Parts 1–4, page 2 Parts 5–6 (more log pages when full), then the ENR Notice (Parts A–C, no code or number of its own). Agreed differences: no Requester signature on the SWAP; Excavation is also an EHS permit of the GWP.

> **Backend (Supabase, optional at build time):** without `--dart-define=SUPABASE_URL` / `SUPABASE_PUBLISHABLE_KEY` the app is the local demo (role picked on the device, data in localStorage). With them: email/password sign-in, roles from `memberships`, every write through the `ptw-commit` Edge Function (workflow + role + signer checks, server numbers, HMAC `#CODE`, version check, audit log), ENR links stored hashed on the server (`enr-link`, public, rate-limited); photos/drawings stored once in `permit_images` (per project + SHA-256, permits hold `ptwimg:<hash>`), downloaded once per device into IndexedDB `ptw-server-images`, and only new ones uploaded; every 45 s the app pulls only permits changed since its cursor (`fetchPermitsChangedSince`). Code: `supabase/` (migrations, `functions/_shared/policy.ts` mirrors `PtwAccessPolicy` — keep both in sync), `lib/data/remote/`, `lib/data/repositories/remote_permit_repository.dart`. Backend tests: `cd supabase && npm install && npm test && npm run typecheck` (PGlite, no Docker). Setup: [docs/backend-supabase-setup.md](docs/backend-supabase-setup.md).

---

## 4. Workflow Rules for Claude Code When Testing

- **Inspect & Test First:** Always run `flutter analyze --no-fatal-infos` and `flutter test` before modifying anything.
- **Report Before Fixing (unless asked to fix):** When auditing the app, write failing/regression tests or reproduce bugs first and present a clear bug/edge-case report (file, line, reproduction, expected vs actual) before changing production code.
- **No Unsolicited Pushes or Destructive Git Ops:** Do not run `git push`, reset, or overwrite `PTW_Antigravity_Package/` without explicit approval.
