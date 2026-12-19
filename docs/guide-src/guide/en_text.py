# -*- coding: utf-8 -*-
# English "what it proves" for every test (same keys as AR in build.py).
EN = {
 'TAP PDF carries its ENR Notice as the last page':
  'The TAP PDF prints its linked ENR Notice as the last page: 3 pages with an ENR, 2 without.',
 'ENR Notice is part of its TAP, not a separate list entry':
  'The ENR Notice is not listed on its own; it shows inside its TAP screen in the ENR Notice (Ifada) section.',
 'Generates valid A4 PDFs for TAP (2 & 3 pages), GWP, SWAP, and ENR':
  'Produces a valid official A4 PDF for every permit type (TAP with 2 and 3 pages, GWP, SWAP, ENR) with the correct page size.',
 'PinHasher PBKDF2-HMAC-SHA256 matches published test vectors':
  'PIN hashing reproduces the published PBKDF2-HMAC-SHA256 test vectors, so the implementation is correct.',
 'PinHasher salted hash verifies the right PIN only and never repeats':
  'Only the correct PIN verifies, and the same PIN is stored differently each time (salt), so it cannot be guessed from storage.',
 'PinHasher legacy h53 hashes still verify and are flagged for upgrade':
  'Old (h53) PIN hashes still work and are marked for upgrade to the new hash on the next correct entry.',
 'PinHasher malformed stored hashes are rejected':
  'A corrupted stored hash is rejected and never accepted as a valid PIN.',
 'PinLockoutStore locks after 5 wrong PINs, escalates, and unlocks after the wait':
  'After 5 wrong PINs the signer is locked; each lock lasts longer, and it opens again after the wait.',
 'PinLockoutStore lock is capped at one hour':
  'The longest lock is one hour, so site work is never blocked for a whole day.',
 'EnrLinkPolicy issues 256-bit random tokens with expiry':
  'External ENR links carry a random 256-bit token and an expiry date.',
 'EnrLinkPolicy checks token, stage, expiry and single use':
  'A link is refused if the token is wrong, the stage is wrong, it has expired, or it was already used.',
 'EnrLinkPolicy parses deep links and rejects malformed ones':
  'ENR deep links are parsed from the URL; any tampered link is rejected.',
 'CSV export neutralizes formula injection and escapes quotes':
  'The Register CSV is protected against Excel formula injection (e.g. =HYPERLINK) and quotes are escaped.',
 'LocalPermitRepository corrupt data is preserved, never re-seeded':
  'Unreadable stored data is kept (ptw.v2.corrupt) and never silently replaced with sample data.',
 'LocalPermitRepository legacy bare-list data migrates to the versioned envelope':
  'Data in the old format is migrated automatically to the versioned format.',
 'LocalPermitRepository export/import round-trips and invalid imports change nothing':
  'JSON export then import returns exactly the same data; an invalid import file changes nothing.',
 'LocalPermitRepository reset keeps a device backup of the previous data':
  'Reset keeps a backup copy of the data that was there before.',
 'PtwController guards corrupt storage surfaces an error instead of wiping data':
  'If storage is corrupt the app shows an error instead of wiping data.',
 'PtwController guards actions are refused for the wrong role':
  'Any action by a role that is not allowed is refused inside the controller itself, not only in the UI.',
 'PtwController guards ENR two-stage links are single use and stage-bound':
  'Each of the two ENR links can be used once and only for its own stage.',
 'PtwController guards re-issuing a link disables the old one':
  'When the permit manager re-issues a link, the old link stops working.',
 'PtwController guards new PIN profiles are stored with salted PBKDF2':
  'New PINs are stored with salted PBKDF2, never as plain text.',
 'Verification #CODE keyed codes depend on the secret and differ from the public hash':
  'The #CODE depends on a secret key, so nobody can compute it themselves.',
 'Verification #CODE controller signs with a device key and codes are found in the register':
  'Signing produces a #CODE that is found in the Register when verified.',
 'Device storage limit a save that does not fit is undone on screen and reported':
  'If browser storage is full, the save is undone on screen and "Not saved" is shown; nothing is lost silently.',
 'Device storage limit warns before the storage is full':
  'The app warns before storage runs out.',
 'PtwEngine & Utilities parseKpMeters parses standard railway KP, plain km, KP prefix, and Arabic digits':
  'KP input is read in every form: 12+300, 12, KP 12.5 and Arabic-Indic digits.',
 'PtwEngine & Utilities pmOf routes TAP, ENR, GWP, and SWAP correctly':
  'Each permit goes to the correct permit manager (ALSTOM or partner) by type and company.',
 'PtwEngine & Utilities nextPermitNumber increments sequentially per project and type':
  'Numbering is sequential per project and per permit type.',
 'PtwEngine & Utilities findClashes detects overlapping TAP KPs & tracks and GWP rooms':
  'Clash detection: two TAPs on the same KP range and track, or two GWPs in the same room.',
 'PtwEngine & Utilities Appendix 4 500m warning triggers only for Slackness 30 km/h > 500m':
  'The Appendix 4 warning appears only when a 30 km/h slackness exceeds 500 m per direction.',
 'PtwEngine & Utilities h53, pinHash, and 6-char verificationCode are deterministic':
  'Legacy codes give the same result every time (needed for compatibility with old data).',
 'PtwEngine & Utilities CSV exporter builds exact 11 columns for issued CL1 permits':
  'The CSV has exactly the 11 required columns for issued permits.',
 'PtwEngine & Utilities validatePermitDateRange enforces 30 days max duration':
  'A permit lasts at most exactly 30 days; longer requests are refused.',
 'PtwEngine & Utilities overnight Daily ENR Window anchors to start date and ends next day':
  'An overnight daily ENR window starts on its date and ends the next day.',
 'PtwEngine & Utilities generateDailyWindows respects working days, excludes Friday and excludedDates':
  'Daily windows are created for working days only, excluding Fridays and excluded dates.',
 'PtwEngine & Utilities Daily ENR tasks surface at D-1, block book-in when overdue/unconfirmed, and support weekly renewal':
  'Daily ENR tasks appear on D-1, book-in is blocked when the window is not confirmed, and weekly renewal works.',
 'PtwEngine & Utilities Permit JSON round-trip preserves dailyWindows and portal signatures':
  'Converting a permit to JSON and back keeps daily windows and portal signatures.',
 'PtwEngine & Utilities Cut line on UP/DOWN auto-applies Slackness 8 km/h on adjacent track & counts in Appendix 4':
  'Choosing Cut line on one track automatically applies Slackness 8 km/h on the other track and counts it in Appendix 4.',
 'PtwEngine & Utilities todosForRole matches todoForRole for every permit and role':
  'The fast task-list calculation gives exactly the same result as the original for every permit and role.',
 'not signed in: sign-in screen, no permits':
  'Without sign-in: the sign-in screen is shown and no permit is visible.',
 'sign in loads account, roles and permits; wrong password refused':
  'Sign-in loads the account, roles and permits; a wrong password is refused.',
 'roles and projects are limited to the account':
  'A user sees only the projects and roles in their account and cannot change their own name.',
 'account without roles is signed out with a clear message':
  'An account with no roles is signed out with a clear message.',
 'actions are committed to the server with the known version':
  'Every action is sent to the server with its version number, so nobody overwrites someone else\'s work.',
 'role guard still runs before anything is sent':
  'The role check runs on the device before anything is sent.',
 'conflict: nothing changes locally, latest data is reloaded':
  'If someone else changed the permit at the same time, nothing changes and the latest copy is loaded.',
 'ENR link token is fetched for the PM and kept in memory only':
  'The ENR link token is given to the permit manager only and kept in memory, never stored.',
 'server-made ENR records survive the app JSON round-trip unchanged':
  'ENR records created by the server come back unchanged after the app reads them.',
 'Verify #CODE asks the server for 8-character codes':
  'Verifying an 8-character #CODE queries the server.',
 'offline book-in/out book-in is queued offline, shown locally, sent later in one commit':
  'A book-in with no connection is saved on the device, shown, and sent when the connection returns.',
 'offline book-in/out approvals are never queued':
  'Approvals and issue are never saved offline; they need the server.',
 'offline book-in/out a queued change refused by the server is kept with the reason':
  'If the server refuses a queued change, it stays visible with the reason.',
 'photos stored once on the server downloaded once, kept on the device, never re-uploaded':
  'A photo is downloaded once and kept on the device, and never re-uploaded if the server already has it.',
 'photos stored once on the server a new photo is uploaded once, then sent as a reference':
  'A new photo is uploaded once; after that only its reference is sent.',
 'automatic refresh fetches only changes since the last look, and shows them':
  'Automatic refresh fetches only the permits that changed, without a full reload.',
 'automatic refresh offline refresh fails quietly and keeps the data':
  'With no connection, the refresh is skipped quietly and the data stays as it is.',
 'user-facing messages for refused actions':
  'Refusals are shown to the user in plain language.',
 'App renders cleanly on desktop (1280x800) and switches tabs':
  'The app opens on a desktop screen without errors and tab switching works.',
 'App renders cleanly on mobile (390x844)':
  'The app opens on a mobile screen without errors.',
 'photos are stored outside the permit JSON and come back on load':
  'Photos are stored outside the permit data (IndexedDB) and put back on load.',
 'old data with inline photos still loads and moves out on next save':
  'Old data with photos inside the permit still opens, and photos move out on the next save.',
 'unused images are removed, images in the device backup are kept':
  'Unused images are removed; images referenced by the backup are kept.',
 'export carries the photos themselves':
  'The export file contains the photos themselves, not just references.',
 'if the image store fails, photos are kept inline (nothing lost)':
  'If the image store fails, photos stay inside the permit; nothing is lost.',
 'default store (mobile/desktop) keeps images in their own keys':
  'On mobile and desktop each image has its own storage key.',
 'tampered ENR link shows the problem screen and no permit data':
  'A tampered ENR link shows an error screen and no data.',
 'unknown ENR number shows the problem screen':
  'An unknown ENR number shows an error screen.',
 'valid token for a completed notice opens read-only portal':
  'A valid link to a completed notice opens the portal read-only.',
 'reset asks for confirmation and cancel keeps data':
  'Reset asks for confirmation; cancelling keeps the data.',
 'GWP: request -> PIC -> EHS -> PM issue, server numbers and #CODEs':
  'A full GWP from request to issue: the server assigns the number and computes the #CODE itself, ignoring values from the device.',
 'wrong role, missing membership, missing token, stale version':
  'Refuses: wrong role, user not a project member, no sign-in (401), or stale version (409).',
 'TAP + two-stage external ENR, then issue':
  'A TAP with a two-stage external ENR (Resident Eng. then Track Eng.), then issue.',
 'no second ENR notice once the TAP is issued':
  'No second ENR once the TAP is issued.',
 'public endpoints are rate limited per IP':
  'Public endpoints have a per-IP request limit (against guessing and flooding).',
 'photos and drawings are stored once, outside the permit':
  'Photos and signature drawings are stored once outside the permit; a reference to a missing image is refused.',
 'pmOf / needsEnr mirror the app engine':
  'Server rules are exactly the same as the app rules.',
 'only REQ creates, at status pic, without a number':
  'Only REQ creates a request; it starts at PIC, without a number.',
 'signature must belong to the signed-in actor':
  'A signature must carry the name of the user who is actually signed in.',
 'approval chain follows roles':
  'The approval chain follows roles: PIC, then EHS, then PM.',
 'issue: only the right PM, number assigned by server, ENR required for TAP':
  'Issue only by the correct permit manager; number from the server; a TAP needs an approved ENR.',
 'form fields locked outside resubmit; conditions editable on closure request':
  'Form fields are locked except on resubmit; conditions are editable on a closure request.',
 'existing signatures cannot be removed or altered':
  'An existing signature cannot be removed or changed.',
 'open permit: each act only by its owner role':
  'On an open permit each act can only be done by its own role.',
 'immutable identity fields':
  'Core fields (type, project, id) cannot change.',
 'ENR create: only the TAP PM while TAP waits at pm':
  'An ENR can only be created by the TAP\'s permit manager while the TAP waits at that stage.',
 'portal-channel ENR responses cannot be posted by a signed-in user':
  'External ENR portal responses cannot be forged by a signed-in user.',
 'client cannot set link tokens':
  'The device cannot set link tokens itself.',
 'collectSignatures finds nested records but skips form fields':
  'The server finds every signature, including nested ones, without confusing them with form fields.',
 'HMAC matches RFC 4231 case 2 and #CODE is stable':
  'The HMAC matches the official RFC 4231 test case and the code is stable.',
 'setAtPath writes into nested arrays':
  'The #CODE is written in the right place, including inside lists.',
 'secret is generated server-side: 64 hex chars':
  'The secret key is generated on the server (64 hex characters) and never exposed.',
 'members read only their projects; anon reads nothing':
  'Members read only their own projects; anonymous users read nothing at all.',
 'deactivated user loses read access':
  'A deactivated user loses read access immediately.',
 'clients cannot write permits, codes or audit directly':
  'Nobody can write permits, codes or the audit log directly; only through the server.',
 'clients cannot reach private schema or service RPCs':
  'The private schema and service functions are closed to users.',
 'users cannot make themselves admin or add memberships':
  'Nobody can make themselves admin or give themselves a role.',
 'profiles: co-members visible, other projects hidden':
  'Profiles of people in your projects are visible; other projects\' people are hidden.',
 'numbering is per project/type and never repeats':
  'Numbering is per project and type and never repeats.',
 'stale version is rejected (no lost updates)':
  'Saving on a stale version is refused, so no update is lost.',
 'a failed batch writes nothing (atomic)':
  'If any part of a batch fails, nothing is written (atomic).',
 'ENR link: single use, revocation, lookup':
  'ENR links: single use, revocable, stored hashed.',
 'rate limit allows N hits per window':
  'The rate limit allows a fixed number of requests per window.',
 'codes and audit rows are stored by the service batch':
  'Codes and audit rows are recorded with every save.',
 'images: members read their project only; clients cannot write':
  'Images: each member sees only their project\'s images; nobody writes them directly.',
}

