//! what GURT knows: read straight from gurt's own files (the same as `gurt-gui.py`'s state() used to)
use std::collections::{BTreeMap, HashMap, HashSet};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::OnceLock;

pub static GURT: OnceLock<String> = OnceLock::new();
pub fn gurt() -> &'static str {
    GURT.get().map(|s| s.as_str()).unwrap_or("gurt")
}

pub fn home() -> PathBuf {
    #[cfg(windows)]
    if let Some(h) = std::env::var_os("USERPROFILE") {
        return PathBuf::from(h);
    }
    std::env::var_os("HOME").map(PathBuf::from).unwrap_or_else(|| PathBuf::from("/"))
}
pub fn config_dir() -> PathBuf {
    #[cfg(windows)]
    if let Some(d) = std::env::var_os("APPDATA") {
        return PathBuf::from(d);
    }
    std::env::var_os("XDG_CONFIG_HOME").map(PathBuf::from).filter(|p| p.is_absolute()).unwrap_or_else(|| home().join(".config"))
}
pub fn state_dir() -> PathBuf {
    #[cfg(windows)]
    if let Some(d) = std::env::var_os("LOCALAPPDATA") {
        return PathBuf::from(d);
    }
    std::env::var_os("XDG_STATE_HOME").map(PathBuf::from).filter(|p| p.is_absolute()).unwrap_or_else(|| home().join(".local/state"))
}

/// a gurt command, ready for args: gurt itself on Linux; on Windows gurt.ps1 through PowerShell, with no console window
pub fn gurt_cmd() -> Command {
    let g = gurt();
    #[cfg(windows)]
    if g.to_ascii_lowercase().ends_with(".ps1") {
        let mut c = Command::new("powershell.exe");
        c.args(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", g]);
        hidden(&mut c);
        return c;
    }
    let mut c = Command::new(g);
    hidden(&mut c);
    c
}
/// Windows: start it without flashing a console window (no-op elsewhere)
pub fn hidden(c: &mut Command) -> &mut Command {
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        c.creation_flags(0x0800_0000); // CREATE_NO_WINDOW
    }
    c
}
/// db folders are <source>:<id>. Windows sees WSL's through \\wsl$, where a ':' in a name shows up as U+F03A
/// (and gurt.ps1 used to keep its own as <source>@<id>)
pub fn split_key(key: &str) -> Option<(&str, &str)> {
    key.split_once(':').or_else(|| if cfg!(windows) { key.split_once('\u{f03a}').or_else(|| key.split_once('@')) } else { None })
}

/// run gurt quietly (no colours) and hand back what it printed
pub fn gurt_out(args: &[&str]) -> String {
    gurt_cmd()
        .args(args)
        .env("NO_COLOR", "1")
        .env("GURT_PLAIN", "1")
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output()
        .map(|o| String::from_utf8_lossy(&o.stdout).into_owned())
        .unwrap_or_default()
}
#[cfg(unix)]
pub fn gurt_out_all(args: &[&str]) -> String {
    gurt_cmd()
        .args(args)
        .env("NO_COLOR", "1")
        .env("GURT_PLAIN", "1")
        .stdin(Stdio::null())
        .output()
        .map(|o| strip_ansi(&(String::from_utf8_lossy(&o.stdout).into_owned() + &String::from_utf8_lossy(&o.stderr))))
        .unwrap_or_default()
}

pub fn strip_ansi(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    let mut it = s.chars().peekable();
    while let Some(c) = it.next() {
        if c == '\x1b' && it.peek() == Some(&'[') {
            it.next();
            for d in it.by_ref() {
                if d.is_ascii_alphabetic() {
                    break;
                }
            }
        } else if c != '\r' {
            out.push(c);
        }
    }
    out
}

/// gurt __paths: version, repo, db, cache, pm, wsl…
pub fn paths() -> HashMap<String, String> {
    gurt_out(&["__paths"])
        .lines()
        .filter_map(|l| l.split_once('=').map(|(a, b)| (a.to_string(), b.to_string())))
        .collect()
}

/// a `key = value` info file (.gurtinfo, a db entry's info). alias / depends / arch / source can repeat
pub fn kv(path: &Path) -> HashMap<String, Vec<String>> {
    let mut out: HashMap<String, Vec<String>> = HashMap::new();
    if let Ok(s) = fs::read_to_string(path) {
        for line in s.lines() {
            if let Some((k, v)) = line.split_once(" = ") {
                out.entry(k.to_string()).or_default().push(v.to_string());
            }
        }
    }
    out
}
fn one(m: &HashMap<String, Vec<String>>, k: &str) -> String {
    m.get(k).and_then(|v| v.last()).cloned().unwrap_or_default()
}

// ── the app's own settings: ~/.config/gurt/gui.json ──
pub fn conf_path() -> PathBuf {
    config_dir().join("gurt/gui.json")
}
pub fn conf() -> serde_json::Map<String, serde_json::Value> {
    fs::read_to_string(conf_path())
        .ok()
        .and_then(|s| serde_json::from_str::<serde_json::Value>(&s).ok())
        .and_then(|v| v.as_object().cloned())
        .unwrap_or_default()
}
pub fn conf_str(k: &str) -> Option<String> {
    conf().get(k).and_then(|v| v.as_str()).map(str::to_string)
}
pub fn conf_bool(k: &str, def: bool) -> bool {
    conf().get(k).and_then(|v| v.as_bool()).unwrap_or(def)
}
pub fn save_conf(k: &str, v: serde_json::Value) {
    let mut c = conf();
    c.insert(k.to_string(), v);
    let p = conf_path();
    let _ = fs::create_dir_all(p.parent().unwrap());
    let _ = fs::write(&p, serde_json::Value::Object(c).to_string());
}

// ── free software or not: the same rule as gurt's foss_class and the site's fossOf ──
pub fn foss_class(lic: &str) -> &'static str {
    let l = lic.trim().to_lowercase();
    if l.is_empty() || l.starts_with("see ") || l == "unknown" || l == "other" {
        return "unknown";
    }
    let words: Vec<&str> = l.split(|c: char| c == '-' || c == ' ').collect();
    let closed = l.contains("proprietary")
        || l == "custom"
        || (l.contains("licenseref-") && !l.contains("licenseref-kde-accepted"))
        || l.contains("sspl")
        || words.iter().any(|w| *w == "nc" || *w == "nd")
        || l.contains("sul-1")
        || l.contains("freeware")
        || l.contains("shareware");
    if closed { "closed" } else { "foss" }
}

pub fn foss_strict() -> bool {
    match std::env::var("GURT_FOSS") {
        Ok(v) => v == "on",
        Err(_) => fs::read_to_string(config_dir().join("gurt/foss")).map(|s| s.trim() == "on").unwrap_or(false),
    }
}

#[derive(Clone, Debug, Default)]
pub struct Pkg {
    pub name: String,
    pub ver: String,
    pub desc: String,
    pub alias: Vec<String>,
    pub ikey: String,     // where it lands once installed (flatpak:<id>, <repo>:<pkg>, or its own name)
    pub flatpak: String,  // its Flathub id, when it comes from Flathub
    pub vpkg: String,
    pub vtype: String,    // flatpak | snap | repo | ""
    pub icon: String,     // a logo URL (Flathub's, or the recipe's icon=)
    pub category: String,
    pub trust: String,
    pub license: String,
    pub foss: &'static str,
    pub url: String,
    #[allow(dead_code)] // DIRT + Main GURT recipes carry it; the app doesn't show it yet
    pub maintainer: String,
    pub search: String,   // name + desc + aliases, lowercase, for filtering
}

#[derive(Clone, Debug, Default)]
pub struct Installed {
    pub key: String,
    pub via: String,
    pub spec: String,
    pub name: String,
    pub src: String,
    pub ver: String,
    pub desc: String,
    pub reason: String,
    pub held: bool,
}

#[derive(Clone, Debug, Default)]
pub struct GhApp {
    pub cat: String,
    pub repo: String,
    pub name: String,
    pub desc: String,
}

