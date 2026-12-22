#!/usr/bin/env python3
"""GURT's sys/ maintainer bot 🤖 — keeps every sys/ package on upstream's newest release, signatures checked.

  python3 tools/sys-bump.py              # dry run: what's newer upstream
  python3 tools/sys-bump.py --write      # pin the new versions + checksums into sys/*/GURTBUILD (and keys/)
  python3 tools/sys-bump.py --pr         # --write, then one PR on the bot/sys-update branch (CI uses this)
  python3 tools/sys-bump.py --check      # CI: every sys/ recipe's local-file checksums (_lsum_*) are current
  python3 tools/sys-bump.py --only glibc

Where each one comes from:
  linux-gurt  kernel.org/releases.json: newest stable, newest longterm (lts), mainline (rc snapshots included)
  glibc coreutils grub   ftp.gnu.org/gnu/<name>/
  bash        ftp.gnu.org/gnu/bash/ + every official patch in bash-X.Y-patches/
  util-linux  cdn.kernel.org/pub/linux/utils/util-linux/
  systemd     github.com/systemd/systemd releases (not signed upstream: the sha256 is pinned)

A new version is only pinned after its signature checks out. The signer has to be in the recipe's
validpgpkeys, or (a new signer) in the upstream's own keyring (GNU's gnu-keyring.gpg, kernel.org's pgpkeys.git):
then it's added to validpgpkeys + keys/<FPR>.gpg and the PR says so in bold, for a human to check. 🔑
Nothing is ever merged by the bot.
"""
import hashlib, json, lzma, os, pathlib, re, shutil, subprocess, sys, tempfile, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
SYS = ROOT / "sys"
UA = {"User-Agent": "gurt-sys-bot"}
GNU = os.environ.get("GURT_GNU_MIRROR", "https://ftp.gnu.org/gnu")
KORG = os.environ.get("GURT_KORG", "https://cdn.kernel.org/pub")
WORK = pathlib.Path(tempfile.mkdtemp(prefix="gurt-sysbot."))
NOTES = []      # what goes in the PR body
KEYFILES = {}   # keys/<FPR>.gpg to write (with --write)


def get(url, binary=False):
    headers = dict(UA)
    if "api.github.com" in url and os.environ.get("GITHUB_TOKEN"):
        headers["Authorization"] = f"Bearer {os.environ['GITHUB_TOKEN']}"
    with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=120) as r:
        data = r.read()
    return data if binary else data.decode("utf-8", "replace")


def fetch(url, name=None):
    """download into the work folder (once) → path"""
    p = WORK / (name or url.rsplit("/", 1)[-1])
    if not p.exists():
        tmp = p.with_suffix(p.suffix + ".part")
        with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=600) as r, open(tmp, "wb") as f:
            shutil.copyfileobj(r, f)
        tmp.rename(p)
    return p


def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def vkey(v):
    """6.13-rc5 < 6.13 < 6.13.1"""
    m = re.match(r"(\d+(?:\.\d+)*)(?:-rc(\d+))?", v)
    nums = [int(x) for x in m.group(1).split(".")] + [0] * 4
    return tuple(nums[:4]) + (int(m.group(2)) if m.group(2) else 1 << 30,)


def listing(url, pattern):
    """versions out of an index page: pattern has one group, the version"""
    return sorted({m.group(1) for m in re.finditer(pattern, get(url))}, key=vkey)


# ── the recipes' pinned lines ──
def var(text, name):
    m = re.search(rf"^{re.escape(name)}=(\S*)", text, re.M)
    return m.group(1) if m else None


def setvar(text, name, value):
    new, n = re.subn(rf"^({re.escape(name)}=)(\([^)]*\)|\S*)", lambda m: m.group(1) + value, text, count=1, flags=re.M)
    if not n:
        raise RuntimeError(f"no {name}= line")
    return new


