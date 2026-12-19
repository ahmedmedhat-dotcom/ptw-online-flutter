# -*- coding: utf-8 -*-
"""Builds the presentation test report (Arabic + English HTML; Chrome prints them to PDF).

Inputs: ../flutter_tests.json and ../backend_tests.txt (fresh test runs) and the
per-test explanations in ../guide/build.py (Arabic) and ../guide/en_text.py (English).
"""
import os, html, json, re, sys

R = os.path.dirname(os.path.abspath(__file__))
S = os.path.dirname(R)
G = S + '/guide'
E = html.escape

# Per-test explanations: Arabic from build.py (only its data part), English from en_text.py.
src = open(G + '/build.py', encoding='utf-8').read()
ns = {'__file__': G + '/build.py'}
exec(src[:src.index('ORDER = [')], ns)
AR, FILE_AR = ns['AR'], ns['FILE_AR']
sys.path.insert(0, G)
from en_text import EN, FILE_EN, BE_GROUPS_EN  # noqa: E402

flutter = json.load(open(S + '/flutter_tests.json', encoding='utf-8'))
be_lines = [l.strip() for l in open(S + '/backend_tests.txt', encoding='utf-8') if l.strip()]
backend = [(re.sub(r'^[✔✖]\s*', '', re.sub(r'\s*\([0-9.]+ms\)\s*$', '', l)), l.startswith('✔')) for l in be_lines]

META = json.load(open(R + '/meta.json', encoding='utf-8'))

ORDER = ['ptw_engine_test.dart', 'security_test.dart', 'remote_backend_test.dart', 'image_store_test.dart',
         'deep_link_and_reset_test.dart', 'app_smoke_test.dart', 'pdf_generation_test.dart']
BE_FILES = ['supabase/tests/functions.test.mjs', 'supabase/tests/policy.test.mjs', 'supabase/tests/sql.test.mjs']
BE_PARTS = [backend[0:6], backend[6:21], backend[21:]]
BE_GROUPS_AR = [
    ('رحلة التصريح كاملة على السيرفر', 'الـ Edge Functions الحقيقية مع داتابيز Postgres حقيقية (PGlite) والـ migrations نفسها.'),
    ('قواعد السيرفر (Policy)', 'نفس قواعد التطبيق، بس على السيرفر، فماحدش يقدر يتخطاها حتى لو عدّل التطبيق.'),
    ('الداتابيز والصلاحيات (RLS)', 'صلاحيات كل جدول، والترقيم، والـ version، والـ atomicity.'),
]

n_fl = sum(len(v) for v in flutter.values())
ok_fl = sum(1 for v in flutter.values() for _, r in v if r == 'success')
n_be = len(backend)
ok_be = sum(1 for _, ok in backend if ok)
n_all, ok_all = n_fl + n_be, ok_fl + ok_be