#[derive(Clone, Debug, Default)]
pub struct State {
    pub version: String,
    pub pm: String,
    pub dirt: bool,
    pub wsl: bool,
    pub cros: bool,
    pub windows: bool, // native gurt on Windows (gurt.ps1)
    pub bsd: String,   // freebsd | ghostbsd | dragonfly | openbsd | netbsd, empty elsewhere
    pub nixos: bool,
    pub native: bool,       // native first: your distro's build before Flathub's
    pub real: Option<bool>, // real packages (None: not on this distro)   // NixOS: nixpkgs, AppImages and Flathub, not other distros' packages (yet)
    pub hook: bool,
    pub dev: String,
    pub fossonly: bool,
    pub notify: bool,
    pub main: Vec<Pkg>,
    pub dirtpkgs: Vec<Pkg>,
    pub installed: Vec<Installed>,
    pub outside: HashMap<String, String>, // Main GURT apps on this computer, not from gurt → how
    pub byhand: Vec<Hand>,                // apps you unpacked yourself that Main GURT doesn't have
    pub vibes: HashMap<String, Vec<String>>,
    pub packs: Vec<Pack>,
    pub ghonly: Vec<GhApp>,
    pub cache: String,
    #[allow(dead_code)]
    pub repo: String,
    pub unlocks: HashSet<String>, // what GURT keys unlocked: app:… skin:… track:… ach:…
    pub all_unlocked: bool,       // 🧪 dev builds
    pub repos: Vec<(String, String)>, // the ones you added (gurt repo add): name, apt | rpm | pacman
}

impl State {
    /// a source that works here: the BSDs have no Flatpak, Snap, Homebrew, nix or AppImages, and only
    /// FreeBSD (its Linux layer) runs the Linux distros' programs
    pub fn src_ok(&self, src: &str) -> bool {
        // OBS projects go in your own package manager, so it has to be one OBS builds for
        if src == "obs" {
            return !self.nixos && matches!(self.pm.as_str(), "apt" | "dnf" | "yum" | "zypper" | "pacman");
        }
        // NixOS: snaps, Homebrew and Gentoo don't run there. other distros' apps (AUR builds too) go in a Pond (gurt's
        // own little Linux per distro, in /var/lib/pond), nixpkgs, AppImages, Flathub, gh/ … run as they are
        if self.nixos {
            return !matches!(src, "gentoo" | "snap" | "brew");
        }
        if self.bsd.is_empty() {
            return true;
        }
        if matches!(src, "flatpak" | "snap" | "brew" | "nix" | "nur" | "appimage") {
            return false;
        }
        let linux = matches!(src, "aur" | "apt" | "dnf" | "zypper" | "pacman" | "xbps" | "eopkg" | "apk" | "gentoo");
        !linux || self.bsd == "freebsd" || self.bsd == "ghostbsd"
    }
}

pub const FLATHUB_ICON: &str = "https://dl.flathub.org/repo/appstream/x86_64/icons/128x128/";

fn recipe_trust(info: &HashMap<String, Vec<String>>) -> String {
    match one(info, "via_type").as_str() {
        "flatpak" => return "flathub".into(),
        "snap" => return "snap".into(),
        _ => {}
    }
    if !one(info, "via_repo").is_empty() {
        return "official".into();
    }
    let src = info.get("source").map(|v| v.join(" ")).unwrap_or_default();
    if src.contains("git+") {
        "source".into()
    } else if src.contains("://") {
        "prebuilt".into()
    } else {
        "gurt".into()
    }
}

// ── icontd (an Arch-based distro): its gurt lives in /usr/lib/icontd/bin, off PATH. what changes the system runs as
//    pkexec /usr/lib/icontd/bin/gurt … (icontd's polkit rule asks for the password); browsing never needs root, and Main
//    GURT's list comes straight from gurtproject.org instead of from gurt ──
#[cfg_attr(windows, allow(dead_code))]
pub const ICONTD_GURT: &str = "/usr/lib/icontd/bin/gurt";
pub fn is_icontd() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| {
        fs::read_to_string("/etc/os-release")
            .unwrap_or_default()
            .lines()
            .any(|l| l.strip_prefix("ID=").is_some_and(|v| v.trim().trim_matches(|c| c == '"' || c == '\'') == "icontd"))
    })
}
/// does this gurt command change the system? (on icontd: run it through pkexec)
#[cfg_attr(windows, allow(dead_code))]
pub fn needs_root(args: &[String]) -> bool {
    let mut words = args.iter().filter(|a| !a.starts_with('-'));
    let cmd = words.next().map(String::as_str).unwrap_or("");
    let sub = words.next().map(String::as_str).unwrap_or("");
    match cmd {
        // (not "update": it only looks for what's waiting, and the app runs it on its own at startup)
        "install" | "i" | "get" | "add" | "remove" | "rm" | "uninstall" | "yeet" | "upgrade" | "up" | "sysup" | "utils" | "outsource"
        | "os" | "clone" | "import" | "undo" | "rollback" | "autoremove" | "hold" | "unhold" | "pin" | "unpin" | "de" => true,
        "pack" | "packs" => !matches!(sub, "" | "list" | "ls" | "show"),
        "android" => matches!(sub, "install" | "i" | "remove" | "rm" | "setup"),
        _ => false,
    }
}
/// icontd: Main GURT from https://gurtproject.org/packages.json (the site's own list), kept in gurt's cache for when
/// you're offline. None = no list (no network, no cached copy): the app falls back to gurt's local copy of the recipes
fn icontd_catalogue(full: bool, unlocked: &dyn Fn(&str) -> bool) -> Option<Vec<Pkg>> {
    let cache = std::env::var_os("XDG_CACHE_HOME").map(PathBuf::from).filter(|p| p.is_absolute()).unwrap_or_else(|| home().join(".cache"));
    let file = cache.join("gurt/packages.json");
    let fresh = fs::metadata(&file).and_then(|m| m.modified()).ok().and_then(|t| t.elapsed().ok()).is_some_and(|age| age.as_secs() < 6 * 3600);
    if !fresh {
        let mut req = ehttp::Request::get("https://gurtproject.org/packages.json");
        req.timeout = Some(std::time::Duration::from_secs(20));
        if let Ok(r) = ehttp::fetch_blocking(&req) {
            if r.ok && serde_json::from_slice::<serde_json::Value>(&r.bytes).is_ok() {
                let _ = fs::create_dir_all(file.parent().unwrap_or(&cache));
                let tmp = file.with_extension("json.part");
                if fs::write(&tmp, &r.bytes).is_ok() {
                    let _ = fs::rename(&tmp, &file);
                }
            }
        }
    }
    let v: serde_json::Value = serde_json::from_slice(&fs::read(&file).ok()?).ok()?;
    let mut out: Vec<Pkg> = v
        .get("packages")?
        .as_array()?
        .iter()
        .filter_map(|p| {
            let o = p.as_object()?;
            let mut info: HashMap<String, Vec<String>> = HashMap::new();
            for (k, val) in o {
                let vals: Vec<String> = match val {
                    serde_json::Value::String(s) => vec![s.clone()],
                    serde_json::Value::Array(a) => a.iter().filter_map(|x| x.as_str().map(str::to_string)).collect(),
                    serde_json::Value::Number(n) => vec![n.to_string()],
                    serde_json::Value::Bool(b) => vec![b.to_string()],
                    _ => continue,
                };
                if !vals.is_empty() {
                    info.insert(k.clone(), vals);
                }
            }
            let name = one(&info, "pkgname");
            if name.is_empty() {
                return None;
            }
            pkg_of(&name, &info, full, unlocked)
        })
        .collect();
    out.sort_by(|a, b| a.name.cmp(&b.name));
    (!out.is_empty()).then_some(out)
}

