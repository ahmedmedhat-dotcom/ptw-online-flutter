# خطة الـ Backend — Azure + Entra ID (البناء دلوقتي، وخطوة IT بعدين)

> **اتلغت (15/12/2026):** المسؤولية مشتركة مع البارتنر، فاخترنا Supabase بدل Azure. شوف [backend-supabase-setup.md](backend-supabase-setup.md).

**الهدف:** نحل البنود اللي محتاجة سيرفر: Auth حقيقي، وصلاحيات على السيرفر، وروابط ENR تشتغل على أي جهاز، و`#CODE` بيتحقق منه السيرفر، وBackups.
**المبدأ:** كل حاجة تتبني وتتجرّب محلياً من غير tenant ولا اشتراك. وخطوة IT تبقى مجرد إعدادات في الآخر.

## المعمارية

```
Flutter app (web / Android / iOS)
  └─ PermitRepository ──► RemotePermitRepository (HTTPS + offline queue)
  └─ AuthService      ──► DevAuthService (local only) | EntraAuthService (MSAL, بعد IT)
                              │  Bearer token
                              ▼
Azure Functions API (TypeScript, Node 20)        ← azurite + func core tools محلياً
  ├─ auth middleware: يتحقق من الـ JWT (Entra) أو dev token (local only)
  ├─ PtwAccessPolicy منقولة للسيرفر (نفس القواعد ونفس التستات)
  ├─ /permits  CRUD + actions (approve, issue, close, ...)
  ├─ /enr-links  issue / check / consume  (توكن 256-bit متخزن hashed، expiry، single-use)
  ├─ /codes/verify  #CODE = HMAC(server secret)  ← Key Vault في الـ production
  └─ audit log لكل action (who / what / when)
                              ▼
Azure SQL Database (local: SQL Server في Docker)   ← migrations متسجلة في الـ repo
  └─ Point-in-time restore + long-term backup (بيتفعّل مع الـ deploy)
```

## المراحل

| # | المرحلة | الناتج | محتاج IT؟ |
|---|---|---|---|
| 1 | هيكل `backend/` (Functions + TypeScript + tests) و docker-compose (SQL + Azurite) | API فاضي شغال محلياً | لا |
| 2 | Schema + migrations (permits, signatures, enr_links, audit_log, users/roles) | DB جاهزة | لا |
| 3 | نقل `PtwAccessPolicy` و `EnrLinkPolicy` للسيرفر + endpoints التصاريح | الصلاحيات على السيرفر | لا |
| 4 | روابط ENR على السيرفر (الرابط يفتح على أي موبايل) + `#CODE` بـ HMAC على السيرفر + `/codes/verify` | C2 و H2 اتحلّوا | لا |
| 5 | `AuthService` في Flutter: `DevAuthService` (مقفول في production) + `EntraAuthService` (MSAL) | الـ role بيجي من الـ token مش من dropdown | لا (الكود بس) |
| 6 | `RemotePermitRepository` + offline queue + نقل بيانات localStorage للسيرفر مرة واحدة | التطبيق شغال على السيرفر | لا |
| 7 | Infrastructure as Code (Bicep): Functions، SQL، Key Vault، backups، budget alerts | deploy بأمر واحد | لا (الملفات بس) |
| 8 | **خطوة IT:** App registration (clientId/tenantId + app roles)، اشتراك Azure، دومين خاص | تفعيل Entra + deploy | **أيوه** |

## خطوة IT — المطلوب بالظبط (هجهزلك نص الطلب)
- App registration في Entra ID، فيها app roles: `REQ, PIC, EHS, HOST, PMA, PMP`.
- Resource group + اشتراك Azure (Functions Consumption + Azure SQL Basic/S0 + Key Vault).
- دومين، مثلاً `ptw.<project>.alstom...`، وده بيحل مشكلة الـ origin المتشارك على github.io.
- Budget alert على الاشتراك (بيقفل بند Spending limits).

## المخاطر
- IT ممكن يطلبوا Dataverse أو Power Platform بدل Functions + SQL. **الحل:** كل حاجة ورا `PermitRepository` و `AuthService`، فلو اتغيّر الـ backend مش هنحتاج نغيّر الـ UI.
- لحد مرحلة 8، التطبيق اللايف هيفضل Demo محلي (زي دلوقتي). وماينفعش يتستخدم لتصاريح حقيقية قبلها.

## التحقق في كل مرحلة
- تستات API (Jest) لكل قاعدة صلاحية، ولكل حالة من حالات الرابط (valid / expired / used / wrong stage).
- `flutter analyze` + `flutter test` لازم يعدّوا قبل أي commit.