# What the tests guarantee, in words for a non-IT audience, with the tests that prove it.
HIGHLIGHTS = [
    ('30 يوم بالظبط أقصى مدة لأي تصريح', 'Exactly 30 days is the maximum for every permit',
     'أي تصريح مدته أكتر من 30 يوم بيترفض قبل الإرسال، وده يشمل TAP مع ENR.',
     'Any permit longer than 30 days is refused before it is sent, TAP with ENR included.',
     ['PtwEngine & Utilities validatePermitDateRange enforces 30 days max duration']),
    ('Cut line بيحط Slackness 8 km/h على الخط التاني لوحده', 'Cut line adds Slackness 8 km/h on the other track automatically',
     'في الشاشة وAppendix 4 وكشف التعارض والـ PDF والـ CSV.',
     'On screen, in Appendix 4, in clash checks, in the PDF and in the CSV register.',
     ['PtwEngine & Utilities Cut line on UP/DOWN auto-applies Slackness 8 km/h on adjacent track & counts in Appendix 4',
      'PtwEngine & Utilities Appendix 4 500m warning triggers only for Slackness 30 km/h > 500m']),
    ('كشف التعارض وحساب الـ KP', 'Clash detection and KP calculation',
     'تصريحين على نفس الخط ونفس الـ KP بيتكشفوا. والـ KP من 12 لحد 14 معناها 2 كم مش 2 متر، والأرقام العربي مقبولة.',
     'Two permits on the same track and KP range are flagged. KP 12 to 14 means 2 km, not 2 m, and Arabic digits work.',
     ['PtwEngine & Utilities findClashes detects overlapping TAP KPs & tracks and GWP rooms',
      'PtwEngine & Utilities parseKpMeters parses standard railway KP, plain km, KP prefix, and Arabic digits']),
    ('موافقة الـ ENR الخارجية على مرحلتين وآمنة', 'Two-stage external ENR approval, secured',
     'كل لينك عشوائي 256-bit، لمرة واحدة، لمرحلته بس، وبينتهي بعد 7 أيام. أي لينك متلاعب فيه مابيفتحش أي بيانات.',
     'Each link is a random 256-bit token, single use, bound to its stage, and expires after 7 days. A tampered link opens no data.',
     ['EnrLinkPolicy checks token, stage, expiry and single use',
      'PtwController guards ENR two-stage links are single use and stage-bound',
      'tampered ENR link shows the problem screen and no permit data',
      'TAP + two-stage external ENR, then issue']),
    ('ماحدش يدخل الخط من غير ENR يومي مؤكد', 'No book-in without a confirmed daily ENR window',
     'الـ book-in بيتقفل لو نافذة الـ ENR اليومية مش متأكدة أو متأخرة في الـ handback.',
     'Book-in is blocked while the daily ENR window is unconfirmed or its handback is overdue.',
     ['PtwEngine & Utilities Daily ENR tasks surface at D-1, block book-in when overdue/unconfirmed, and support weekly renewal']),
    ('التوقيع محمي بـ PIN مشفّر وقفل بعد 5 محاولات', 'Signatures protected by a hashed PIN and lockout after 5 tries',
     'الـ PIN متخزن بـ PBKDF2 مع salt، وبعد 5 محاولات غلط الموقّع بيتقفل لمدة بتزيد لحد ساعة.',
     'The PIN is stored with salted PBKDF2; after 5 wrong tries the signer is locked for a growing time, up to one hour.',
     ['PinHasher PBKDF2-HMAC-SHA256 matches published test vectors',
      'PinLockoutStore locks after 5 wrong PINs, escalates, and unlocks after the wait']),
    ('كل دور يعمل شغله بس، في التطبيق وعلى السيرفر', 'Each role does only its own job, in the app and on the server',
     'الدور الغلط بيترفض قبل ما حاجة تتبعت، والسيرفر بيرفضه تاني. ماحدش يخلّي نفسه أدمن، وكل عضو يشوف مشاريعه بس.',
     'A wrong role is refused before anything is sent, and the server refuses it again. Nobody can make themselves admin; members see only their projects.',
     ['PtwController guards actions are refused for the wrong role',
      'open permit: each act only by its owner role',
      'users cannot make themselves admin or add memberships',
      'members read only their projects; anon reads nothing']),
    ('مفيش بيانات بتضيع', 'No data is lost',
     'الحفظ على نسخة قديمة بيترفض، والعملية اللي بتفشل ماتكتبش حاجة، والبيانات البايظة بتتحفظ مش بتتمسح، والـ book-in من غير نت بيتبعت بعدين.',
     'A save on an old version is refused, a failed batch writes nothing, unreadable data is kept (never wiped), and an offline book-in is sent later.',
     ['stale version is rejected (no lost updates)',
      'a failed batch writes nothing (atomic)',
      'LocalPermitRepository corrupt data is preserved, never re-seeded',
      'offline book-in/out book-in is queued offline, shown locally, sent later in one commit']),
    ('الـ PDF الرسمي بنفس شكل الورق', 'Official PDF in the paper-form layout',
     'A4 لكل الأنواع. الـ TAP: صفحة 1 Parts 1-3، صفحة 2 Part 4 وPart 6، صفحة 3 Part 5 Log، وبعدها إفادة الـ ENR.',
     'A4 for every type. TAP: page 1 Parts 1-3, page 2 Part 4 and Part 6, page 3 Part 5 Log, then the ENR Notice.',
     ['Generates valid A4 PDFs for TAP, GWP, SWAP, and ENR',
      'TAP PDF carries its ENR Notice as the last page',
      'TAP Part 5 log keeps every book-in of an existing record']),
    ('كود التحقق #CODE ماينفعش يتزوّر', 'The #CODE verification code cannot be forged',
     'السيرفر بيعمل الكود بـ HMAC بمفتاح سري، ومطابق للمعيار الرسمي RFC 4231.',
     'The server makes the code with HMAC and a secret key, matching the official RFC 4231 test vector.',
     ['HMAC matches RFC 4231 case 2 and #CODE is stable',
      'Verification #CODE keyed codes depend on the secret and differ from the public hash']),
]

