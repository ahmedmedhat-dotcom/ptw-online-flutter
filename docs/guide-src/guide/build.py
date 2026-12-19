# -*- coding: utf-8 -*-
"""Builds the PTW Online guide + test report as HTML (printed to PDF by Chrome)."""
import os, html, json, re, sys

S = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
flutter = json.load(open(f'{S}/flutter_tests.json', encoding='utf-8'))
backend = [re.sub(r'^[✔✖]\s*', '', re.sub(r'\s*\([0-9.]+ms\)\s*$', '', l.strip()))
           for l in open(f'{S}/backend_tests.txt', encoding='utf-8') if l.strip()]
backend_ok = all(l.startswith('✔') for l in open(f'{S}/backend_tests.txt', encoding='utf-8') if l.strip())

E = html.escape

# Arabic explanation of every test (what it proves).
AR = {
 'TAP PDF carries its ENR Notice as the last page':
  'الـ PDF بتاع الـ TAP بيطبع إفادة الـ ENR المرتبطة بيه كآخر صفحة: 4 صفحات لو فيه ENR، و3 لو مفيش (صفحة 1 لـ Parts 1-3، صفحة 2 لـ Part 4 وPart 6، صفحة 3 لـ Part 5 Log).',
 'TAP Part 5 log keeps every book-in of an existing record':
  'التصاريح القديمة المتسجلة بتفتح من غير ما أي book-in أو renewal يضيع، ولو الـ book-ins أكتر من 31 بتكمّل على صفحة Log تانية.',
 'ENR Notice is part of its TAP, not a separate list entry':
  'الإفادة مش بتظهر لوحدها في قائمة التصاريح، وبتظهر جوه شاشة الـ TAP بتاعها. وكمان شاشة الـ TAP فيها قسم book-in/out واحد بس (Part 5 Log) بييجي بعد Part 4 Weekly renewal.',
 # pdf
 'Generates valid A4 PDFs for TAP, GWP, SWAP, and ENR':
  'بيطلّع PDF رسمي A4 لكل نوع تصريح (TAP وGWP وSWAP وENR)، ويتأكد إن الملف سليم ومقاس الصفحة صح.',
 # security
 'PinHasher PBKDF2-HMAC-SHA256 matches published test vectors':
  'تشفير الـ PIN بيدي نفس النتايج الرسمية المنشورة لخوارزمية PBKDF2-HMAC-SHA256، يعني التطبيق مظبوط.',
 'PinHasher salted hash verifies the right PIN only and never repeats':
  'الـ PIN الصح بس هو اللي بيعدّي، ونفس الـ PIN بيتخزن بشكل مختلف كل مرة (salt)، فمحدش يقدر يخمّنه من الملف.',
 'PinHasher legacy h53 hashes still verify and are flagged for upgrade':
  'الـ PIN القديمة (h53) لسه بتشتغل، وبتتعلّم إنها لازم تترقّى للتشفير الجديد أول ما صاحبها يدخلها صح.',
 'PinHasher malformed stored hashes are rejected':
  'أي hash متخزن بشكل بايظ بيترفض، ومبيتقبلش كـ PIN صح.',
 'PinLockoutStore locks after 5 wrong PINs, escalates, and unlocks after the wait':
  'بعد 5 محاولات PIN غلط الموقّع بيتقفل، ومدة القفل بتزيد مع كل مرة، وبعد المدة بيتفتح.',
 'PinLockoutStore lock is capped at one hour':
  'أقصى مدة قفل ساعة واحدة، عشان الشغل مايقفش يوم كامل.',
 'EnrLinkPolicy issues 256-bit random tokens with expiry':
  'لينكات الـ ENR الخارجية فيها token عشوائي 256-bit وليها تاريخ انتهاء.',
 'EnrLinkPolicy checks token, stage, expiry and single use':
  'اللينك بيترفض لو الـ token غلط، أو للمرحلة الغلط، أو منتهي، أو اتستخدم قبل كده.',
 'EnrLinkPolicy parses deep links and rejects malformed ones':
  'قراءة لينك الـ ENR من الرابط، وأي لينك متلاعب فيه بيترفض.',
 'CSV export neutralizes formula injection and escapes quotes':
  'ملف الـ CSV للـ Register محمي من حقن معادلات Excel (زي =HYPERLINK)، والعلامات بتتحفظ صح.',
 'LocalPermitRepository corrupt data is preserved, never re-seeded':
  'لو البيانات المحفوظة بايظة، بتتحفظ نسخة منها (ptw.v2.corrupt) وعمرها ما بتتبدّل ببيانات تجريبية.',
 'LocalPermitRepository legacy bare-list data migrates to the versioned envelope':
  'البيانات بالشكل القديم بتتنقل لوحدها للشكل الجديد اللي فيه رقم version.',
 'LocalPermitRepository export/import round-trips and invalid imports change nothing':
  'تصدير واستيراد الـ JSON بيرجّع نفس البيانات بالظبط، وأي ملف استيراد غلط مبيغيّرش حاجة.',
 'LocalPermitRepository reset keeps a device backup of the previous data':
  'زرار Reset بيحتفظ بنسخة احتياطية من البيانات اللي قبله.',
 'PtwController guards corrupt storage surfaces an error instead of wiping data':
  'لو التخزين بايظ، التطبيق بيظهر رسالة بدل ما يمسح البيانات.',
 'PtwController guards actions are refused for the wrong role':
  'أي action من دور مش من حقه بيترفض جوه الـ controller نفسه، مش في الواجهة بس.',
 'PtwController guards ENR two-stage links are single use and stage-bound':
  'لينكات الـ ENR بمرحلتيها: كل لينك يُستخدم مرة واحدة وللمرحلة بتاعته بس.',
 'PtwController guards re-issuing a link disables the old one':
  'لما مدير التصاريح يطلّع لينك جديد، القديم بيبطل يشتغل.',
 'PtwController guards new PIN profiles are stored with salted PBKDF2':
  'أي PIN جديد بيتخزن بـ PBKDF2 مع salt، مش نص عادي.',
 'Verification #CODE keyed codes depend on the secret and differ from the public hash':
  'كود التحقق #CODE معتمد على مفتاح سري، فماينفعش حد يحسبه لوحده.',
 'Verification #CODE controller signs with a device key and codes are found in the register':
  'التوقيع بيطلّع #CODE، والكود ده بيتلاقي في الـ Register عند التحقق.',
 'Device storage limit a save that does not fit is undone on screen and reported':
  'لو مساحة المتصفح خلصت، الحفظ بيترجع على الشاشة وبتظهر رسالة "Not saved"، مفيش بيانات بتضيع في صمت.',
 'Device storage limit warns before the storage is full':
  'التطبيق بيحذّر قبل ما المساحة تخلص.',
 # engine
 'PtwEngine & Utilities parseKpMeters parses standard railway KP, plain km, KP prefix, and Arabic digits':
  'قراءة الـ KP بكل الأشكال: 12+300، و12، وKP 12.5، والأرقام العربية.',
 'PtwEngine & Utilities pmOf routes TAP, ENR, GWP, and SWAP correctly':
  'كل تصريح بيروح لمدير التصاريح الصح (ALSTOM أو الشريك) حسب نوعه والشركة.',
 'PtwEngine & Utilities nextPermitNumber increments sequentially per project and type':
  'الترقيم متسلسل لكل مشروع ولكل نوع تصريح.',
 'PtwEngine & Utilities findClashes detects overlapping TAP KPs & tracks and GWP rooms':
  'اكتشاف التعارض: تصريحين TAP على نفس الـ KP ونفس الخط، أو GWP في نفس الغرفة.',
 'PtwEngine & Utilities Appendix 4 500m warning triggers only for Slackness 30 km/h > 500m':
  'تحذير Appendix 4 بيظهر بس لما Slackness 30 km/h تعدّي 500 متر في الاتجاه الواحد.',
 'PtwEngine & Utilities h53, pinHash, and 6-char verificationCode are deterministic':
  'الأكواد القديمة بتطلع نفس النتيجة كل مرة (مهم للتوافق مع البيانات القديمة).',
 'PtwEngine & Utilities CSV exporter builds exact 11 columns for issued CL1 permits':
  'الـ CSV فيه الـ 11 عمود المطلوبين بالظبط للتصاريح الصادرة.',
 'PtwEngine & Utilities validatePermitDateRange enforces 30 days max duration':
  'أقصى مدة للتصريح 30 يوم بالظبط، ولو أكتر الإرسال بيترفض.',
 'PtwEngine & Utilities overnight Daily ENR Window anchors to start date and ends next day':
  'شباك الـ ENR اليومي اللي بالليل بيبدأ في يومه وبيخلص اليوم اللي بعده.',
 'PtwEngine & Utilities generateDailyWindows respects working days, excludes Friday and excludedDates':
  'الشبابيك اليومية بتتعمل لأيام الشغل بس، من غير الجمعة والأيام المستثناة.',
 'PtwEngine & Utilities Daily ENR tasks surface at D-1, block book-in when overdue/unconfirmed, and support weekly renewal':
  'مهام الـ ENR اليومية بتظهر يوم D-1، والـ book-in بيتقفل لو الشباك متأكدش، والتجديد الأسبوعي شغال.',
 'PtwEngine & Utilities Permit JSON round-trip preserves dailyWindows and portal signatures':
  'تحويل التصريح لـ JSON والعكس بيحافظ على الشبابيك اليومية وتوقيعات البوابة.',
 'PtwEngine & Utilities Cut line on UP/DOWN auto-applies Slackness 8 km/h on adjacent track & counts in Appendix 4':
  'لما تختار Cut line على خط، Slackness 8 km/h بتتحط لوحدها على الخط التاني، وبتتحسب في Appendix 4.',
 'PtwEngine & Utilities todosForRole matches todoForRole for every permit and role':
  'النسخة السريعة لحساب المهام بتدي نفس نتيجة النسخة الأصلية بالظبط لكل تصريح ولكل دور.',
 # remote
 'not signed in: sign-in screen, no permits':
  'من غير تسجيل دخول: تظهر شاشة الدخول ومفيش أي تصريح.',
 'sign in loads account, roles and permits; wrong password refused':
  'الدخول بيحمّل الحساب والأدوار والتصاريح، والباسورد الغلط بيترفض.',
 'roles and projects are limited to the account':
  'المستخدم يشوف بس المشاريع والأدوار اللي في حسابه، ومايقدرش يغيّر اسمه.',
 'account without roles is signed out with a clear message':
  'حساب من غير أدوار بيتعمله تسجيل خروج مع رسالة واضحة.',
 'actions are committed to the server with the known version':
  'كل action بيتبعت للسيرفر ومعاه رقم الـ version عشان ماحدش يكتب فوق شغل حد تاني.',
 'role guard still runs before anything is sent':
  'فحص الدور بيحصل على الجهاز قبل ما أي حاجة تتبعت للسيرفر.',
 'conflict: nothing changes locally, latest data is reloaded':
  'لو حد عدّل التصريح في نفس الوقت: مفيش حاجة بتتغير، وآخر نسخة بتتحمّل.',
 'ENR link token is fetched for the PM and kept in memory only':
  'token لينك الـ ENR بيجي لمدير التصاريح بس، وبيفضل في الذاكرة، مش بيتخزن.',
 'server-made ENR records survive the app JSON round-trip unchanged':
  'سجلات الـ ENR اللي السيرفر عملها بترجع زي ما هي بعد ما التطبيق يقراها.',
 'Verify #CODE asks the server for 8-character codes':
  'التحقق من #CODE (8 خانات) بيسأل السيرفر.',
 'offline book-in/out book-in is queued offline, shown locally, sent later in one commit':
  'الـ book-in من غير نت بيتحفظ على الجهاز، ويظهر، وبيتبعت أول ما النت يرجع.',
 'offline book-in/out approvals are never queued':
  'الموافقات والإصدار عمرها ما بتتحفظ أوفلاين، لازم سيرفر.',
 'offline book-in/out a queued change refused by the server is kept with the reason':
  'لو السيرفر رفض حاجة كانت متأجلة، بتفضل ظاهرة ومعاها السبب.',
 'photos stored once on the server downloaded once, kept on the device, never re-uploaded':
  'الصورة بتتنزل مرة واحدة وتتحفظ على الجهاز، ومبتترفعش تاني لو السيرفر عنده نسختها.',
 'photos stored once on the server a new photo is uploaded once, then sent as a reference':
  'الصورة الجديدة بتترفع مرة واحدة، وبعد كده بيتبعت المرجع بتاعها بس.',
 'automatic refresh fetches only changes since the last look, and shows them':
  'التحديث التلقائي بيجيب التصاريح اللي اتغيرت بس، من غير reload كامل.',
 'automatic refresh offline refresh fails quietly and keeps the data':
  'لو مفيش نت، التحديث بيعدّي في صمت والبيانات بتفضل زي ما هي.',
 'user-facing messages for refused actions':
  'رسايل الرفض بتظهر للمستخدم بكلام مفهوم.',
 # smoke
 'App renders cleanly on desktop (1280x800) and switches tabs':
  'التطبيق بيفتح على شاشة كمبيوتر من غير أخطاء، والتنقل بين التابات شغال.',
 'App renders cleanly on mobile (390x844)':
  'التطبيق بيفتح على شاشة موبايل من غير أخطاء.',
 # image store
 'photos are stored outside the permit JSON and come back on load':
  'الصور بتتخزن بره بيانات التصريح (IndexedDB) وبترجع مكانها وقت التحميل.',
 'old data with inline photos still loads and moves out on next save':
  'البيانات القديمة اللي فيها الصور جوه التصريح بتفتح عادي، وبتتنقل بره مع أول حفظ.',
 'unused images are removed, images in the device backup are kept':
  'الصور اللي مبقتش مستخدمة بتتمسح، والصور اللي في النسخة الاحتياطية بتفضل.',
 'export carries the photos themselves':
  'ملف التصدير فيه الصور نفسها، مش مراجع بس.',
 'if the image store fails, photos are kept inline (nothing lost)':
  'لو مخزن الصور فشل، الصور بتتحفظ جوه التصريح، ومفيش حاجة بتضيع.',
 'default store (mobile/desktop) keeps images in their own keys':
  'على الموبايل والديسكتوب كل صورة ليها مكان تخزين لوحدها.',
 # deep link
 'tampered ENR link shows the problem screen and no permit data':
  'لينك ENR متلاعب فيه بيظهر شاشة مشكلة، ومبيظهرش أي بيانات.',
 'unknown ENR number shows the problem screen':
  'رقم ENR مش موجود بيظهر شاشة مشكلة.',
 'valid token for a completed notice opens read-only portal':
  'لينك سليم لإشعار خلص بيفتح البوابة للقراية بس.',
 'reset asks for confirmation and cancel keeps data':
  'زرار Reset بيطلب تأكيد، ولو لغيت البيانات بتفضل.',
 # backend
 'GWP: request -> PIC -> EHS -> PM issue, server numbers and #CODEs':
  'GWP كامل من الطلب لحد الإصدار: السيرفر بيدي الرقم ويحسب #CODE بنفسه، ومبيقبلش أرقام من الجهاز.',
 'wrong role, missing membership, missing token, stale version':
  'رفض: دور غلط، أو مستخدم مش عضو في المشروع، أو من غير دخول (401)، أو version قديمة (409).',
 'TAP + two-stage external ENR, then issue':
  'TAP مع ENR بمرحلتين خارجيتين (Resident Eng. وبعدين Track Eng.)، وبعدها الإصدار.',
 'no second ENR notice once the TAP is issued':
  'ماينفعش ENR تاني بعد ما الـ TAP يصدر.',
 'public endpoints are rate limited per IP':
  'الروابط العامة ليها حد أقصى للطلبات لكل IP (ضد التخمين والإغراق).',
 'photos and drawings are stored once, outside the permit':
  'الصور ورسومات التوقيع بتتخزن مرة واحدة بره التصريح، وأي مرجع لصورة مش موجودة بيترفض.',
 'pmOf / needsEnr mirror the app engine':
  'قواعد السيرفر هي نفس قواعد التطبيق بالظبط.',
 'only REQ creates, at status pic, without a number':
  'الطلب الجديد من REQ بس، ويبدأ عند PIC، ومن غير رقم.',
 'signature must belong to the signed-in actor':
  'التوقيع لازم يكون باسم الشخص اللي داخل فعلاً.',
 'approval chain follows roles':
  'سلسلة الموافقات بتمشي حسب الأدوار: PIC، وبعدين EHS، وبعدين PM.',
 'issue: only the right PM, number assigned by server, ENR required for TAP':
  'الإصدار من مدير التصاريح الصح بس، والرقم من السيرفر، والـ TAP محتاج ENR متوافق عليه.',
 'form fields locked outside resubmit; conditions editable on closure request':
  'بيانات الفورم مقفولة إلا وقت إعادة الإرسال، والشروط تتعدّل وقت طلب القفل.',
 'existing signatures cannot be removed or altered':
  'أي توقيع موجود ماينفعش يتمسح أو يتعدّل.',
 'open permit: each act only by its owner role':
  'التصريح المفتوح: كل خطوة يعملها صاحب الدور بتاعها بس.',
 'immutable identity fields':
  'الحقول الأساسية (النوع، المشروع، الـ id) ماتتغيرش.',
 'ENR create: only the TAP PM while TAP waits at pm':
  'الـ ENR يعمله مدير تصاريح الـ TAP بس، ووقت ما الـ TAP مستني عنده.',
 'portal-channel ENR responses cannot be posted by a signed-in user':
  'ردود بوابة الـ ENR الخارجية مايقدرش يزوّرها مستخدم داخل.',
 'client cannot set link tokens':
  'الجهاز مايقدرش يحط tokens للينكات بنفسه.',
 'collectSignatures finds nested records but skips form fields':
  'السيرفر بيلاقي كل التوقيعات حتى المتداخلة، ومبيلخبطهاش بحقول الفورم.',
 'HMAC matches RFC 4231 case 2 and #CODE is stable':
  'الـ HMAC مطابق للمعيار الرسمي RFC 4231، والكود ثابت.',
 'setAtPath writes into nested arrays':
  'كتابة #CODE في المكان الصح حتى جوه القوايم.',
 'secret is generated server-side: 64 hex chars':
  'المفتاح السري بيتولّد على السيرفر (64 حرف hex) ومحدش يشوفه.',
 'members read only their projects; anon reads nothing':
  'كل عضو يقرا مشاريعه بس، واللي مش داخل مايقراش حاجة خالص.',
 'deactivated user loses read access':
  'المستخدم الموقوف بيفقد صلاحية القراية فوراً.',
 'clients cannot write permits, codes or audit directly':
  'ماحدش يقدر يكتب في التصاريح أو الأكواد أو سجل المراجعة مباشرة، لازم من خلال السيرفر.',
 'clients cannot reach private schema or service RPCs':
  'الجزء الخاص من الداتابيز ودوال الخدمة مقفولين على المستخدمين.',
 'users cannot make themselves admin or add memberships':
  'ماحدش يقدر يخلّي نفسه أدمن أو يدّي لنفسه دور.',
 'profiles: co-members visible, other projects hidden':
  'بيانات الناس اللي معاك في المشروع ظاهرة، وبتوع المشاريع التانية مستخبية.',
 'numbering is per project/type and never repeats':
  'الترقيم لكل مشروع ونوع، وعمره ما بيتكرر.',
 'stale version is rejected (no lost updates)':
  'الحفظ على version قديمة بيترفض، فمفيش تعديل بيضيع.',
 'a failed batch writes nothing (atomic)':
  'لو جزء من العملية فشل، ولا حاجة بتتكتب (atomic).',
 'ENR link: single use, revocation, lookup':
  'لينك الـ ENR: مرة واحدة، ويتلغي، ومتخزن مشفّر (hash).',
 'rate limit allows N hits per window':
  'حد الطلبات بيسمح بعدد معين في كل فترة.',
 'codes and audit rows are stored by the service batch':
  'الأكواد وسجل المراجعة بيتسجلوا مع كل حفظ.',
 'images: members read their project only; clients cannot write':
  'الصور: كل عضو يشوف صور مشروعه بس، ومحدش يكتب فيها مباشرة.',
}