FILE_EN = {
 'TAP PDF carries its ENR Notice as the last page':
  'The TAP PDF prints its linked ENR Notice as the last page: 3 pages with an ENR, 2 without.',
 'ENR Notice is part of its TAP, not a separate list entry':
  'The ENR Notice is not listed on its own; it shows inside its TAP screen in the ENR Notice (Ifada) section.',
 'security_test.dart': ('Security and data protection', 'PIN, lockout, ENR links, CSV protection and storage protection.'),
 'ptw_engine_test.dart': ('Domain rules', 'Engineering and operating rules: KP, clashes, 30 days, daily ENR, Cut line.'),
 'remote_backend_test.dart': ('Server mode (Supabase)', 'Sign-in, roles, versioned saves, offline queue, photos, automatic refresh.'),
 'image_store_test.dart': ('Photo storage on the device', 'Photos outside the permit data, in IndexedDB.'),
 'deep_link_and_reset_test.dart': ('External links and Reset', 'External ENR portal protection and reset confirmation.'),
 'app_smoke_test.dart': ('UI smoke tests', 'The app opens on desktop and mobile without errors.'),
 'pdf_generation_test.dart': ('Official PDF forms', 'Official A4 paper forms.'),
}

BE_GROUPS_EN = [
 ('Full permit journey on the server', 'Real Edge Function code against a real Postgres database (PGlite) with the same migrations.'),
 ('Server rules (policy)', 'The same rules as the app, enforced on the server, so they cannot be bypassed even with a modified client.'),
 ('Database and permissions (RLS)', 'Per-table permissions, numbering, versions and atomicity.'),
]