fn read_tree(dir: &Path, full: bool, unlocked: &dyn Fn(&str) -> bool) -> Vec<Pkg> {
    let mut names: Vec<String> = fs::read_dir(dir)
        .map(|rd| rd.filter_map(|e| e.ok()).map(|e| e.file_name().to_string_lossy().into_owned()).collect())
        .unwrap_or_default();
    names.sort();
    names.iter().filter_map(|name| pkg_of(name, &kv(&dir.join(name).join(".gurtinfo")), full, unlocked)).collect()
}

/// one Main GURT / DIRT app from its .gurtinfo (a local recipe, or an entry of gurtproject.org's packages.json)
fn pkg_of(name: &str, info: &HashMap<String, Vec<String>>, full: bool, unlocked: &dyn Fn(&str) -> bool) -> Option<Pkg> {
    // hidden + secret recipes stay out of sight, unless a GURT key unlocked them
    if info.is_empty() || ((one(&info, "hidden") == "true" || one(&info, "secret") == "true") && !unlocked(&format!("app:{name}"))) {
        return None;
    }
    let (vt, vp, vr) = (one(&info, "via_type"), one(&info, "via_pkg"), one(&info, "via_repo"));
    let pname = { let n = one(&info, "pkgname"); if n.is_empty() { name.to_string() } else { n } };
    let ikey = if vt == "flatpak" || vt == "snap" {
        format!("{vt}:{vp}")
    } else if vt == "flatpak_bundle" {
        format!("flatpak:{vp}")   // the app's own .flatpak file: flatpak keeps it like a Flathub app
    } else if !vr.is_empty() {
        format!("{vr}:{}", if vp.is_empty() { name } else { &vp })
    } else {
        name.to_string()
    };
    let mut icon = one(&info, "icon");
    if icon.is_empty() && vt == "flatpak" && !vp.is_empty() {
        icon = format!("{FLATHUB_ICON}{vp}.png");
    }
    let alias = info.get("alias").cloned().unwrap_or_default();
    let desc = one(&info, "pkgdesc");
    let ver = if full && !vr.is_empty() { "latest".to_string() } else { format!("{}-{}", one(&info, "pkgver"), one(&info, "pkgrel")) };
    let license = one(&info, "license");
    let search = format!("{} {} {}", pname, desc, alias.join(" ")).to_lowercase();
    Some(Pkg {
        foss: foss_class(&license),
        trust: if full { recipe_trust(&info) } else { "dirt".into() },
        vtype: if !vt.is_empty() { vt.clone() } else if !vr.is_empty() { "repo".into() } else { String::new() },
        flatpak: if vt == "flatpak" { vp.clone() } else { String::new() },
        name: pname, ver, desc, alias, ikey, vpkg: vp, icon, license, search,
        category: one(&info, "category"), url: one(&info, "url"), maintainer: one(&info, "maintainer"),
    })
}

pub fn ghonly(repo: &str) -> Vec<GhApp> {
    let mut cands = vec![PathBuf::from(repo).join("gh-only.map")];
    cands.extend(share_dirs().into_iter().map(|d| d.join("gh-only.map")));
    for f in cands {
        if let Ok(s) = fs::read_to_string(&f) {
            return s
                .lines()
                .filter(|l| !l.starts_with('#'))
                .filter_map(|l| {
                    let p: Vec<&str> = l.splitn(4, '|').collect();
                    (p.len() == 4).then(|| GhApp { cat: p[0].into(), repo: p[1].into(), name: p[2].into(), desc: p[3].into() })
                })
                .collect();
        }
    }
    Vec::new()
}

/// a package pack (packs.map): a bunch of Main GURT apps for one thing, installed together
#[derive(Clone, Debug)]
pub struct Pack {
    pub id: String,
    pub name: String,
    pub desc: String,
    pub apps: Vec<String>,
}
pub fn packs(repo: &str) -> Vec<Pack> {
    let mut cands = vec![PathBuf::from(repo).join("packs.map")];
    cands.extend(share_dirs().into_iter().map(|d| d.join("packs.map")));
    for f in cands {
        if let Ok(s) = fs::read_to_string(&f) {
            return s
                .lines()
                .filter(|l| !l.starts_with('#'))
                .filter_map(|l| {
                    let mut it = l.splitn(4, '|');
                    let (id, name, desc, apps) = (it.next()?, it.next()?, it.next()?, it.next()?);
                    Some(Pack { id: id.into(), name: name.into(), desc: desc.into(), apps: apps.split_whitespace().map(str::to_string).collect() })
                })
                .collect();
        }
    }
    Vec::new()
}

pub fn vibes(repo: &str) -> HashMap<String, Vec<String>> {
    let mut out = HashMap::new();
    let mut cands = vec![PathBuf::from(repo).join("vibes.map")];
    cands.extend(share_dirs().into_iter().map(|d| d.join("vibes.map")));
    for f in cands {
        if let Ok(s) = fs::read_to_string(&f) {
            for line in s.lines() {
                if line.starts_with('#') {
                    continue;
                }
                if let Some((keys, apps)) = line.split_once(':') {
                    let apps: Vec<String> = apps.split_whitespace().map(str::to_string).collect();
                    for k in keys.split('|') {
                        out.insert(k.trim().to_lowercase(), apps.clone());
                    }
                }
            }
            break;
        }
    }
    out
}

/// where gurt keeps its shared files (vibes.map, gh-only.map…), next to the gurt that's running us first
pub fn share_dirs() -> Vec<PathBuf> {
    let mut v = Vec::new();
    if let Ok(g) = which(gurt()).map(|p| fs::canonicalize(&p).unwrap_or(p)) {
        if let Some(d) = g.parent() {
            v.push(d.to_path_buf());
            v.push(d.join("../share/gurt"));
        }
    }
    v.push("/usr/local/share/gurt".into());
    v.push("/usr/share/gurt".into());
    v
}

pub fn which(cmd: &str) -> Result<PathBuf, ()> {
    if cmd.contains('/') {
        return if Path::new(cmd).exists() { Ok(cmd.into()) } else { Err(()) };
    }
    for d in std::env::var("PATH").unwrap_or_default().split(':') {
        let p = Path::new(d).join(cmd);
        if p.is_file() {
            return Ok(p);
        }
    }
    Err(())
}
pub fn has(cmd: &str) -> bool {
    which(cmd).is_ok()
}

pub fn notify_on() -> bool {
    if config_dir().join("systemd/user/gurt-notify.timer").exists() || config_dir().join("autostart/gurt-notify.desktop").exists() {
        return true;
    }
    Command::new("crontab").arg("-l").stderr(Stdio::null()).output().map(|o| String::from_utf8_lossy(&o.stdout).contains("gurt notify now")).unwrap_or(false)
}

// ── apps you got without gurt (your distro's package manager, flatpak, snap, an AppImage, /opt) still count ──
fn native_pkgs(pm: &str) -> HashSet<String> {
    let cmd: &[&str] = match pm {
        "zypper" | "dnf" | "yum" => &["rpm", "-qa", "--qf", "%{NAME}\n"],
        "apt" => &["dpkg-query", "-W", "-f=${Package}\n"],
        "pacman" => &["pacman", "-Qq"],
        "apk" => &["apk", "info"],
        "xbps" => &["xbps-query", "-l"],
        "eopkg" => &["eopkg", "li"],
        // Gentoo: /var/db/pkg/<category>/<name>-<version>
        "emerge" => {
            let mut out = HashSet::new();
            for cat in fs::read_dir("/var/db/pkg").into_iter().flatten().flatten() {
                for p in fs::read_dir(cat.path()).into_iter().flatten().flatten() {
                    let b = p.file_name().to_string_lossy().to_string();
                    // name-1.2.3-r1 → name (the version starts at the first "-<digit>" that isn't part of the name)
                    let mut name = b.as_str();
                    for (i, _) in b.match_indices('-') {
                        if b[i + 1..].starts_with(|c: char| c.is_ascii_digit()) {
                            name = &b[..i];
                            break;
                        }
                    }
                    out.insert(name.to_lowercase());
                }
            }
            return out;
        }
        _ => return HashSet::new(),
    };
    let out = Command::new(cmd[0]).args(&cmd[1..]).stderr(Stdio::null()).output().map(|o| String::from_utf8_lossy(&o.stdout).into_owned()).unwrap_or_default();
    out.lines()
        .filter_map(|l| {
            let w: Vec<&str> = l.split_whitespace().collect();
            let n = if pm == "xbps" { w.get(1)? } else { w.first()? };
            let n = if pm == "xbps" { n.rsplit_once('-').map(|(a, _)| a).unwrap_or(n) } else { n };
            Some(n.to_lowercase())
        })
        .collect()
}

