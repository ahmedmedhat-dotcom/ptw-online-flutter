# ALSTOM · PTW Online (Flutter)

Digital Permit to Work application built with Flutter (Android, iOS, and Web) following the **ALSTOM Visual Identity & Design System** and matching `PTW_Antigravity_Package/01_App/index.html` and `05_Official_Forms_and_Procedure/`.

---

## Features Implemented
- **4 Permit Types:** TAP (Track Access Permit), GWP (General Work Permit), SWAP (Shared Works Area Permit), and ENR Notice (Ifada).
- **4 Projects & Partners:** `CL1` (RME), `CL2` (CP), `CL3` (RME), and `B10` (RME & CP with 3-logo PDF header).
- **Exact Role & Routing Logic:** `Requester → PIC → EHS → [Host (SWAP)] → [ENR Notice] → Permit Manager (Partner / ALSTOM)` with Return-with-reason and **Edit & Resubmit** support.
- **Safety & Contract Rules:** Auto KP Length calculation, Distance `d` → ENR requirement auto-mapping, Clash detection, Appendix 4 active slackness meters (max 2 at `8 km/h` and 2 at `30 km/h`) + **500 m / single-side non-blocking warning** for `30 km/h`.
- **Operations & Register:** Daily Book-in / Go-ahead / Book-out + block permit photo, Weekly Renewal (7-day cycle, overdue auto-suspension), Suspend / Resume, Closure & Cancellation (10.1), automatic sequential numbering, and CSV/Excel export.
- **Hand Signatures & Verification:** Draw once + 4-digit PIN, fresh drawing enforced on Issue / Close / Cancel, 6-char verification code `#CODE`.
- **Official A4 PDF Forms (`View form · PDF`):** Preserves the exact paper-form layout (`#1F3864` bars, `#0B3D91` data, logos, dynamic `Page X of Y`, miniature signatures + `#CODE` in Weekly Renewal).

---

## Architecture & Future Backend / Login Readiness
- **Single Brand Theme File:** [lib/theme/alstom_brand_theme.dart](lib/theme/alstom_brand_theme.dart) — every token is tagged `OFFICIAL` (with source) or `ASSUMED`.
- **Auth & Storage Abstractions:** [lib/data/repositories/permit_repository.dart](lib/data/repositories/permit_repository.dart) defines `PermitRepository` (currently `LocalPermitRepository` via `SharedPreferences`) and `AuthService` (currently `DemoRoleAuthService`), ready to swap for Microsoft Entra ID (MSAL) and Dataverse / Azure API + Offline Queue inside ALSTOM's approved IT environment.

---

## Run & Build Commands

```bash
cd /Users/ahmedmedhat/Documents/alstom-design-system/flutter

# Analyze & run unit/PDF tests
flutter analyze
flutter test

# Run on Web (Chrome)
flutter run -d chrome

# Build Web release
flutter build web

# Run on Android / iOS (connected device or simulator/emulator)
flutter run
```
