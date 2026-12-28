"""Downloads the recordings named in samples.txt into ~/.cache/axie-build/samples (about 1.3 GB, once). Files already there are kept."""
import fnmatch, json, os, subprocess, tempfile, urllib.parse
HERE = os.path.dirname(os.path.abspath(__file__)); TO = os.path.expanduser('~/.cache/axie-build/samples/'); REPO = {'vcsl': 'sgossner/VCSL', 'vsco': 'sgossner/VSCO-2-CE'}
want = [l.strip().split(' ', 1) for l in open(HERE + '/samples.txt') if l.strip() and l[0] != '#']
jobs = []
for lib, repo in REPO.items():
    os.makedirs(TO + lib, exist_ok=True); index = f'{TO}{lib}.json'
    if not os.path.exists(index): subprocess.run(['curl', '-sSf', '-o', index, f'https://api.github.com/repos/{repo}/git/trees/master?recursive=1'], check=True)
    for f in json.load(open(index))['tree']:
        p = f['path']
        if not (p == 'LICENSE' or p.lower().endswith('.wav') and any(l == lib and fnmatch.fnmatchcase(p, q) for l, q in want)): continue
        assert '..' not in p and p[0] != '/', p
        out = TO + lib + '/' + p
        if not os.path.exists(out) or os.path.getsize(out) != f['size']: jobs.append((f'https://raw.githubusercontent.com/{repo}/master/{urllib.parse.quote(p)}', out, f['size']))
print(len(jobs), 'files,', sum(j[2] for j in jobs) // 1000000, 'MB to fetch')
if jobs:
    with tempfile.NamedTemporaryFile('w', suffix='.txt', delete=False) as t:
        for url, out, _ in jobs: t.write(f'url = "{url}"\noutput = "{out}"\n')
    subprocess.run(['curl', '-sSf', '--parallel', '--parallel-max', '24', '--retry', '3', '--create-dirs', '-K', t.name]); os.unlink(t.name)
    left = [o for _, o, n in jobs if not os.path.exists(o) or os.path.getsize(o) != n]
    print('missing:', len(left), left[:3]) if left else print('all there')