fn squash(s: &str) -> String {
    s.chars().filter(|c| c.is_ascii_alphanumeric()).collect::<String>().to_lowercase()
}

/// Obsidian-1.6.7.AppImage → obsidian
fn appimage_name(f: &str) -> String {
    let low = f.to_lowercase();
    bare_name(&low[..low.len().saturating_sub(9)])
}
/// helium-0.4.5-x86_64_linux → helium (lowercase in, letters + digits out)
fn bare_name(stem: &str) -> String {
    let mut cut = stem.len();
    let b = stem.as_bytes();
    for i in 1..stem.len() {
        if matches!(b[i - 1], b'-' | b'_' | b' ' | b'.') {
            let rest = &stem[i..];
            if rest.starts_with(|c: char| c.is_ascii_digit())
                || (rest.starts_with('v') && rest[1..].starts_with(|c: char| c.is_ascii_digit()))
                || ["x86", "amd64", "aarch64", "arm64", "linux"].iter().any(|w| rest.starts_with(w))
            {
                cut = i - 1;
                break;
            }
        }
    }
    squash(&stem[..cut])
}

// ── apps you unpacked yourself: a folder in /opt (or ~/opt, ~/.local/opt, ~/Applications) with a program in it, or your
//    own menu entry that starts something from your home. your distro's and gurt's own don't count ──
#[derive(Clone, Debug, PartialEq)]
pub struct Hand {
    pub name: String,
    pub desc: String,
    pub place: String, // /opt/helium
    pub run: String,   // the program ("" = none found)
    pub icon: String,  // a file, or a theme icon's name
}
fn file_name(p: &Path) -> String {
    p.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default()
}
fn opt_dirs() -> Vec<PathBuf> {
    let h = home();
    let mut out: Vec<PathBuf> = ["/opt".into(), h.join("opt"), h.join(".local/opt"), h.join("Applications")]
        .iter()
        .flat_map(|d: &PathBuf| fs::read_dir(d).into_iter().flatten().flatten().map(|e| e.path()))
        .filter(|p| p.is_dir())
        .collect();
    out.sort();
    out
}
fn runs(p: &Path) -> bool {
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        fs::metadata(p).is_ok_and(|m| m.is_file() && m.permissions().mode() & 0o111 != 0)
    }
    #[cfg(not(unix))]
    p.is_file()
}
/// the program in an app's folder: one called like the folder, else the only one there is
fn program_in(dir: &Path) -> Option<PathBuf> {
    let want = bare_name(&file_name(dir).to_lowercase());
    let mut all: Vec<PathBuf> = Vec::new();
    for d in [dir.to_path_buf(), dir.join("bin")] {
        for e in fs::read_dir(d).into_iter().flatten().flatten() {
            let (p, n) = (e.path(), e.file_name().to_string_lossy().to_lowercase());
            if runs(&p) && !n.contains(".so") && !n.ends_with(".md") && !n.ends_with(".txt") && !["chrome-sandbox", "chrome_crashpad_handler", "crashpad_handler", "chrome-management-service", "uninstall", "uninstall.sh", "install.sh"].contains(&n.as_str()) {
                all.push(p);
            }
        }
    }
    all.sort();
    let named = |f: &dyn Fn(&str) -> bool| all.iter().find(|p| f(&squash(&file_name(p)))).cloned();
    named(&|n| n == want).or_else(|| named(&|n| !want.is_empty() && (n.starts_with(&want) || want.starts_with(n)))).or_else(|| (all.len() == 1).then(|| all[0].clone()))
}
struct MenuEntry {
    name: String,
    comment: String,
    icon: String,
    exec: PathBuf,
}
fn my_menu() -> Vec<MenuEntry> {
    let mut out = Vec::new();
    for d in [home().join(".local/share/applications"), "/usr/local/share/applications".into(), "/usr/share/applications".into()] {
        for e in fs::read_dir(d).into_iter().flatten().flatten() {
            let Ok(s) = fs::read_to_string(e.path()) else { continue };
            // only the main section: the ones under it are its right-click actions
            let main: Vec<&str> = s.lines().skip_while(|l| l.trim() != "[Desktop Entry]").skip(1).take_while(|l| !l.starts_with('[')).collect();
            let get = |k: &str| main.iter().find_map(|l| l.strip_prefix(k)).unwrap_or("").trim().to_string();
            if get("NoDisplay=") == "true" || get("Hidden=") == "true" {
                continue;
            }
            let exec = get("Exec=");
            let mut words = exec.split_whitespace().skip_while(|w| *w == "env" || w.contains('=')).map(|w| w.trim_matches('"'));
            let Some(x) = words.next().filter(|x| x.starts_with('/')) else { continue };
            if words.any(|w| w.starts_with("--app-id=")) {
                continue; // a website "installed" by a browser
            }
            out.push(MenuEntry { name: get("Name="), comment: get("Comment="), icon: get("Icon="), exec: x.into() });
        }
    }
    out
}
/// does your distro's package manager own this?
fn pm_owns(pm: &str, p: &Path) -> bool {
    let cmd: &[&str] = match pm {
        "apt" => &["dpkg", "-S"],
        "dnf" | "yum" | "zypper" => &["rpm", "-qf"],
        "pacman" => &["pacman", "-Qo"],
        "apk" => &["apk", "info", "--who-owns"],
        "eopkg" => &["eopkg", "search-file"],
        _ => return false,
    };
    Command::new(cmd[0]).args(&cmd[1..]).arg(p).stdout(Stdio::null()).stderr(Stdio::null()).status().is_ok_and(|s| s.success())
}
/// is it in one of gurt's own packages?
fn gurt_owns(db: &Path, p: &Path) -> bool {
    let want = p.display().to_string();
    let want = want.trim_start_matches('/');
    fs::read_dir(db).into_iter().flatten().flatten().any(|d| {
        fs::read_to_string(d.path().join("files")).is_ok_and(|s| s.lines().any(|l| {
            let l = l.trim_start_matches("./").trim_start_matches('/');
            l.strip_prefix(want).is_some_and(|r| r.is_empty() || r.starts_with('/'))
        }))
    })
}
fn by_hand(pm: &str, db: &Path) -> Vec<Hand> {
    let menu = my_menu();
    let h = home();
    let mut out: Vec<Hand> = Vec::new();
    for dir in opt_dirs() {
        let name = file_name(&dir);
        if ["gurt", "containerd", "cni", "homebrew", "rocm", "bin", "lib", "share", "etc"].contains(&name.as_str()) || pm_owns(pm, &dir) || gurt_owns(db, &dir) {
            continue;
        }
        let e = menu.iter().find(|m| m.exec.starts_with(&dir));
        let run = e.map(|m| m.exec.clone()).or_else(|| program_in(&dir));
        if run.is_none() {
            continue; // a folder of something else
        }
        let pretty = bare_name(&name.to_lowercase());
        let icon = e.map(|m| m.icon.clone()).filter(|i| !i.is_empty()).or_else(|| {
            let c = ["product_logo_256.png".to_string(), "product_logo_128.png".into(), "icon.png".into(), format!("{pretty}.png"), format!("{pretty}.svg"), "logo.png".into(), "resources/app/resources/linux/code.png".into(), "browser/chrome/icons/default/default128.png".into()];
            c.iter().map(|f| dir.join(f)).find(|f| f.is_file()).map(|f| f.display().to_string())
        });
        out.push(Hand {
            name: e.map(|m| m.name.clone()).filter(|n| !n.is_empty()).unwrap_or(pretty),
            desc: e.map(|m| m.comment.clone()).unwrap_or_default(),
            place: dir.display().to_string(),
            run: run.map(|r| r.display().to_string()).unwrap_or_default(),
            icon: icon.unwrap_or_default(),
        });
    }
    // your own menu entries for something in your home folder
    for m in menu {
        if m.exec.starts_with(&h) && runs(&m.exec) && !m.name.is_empty() && !out.iter().any(|x| m.exec.starts_with(&x.place)) && !gurt_owns(db, &m.exec) {
            out.push(Hand { place: m.exec.display().to_string(), run: m.exec.display().to_string(), name: m.name, desc: m.comment, icon: m.icon });
        }
    }
    out.sort_by_key(|x| x.name.to_lowercase());
    out.dedup_by(|a, b| a.name == b.name);
    out
}

