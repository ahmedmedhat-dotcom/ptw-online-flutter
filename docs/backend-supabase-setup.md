# الـ Backend على Supabase: إيه اللي اتبنى، وإزاي تشغّله

**القرار (15/12/2026):** التطبيق هيشتغل عند ALSTOM وعند البارتنر، والمسؤولية مشتركة. عشان كده اخترنا backend مستقل على Supabase بدل Azure tenant بتاع ALSTOM. خطة Azure القديمة في [backend-plan-azure.md](backend-plan-azure.md)، ودي اتلغت.

## الـ Backend بيحل إيه

| المشكلة (من المراجعتين) | الحل |
|---|---|
| مفيش تسجيل دخول، والـ role بيتختار من الجهاز | Supabase Auth بالإيميل والباسورد. الأدمن بيعمل الحسابات، والتسجيل العام مقفول. الـ roles بتيجي من جدول `memberships` |
| الصلاحيات في التطبيق بس | كل تعديل بيعدّي على `ptw-commit`. السيرفر بيتأكد من الـ transition والـ role، وإن كل توقيع جديد بتاع الشخص اللي عامل sign-in، وإن مفيش توقيع قديم اتمسح أو اتعدّل |
| الترقيم ممكن يتكرر | `next_permit_number` في Postgres بيطلع رقم مايتكررش لكل project/type، حتى لو اتنين عملوا تصريح في نفس اللحظة |
| تعديلين في نفس الوقت يمسحوا بعض | `version` لكل تصريح. التعديل اللي مبني على نسخة قديمة بيترفض (409)، والتطبيق بيحمّل آخر نسخة |
| روابط ENR بتشتغل على نفس الجهاز بس | الـ tokens محفوظة على السيرفر في schema اسمه `private`، ومتخزنة كـ sha256 hash. كل لينك بيتستخدم مرة واحدة، وبيقعد 7 أيام، ولو اتعمله re-issue القديم بيقف. والمهندس من برة بيفتحه من أي جهاز من غير حساب |
| `#CODE` ممكن يتزوّر | السيرفر بيعمل HMAC-SHA256 بسر عمره ما بيخرج من الداتابيز (8 خانات)، ومتسجل في `signature_codes`. ودالة `verify-code` بتتحقق منه |
| مفيش سجل مين عمل إيه | `audit_log`: كل تعديل متسجل فيه مين، وإمتى، والـ status قبل وبعد |
| البيانات بين الشركات | RLS: كل مستخدم بيشوف تصاريح المشاريع اللي هو عضو فيها بس. ومحدش يقدر يكتب في الجداول مباشرة |
| تخمين اللينكات | Rate limit على كل IP للدوال العامة |

## الملفات

```
supabase/
  migrations/20261215000000_ptw_core.sql         الجداول، RLS، الترقيم، الـ audit، الـ private schema
  migrations/20261215000100_ptw_service_rpc.sql  دوال للسيرفر بس (transaction واحدة لكل حفظ)
  functions/_shared/policy.ts                    قواعد الـ workflow (نفس قواعد التطبيق)
  functions/_shared/handlers.ts                  منطق الدوال التلاتة (بيتجرّب بالـ tests)
  functions/ptw-commit | enr-link | verify-code   نقط الدخول على Supabase
  tests/                                         33 test: SQL حقيقي في PGlite + القواعد + الدوال end-to-end
lib/data/remote/                                  PtwBackend + SupabasePtwBackend
lib/data/repositories/remote_permit_repository.dart
lib/ui/screens/sign_in_screen.dart
```

**وضعين للتشغيل:**
- **من غير `SUPABASE_URL`:** التطبيق بيفضل demo محلي زي دلوقتي بالظبط، والموقع اللايف الحالي مايتأثرش.
- **بـ `SUPABASE_URL` و`SUPABASE_PUBLISHABLE_KEY`:** شاشة sign-in، والـ roles من السيرفر، وكل حفظ بيروح السيرفر.

## تشغيل الـ tests محلياً (من غير Docker)

```bash
cd supabase && npm install && npm test && npm run typecheck
```

## الخطوات اللي محتاجاك (مرة واحدة)

### 1. اعمل المشروع
1. ادخل supabase.com واعمل Project جديد. اختار Region **Frankfurt (eu-central-1)**، وباسورد قوي للداتابيز تحتفظ بيه في password manager.
2. من **Project Settings → API** خد الـ Project URL والـ Publishable key. الاتنين public وينفع يتحطوا في التطبيق.
   **الـ secret / service_role key ماتحطهوش في التطبيق، وماتبعتهوش في الشات.**

### 2. ارفع الـ schema والدوال (من غير Docker)
```bash
cd supabase
npx supabase login
npx supabase link --project-ref <project-ref>
npx supabase db push --remote
npx supabase functions deploy ptw-commit enr-link verify-code --use-api --remote
npx supabase secrets set ALLOWED_ORIGINS=https://ahmedmedhat-dotcom.github.io --remote
npx supabase config push --remote   # إعدادات Auth من config.toml
```
في CLI v3 لازم `--remote`، من غيره بيحاول يوصل لنسخة محلية على Docker.

### 3. إعدادات Auth من الـ Dashboard
- **Authentication → Sign In / Providers:** اقفل "Allow new users to sign up".
- **Authentication → Policies (Password):** خلي أقل طول 12 حرف.

### 4. اعمل المستخدمين وصلاحياتهم
- من **Authentication → Users → Add user** اعمل المستخدم بالإيميل وباسورد مؤقت، وعلّم على Auto-confirm.
- بعدين من **SQL Editor** شغّل الكود ده. الأسماء دي مثال، وحط بدلها البيانات الحقيقية:

```sql
insert into public.profiles (user_id, full_name, company_code, is_admin)
select id, 'Sample Name', 'ALSTOM', false from auth.users where email = 'user@example.com';

insert into public.memberships (user_id, project, role)
select id, 'CL1', 'PIC' from auth.users where email = 'user@example.com';
-- company_code: ALSTOM | RME | CP     project: CL1 | CL2 | CL3 | B10
-- role: PIC (requests and works) | EHS | HOST | PMA | PMP   (REQ: old, read-only)
```

مهم: الـ `full_name` هو الاسم اللي بيظهر على التوقيعات، والسيرفر بيقارن بيه. وكل مستخدم يغيّر الباسورد المؤقت من القايمة ← **Change password**.

### 5. شغّل الموقع على السيرفر
- من GitHub ← **Settings → Secrets and variables → Actions → Variables** ضيف `SUPABASE_URL` و`SUPABASE_PUBLISHABLE_KEY`.
- أول push بعدها هيطلّع الموقع في وضع السيرفر. ولو شلت المتغيرين، الموقع يرجع demo.

### 6. Backups والتكلفة
- **الـ Free plan مافيهوش backups تقدر ترجع منها**، فماينفعش لبيانات حقيقية. للتشغيل الفعلي: **Pro ($25 في الشهر)** فيه daily backups، وفيه Spend cap مفعّل من الأول.
- **القرار (15/12/2026):** الدفع اتأجل، وماشيين على الـ Free دلوقتي. لحد ما تشترك في Pro، اعمل نسخة احتياطية كل أسبوع بنفسك:
  ```bash
  cd supabase && ./backup.sh
  ```
  السكريبت بيقرا البيانات بس (read-only) ومش محتاج Docker (`db dump` محتاجه). بيحفظ `supabase/backups/ptw-backup-<التاريخ>.json`، والملف ده git بيتجاهله. انقله لمكان آمن ومشفّر، لأن فيه أسماء وتوقيعات. اتجرب على السيرفر الحقيقي يوم 15/12/2026.
- **قبل ما تدخّل بيانات حقيقية بجد:** اشترك في Pro. الـ Free مافيهوش استرجاع تلقائي.

## Docker
Docker **مش مطلوب** في أي خطوة من دول. الـ tests شغالة على PGlite، والرفع بيستخدم `--use-api`. Docker بيفيد بس لو عايز نسخة Supabase كاملة على جهازك (`supabase start`). ولو عايزه:
نزّل Docker Desktop (Apple Silicon) من docker.com، أو OrbStack. التسطيب محتاج باسورد الماك والموافقة على شروط الترخيص، فلازم تعمله بنفسك.

## الحالة (15/12/2026)
- **اتعمل وجرّبناه على المشروع الحقيقي:** الـ migrations التلاتة، والدوال التلاتة، و`ALLOWED_ORIGINS`، وإعدادات Auth (التسجيل العام مقفول، والباسورد 12 حرف على الأقل). أول أدمن اتعمل بكل الـ roles على CL1.
- **التجربة الكاملة على السيرفر:** sign-in، وبعدين GWP من الطلب لحد الـ issue. السيرفر رفض الـ issue من PMP (403)، ورفض الحفظ على version قديمة (409)، وإدى رقم CL1-GWP-0001، والـ `#CODE` اتحقق منه بـ `verify-code`، والـ audit_log سجّل 4 خطوات. بعد التجربة اتمسحت بيانات الاختبار واتصفّر العداد.
- **الصور على السيرفر (16/12/2026):** الصور ورسومات التوقيع بتتخزن مرة واحدة في `permit_images` (مفتاحها المشروع + SHA-256)، والتصريح نفسه شايل `ptwimg:<hash>` بس. الجهاز بينزّل كل صورة مرة واحدة ويحفظها في IndexedDB (`ptw-server-images`)، وفي الحفظ مش بيرفع صورة السيرفر عنده نسختها. السيرفر بيرفض أي reference لصورة مش موجودة في نفس المشروع (409). بوابة الـ ENR الخارجية بتشوف الرسمة نفسها مش الـ reference. اتجرب على السيرفر الحقيقي: التصريح طلع 521 حرف بدل ما يشيل الصورة كلها، والصورة اترجعت زي ما هي، وبعدها بيانات الاختبار اتمسحت.
- **التحديث التلقائي:** كل 45 ثانية التطبيق بيبعت الحاجات المتأجلة أوفلاين، وبعدين يجيب التصاريح اللي اتغيرت من آخر مرة بس (`updated_at` وعليه index، وبيرجع ورا دقيقتين احتياطي، والتكرار بيتشال بالـ version). من غير ما يعمل reload كامل، ولو مفيش نت بيعدّيها في صمت.
- **لسه:** الموقع اللايف لسه demo لحد ما متغيرات GitHub تتحط (خطوة 5).

## اللي لسه
- **من غير نت (اتعمل):** الـ book-in/out بس هو اللي بيتحفظ على الجهاز من غير نت، وبيتبعت للسيرفر لوحده أول ما النت يرجع (كل 45 ثانية، أو من زرار "Sync now"). كل تصريح ليه نسخة واحدة مستنية، ومعاها الـ version اللي اتبنت عليه، فلو حد غيّر التصريح في الوقت ده السيرفر بيرفضها، والرفض بيظهر بالسبب. أما الـ approvals والـ issue والـ closure فمش بتتحفظ أوفلاين خالص، وبتظهر "Not saved".
- **Domain خاص** بدل github.io (اختياري): بعدها حدّث `ALLOWED_ORIGINS` و`site_url`.
- **Verify #CODE:** اتربط بالسيرفر (الكود اللي 8 خانات بيتحقق منه السيرفر، والكود القديم اللي 6 خانات بيتحقق منه الجهاز).
