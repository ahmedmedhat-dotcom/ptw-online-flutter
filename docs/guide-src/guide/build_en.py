# -*- coding: utf-8 -*-
import os, html, json, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from en_text import EN, FILE_EN, BE_GROUPS_EN
S = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = S + '/guide'
E = html.escape
flutter = json.load(open(f'{S}/flutter_tests.json', encoding='utf-8'))
backend = [re.sub(r'^[✔✖]\s*', '', re.sub(r'\s*\([0-9.]+ms\)\s*$', '', l.strip()))
           for l in open(f'{S}/backend_tests.txt', encoding='utf-8') if l.strip()]
missing = [n for f in flutter.values() for n, _ in f if n not in EN] + [n for n in backend if n not in EN]
if missing: sys.exit('missing: ' + repr(missing))
ORDER = ['ptw_engine_test.dart', 'security_test.dart', 'remote_backend_test.dart', 'image_store_test.dart',
         'deep_link_and_reset_test.dart', 'app_smoke_test.dart', 'pdf_generation_test.dart']
def table(rows, start):
    out = ['<table class="tests"><thead><tr><th class="n">#</th><th>Test name</th><th>What it proves</th><th class="r">Result</th></tr></thead><tbody>']
    for i, (name, ok) in enumerate(rows, start):
        out.append(f'<tr><td class="n">{i}</td><td class="en">{E(name)}</td><td>{E(EN[name])}</td><td class="r {"pass" if ok else "fail"}">{"✔ Pass" if ok else "✖ Fail"}</td></tr>')
    out.append('</tbody></table>'); return '\n'.join(out)
secs, k = [], 1
for f in ORDER:
    rows = [(n, r == 'success') for n, r in flutter[f]]; t, d = FILE_EN[f]
    secs.append(f'<h3>{E(t)} <span class="file">test/{E(f)}</span> <span class="count">{len(rows)} tests</span></h3><p class="muted">{E(d)}</p>{table(rows, k)}'); k += len(rows)
files = ['supabase/tests/functions.test.mjs', 'supabase/tests/policy.test.mjs', 'supabase/tests/sql.test.mjs']
parts = [backend[0:6], backend[6:21], backend[21:]]
be, k = [], 1
for (t, d), f, rows in zip(BE_GROUPS_EN, files, parts):
    be.append(f'<h3>{E(t)} <span class="file">{E(f)}</span> <span class="count">{len(rows)} tests</span></h3><p class="muted">{E(d)}</p>{table([(n, True) for n in rows], k)}'); k += len(rows)
n_fl = sum(len(v) for v in flutter.values()); n_be = len(backend)
body = open(G + '/body_en.html', encoding='utf-8').read()
body = (body.replace('{{FLUTTER_TABLES}}', '\n'.join(secs)).replace('{{BACKEND_TABLES}}', '\n'.join(be))
        .replace('{{N_FL}}', str(n_fl)).replace('{{N_BE}}', str(n_be)).replace('{{N_ALL}}', str(n_fl + n_be)))
style = open(G + '/style_en.css', encoding='utf-8').read()
doc = f'<!DOCTYPE html><html lang="en" dir="ltr"><head><meta charset="utf-8"><title>ALSTOM PTW Online — Guide and Test Report</title>{style}</head><body>{body}</body></html>'
open(G + '/guide_en.html', 'w', encoding='utf-8').write(doc); print('ok', n_fl, n_be)