/// every system has these commands: finding one says nothing about the app of the same name
const COMMANDS: [&str; 24] = ["echo", "test", "time", "kill", "watch", "look", "split", "join", "sort", "cut", "link", "install", "factor", "fold", "clear", "reset", "column", "script", "write", "wall", "head", "tail", "touch", "yes"];

fn outside_apps(main: &[Pkg], pm: &str, flatpaks: &HashSet<String>) -> HashMap<String, String> {
    let native = native_pkgs(pm);
    let snaps: HashSet<String> = Command::new("snap")
        .arg("list")
        .stderr(Stdio::null())
        .output()
        .map(|o| String::from_utf8_lossy(&o.stdout).lines().skip(1).filter_map(|l| l.split_whitespace().next().map(str::to_lowercase)).collect())
        .unwrap_or_default();
    let mut onpath = HashSet::new();
    for d in std::env::var("PATH").unwrap_or_default().split(':') {
        if let Ok(rd) = fs::read_dir(d) {
            onpath.extend(rd.filter_map(|e| e.ok()).map(|e| e.file_name().to_string_lossy().to_lowercase()));
        }
    }
    let mut images = HashSet::new();
    for d in ["Applications", "Apps", ".local/bin", "bin", "Downloads", "Desktop", "AppImages"] {
        if let Ok(rd) = fs::read_dir(home().join(d)) {
            for e in rd.filter_map(|e| e.ok()) {
                let n = e.file_name().to_string_lossy().into_owned();
                if n.to_lowercase().ends_with(".appimage") {
                    images.insert(appimage_name(&n));
                }
            }
        }
    }
    let opt: HashSet<String> = opt_dirs().iter().map(|d| bare_name(&file_name(d).to_lowercase())).collect();
    let mut out = HashMap::new();
    for a in main {
        let names: Vec<String> = std::iter::once(a.name.to_lowercase()).chain(a.alias.iter().filter(|x| !x.is_empty()).map(|x| x.to_lowercase())).collect();
        let vp = a.vpkg.to_lowercase();
        let how = if !a.flatpak.is_empty() && flatpaks.contains(&a.flatpak) {
            Some("flatpak".to_string())
        } else if a.vtype == "snap" && snaps.contains(&vp) {
            Some("snap".into())
        } else if (!vp.is_empty() && a.vtype == "repo" && native.contains(&vp)) || names.iter().any(|n| native.contains(n)) {
            Some(pm.to_string())
        } else if names.iter().any(|n| snaps.contains(n)) {
            Some("snap".into())
        } else if names.iter().any(|n| onpath.contains(n) && !COMMANDS.contains(&n.as_str())) {
            Some("on your PATH".into())
        } else if names.iter().any(|n| opt.contains(&squash(n))) {
            Some("/opt".into())
        } else if names.iter().any(|n| images.contains(&squash(n))) {
            Some("AppImage".into())
        } else {
            None
        };
        if let Some(h) = how {
            out.insert(a.name.clone(), h);
        }
    }
    out
}

pub fn load_state() -> State {
    let p = paths();
    let g = |k: &str| p.get(k).cloned().unwrap_or_default();
    let repo = g("repo");
    let db = PathBuf::from(g("db"));
    let strict = foss_strict();
    let dev = { let d = g("dev"); if d.is_empty() { "no".to_string() } else { d } };
    let unlocks: HashSet<String> = g("unlocks").split_whitespace().map(str::to_string).collect();
    let all = dev != "no"; // 🧪 dev builds have everything keys unlock
    let unlocked = |u: &str| all || unlocks.contains(u);
    let mut main = if is_icontd() { icontd_catalogue(true, &unlocked) } else { None }
        .unwrap_or_else(|| read_tree(&Path::new(&repo).join("packages"), true, &unlocked));
    main.retain(|m| !(strict && m.foss != "foss"));
    main.sort_by_key(|m| m.foss == "closed"); // stable: free ones first, A–Z inside each
    let dirtpkgs = read_tree(&Path::new(&repo).join("dirt"), false, &unlocked);
    let by_ikey: HashMap<&str, &str> = main.iter().filter(|m| m.ikey != m.name).map(|m| (m.ikey.as_str(), m.name.as_str())).collect();
    let mut installed = Vec::new();
    let mut keys: Vec<String> = fs::read_dir(&db).map(|rd| rd.filter_map(|e| e.ok()).map(|e| e.file_name().to_string_lossy().into_owned()).collect()).unwrap_or_default();
    keys.sort();
    for dir in keys {
        let info = kv(&db.join(&dir).join("info"));
        let reason = fs::read_to_string(db.join(&dir).join("reason")).map(|s| s.trim().to_string()).unwrap_or_default();
        let key = dir.replace('\u{f03a}', ":"); // read through \\wsl$ on Windows
        let (mut src, mut name) = match split_key(&key) {
            Some((a, b)) => (a.to_string(), b.to_string()),
            None => ("gurt".to_string(), key.clone()),
        };
        let rel = one(&info, "pkgrel");
        let mut via = String::new();
        let recipe = { let r = one(&info, "recipe"); if r.is_empty() { by_ikey.get(key.as_str()).map(|s| s.to_string()).unwrap_or_default() } else { r } };
        if !recipe.is_empty() && src != "gurt" {
            via = format!("{src}/{name}");
            src = "gurt".into();
            name = recipe;
        }
        let spec = if src == "gurt" && via.is_empty() { key.clone() } else if !via.is_empty() { name.clone() } else { format!("{src}/{name}") };
        let ver = { let v = one(&info, "pkgver"); let v = if v.is_empty() { "?".to_string() } else { v }; if rel.is_empty() { v } else { format!("{v}-{rel}") } };
        installed.push(Installed { held: db.join(&dir).join("held").exists(), desc: one(&info, "pkgdesc"), key, via, spec, name, src, ver, reason });
    }
    let flatpaks: HashSet<String> = if has("flatpak") {
        Command::new("flatpak").args(["list", "--app", "--columns=application"]).stderr(Stdio::null()).output()
            .map(|o| String::from_utf8_lossy(&o.stdout).split_whitespace().map(str::to_string).collect()).unwrap_or_default()
    } else {
        HashSet::new()
    };
    let gurt_keys: HashSet<String> = installed.iter().map(|i| i.key.clone()).chain(installed.iter().filter(|i| i.src == "gurt").map(|i| i.name.clone())).collect();
    let outside: HashMap<String, String> = outside_apps(&main, &g("pm"), &flatpaks)
        .into_iter()
        .filter(|(n, _)| !gurt_keys.contains(n) && !main.iter().any(|a| &a.name == n && gurt_keys.contains(&a.ikey)))
        .collect();
    // one line per app: a hand-installed one Main GURT knows is in `outside` already
    let known: HashSet<String> = main.iter().filter(|m| HashMap::contains_key(&outside, &m.name)).flat_map(|m| std::iter::once(&m.name).chain(&m.alias)).map(|n| squash(n)).collect();
    let byhand = if g("windows") == "yes" { vec![] } else { by_hand(&g("pm"), &db) }.into_iter().filter(|x| !known.contains(&squash(&x.name)) && !known.contains(&bare_name(&file_name(Path::new(&x.place)).to_lowercase()))).collect();
    State {
        version: g("version"), pm: g("pm"), dirt: g("dirt") == "on", wsl: g("wsl") == "yes", cros: g("cros") == "yes", windows: g("windows") == "yes",
        bsd: Some(g("bsd")).filter(|b| !b.is_empty() && b != "no").unwrap_or_default(),
        nixos: g("nixos") == "yes",
        native: g("native") != "off",
        real: match g("real").as_str() { "on" => Some(true), "off" => Some(false), _ => None },
        repos: g("repos").split_whitespace().filter_map(|r| r.split_once(':')).map(|(n, t)| (n.to_string(), t.to_string())).collect(),
        hook: g("hook") == "on", dev, unlocks, all_unlocked: all,
        fossonly: strict, notify: notify_on(), vibes: vibes(&repo), packs: packs(&repo), ghonly: ghonly(&repo),
        main, dirtpkgs, installed, outside, byhand, cache: g("cache"), repo,
    }
}