def key_block(text):
    """validpgpkeys=(…) → (start, end, [(fpr, comment)]): comments can have parens in them"""
    m = re.search(r"^validpgpkeys=\(", text, re.M)
    if not m:
        raise RuntimeError("no validpgpkeys=( line")
    pos, entries = m.end(), []
    while True:
        nl = text.find("\n", pos)
        line = text[pos:nl if nl >= 0 else len(text)]
        code, _, comment = line.partition("#")
        for fpr in re.findall(r"\b[0-9A-F]{40}\b", code):
            entries.append((fpr, comment.strip()))
        if ")" in code:
            return m.start(), (nl if nl >= 0 else len(text)), entries
        if nl < 0:
            raise RuntimeError("validpgpkeys=( never closes")
        pos = nl + 1


def keys_of(text):
    return [f for f, _ in key_block(text)[2]]


def add_key(text, fpr, who):
    start, end, entries = key_block(text)
    entries.append((fpr, who))
    rows = [f"{f}{')' if i == len(entries) - 1 else ''}" + (f"   # {c}" if c else "") for i, (f, c) in enumerate(entries)]
    return text[:start] + "validpgpkeys=(" + ("\n" + " " * 14).join(rows) + text[end:]


# ── signatures ──
class Keyring:
    """the upstream's own keyring (GNU's, or kernel.org's pgpkeys.git), for signers the recipe doesn't know yet"""
    cache = {}

    @classmethod
    def home(cls, kind):
        if kind in cls.cache:
            return cls.cache[kind]
        h = WORK / f"gnupg-{kind}"
        h.mkdir(mode=0o700)
        gpg = ["gpg", "--batch", "--quiet", "--homedir", str(h)]
        if kind == "gnu":
            subprocess.run(gpg + ["--import", str(fetch(f"{GNU}/gnu-keyring.gpg"))], capture_output=True)
        elif kind == "kernel":
            d = WORK / "pgpkeys"
            subprocess.run(["git", "clone", "-q", "--depth", "1", "https://git.kernel.org/pub/scm/docs/kernel/pgpkeys.git", str(d)], check=True)
            for k in sorted((d / "keys").glob("*.asc")):
                subprocess.run(gpg + ["--import", str(k)], capture_output=True)
        cls.cache[kind] = h
        return h


def gpgv(keyring, sig, data):
    """→ the signer's primary fingerprint, or None"""
    r = subprocess.run(["gpgv", "--status-fd", "1", "--keyring", str(keyring), str(sig), str(data)], capture_output=True, text=True)
    for line in r.stdout.splitlines():
        f = line.split()
        if len(f) > 2 and f[1] == "VALIDSIG":
            return f[-1]
    return None


def verify(d, text, sig, data, kind):
    """checks sig over data → (text with any new key added, signer). raises when nobody trusted signed it"""
    keys = keys_of(text)
    kdir = d / "keys"
    ring = WORK / f"{d.name}.kr"
    ring.write_bytes(b"".join(p.read_bytes() for p in sorted(kdir.glob("*.gpg"))) if kdir.is_dir() else b"")
    fpr = gpgv(ring, sig, data) if ring.stat().st_size else None
    if fpr and fpr in keys:
        return text, fpr
    # someone the recipe doesn't list yet (or the recipe's keys/ isn't there yet): the upstream's keyring decides
    h = Keyring.home(kind)
    full = WORK / f"{kind}.kr"
    if not full.exists():
        full.write_bytes(subprocess.run(["gpg", "--batch", "--homedir", str(h), "--export"], capture_output=True).stdout)
    fpr = gpgv(full, sig, data)
    if not fpr:
        raise RuntimeError(f"🚩 {data.name}: the signature doesn't check out against {kind}'s keyring — not pinning it")
    # (not export-minimal: that leaves expired subkeys out, and GNU's keyring has old copies, so the one that signed can be one)
    key = subprocess.run(["gpg", "--batch", "--homedir", str(h), "--export", "--export-options", "export-clean", fpr], capture_output=True, check=True).stdout
    ring.write_bytes(key)
    if gpgv(ring, sig, data) != fpr:   # gurt only gets this file, so it has to be enough on its own
        raise RuntimeError(f"🚩 {data.name}: {fpr}'s exported key can't check the signature it was picked for — not pinning it")
    KEYFILES[kdir / f"{fpr}.gpg"] = key
    uid = subprocess.run(["gpg", "--batch", "--homedir", str(h), "--list-keys", "--with-colons", fpr], capture_output=True, text=True).stdout
    who = next((l.split(":")[9] for l in uid.splitlines() if l.startswith("uid:")), "?")
    who = re.sub(r"\s*<[^>]*>", "", who) or "?"
    if fpr not in keys:
        text = add_key(text, fpr, who)
        NOTES.append(f"🔑 **{d.name}: new signing key {fpr} ({who})**, from {kind}'s keyring. Check it before merging.")
    return text, fpr