FILE_AR = {
 'security_test.dart': ('الأمان وحماية البيانات', 'PIN، والقفل بعد المحاولات الغلط، ولينكات الـ ENR، وحماية الـ CSV، وحماية التخزين.'),
 'ptw_engine_test.dart': ('قواعد العمل (Domain)', 'القواعد الهندسية والتشغيلية للتصاريح: الـ KP، والتعارض، والـ 30 يوم، والـ ENR اليومي، وCut line.'),
 'remote_backend_test.dart': ('وضع السيرفر (Supabase)', 'الدخول، والأدوار، والحفظ بالـ version، والأوفلاين، والصور، والتحديث التلقائي.'),
 'image_store_test.dart': ('تخزين الصور على الجهاز', 'الصور بره بيانات التصريح في IndexedDB.'),
 'deep_link_and_reset_test.dart': ('اللينكات الخارجية وزرار Reset', 'حماية بوابة الـ ENR الخارجية وتأكيد المسح.'),
 'app_smoke_test.dart': ('تشغيل الواجهة', 'التطبيق بيفتح على الكمبيوتر والموبايل من غير أخطاء.'),
 'pdf_generation_test.dart': ('ملفات الـ PDF الرسمية', 'النماذج الورقية الرسمية A4.'),
}
ORDER = ['ptw_engine_test.dart', 'security_test.dart', 'remote_backend_test.dart', 'image_store_test.dart',
         'deep_link_and_reset_test.dart', 'app_smoke_test.dart', 'pdf_generation_test.dart']