impl State {
    /// did a GURT key unlock this? (skin:gold, track:shanty…) dev builds: yes, always
    pub fn has(&self, u: &str) -> bool {
        self.all_unlocked || self.unlocks.contains(u)
    }
    /// is it installed? (by gurt, or another way for Main GURT apps) → Some(how) where "gurt" = by gurt
    pub fn inst(&self, spec: &str) -> Option<InstHit> {
        let m = self.main.iter().find(|p| p.name == spec);
        if let Some(i) = self.installed.iter().find(|i| i.spec == spec || i.key == spec || m.is_some_and(|m| i.key == m.ikey) || (i.src == "gurt" && i.name == spec)) {
            return Some(InstHit::Gurt(i.spec.clone()));
        }
        m.and_then(|m| self.outside.get(&m.name)).map(|h| InstHit::External(h.clone()))
    }
    pub fn pkg(&self, name: &str) -> Option<&Pkg> {
        self.main.iter().find(|p| p.name == name)
    }
}

pub enum InstHit {
    Gurt(String),     // installed by gurt: its spec, for remove
    External(String), // got it another way (zypper, flatpak, an AppImage…)
}

pub fn how_label(h: &str) -> String {
    match h {
        "AppImage" => "an AppImage you downloaded".into(),
        "on your PATH" => "something on your PATH".into(),
        "/opt" => "a folder you unpacked (in /opt, or your home)".into(),
        _ => h.into(),
    }
}

/// gurt's own text has emoji; the app shows none
pub fn no_emoji(s: &str) -> String {
    let t: String = s
        .chars()
        .filter(|&c| {
            let u = c as u32;
            !(u == 0xFE0F || u == 0x200D || (0x1F000..=0x1FAFF).contains(&u) || (0x2600..=0x27BF).contains(&u) && !matches!(c, '✓' | '✗' | '×') || (0x1F900..=0x1F9FF).contains(&u) || (0x2B00..=0x2BFF).contains(&u) || (0x23E9..=0x23FA).contains(&u) || u == 0x231A || u == 0x231B)
        })
        .collect();
    let mut out = String::with_capacity(t.len());
    let mut sp = false;
    for c in t.chars() {
        if c == ' ' {
            if !sp {
                out.push(c);
            }
            sp = true;
        } else {
            out.push(c);
            sp = false;
        }
    }
    out.trim().to_string()
}

// ── 🖼 app logos from this computer: the app's .desktop file → its Icon= → a file in an icon theme ──
pub struct DesktopIcons {
    by_stem: HashMap<String, String>, // desktop file stem (lowercase) → its Icon= value
}
impl DesktopIcons {
    pub fn scan() -> Self {
        let h = home();
        let dirs = [
            h.join(".local/share/applications"), "/usr/local/share/applications".into(), "/usr/share/applications".into(),
            h.join(".local/share/flatpak/exports/share/applications"), "/var/lib/flatpak/exports/share/applications".into(),
            "/var/lib/snapd/desktop/applications".into(),
        ];
        let mut by_stem = HashMap::new();
        for d in dirs {
            let Ok(rd) = fs::read_dir(&d) else { continue };
            for e in rd.filter_map(|e| e.ok()) {
                let n = e.file_name().to_string_lossy().into_owned();
                let Some(stem) = n.strip_suffix(".desktop") else { continue };
                if let Ok(s) = fs::read_to_string(e.path()) {
                    if let Some(icon) = s.lines().find_map(|l| l.strip_prefix("Icon=")) {
                        by_stem.entry(stem.to_lowercase()).or_insert_with(|| icon.trim().to_string());
                    }
                }
            }
        }
        DesktopIcons { by_stem }
    }
    /// the icon file for an app (name, its Flathub id, its aliases)
    pub fn find(&self, wants: &[String]) -> Option<PathBuf> {
        if let Some(f) = wants.iter().filter(|w| w.starts_with('/')).find_map(|w| theme_icon(w)) {
            return Some(f);
        }
        let wants: Vec<String> = wants.iter().filter(|w| !w.is_empty()).map(|w| w.to_lowercase()).collect();
        for (stem, icon) in &self.by_stem {
            if wants.iter().any(|w| stem == w || stem.ends_with(&format!(".{w}")) || stem.ends_with(&format!("_{w}"))) {
                if let Some(f) = theme_icon(icon) {
                    return Some(f);
                }
            }
        }
        wants.iter().find_map(|w| theme_icon(w))
    }
}

pub fn theme_icon(name: &str) -> Option<PathBuf> {
    let p = Path::new(name);
    if p.is_absolute() {
        let low = name.to_lowercase();
        return (p.is_file() && (low.ends_with(".png") || low.ends_with(".svg"))).then(|| p.to_path_buf());
    }
    let h = home();
    let bases = [h.join(".local/share/icons"), h.join(".icons"), "/usr/local/share/icons".into(), "/usr/share/icons".into(),
        h.join(".local/share/flatpak/exports/share/icons"), "/var/lib/flatpak/exports/share/icons".into()];
    for base in bases {
        let Ok(rd) = fs::read_dir(&base) else { continue };
        let mut themes: Vec<String> = rd.filter_map(|e| e.ok()).map(|e| e.file_name().to_string_lossy().into_owned()).filter(|t| t != "hicolor").collect();
        themes.sort();
        themes.insert(0, "hicolor".into());
        for t in themes {
            for size in ["scalable", "256x256", "128x128", "96x96", "64x64", "48x48", "512x512", "32x32"] {
                let exts: [&str; 2] = if size == "scalable" { ["svg", "png"] } else { ["png", "svg"] };
                for ext in exts {
                    let f = base.join(&t).join(size).join("apps").join(format!("{name}.{ext}"));
                    if f.is_file() {
                        return Some(f);
                    }
                }
            }
        }
    }
    ["png", "svg"].iter().map(|e| PathBuf::from(format!("/usr/share/pixmaps/{name}.{e}"))).find(|f| f.is_file())
}

// ── little things the dialogs read ──
pub struct HistItem {
    pub when: String,
    pub what: String,
    pub app: String,
    pub ver: String,
    pub tx: String,
}
pub fn history() -> Vec<HistItem> {
    let s = fs::read_to_string(state_dir().join("gurt/history")).unwrap_or_default();
    let lines: Vec<&str> = s.lines().collect();
    let start = lines.len().saturating_sub(300);
    lines[start..]
        .iter()
        .rev()
        .filter_map(|l| {
            let p: Vec<&str> = l.split('\t').collect();
            (p.len() >= 4).then(|| HistItem { when: p[0].into(), what: p[1].into(), app: p[2].into(), ver: p[3].into(), tx: p.get(4).unwrap_or(&"").to_string() })
        })
        .collect()
}

pub struct Ach {
    pub title: String,
    pub what: String,
    pub got: bool,
}
pub fn achievements() -> Vec<Ach> {
    gurt_out(&["achievements", "--tsv"])
        .lines()
        .filter_map(|l| {
            let p: Vec<&str> = l.split('\t').collect();
            (p.len() == 4).then(|| Ach { title: p[1].into(), what: p[2].into(), got: !p[3].is_empty() && p[3] != "0" && p[3] != "no" })
        })
        .collect()
}

