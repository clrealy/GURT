#!/usr/bin/env python3
# the package lists nobody publishes in a form gurt could just download. .github/workflows/lists.yml makes them every day and
# puts them on the "lists" release:
#   nixpkgs.tsv.gz  attribute  version  free|closed  description        (from the channel's packages.json, 400 MB unpacked)
#   obs.tsv.gz      project/package  version  distros it's built for  description
#                   (from the repos the Open Build Service's projects publish. people's home: projects aren't in it, there
#                   are tens of thousands: gurt asks build.opensuse.org's search for those)
#   python3 tools/gen-lists.py <out dir> [nixpkgs|obs]
# a list that can't be made is left out, and the one from the day before stays up. no dependencies, needs curl + zstd
import concurrent.futures as cf, gzip, io, json, os, re, subprocess, sys, time, tarfile
import xml.etree.ElementTree as ET

NIX = os.environ.get("NIXPKGS_JSON", "https://channels.nixos.org/nixpkgs-unstable/packages.json.br")
OBS = os.environ.get("OBS_REPOS", "https://download.opensuse.org/repositories")
OBS_ORIGIN = os.environ.get("OBS_ORIGIN", "https://downloadcontent.opensuse.org/repositories")   # no mirrors: never a file that isn't there yet
OBS_MAX_SECONDS = int(os.environ.get("OBS_MAX_SECONDS", "900"))
one = lambda t, n=200: " ".join(str(t or "").split())[:n]


def get(url, tries=3, timeout=60):
    for n in range(tries):
        r = subprocess.run(["curl", "-fsSL", "--compressed", "-m", str(timeout), "-A", "gurtproject.org package lists", url], capture_output=True)
        if r.returncode == 0:
            return r.stdout
        if b"404" in r.stderr or b"403" in r.stderr:
            break
        time.sleep(2 * (n + 1))
    raise RuntimeError(f"{url}: {r.stderr.decode(errors='replace').strip()[-120:]}")


def write(out, name, rows):
    rows = sorted(set(rows))
    data = "".join("\t".join(r) + "\n" for r in rows).encode()
    with open(os.path.join(out, name), "wb") as f:
        f.write(gzip.compress(data, 9, mtime=0))
    print(f"{name}: {len(rows)} packages, {os.path.getsize(os.path.join(out, name)) // 1024} KB")


# ── nixpkgs ──
def closed(m):
    lic = m.get("license")
    lic = lic if isinstance(lic, list) else [lic]
    return any(isinstance(x, dict) and x.get("free") is False for x in lic)

def nixpkgs(out):
    rows = []
    for attr, p in json.loads(get(NIX, timeout=300))["packages"].items():
        m = p.get("meta") or {}
        plat = m.get("platforms") or []
        linux = not plat or any(isinstance(x, dict) or str(x).endswith("-linux") for x in plat)
        if attr.startswith("androidenv.") or m.get("broken") or not linux or not re.fullmatch(r"[A-Za-z0-9_.+-]+", attr):
            continue
        rows.append((attr, one(p.get("version"), 40), "closed" if closed(m) else "free", one(m.get("description"))))
    if len(rows) < 20000:
        raise RuntimeError(f"only {len(rows)} packages in {NIX}?")
    write(out, "nixpkgs.tsv.gz", rows)


# ── the Open Build Service ──
# the repo folders gurt can use (obs_targets in gurt has the names)
# for distros that still get updates
WANT = re.compile(r"openSUSE_(Tumbleweed|Slowroll)|(openSUSE_Leap_)?(15\.[6-9]|1[6-9]\.\d+)|Fedora_(4[2-9]|[5-9]\d|Rawhide)|Debian_(1[1-9]|Testing|Unstable)|xUbuntu_(2[2-9]|[3-9]\d)\.\d+|Arch|(RHEL|AlmaLinux|CentOS|Rocky)_([89]|1\d)")
# namespaces that aren't apps for people: everybody's own, the distros' insides (openSUSE:Maintenance alone has a folder per update)
SKIP = re.compile(r"(home|openSUSE|SUSE|SLE|SUSE_.*|Maintenance|PTF|Fedora|Debian|Ubuntu|Arch|RedHat|CentOS|deleted|.*[Ss]taging.*|branches|.*[Bb]ranch.*|[Tt]est.*|\d+):?/")

def ls(path):
    return [e["name"] for e in json.loads(get(f"{OBS}/{path}?json", timeout=30)) if e["name"].endswith("/")]