def xz_tar(p):
    """kernel.org signs the .tar inside the .tar.xz"""
    out = p.with_suffix("")
    if not out.exists():
        with lzma.open(p) as src, open(out, "wb") as dst:
            shutil.copyfileobj(src, dst)
    return out


# ── each upstream ──
def gnu_one(d, text, name):
    vs = [v for v in listing(f"{GNU}/{name}/", rf'href="{name}-(\d+(?:\.\d+)+)\.tar\.xz"')]
    new, old = vs[-1], var(text, "pkgver")
    if old == new and var(text, "_sum") != "SKIP":
        return text, None
    tb = fetch(f"{GNU}/{name}/{name}-{new}.tar.xz")
    sig = fetch(f"{GNU}/{name}/{name}-{new}.tar.xz.sig")
    text, fpr = verify(d, text, sig, tb, "gnu")
    text = setvar(setvar(setvar(text, "pkgver", new), "_sum", sha256(tb)), "pkgrel", "1")
    return text, (old, new, fpr)


def bash_one(d, text):
    bases = listing(f"{GNU}/bash/", r'href="bash-(\d+\.\d+)\.tar\.gz"')
    base, ob, op = bases[-1], var(text, "_base"), var(text, "_patchlevel")
    pdir = f"{GNU}/bash/bash-{base}-patches"
    try:
        nums = [int(n) for n in listing(pdir + "/", rf'href="bash{base.replace(".", "")}-(\d{{3}})"')]
    except Exception:
        nums = []
    level = max(nums) if nums else 0
    if (ob, op) == (base, str(level)) and var(text, "_sum") != "SKIP":
        return text, None
    tb = fetch(f"{GNU}/bash/bash-{base}.tar.gz")
    text, fpr = verify(d, text, fetch(f"{GNU}/bash/bash-{base}.tar.gz.sig"), tb, "gnu")
    sums = []
    for i in range(1, level + 1):
        p = f"bash{base.replace('.', '')}-{i:03d}"
        pf = fetch(f"{pdir}/{p}")
        text, _ = verify(d, text, fetch(f"{pdir}/{p}.sig"), pf, "gnu")
        sums.append(sha256(pf))
    text = setvar(text, "_base", base)
    text = setvar(text, "_patchlevel", str(level))
    text = setvar(text, "_patchsums", "(" + ("\n" + " " * 12).join(sums) + ")" if sums else "()")
    text = setvar(setvar(text, "_sum", sha256(tb)), "pkgrel", "1")
    return text, (f"{ob}.{op}" if ob != "0" else "0", f"{base}.{level}", fpr)


def utillinux_one(d, text):
    mm = listing(f"{KORG}/linux/utils/util-linux/", r'href="v(\d+\.\d+)/"')[-1]
    vs = listing(f"{KORG}/linux/utils/util-linux/v{mm}/", r'href="util-linux-(\d+\.\d+(?:\.\d+)?)\.tar\.xz"')
    new, old = vs[-1], var(text, "pkgver")
    if old == new and var(text, "_sum") != "SKIP":
        return text, None
    base = f"{KORG}/linux/utils/util-linux/v{mm}/util-linux-{new}"
    tb = fetch(base + ".tar.xz")
    text, fpr = verify(d, text, fetch(base + ".tar.sign"), xz_tar(tb), "kernel")
    text = setvar(setvar(setvar(text, "pkgver", new), "_sum", sha256(tb)), "pkgrel", "1")
    return text, (old, new, fpr)