pub struct Junk {
    pub what: String,
    pub bytes: u64,
    pub desc: String,
    pub root: bool,
}
pub fn disk() -> (Vec<Junk>, Vec<(u64, String)>) {
    let junk = gurt_out(&["hogs", "junk", "--tsv"])
        .lines()
        .filter_map(|l| {
            let p: Vec<&str> = l.split('\t').collect();
            (p.len() == 4).then(|| Junk { what: p[0].into(), bytes: p[1].parse().unwrap_or(0), desc: p[2].into(), root: p[3] == "1" })
        })
        .collect();
    let big = gurt_out(&["-a", "hogs", "--tsv"])
        .lines()
        .filter_map(|l| l.split_once('\t').map(|(b, n)| (b.parse().unwrap_or(0), n.to_string())))
        .take(25)
        .collect();
    (junk, big)
}
pub fn sizes() -> HashMap<String, u64> {
    gurt_out(&["hogs", "--tsv"]).lines().filter_map(|l| l.split_once('\t').and_then(|(b, k)| b.parse().ok().map(|b| (k.to_string(), b)))).collect()
}

pub fn fmt_size(b: u64) -> String {
    if b >= 1 << 30 {
        format!("{:.1} GB", b as f64 / (1u64 << 30) as f64)
    } else if b > 1 << 20 {
        format!("{:.1} MB", b as f64 / (1u64 << 20) as f64)
    } else {
        format!("{} KB", (b / 1024).max(1))
    }
}

pub struct Doctor {
    pub distro: String,
    pub pm: String,
    pub wsl: bool,
    pub cros: bool,
    pub sudo: bool,
    pub root: String, // what gurt uses for root: sudo / doas / root (you are) / "" (none)
    pub missing: Vec<String>,
    pub notify: bool,
}
// Windows: the apps live in WSL, and gurt.ps1 sets WSL + gurt up the first time an app needs them
#[cfg(windows)]
pub fn doctor() -> Doctor {
    let p = paths();
    let d = p.get("wsldistro").cloned().unwrap_or_default();
    let distro = if d.is_empty() { "Windows (WSL isn't set up yet)".to_string() } else { format!("Windows + {d} in WSL") };
    Doctor { distro, pm: p.get("pm").cloned().unwrap_or_else(|| "?".into()), wsl: true, cros: false, sudo: true, root: "sudo".into(), missing: vec![], notify: false }
}
#[cfg(unix)]
pub fn doctor() -> Doctor {
    let out = gurt_out_all(&["utils", "list"]);
    let missing = out
        .lines()
        .filter_map(|l| {
            let t = l.trim_start();
            t.strip_prefix('✗').map(|r| r.split_whitespace().next().unwrap_or("").to_string())
        })
        .filter(|s| !s.is_empty())
        .collect();
    let osr = fs::read_to_string("/etc/os-release").unwrap_or_default();
    let get = |k: &str| osr.lines().find_map(|l| l.strip_prefix(&format!("{k}="))).map(|v| v.trim_matches('"').to_string());
    let p = paths();
    let euid = unsafe { libc::geteuid() };
    Doctor {
        distro: get("PRETTY_NAME").or_else(|| get("ID")).unwrap_or_default(),
        pm: p.get("pm").cloned().unwrap_or_else(|| "?".into()),
        wsl: p.get("wsl").is_some_and(|v| v == "yes"),
        cros: p.get("cros").is_some_and(|v| v == "yes"),
        sudo: euid == 0 || has("sudo") || has("doas"),
        root: p.get("root").cloned().unwrap_or_else(|| if euid == 0 { "root" } else if has("sudo") { "sudo" } else if has("doas") { "doas" } else { "" }.into()),
        missing,
        notify: notify_on(),
    }
}

/// the lottery's streak lives in the same file `gurt lottery` uses, so the CLI and the app share one
pub struct Lotto {
    pub streak: u32,
    pub best: u32,
    pub rarity: &'static str,
}
pub const LEGENDARY: [&str; 6] = ["hpa2", "tsudore", "opsec", "oneko", "zsnes", "frozen-bubble"];
pub fn lotto_spin() -> Lotto {
    let f = config_dir().join("gurt/lottery");
    let st: BTreeMap<String, String> = fs::read_to_string(&f)
        .unwrap_or_default()
        .lines()
        .filter_map(|l| l.trim().split_once('=').map(|(a, b)| (a.to_string(), b.to_string())))
        .collect();
    let today = today();
    let mut streak: u32 = st.get("streak").and_then(|s| s.parse().ok()).unwrap_or(0);
    let mut best: u32 = st.get("best").and_then(|s| s.parse().ok()).unwrap_or(0);
    let last = st.get("last").cloned().unwrap_or_default();
    if last != today.0 {
        streak = if last == today.1 { streak + 1 } else { 1 };
    }
    best = best.max(streak);
    let _ = fs::create_dir_all(f.parent().unwrap());
    let _ = fs::write(&f, format!("last={}\nstreak={streak}\nbest={best}\n", today.0));
    let r = rand_below(1000);
    let leg = (10 + 5 * (streak.saturating_sub(1))).min(50);
    let rarity = if r < leg { "legendary" } else if r < leg + 70 { "epic" } else if r < leg + 290 { "rare" } else { "common" };
    Lotto { streak, best, rarity }
}
/// a time → your local date + time (localtime_r on Linux, localtime_s on Windows)
unsafe fn local_tm(t: &libc::time_t, tm: &mut libc::tm) {
    #[cfg(unix)]
    libc::localtime_r(t, tm);
    #[cfg(windows)]
    libc::localtime_s(tm, t);
}
/// (today, yesterday) as YYYY-MM-DD, local time
fn today() -> (String, String) {
    let fmt = |t: libc::time_t| unsafe {
        let mut tm: libc::tm = std::mem::zeroed();
        local_tm(&t, &mut tm);
        format!("{:04}-{:02}-{:02}", tm.tm_year + 1900, tm.tm_mon + 1, tm.tm_mday)
    };
    let now = unsafe { libc::time(std::ptr::null_mut()) };
    (fmt(now), fmt(now - 86400))
}
pub fn rand_below(n: u32) -> u32 {
    use std::hash::{BuildHasher, Hasher};
    let mut h = std::collections::hash_map::RandomState::new().build_hasher();
    h.write_u128(std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_nanos()).unwrap_or(0));
    (h.finish() % n.max(1) as u64) as u32
}
pub fn local_hour() -> i32 {
    unsafe {
        let t = libc::time(std::ptr::null_mut());
        let mut tm: libc::tm = std::mem::zeroed();
        local_tm(&t, &mut tm);
        tm.tm_hour
    }
}

pub fn downloads_dir() -> PathBuf {
    let cros = Path::new("/mnt/chromeos/MyFiles/Downloads");
    if cros.is_dir() {
        return cros.into();
    }
    if let Ok(o) = Command::new("xdg-user-dir").arg("DOWNLOAD").stderr(Stdio::null()).output() {
        let d = PathBuf::from(String::from_utf8_lossy(&o.stdout).trim());
        if d.is_dir() && fs::canonicalize(&d).ok() != fs::canonicalize(home()).ok() {
            return d;
        }
    }
    let d = home().join("Downloads");
    if d.is_dir() { d } else { home() }
}

/// a free name in a folder: thing.deb, thing-2.deb, thing-3.deb…
pub fn unique_path(dir: &Path, name: &str) -> PathBuf {
    let (stem, ext) = split_pkg_ext(name);
    let mut p = dir.join(name);
    let mut i = 2;
    while p.exists() {
        p = dir.join(format!("{stem}-{i}{ext}"));
        i += 1;
    }
    p
}
pub fn split_pkg_ext(name: &str) -> (&str, &str) {
    let low = name.to_lowercase();
    for e in [".pkg.tar.zst", ".pkg.tar.xz", ".pkg.tar.gz", ".pkg.tar", ".tar.gz", ".tar.xz", ".tar.zst", ".tar.bz2"] {
        if low.ends_with(e) {
            return name.split_at(name.len() - e.len());
        }
    }
    for e in [".deb", ".rpm", ".apk", ".xbps", ".eopkg", ".appimage", ".gurt", ".zip", ".exe", ".msi", ".7z", ".tgz"] {
        if low.ends_with(e) {
            return name.split_at(name.len() - e.len());
        }
    }
    (name, "")
}

