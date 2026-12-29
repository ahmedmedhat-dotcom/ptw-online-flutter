# ALSTOM PTW Online — Handoff for the next agent

Last updated: 19 December 2026 · Branch `main` @ `78885c4` (pushed, CI green, live)

This file is the single entry point to the Permit To Work (PTW) work: the app, the backend, the presentation material, what is live, and what is still open. Read it first, then [CLAUDE.md](../CLAUDE.md), which holds the commands, code map and domain rules that must not change.

---

## 1. Working with the owner

- The owner writes in Egyptian Arabic. Reply in Egyptian Arabic and keep technical terms in English.
- The owner is not a developer. Explain decisions in plain words, recommend one option, and ask only when the choice is genuinely theirs.
- Ask before: `git push`, anything destructive, paid services, and real user/person data. Commit messages end with the co-author line from the session's instructions.
- **Sample data only** in code and documents. Never put a real person's name, email or phone number in the repository or in generated documents.
- Never enter passwords or verification codes for the owner, and never print secrets. The Supabase `service_role` key must never reach the app, a document or the chat. The publishable key is designed to be public, but don't paste it in full anyway.
- A Stop hook carries the owner's standing goal ("solve everything, taking into account everything you found and everything Gemini found"). It will keep listing items that wait on the owner (team accounts, on-device confirmation). Those are blocked on the owner and you can't do them yourself. The owner can run `/goal clear` to stop the reminders.

---

## 2. What the app is

An electronic Permit To Work system for railway projects. It turns the official paper forms (TAP, GWP, SWAP, ENR) into an approval workflow with signatures, `#CODE` verification, clash detection, and PDFs that keep the official paper layout.

| | |
|---|---|
| Client | Flutter (web on GitHub Pages; Android APK builds; iOS through Safari "Add to Home Screen") |
| Backend | Supabase (Postgres + RLS + 3 Edge Functions), Frankfurt region |
| Live site | https://ahmedmedhat-dotcom.github.io/ptw-online-flutter/ (server mode, sign-in required) |
| Supabase project ref | `kdjlcwqqviezjqbshwxl` |
| Repo | GitHub, `main` protected (no force push, no deletion; CI check `build` required) |

**Two run modes.** Built without `--dart-define=SUPABASE_URL` / `SUPABASE_PUBLISHABLE_KEY` it is a local demo (role picked on the device, sample data in browser storage). Built with them it is server mode: email/password sign-in, roles from `memberships`, every write through `ptw-commit`. The GitHub Actions deploy passes both from repository **variables**, so the live site is in server mode.

### Domain in one minute

- **Permit types:** TAP (track access), GWP (general work), SWAP (shared works area), ENR (engineering notice; belongs to a TAP).
- **Roles:** PIC (requests the permit; REQ is old and read-only), EHS, HOST, PMA (ALSTOM permit manager), PMP (partner permit manager). `PtwEngine.pmOf` picks PMA or PMP.
- **Lifecycle:** REQ submit → PIC check → EHS validate → PM issue (open) → daily book-in/out → weekly renewal → close. Can be returned, cancelled, suspended/resumed.
- **ENR, two layers:** a Master ENR Notice covers the whole TAP period and must be approved before the TAP is issued; Daily ENR Windows are generated at D-1, requested by the PIC, confirmed by the PM, handed back before book-in completes.
- **External ENR approval:** Link #1 (Resident Engineer, no account, no PIN) → auto Link #2 (Track Engineer) → approved after both sign. Links are 256-bit, single use, 7-day expiry, stored hashed on the server.
- The 10 invariants in CLAUDE.md §3 are covered by tests. Don't change them without the owner deciding.

---

## 3. Code map (where to look)

Full map in CLAUDE.md §2. The parts touched most recently:

| Area | Files |
|---|---|
| Domain rules | `lib/domain/ptw_engine.dart`, `lib/domain/access_policy.dart`, `lib/domain/enr_link_policy.dart` |
| State | `lib/state/ptw_controller.dart` (outbox sync + 45 s `pullChanges()` refresh) |
| Server client | `lib/data/remote/ptw_backend.dart`, `supabase_ptw_backend.dart`, `lib/data/repositories/remote_permit_repository.dart` |
| Images | `lib/data/storage/image_store*.dart` (device: IndexedDB `ptw-images`; server cache: `ptw-server-images`) |
| Screens | `lib/ui/screens/permit_detail_screen.dart`, `permits_list_detail_view.dart`, `home_shell.dart` |
| PDFs | `lib/pdf/tap_pdf_builder.dart` (now appends the ENR page), `enr_pdf_builder.dart` |
| Backend | `supabase/migrations/*.sql` (4 files), `supabase/functions/{ptw-commit,enr-link,verify-code}`, `supabase/functions/_shared/{handlers,policy,supabase_db}.ts` |
| Backend tests | `supabase/tests/*.mjs` (PGlite = real Postgres in memory, no Docker) |
| Backup | `supabase/backup.sh` → `supabase/backups/` (git-ignored, contains personal data) |