missing = [n for f in flutter.values() for n, _ in f if n not in AR] + [n for n in backend if n not in AR]
if missing:
    sys.exit('missing explanations: ' + repr(missing))

n_fl = sum(len(v) for v in flutter.values())
ok_fl = sum(1 for v in flutter.values() for _, r in v if r == 'success')
n_be = len(backend)
assert ok_fl == n_fl and backend_ok

LATIN = re.compile(r'[A-Za-z0-9#][A-Za-z0-9#\-_./+:=]*(?:[ ][A-Za-z0-9#][A-Za-z0-9#\-_./+:=]*)*')
def iso(t):
    # Keeps English terms left-to-right inside Arabic text (e.g. 256-bit).
    return LATIN.sub(lambda m: f'<bdi dir="ltr">{m.group(0)}</bdi>', t)

def table(rows, start):
    out = ['<table class="tests"><thead><tr><th class="n">#</th><th>اسم الاختبار</th><th>بيثبت إيه</th><th class="r">النتيجة</th></tr></thead><tbody>']
    for i, (name, ok) in enumerate(rows, start):
        out.append(f'<tr><td class="n">{i}</td><td class="en">{E(name)}</td><td>{iso(E(AR[name]))}</td>'
                   f'<td class="r {"pass" if ok else "fail"}">{"✔ نجح" if ok else "✖ فشل"}</td></tr>')
    out.append('</tbody></table>')
    return '\n'.join(out)