def systemd_one(d, text):
    rel = json.loads(get("https://api.github.com/repos/systemd/systemd/releases/latest"))
    new, old = rel["tag_name"].lstrip("v"), var(text, "pkgver")
    if not re.fullmatch(r"\d+(\.\d+)*", new):
        raise RuntimeError(f"odd systemd tag {rel['tag_name']}")
    if old == new and var(text, "_sum") != "SKIP":
        return text, None
    tb = fetch(f"https://github.com/systemd/systemd/archive/refs/tags/v{new}.tar.gz", f"systemd-{new}.tar.gz")
    NOTES.append(f"systemd {new}: systemd doesn't sign its releases, so this is GitHub's tarball, sha256 pinned.")
    text = setvar(setvar(setvar(text, "pkgver", new), "_sum", sha256(tb)), "pkgrel", "1")
    return text, (old, new, None)


def kernel_one(d, text):
    rel = json.loads(get("https://www.kernel.org/releases.json"))
    pick = {"stable": rel["latest_stable"]["version"],
            "lts": max((r["version"] for r in rel["releases"] if r["moniker"] == "longterm"), key=vkey),
            "mainline": next(r["version"] for r in rel["releases"] if r["moniker"] == "mainline")}
    changes = []
    for variant, new in pick.items():
        old = var(text, f"_ver_{variant}")
        if old == new and var(text, f"_sum_{variant}") != "SKIP":
            continue
        major = new.split(".")[0]
        if "-rc" in new:   # rc snapshots aren't signed: TLS + the pinned sum
            tb = fetch(f"https://git.kernel.org/torvalds/t/linux-{new}.tar.gz")
            fpr = None
            NOTES.append(f"linux-gurt:mainline {new}: release candidates are git.kernel.org snapshots (not signed), sha256 pinned.")
        else:
            tb = fetch(f"{KORG}/linux/kernel/v{major}.x/linux-{new}.tar.xz")
            text, fpr = verify(d, text, fetch(f"{KORG}/linux/kernel/v{major}.x/linux-{new}.tar.sign"), xz_tar(tb), "kernel")
        text = setvar(setvar(text, f"_ver_{variant}", new), f"_sum_{variant}", sha256(tb))
        changes.append(f"{variant} {old} → {new}")
    return text, (None, ", ".join(changes), None) if changes else None


def local_sums(d, text):
    """_lsum_<file>=: a file next to the recipe (gurt.config → _lsum_gurt_config)"""
    for m in re.finditer(r"^_lsum_(\w+)=(\S*)", text, re.M):
        cand = [p for p in d.iterdir() if p.is_file() and re.sub(r"\W", "_", p.name) == m.group(1)]
        if not cand:
            raise RuntimeError(f"{d.name}: _lsum_{m.group(1)} matches no file next to the recipe")
        s = sha256(cand[0])
        if s != m.group(2):
            text = setvar(text, f"_lsum_{m.group(1)}", s)
    return text


WHAT = {"linux-gurt": kernel_one, "bash": bash_one, "util-linux": utillinux_one, "systemd": systemd_one,
        "glibc": lambda d, t: gnu_one(d, t, "glibc"), "coreutils": lambda d, t: gnu_one(d, t, "coreutils"),
        "grub": lambda d, t: gnu_one(d, t, "grub")}


def git(*a, check=True):
    return subprocess.run(["git", *a], cwd=ROOT, capture_output=True, text=True, check=check)