`supabase/functions/_shared/policy.ts` mirrors `PtwAccessPolicy` in Dart. **Keep both in sync** when you change who may do what.

---

## 4. Verify before and after any change

```bash
export PATH="$HOME/development/flutter/bin:$PATH"
flutter analyze --no-fatal-infos   # expect 26 infos, 0 warnings, 0 errors
flutter test                        # expect 70 passed
cd supabase && npm install && npm test && npm run typecheck   # expect 35 passed, tsc clean
```

Last run (after `78885c4`): Flutter 70/70, analyze 26 infos only, backend 35/35. The repo is **not** `dart format`-clean; don't run `dart format` on whole files, or you'll get huge noise diffs. Format only the lines you change.

Supabase CLI runs through `npx supabase@latest` (no global install, no Docker). Remote commands need `--remote` and, where asked, `--yes`. Use `db query --remote --read-only` for read-only queries. Deploy functions with `npx supabase functions deploy <name> --project-ref kdjlcwqqviezjqbshwxl`.

---

## 5. What is live and verified

| Item | State |
|---|---|
| Server mode on the live site | Live; sign-in screen, clean console; CORS `verify-code` returns 200 from the site origin |
| Owner admin account | Created (owner typed their own password); admin + all 6 roles on CL1 |
| Full workflow on the real server | GWP REQ → PIC → EHS → PMA tested: server numbers (`CL1-GWP-0001`), HMAC `#CODE` valid, audit rows, wrong-role 403, stale-version 409. Test data deleted afterwards |
| Photos stored once on the server | `permit_images` (project + sha256); permit rows hold `ptwimg:<hash>`; missing ref → 409; device downloads each image once |
| Automatic refresh | Every 45 s, only permits changed since the cursor (2-minute overlap, version dedupe) |
| Offline | Book-in/out queued on the device and sent later; approvals/issue are never queued (by design) |
| Speed audit items | Done: O(n) task list, lazy lists, paged Register, font subset (−1.9 MB), image cache sizes, indexes |
| Gemini audit items | Verified in code: reset confirmation, `ptw.v2.corrupt`, `_ensure` guards in the controller, 7-day link TTL, PBKDF2 + 5-try lockout, server HMAC, `allowRuntimeFetching=false`, branch protection |
| `ALLOWED_ORIGINS` secret | Site origin only (`https://ahmedmedhat-dotcom.github.io`). If you widen it for local testing, restore it |
| ENR Notice inside the TAP (latest change, `78885c4`) | Live. See §6 |

---

## 6. Latest change: ENR Notice (Ifada) is part of its TAP

The owner asked for the ENR Notice not to be separate from the TAP, and to be the last page of the TAP PDF. They chose the "PDF + one screen" scope:

- **PDF:** the TAP PDF appends the linked ENR as its last page; the page count includes it (TAP 1 and 2 of 3, ENR 3 of 3). `EnrPdfBuilder.build` takes optional `pageNumber` / `totalPages`, which default to 1/1 for the standalone ENR PDF that the external portal still uses.
- **Screen:** the TAP detail screen shows an "ENR Notice (Ifada)" section (details, status, response/signatures) and the ENR action panels (Link #1 / Link #2).
- **Lists:** ENR rows are hidden from All permits and My tasks, and ENR is removed from the type filter. A task on an ENR shows on its TAP, prefixed "ENR:". Selecting an ENR opens its TAP.
- **Unchanged on purpose:** the ENR still has its own record, number (`CL1-ENR-xxxx`), two-link approval, server policy and portal. No server or data migration was needed.
- **Left as is, owner may decide:** the **Register** screen and the CSV export still list ENR rows, because they are the official log. Ask the owner before hiding them there.
- Tests: `test/pdf_generation_test.dart` ("TAP PDF carries its ENR Notice as the last page"), `test/app_smoke_test.dart` ("ENR Notice is part of its TAP, not a separate list entry"; fails on the old UI).

---

## 7. Presentation material

There is **no slide deck** in the repository. The presentation material is the guide and test report written for an IT reviewer:

| File | Content |
|---|---|
| `docs/PTW_Online_Guide_and_Test_Report.pdf` | Arabic (RTL), 17 pages |
| `docs/PTW_Online_Guide_and_Test_Report_EN.pdf` | English, 19 pages |
| `docs/guide-src/` | Sources to rebuild both PDFs |

Both PDFs cover: executive summary, permit types and roles, lifecycle, architecture diagram, key files, the 10 invariants, security layers, performance table, data and backups, deployment, a table explaining every test, 17 live-server checks, known limits, and the commit history.

**Current as of `78885c4`** (rebuilt 19 Dec 2026): 105 tests (70 Flutter + 35 backend), ENR-inside-TAP included. Arabic is 17 pages, English 19. They are untracked; the owner hasn't decided whether to commit them.

To rebuild (macOS, Google Chrome installed):

```bash
cd docs/guide-src
# 1. refresh flutter_tests.json and backend_tests.txt from a fresh test run
#    (flutter_tests.json maps test file -> [[test name, "success"|"error"], ...];
#     backend_tests.txt is the node:test output lines "✔ name (Xms)").
#    Every test name needs an explanation: Arabic in guide/build.py (AR dict),
#    English in guide/en_text.py (EN dict). The build stops and lists any missing name.
python3 guide/build.py      # -> guide/guide.html    (Arabic)
python3 guide/build_en.py   # -> guide/guide_en.html (English)
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu \
  --no-pdf-header-footer --print-to-pdf="$PWD/guide.pdf" "file://$PWD/guide/guide.html"
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu \
  --no-pdf-header-footer --print-to-pdf="$PWD/guide_en.pdf" "file://$PWD/guide/guide_en.html"
```

HTML printed by Chrome was chosen because it renders Arabic RTL correctly; reportlab does not. The backend group split in `build.py` / `build_en.py` is by position (6 functions, 15 policy, 14 SQL tests), so update it if backend tests are added. When tests change, add each new test's explanation (AR + EN), refresh the two input files, and rebuild.

---

## 8. Builds and devices

- **Android:** `flutter build apk --release` with the two `--dart-define`s (server mode). Latest APK (with the ENR change) is on the owner's Desktop as `ALSTOM-PTW-Online.apk`, about 66 MB. There is no `android/key.properties`, so the release build is **debug-signed**. The Gradle file warns that such an APK must not be distributed. It's OK on the owner's own phone; before handing it to the team or the Play Store, create a release keystore (owner-held passwords) and add `key.properties`.
- **iPhone:** the owner chose the **website route** (Safari → Share → Add to Home Screen). `web/index.html` already has `apple-mobile-web-app-title` "PTW Online", an apple-touch-icon, and `display: standalone`. A native iOS build was started and then stopped at the owner's request. It would need CocoaPods (not installed; no Homebrew; system Ruby 2.6), signing into Xcode with an Apple ID, and an Apple Developer Program membership ($99/year) for builds that don't expire after 7 days.
- Minor: `web/manifest.json` `name` / `short_name` are still `alstom_ptw_online` (Android Chrome "install" label). Not changed yet.

---

## 9. Open items

| # | Item | Waiting on | Notes |
|---|---|---|---|
| 1 | Team accounts | Owner | For each person: name, email, company, project, role(s). Plan: invite by email from Supabase Auth so each person sets their own password (12+ chars), then insert `profiles` + `memberships` by SQL. Public sign-up is closed. Never set passwords yourself |
| 2 | On-device check | Owner | After sign-in the banner should read "Connected to the PTW server". Verified in the built JS only; it needs the owner's own sign-in |
| 3 | Automatic backups | Owner decision (postponed) | Free plan has none. Recommend Supabase Pro ($25/month) before real data. Until then run `cd supabase && ./backup.sh` weekly |
| 4 | Guide PDFs | Owner decision | Up to date; commit or keep local (§7) |
| 5 | Register / CSV ENR rows | Owner decision | Keep (current) or hide like the lists (§6) |
| 6 | Android release signing | Owner (passwords) | Needed before giving the APK to anyone else (§8) |
| 7 | Custom domain | Optional | If added, update `ALLOWED_ORIGINS` and Auth `site_url` |
| 8 | Analyzer infos | Optional | 26 style-only infos (deprecated `material.dart` import notice, curly braces); no warnings |
| 9 | Untracked `speed-engineer-SKILL.md` | — | The owner's own file. Don't touch, commit or delete it |

---

## 10. Recent history

```
78885c4 ENR Notice (Ifada) is part of its TAP: last page of the TAP PDF, handled inside the TAP screen
c8195db Weekly backup script without Docker; Pro plan postponed
5c19c68 Docs: server photo storage and automatic refresh
50717e0 Server photos stored once + automatic refresh of changed permits
2c711e2 Server mode: 'Connected to the PTW server' instead of the demo note
b65c05a Supabase config: 12-char minimum password
f3a2eae Store permit photos outside localStorage (IndexedDB on web)
b98afdf Never lose a local save silently when browser storage is full
```

More background: [docs/backend-supabase-setup.md](backend-supabase-setup.md) (Arabic; setup steps, status, backup decision). [docs/backend-plan-azure.md](backend-plan-azure.md) is a cancelled plan, kept for the record (Supabase was chosen because the system is shared with the partner).