sections = []
k = 1
for f in ORDER:
    rows = [(n, r == 'success') for n, r in flutter[f]]
    t, d = FILE_AR[f]
    sections.append(f'<h3>{E(t)} <span class="file">test/{E(f)}</span> <span class="count">{len(rows)} اختبار</span></h3><p class="muted">{E(d)}</p>{table(rows, k)}')
    k += len(rows)
flutter_tables = '\n'.join(sections)

be_groups = [
 ('رحلة التصريح كاملة على السيرفر', 'supabase/tests/functions.test.mjs', 'الـ Edge Functions الحقيقية مع داتابيز Postgres حقيقية (PGlite) والـ migrations نفسها.', backend[0:6]),
 ('قواعد السيرفر (Policy)', 'supabase/tests/policy.test.mjs', 'نفس قواعد التطبيق بالظبط، بس على السيرفر، فماحدش يقدر يتخطاها حتى لو عدّل التطبيق.', backend[6:21]),
 ('الداتابيز والصلاحيات (RLS)', 'supabase/tests/sql.test.mjs', 'صلاحيات كل جدول، والترقيم، والـ version، والـ atomicity.', backend[21:]),
]
be_html = []
k = 1
for t, f, d, rows in be_groups:
    be_html.append(f'<h3>{E(t)} <span class="file">{E(f)}</span> <span class="count">{len(rows)} اختبار</span></h3><p class="muted">{E(d)}</p>{table([(n, True) for n in rows], k)}')
    k += len(rows)
backend_tables = '\n'.join(be_html)

tpl = open(f'{S}/guide/template.html', encoding='utf-8').read()
out = (tpl.replace('{{FLUTTER_TABLES}}', flutter_tables)
          .replace('{{BACKEND_TABLES}}', backend_tables)
          .replace('{{N_FL}}', str(n_fl)).replace('{{N_BE}}', str(n_be))
          .replace('{{N_ALL}}', str(n_fl + n_be)))
open(f'{S}/guide/guide.html', 'w', encoding='utf-8').write(out)
print('ok', n_fl, n_be)