def open_pr(done):
    branch = "bot/sys-update"
    base = git("rev-parse", "--abbrev-ref", "HEAD").stdout.strip()
    title = "sys/: " + "; ".join(f"{n} {c[1]}" if c[0] is None else f"{n} {c[0]} → {c[1]}" for n, c in done)
    if len(title) > 120:
        title = f"sys/: {len(done)} base system updates"
    git("checkout", "-q", "-B", branch)
    git("add", "sys")
    git("commit", "-q", "-m", f"{title}\n\npinned by the sys-update bot after checking upstream's signatures 🤖")
    git("push", "-q", "--force", "origin", branch)
    body = "🤖 Newer base system releases upstream, signatures checked:\n\n"
    body += "\n".join(f"- **{n}** {c[1] if c[0] is None else f'{c[0]} → {c[1]}'}" + (f" (signed by `{c[2]}`)" if c[2] else "") for n, c in done)
    if NOTES:
        body += "\n\n" + "\n".join(f"- {x}" for x in NOTES)
    body += "\n\nWhen this merges, `sys-build` builds the prebuilt .gurt files (x86_64 + aarch64), signs them and releases them."
    have = subprocess.run(["gh", "pr", "list", "--head", branch, "--state", "open", "--json", "number", "-q", ".[].number"],
                          cwd=ROOT, capture_output=True, text=True).stdout.strip()
    if have:
        subprocess.run(["gh", "pr", "edit", have, "--title", title, "--body", body], cwd=ROOT, check=True)
    else:
        r = subprocess.run(["gh", "pr", "create", "--base", base, "--head", branch, "--title", title, "--body", body],
                           cwd=ROOT, capture_output=True, text=True)
        if r.returncode:
            git("checkout", "-q", base)
            repo = os.environ.get("GITHUB_REPOSITORY", "clrealy/GURT")
            print(r.stderr.strip())
            hint = ("turn on Settings → Actions → General → Workflow permissions → \"Allow GitHub Actions to create and approve "
                    "pull requests\" (or add a SYS_BOT_TOKEN secret)" if "not permitted to create" in r.stderr else "see gh's error above")
            print(f"::error::the {branch} branch is pushed, but the PR couldn't be opened: {hint}. "
                  f"open it by hand: https://github.com/{repo}/compare/{base}...{branch}?expand=1")
            raise SystemExit(1)
        print(r.stdout.strip())
    git("checkout", "-q", base)


def main():
    args = sys.argv[1:]
    only = [args[i + 1] for i, a in enumerate(args) if a == "--only" and i + 1 < len(args)]
    recipes = sorted(p.parent for p in SYS.glob("*/GURTBUILD") if not only or p.parent.name in only)
    if "--check" in args:   # CI: local files' sums are current
        bad = [d.name for d in recipes if local_sums(d, (d / "GURTBUILD").read_text()) != (d / "GURTBUILD").read_text()]
        for n in bad:
            print(f"❌ sys/{n}: a file next to the recipe changed but its _lsum_ didn't (run: python3 tools/sys-bump.py --write --only {n})")
        return 1 if bad else 0
    write = "--write" in args or "--pr" in args
    done, failed = [], 0
    for d in recipes:
        f = d / "GURTBUILD"
        text = orig = f.read_text()
        if d.name not in WHAT:
            print(f"⚠️  sys/{d.name}: the bot doesn't know where it comes from")
            continue
        try:
            text, change = WHAT[d.name](d, text)
            text = local_sums(d, text)
        except Exception as e:   # one upstream being down shouldn't stop the rest
            print(f"⚠️  sys/{d.name}: {e}")
            failed += 1
            continue
        if change:
            print(f"⬆️  sys/{d.name}: {change[1] if change[0] is None else f'{change[0]} -> {change[1]}'}")
            done.append((d.name, change))
        if write and text != orig:
            f.write_text(text)
    if write:
        for p, data in KEYFILES.items():
            p.parent.mkdir(exist_ok=True)
            p.write_bytes(data)
    for x in NOTES:
        print("   " + x)
    if not done and not failed:
        print("the base system is up to date 😎")
    elif "--pr" in args:
        open_pr(done)
    shutil.rmtree(WORK, ignore_errors=True)
    return 1 if failed and not done else 0


if __name__ == "__main__":
    sys.exit(main())
