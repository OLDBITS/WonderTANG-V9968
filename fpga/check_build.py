"""Checks a Gowin build before release. Usage: python check_build.py <impl/pnr folder>
Fails on a timing violation, a wrong pin or an MSX data pin that is not input only."""
import re, sys, os
d = sys.argv[1]; base = os.path.join(d, 'wt_v9968_mirror'); bad = []
t = re.sub(r'\s+', ' ', re.sub(r'<[^>]+>', ' ', open(base + '_tr_content.html', encoding='utf-8', errors='replace').read()))
for k in ('Setup', 'Hold'):
    n = int(re.search(r'Numbers of %s Violated Endpoints (\d+)' % k, t).group(1))
    print('%s: %d violated endpoints' % (k, n)); n and bad.append(k)
neg = [(c, a, v) for c, a, v in re.findall(r'(\S+) (Setup|Hold) (-?\d+\.\d+) \d+', t[t.index('Total Negative Slack Summary'):]) if float(v) < 0]
print('Negative TNS:', neg or 'none'); neg and bad.append('TNS')
r = open(base + '.rpt.txt', encoding='utf-8', errors='replace').read()
pin = {}
for l in r.splitlines():
    c = [x.strip() for x in l.split('|')]
    # Port Name | Diff Pair | Loc./Bank | Constraint | Dir. | ...
    if len(c) > 5 and re.match(r'^\d+(,\d+)?/\d+$', c[2]) and c[4] in ('in', 'out', 'io'):
        pin[c[0]] = (c[2].split('/')[0], [c[4]])
expected = {'slot_rd_n': '15', 'slot_wr_n': '16', 'slot_wait': '42', 'slot_intr': '73', 'slot_data_dir': '52', 'slot_busdir_n': '74', 'clk27m': '4',
       'buf_cs[0]': '20', 'buf_cs[1]': '17', 'buf_cs[2]': '19'}
expected.update({'slot_d[%d]' % i: p for i, p in enumerate('48 56 54 79 72 71 51 55'.split())})
expected.update({'buf_d[%d]' % i: p for i, p in enumerate('77 27 28 25 26 29 30 31'.split())})
for n, p in expected.items():
    q = pin.get(n); e = 'out' if n in ('slot_wait', 'slot_intr', 'slot_data_dir', 'slot_busdir_n') or n.startswith('buf_cs') else 'in'
    ok = q and q[0] == p and q[1] == [e]
    if not ok or n.startswith('slot_'): print('%-14s pin %-3s %-4s %s' % (n, q and q[0], q and q[1], 'ok' if ok else 'WRONG, expected %s %s' % (p, e)))
    if not ok: bad.append(n)
extra = [n for n in pin if n not in expected and not re.match(r'(O_sdram|IO_sdram|tmds|button)', n)]
print('unexpected ports:', extra or 'none'); bad += extra
print('RESULT:', 'FAILED ' + str(bad) if bad else 'PASSED'); sys.exit(bool(bad))