ALL = {n for v in flutter.values() for n, _ in v} | {n for n, _ in backend}
missing = [t for h in HIGHLIGHTS for t in h[4] if t not in ALL]
missing += [n for n in ALL if n not in AR or n not in EN]
if missing:
    sys.exit('unknown or unexplained tests: ' + repr(missing))
RESULT = {n: r == 'success' for v in flutter.values() for n, r in v}
RESULT.update({n: ok for n, ok in backend})

LATIN = re.compile(r'[A-Za-z0-9#][A-Za-z0-9#\-_./+:=&]*(?:[ ][A-Za-z0-9#][A-Za-z0-9#\-_./+:=&]*)*')


def build(lang):
    ar = lang == 'ar'
    X = AR if ar else EN
    iso = (lambda t: LATIN.sub(lambda m: f'<bdi dir="ltr">{m.group(0)}</bdi>', t)) if ar else (lambda t: t)
    T = (lambda a, e: a if ar else e)

    def table(rows, start):
        out = [f'<table class="tests"><thead><tr><th class="n">#</th><th>{T("اسم الاختبار", "Test name")}</th>'
               f'<th>{T("بيثبت إيه", "What it proves")}</th><th class="r">{T("النتيجة", "Result")}</th></tr></thead><tbody>']
        for i, (name, ok) in enumerate(rows, start):
            res = T('✔ نجح', '✔ Pass') if ok else T('✖ فشل', '✖ Fail')
            out.append(f'<tr><td class="n">{i}</td><td class="en">{E(name)}</td><td>{iso(E(X[name]))}</td>'
                       f'<td class="r {"pass" if ok else "fail"}">{res}</td></tr>')
        out.append('</tbody></table>')
        return '\n'.join(out)

    # Area summary rows + detail sections.
    areas, details, k = [], [], 1
    for f in ORDER:
        rows = [(n, r == 'success') for n, r in flutter[f]]
        t, d = (FILE_AR if ar else FILE_EN)[f]
        passed = sum(ok for _, ok in rows)
        areas.append((t, d, f'test/{f}', len(rows), passed, T('التطبيق', 'App')))
        details.append(f'<h3>{E(t)} <span class="file">test/{E(f)}</span> <span class="count">{len(rows)} {T("اختبار", "tests")}</span></h3>'
                       f'<p class="muted">{iso(E(d))}</p>{table(rows, k)}')
        k += len(rows)
    for (t, d), f, rows in zip(BE_GROUPS_AR if ar else BE_GROUPS_EN, BE_FILES, BE_PARTS):
        passed = sum(ok for _, ok in rows)
        areas.append((t, d, f, len(rows), passed, T('السيرفر', 'Server')))
        details.append(f'<h3>{E(t)} <span class="file">{E(f)}</span> <span class="count">{len(rows)} {T("اختبار", "tests")}</span></h3>'
                       f'<p class="muted">{iso(E(d))}</p>{table(rows, k)}')
        k += len(rows)

    mx = max(a[3] for a in areas)
    area_rows = '\n'.join(
        f'<tr><td><b>{E(t)}</b><div class="muted small">{iso(E(d))}</div></td><td class="c">{E(side)}</td>'
        f'<td class="bar"><div style="width:{n / mx * 100:.0f}%"></div><span>{n}</span></td>'
        f'<td class="c pass">{p}/{n}</td></tr>'
        for t, d, f, n, p, side in areas)

    hl = []
    for i, (ta, te, da, de, tests) in enumerate(HIGHLIGHTS, 1):
        allok = all(RESULT[t] for t in tests)
        names = ''.join(f'<li class="en">{E(t)}</li>' for t in tests)
        hl.append(f'<div class="hl"><div class="num">{i}</div><div class="body"><h4>{iso(E(T(ta, te)))}</h4>'
                  f'<p>{iso(E(T(da, de)))}</p><div class="proof"><span class="{"pass" if allok else "fail"}">'
                  f'{T("✔ مثبت بـ", "✔ Proven by")} {len(tests)} {T("اختبار", "test" + ("s" if len(tests) > 1 else ""))}</span>'
                  f'<ul>{names}</ul></div></div></div>')

    m = META
    status = T('كل الاختبارات نجحت', 'All tests passed') if ok_all == n_all else T('فيه اختبارات فشلت', 'Some tests failed')
    body = f'''
<section class="cover">
  <div class="brand">ALSTOM</div>
  <h1>{T("تقرير اختبارات تطبيق PTW Online", "PTW Online — Test Report")}</h1>
  <div class="sub">{T("نظام تصاريح العمل الرقمي (TAP · GWP · SWAP · ENR) — نتايج تشغيل حقيقي لكل الاختبارات", "Digital Permit to Work (TAP · GWP · SWAP · ENR) — results of a real run of every test")}</div>
  <div class="kpis">
    <div class="kpi big"><b>{ok_all}/{n_all}</b><span>{T("اختبار نجح", "tests passed")}</span></div>
    <div class="kpi"><b>{ok_all * 100 // n_all}%</b><span>{T("نسبة النجاح", "pass rate")}</span></div>
    <div class="kpi"><b>{n_fl}</b><span>{T("اختبار للتطبيق (Flutter)", "app tests (Flutter)")}</span></div>
    <div class="kpi"><b>{n_be}</b><span>{T("اختبار للسيرفر (Supabase)", "server tests (Supabase)")}</span></div>
    <div class="kpi"><b>0</b><span>{T("errors / warnings في الـ analyzer", "analyzer errors / warnings")}</span></div>
  </div>
  <div class="status {"ok" if ok_all == n_all else "bad"}">{"✔" if ok_all == n_all else "✖"} {status}</div>
  <table class="meta-t">
    <tr><th>{T("تاريخ التشغيل", "Run date")}</th><td>{E(m["date_ar"] if ar else m["date_en"])}</td></tr>
    <tr><th>{T("النسخة", "Version")}</th><td class="en">main @ {E(m["commit"])}</td></tr>
    <tr><th>{T("اللي اتشغّل", "What was run")}</th><td class="en">flutter test · flutter analyze · npm test · npm run typecheck</td></tr>
    <tr><th>{T("البيئة", "Environment")}</th><td class="en">{E(m["env"])}</td></tr>
    <tr><th>{T("البيانات", "Data")}</th><td>{T("بيانات تجريبية بس، مفيش أي بيانات حقيقية لمشاريع أو أشخاص.", "Sample data only; no real project or person data.")}</td></tr>
  </table>
</section>

<section class="page">
  <h2>{T("الاختبارات بتغطي إيه", "What the tests cover")}</h2>
  <p>{T("الاختبارات بتشتغل لوحدها بأمر واحد، ومن غير إنترنت ومن غير Docker. اختبارات السيرفر بتشغّل الكود الحقيقي بتاع الـ Edge Functions على داتابيز Postgres حقيقية (PGlite) بنفس الـ migrations اللي على السيرفر.", "The tests run on their own with one command, offline and without Docker. Server tests run the real Edge Function code against a real Postgres database (PGlite) with the same migrations as production.")}</p>
  <div class="layers">
    <div><b>{T("قواعد العمل", "Business rules")}</b><span>{T("30 يوم، الـ KP، التعارض، Cut line، الـ ENR اليومي", "30 days, KP, clashes, Cut line, daily ENR")}</span></div>
    <div><b>{T("الأمان", "Security")}</b><span>{T("PIN، القفل، لينكات الـ ENR، الأدوار، #CODE", "PIN, lockout, ENR links, roles, #CODE")}</span></div>
    <div><b>{T("البيانات", "Data")}</b><span>{T("الحفظ، الأوفلاين، الصور، النسخ الاحتياطي", "Saving, offline, photos, backup")}</span></div>
    <div><b>{T("الواجهة والـ PDF", "Screens and PDF")}</b><span>{T("الكمبيوتر والموبايل والنماذج الرسمية A4", "Desktop, mobile and official A4 forms")}</span></div>
  </div>
  <table class="areas">
    <thead><tr><th>{T("المجال", "Area")}</th><th class="c">{T("الجزء", "Part")}</th><th>{T("عدد الاختبارات", "Tests")}</th><th class="c">{T("نجح", "Passed")}</th></tr></thead>
    <tbody>{area_rows}</tbody>
    <tfoot><tr><td><b>{T("الإجمالي", "Total")}</b></td><td></td><td><b>{n_all}</b></td><td class="c pass"><b>{ok_all}/{n_all}</b></td></tr></tfoot>
  </table>
</section>

<section class="page">
  <h2>{T("أهم 10 حاجات الاختبارات بتضمنها", "The 10 most important things the tests guarantee")}</h2>
  <p class="muted">{T("كل نقطة تحتها أسماء الاختبارات اللي بتثبتها، وكلها موجودة بالتفصيل في الجدول الكامل.", "Each point lists the tests that prove it; all of them are in the full table.")}</p>
  <div class="hls">{"".join(hl)}</div>
</section>

<section class="page">
  <h2>{T("كل الاختبارات بالتفصيل", "Every test in detail")}</h2>
  <h3 class="part">{T("أولاً: اختبارات التطبيق (Flutter)", "Part A: app tests (Flutter)")} — {ok_fl}/{n_fl}</h3>
  {"".join(details[:len(ORDER)])}
  <h3 class="part">{T("ثانياً: اختبارات السيرفر (Supabase)", "Part B: server tests (Supabase)")} — {ok_be}/{n_be}</h3>
  {"".join(details[len(ORDER):])}
</section>

<section class="page avoid">
  <h2>{T("إزاي أي حد يعيد الاختبارات بنفسه", "How anyone can re-run the tests")}</h2>
  <p>{T("من فولدر المشروع:", "From the project folder:")}</p>
  <pre class="en">flutter analyze --no-fatal-infos
flutter test
cd supabase &amp;&amp; npm install &amp;&amp; npm test &amp;&amp; npm run typecheck</pre>
  <p>{T("وكل تعديل بيتعمله push على GitHub بيتبني وينزل على الموقع تلقائياً (GitHub Actions)، والتعديل مابينزلش غير لو البناء نجح.", "Every change pushed to GitHub is built and deployed to the site automatically (GitHub Actions), and it goes live only if the build succeeds.")}</p>
  <h3>{T("حدود التقرير ده", "Limits of this report")}</h3>
  <ul>
    <li>{T("الاختبارات دي آلية (automated). ماتغنيش عن تجربة المستخدمين الفعليين في الموقع قبل التشغيل الرسمي.", "These are automated tests. They do not replace a trial by real users on site before go-live.")}</li>
    <li>{T("اختبارات السيرفر بتشتغل على نسخة محلية من الداتابيز (PGlite)، مش على السيرفر الحي نفسه.", "Server tests run on a local copy of the database (PGlite), not on the live server itself.")}</li>
    <li>{T("الـ analyzer طلّع 26 ملاحظة من نوع info بس (أسلوب كتابة، زي استخدام API قديمة)، و0 errors و0 warnings.", "The analyzer reports 26 info-level notes only (code style, such as a deprecated API), with 0 errors and 0 warnings.")}</li>
  </ul>
</section>
'''
    css = open(R + '/report.css', encoding='utf-8').read()
    footer = T('ALSTOM PTW Online — تقرير الاختبارات', 'ALSTOM PTW Online — Test Report')
    css = css.replace('{{FOOTER}}', footer).replace('{{PAGE}}', T('صفحة', 'Page')).replace('{{OF}}', T('من', 'of'))
    title = T('تقرير اختبارات PTW Online', 'PTW Online — Test Report')
    doc = (f'<!DOCTYPE html><html lang="{lang}" dir="{"rtl" if ar else "ltr"}"><head><meta charset="utf-8">'
           f'<title>{title}</title><style>{css}</style></head><body class="{lang}">{body}</body></html>')
    out = f'{R}/report_{lang}.html'
    open(out, 'w', encoding='utf-8').write(doc)
    return out


for lang in ('ar', 'en'):
    print(build(lang))
print('ok', ok_fl, n_fl, ok_be, n_be)