/// files gurt can install / convert (the same list gurt outsource understands)
pub fn droppable(name: &str) -> bool {
    let l = name.to_lowercase();
    let exts = [".deb", ".rpm", ".apk", ".xbps", ".eopkg", ".gurt", ".gurtsrc", ".appimage", ".dmg", ".exe", ".msi", ".snap", ".flatpak", ".flatpakref",
        ".tgz", ".tbz", ".tbz2", ".txz", ".tzst", ".zip", ".7z", ".gz", ".xz", ".bz2", ".zst", ".tar"];
    exts.iter().any(|e| l.ends_with(e)) || l.contains(".pkg.tar") || l.contains(".tar.")
}

/// a package name / spec that's safe to hand to gurt
/// 🔗 a gpm:// link: gpm://install/a,b · gpm://pack/<id> · gpm://setup?apps=a,b&packs=x&srcs=flatpak&skin=xp
/// (the same rules as gurt's gpm_parse: anything odd and it's not a link at all)
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Link {
    pub kind: String,
    pub apps: Vec<String>,
    pub packs: Vec<String>,
    pub srcs: Vec<String>,
    pub skin: String,
}
pub const LINK_SKINS: [&str; 6] = ["gurt", "win11", "xp", "w95", "vapor", "hacker"];
fn url_decode(s: &str) -> Option<String> {
    let b = s.as_bytes();
    let mut out = Vec::with_capacity(b.len());
    let mut i = 0;
    while i < b.len() {
        match b[i] {
            b'%' => {
                let h = std::str::from_utf8(b.get(i + 1..i + 3)?).ok()?;
                out.push(u8::from_str_radix(h, 16).ok()?);
                i += 3;
            }
            b'+' => {
                out.push(b' ');
                i += 1;
            }
            c => {
                out.push(c);
                i += 1;
            }
        }
    }
    String::from_utf8(out).ok()
}
fn ident_ok(s: &str, max: usize) -> bool {
    !s.is_empty() && s.len() <= max && s.chars().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '-')
}
pub fn parse_link(url: &str) -> Option<Link> {
    let u = url.strip_prefix("gpm://").or_else(|| url.strip_prefix("gpm:"))?.trim_start_matches('/').trim_end_matches('/');
    let (kind, rest) = match u.find(['/', '?']) {
        Some(i) => (&u[..i], u[i..].trim_start_matches('/')),
        None => (u, ""),
    };
    let mut l = Link { kind: kind.to_string(), ..Default::default() };
    let list = |v: &str| -> Option<Vec<String>> { url_decode(v)?.split(',').filter(|x| !x.is_empty()).map(|x| Some(x.to_string())).collect() };
    match kind {
        "install" => l.apps = list(rest.split('?').next().unwrap_or(""))?,
        "pack" => {
            let id = url_decode(rest.split(['/', '?']).next().unwrap_or(""))?;
            ident_ok(&id, 40).then_some(())?;
            l.packs = vec![id];
        }
        "setup" => {
            for kv in rest.trim_start_matches('?').split('&').filter(|x| !x.is_empty()) {
                let (k, v) = kv.split_once('=').unwrap_or((kv, ""));
                match k {
                    "apps" => l.apps = list(v)?,
                    "packs" => l.packs = list(v)?,
                    "srcs" => l.srcs = list(v)?,
                    "skin" => l.skin = url_decode(v).filter(|s| LINK_SKINS.contains(&s.as_str())).unwrap_or_default(),
                    _ => {}
                }
            }
        }
        _ => return None,
    }
    let ok = l.apps.iter().all(|a| spec_ok(a) && !a.contains(".."))
        && l.packs.iter().all(|p| ident_ok(p, 40))
        && l.srcs.iter().all(|s| s.len() <= 20 && s.chars().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit()));
    let any = !l.apps.is_empty() || !l.packs.is_empty() || !l.srcs.is_empty() || !l.skin.is_empty();
    (ok && any && l.apps.len() <= 60).then_some(l)
}

pub fn spec_ok(s: &str) -> bool {
    !s.is_empty()
        && s.len() <= 200
        && !s.starts_with('-')
        && s.chars().next().is_some_and(|c| c.is_ascii_alphanumeric())
        && s.chars().all(|c| c.is_ascii_alphanumeric() || "._+°:@/-".contains(c))
}
pub fn url_ok(s: &str) -> bool {
    let is_url = (s.starts_with("https://") || s.starts_with("http://") || s.starts_with("git@")) && s.len() < 300 && !s.chars().any(|c| c.is_whitespace());
    let is_repo = s.split('/').count() == 2 && s.chars().all(|c| c.is_ascii_alphanumeric() || "_.-/".contains(c)) && !s.starts_with('-');
    is_url || is_repo
}

#[cfg(test)]
mod link_tests {
    use super::parse_link;
    #[test]
    fn good_links() {
        let l = parse_link("gpm://install/firefox,flatpak/org.gimp.GIMP").unwrap();
        assert_eq!((l.kind.as_str(), l.apps.clone()), ("install", vec!["firefox".to_string(), "flatpak/org.gimp.GIMP".into()]));
        assert_eq!(parse_link("gpm://pack/dev").unwrap().packs, vec!["dev".to_string()]);
        let s = parse_link("gpm://setup?apps=gimp,krita&packs=dev&srcs=flatpak&skin=xp").unwrap();
        assert_eq!((s.apps.len(), s.packs.len(), s.srcs.len(), s.skin.as_str()), (2, 1, 1, "xp"));
        assert_eq!(parse_link("gpm://setup?apps=g%2B%2B").unwrap().apps, vec!["g++".to_string()]);
        assert_eq!(parse_link("gpm://setup?apps=x&skin=gold").unwrap().skin, ""); // a locked skin: no skin
    }
    #[test]
    fn odd_links() {
        for u in ["gpm://install/--force", "gpm://install/../../etc", "gpm://nuke/x", "gpm://install/$(id)", "gpm://install/", "gpm://pack/Dev!", "gpm://install/a%20b", "https://x", "gpm://setup?srcs=a/b"] {
            assert!(parse_link(u).is_none(), "{u} should be refused");
        }
        let many = format!("gpm://install/{}", vec!["a"; 61].join(","));
        assert!(parse_link(&many).is_none());
    }
}

#[cfg(all(test, unix))]
mod hand_tests {
    use super::*;
    #[test]
    fn names() {
        for (f, n) in [("helium-0.4.5.1-x86_64_linux", "helium"), ("helium", "helium"), ("android-studio", "androidstudio"), ("vscode-linux-x64", "vscode"), ("idea_v2026.1", "idea")] {
            assert_eq!(bare_name(f), n, "{f}");
        }
        assert_eq!(appimage_name("Obsidian-1.6.7.AppImage"), "obsidian");
    }
    #[test]
    fn programs() {
        use std::os::unix::fs::PermissionsExt;
        let t = std::env::temp_dir().join(format!("gurt-hand-{}", std::process::id()));
        let d = t.join("helium-0.4.5-x86_64_linux");
        fs::create_dir_all(&d).unwrap();
        assert_eq!(program_in(&d), None); // just a folder
        for (f, mode) in [("chrome-sandbox", 0o755), ("helium", 0o755), ("helper", 0o755), ("notes.txt", 0o755), ("data", 0o644)] {
            fs::write(d.join(f), "x").unwrap();
            fs::set_permissions(d.join(f), fs::Permissions::from_mode(mode)).unwrap();
        }
        assert_eq!(program_in(&d), Some(d.join("helium")));
        fs::remove_dir_all(&t).unwrap();
    }
}