def projects():
    """every project with repos, but SKIP → (project, [repo folders])"""
    found, seen, t0 = [], {}, time.time()
    def walk(path):
        try:
            return path, ls(path)
        except Exception as e:
            print(f"  skipped {path}: {e}")
            return path, []
    with cf.ThreadPoolExecutor(12) as ex:
        todo = {ex.submit(walk, "")}
        while todo:
            done, todo = cf.wait(todo, return_when=cf.FIRST_COMPLETED)
            for f in done:
                path, names = f.result()
                seen[path.split("/")[0]] = seen.get(path.split("/")[0], 0) + 1
                repos = [n[:-1] for n in names if WANT.fullmatch(n[:-1])]
                if path and repos:
                    found.append((path, repos))
                elif not path or path.endswith(":/"):   # Apache:/ holds Apache:Modules/ …; anything else is a project's own folder
                    if time.time() - t0 < OBS_MAX_SECONDS:
                        todo |= {ex.submit(walk, path + n) for n in names if not SKIP.fullmatch(n)}
    print("obs: folders looked at:", " ".join(f"{k}{v}" for k, v in sorted(seen.items(), key=lambda x: -x[1])[:15]))
    return found

def rpms(base):
    C = "{http://linux.duke.edu/metadata/common}"
    href = re.search(rb'<data type="primary">.*?href="([^"]+)"', get(f"{base}/repodata/repomd.xml", timeout=30), re.S)[1].decode()
    data = get(f"{base}/{href}")
    if href.endswith(".gz"):
        data = gzip.decompress(data)
    elif href.endswith(".zst"):
        data = subprocess.run(["zstd", "-qdc"], input=data, capture_output=True, check=True).stdout
    for _, el in ET.iterparse(io.BytesIO(data)):
        if el.tag == C + "package":
            if el.findtext(C + "arch") not in ("src", "nosrc"):
                yield el.findtext(C + "name"), el.find(C + "version").get("ver"), el.findtext(C + "summary")
            el.clear()

def debs(base):
    for par in gzip.decompress(get(f"{base}/Packages.gz", timeout=60)).decode(errors="replace").split("\n\n"):
        f = dict(re.findall(r"^(Package|Version|Description): (.*)$", par, re.M))
        if "Package" in f:
            yield f["Package"], re.sub(r"^\d+:|-[^-]*$", "", f.get("Version", "")), f.get("Description")

def arch(base, name):
    with tarfile.open(fileobj=io.BytesIO(get(f"{base}/x86_64/{name}.db", timeout=30))) as t:
        for m in t:
            if m.name.endswith("/desc"):
                d = t.extractfile(m).read().decode(errors="replace")
                g = lambda k: (re.search(rf"%{k}%\n(.*)", d) or [None, ""])[1]
                yield g("NAME"), re.sub(r"^\d+:|-[^-]*$", "", g("VERSION")), g("DESC")

SIDE = re.compile(r".*(-debuginfo|-debugsource|-dbgsym|-dbg|-devel-static|-lang)$")   # nobody looks for these

def obs(out):
    t0 = time.time()
    projs = projects()
    print(f"obs: {len(projs)} projects, {sum(len(r) for _, r in projs)} repos ({time.time() - t0:.0f}s)")
    pkgs, left, bad, t0 = {}, 0, 0, time.time()
    def one_repo(job):
        path, repo = job
        if time.time() - t0 > OBS_MAX_SECONDS:
            return job, None
        base, proj = f"{OBS_ORIGIN}/{path}{repo}", path.replace("/", "").rstrip(":")
        try:
            it = debs(base) if re.match("Debian|x?Ubuntu", repo) else arch(base, f"{proj.replace(':', '_')}_{repo}") if repo.startswith("Arch") else rpms(base)
            return job, [(n, v, one(d)) for n, v, d in it if n and not SIDE.fullmatch(n)]
        except Exception:
            return job, False   # nothing published there right now
    jobs = [(p, r) for p, rs in projs for r in rs]
    with cf.ThreadPoolExecutor(12) as ex:
        for (path, repo), got in ex.map(one_repo, jobs):
            if got is None:
                left += 1
                continue
            if got is False:
                bad += 1
                continue
            proj = path.replace("/", "")
            for n, v, d in got:
                e = pkgs.setdefault(f"{proj}/{n}", [v, set(), d])
                e[1].add(repo)
                if repo == "openSUSE_Tumbleweed" or not e[2]:
                    e[0], e[2] = v, d or e[2]
    print(f"obs: {time.time() - t0:.0f}s, {bad} empty or broken repos, {left} left out (out of time)")
    if len(pkgs) < 1000:
        raise RuntimeError(f"only {len(pkgs)} packages?")
    write(out, "obs.tsv.gz", [(k, one(v, 40), ",".join(sorted(r)), d) for k, (v, r, d) in pkgs.items() if re.fullmatch(r"[A-Za-z0-9_.:+-]+/[A-Za-z0-9_.+-]+", k)])


if __name__ == "__main__":
    out, which = sys.argv[1], sys.argv[2:] or ["nixpkgs", "obs"]
    os.makedirs(out, exist_ok=True)
    bad = 0
    for w in which:
        try:
            {"nixpkgs": nixpkgs, "obs": obs}[w](out)
        except Exception as e:
            print(f"::warning::the {w} list couldn't be made: {e}")
            bad = 1
    sys.exit(bad)
