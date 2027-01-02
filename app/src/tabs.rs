//! the tabs: Discover, Installed, Updates, Desktops, Setup (Install a file is congurter.rs, Settings settings.rs)
use crate::app::{verb, Act, After, App, Dialog, Hit, Lotto};
use crate::data::{self, fmt_size, InstHit};
use crate::skin::{hex, mono, monob, sans, sansb, Pal, Skin};
use crate::widgets::{self as w, ChipKind, Kind};
use egui::{pos2, vec2, Align2, Color32, CornerRadius, Rect, Sense, Stroke, Ui, UiBuilder};
use std::time::{Duration, Instant};

/// every source, in the order of the buttons (`State::src_ok` hides the ones that don't work here)
pub const SOURCES: [(&str, &str); 22] = [
    ("gurt", "Main GURT"), ("aur", "Arch User Repo"), ("apt", "Debian · Ubuntu"), ("dnf", "Fedora"), ("zypper", "openSUSE"), ("pacman", "Arch"),
    ("xbps", "Void"), ("eopkg", "Solus"), ("apk", "Alpine"), ("gentoo", "Gentoo"), ("gh", "GitHub releases"), ("appimage", "AppImageHub"),
    ("pip", "PyPI"), ("npm", "npm"), ("cargo", "crates.io"), ("brew", "Homebrew"), ("flatpak", "Flathub"), ("snap", "Snap Store"), ("nix", "nixpkgs"), ("nur", "NUR"), ("obs", "Open Build Service"), ("dirt", "18+"),
];
fn blurb(src: &str) -> &'static str {
    match src {
        "aur" => "The Arch User Repository — PKGBUILDs gurt builds from source, on any distro.",
        "apt" => "Debian's packages (.deb). gurt downloads, checks and installs them on whatever you run.",
        "dnf" => "Fedora's packages (.rpm), installable anywhere.",
        "zypper" => "openSUSE Tumbleweed's packages — yes, even on Red Star OS",
        "pacman" => "Arch's official binary packages, installable on non-Arch distros.",
        "xbps" => "Void Linux's binary packages, installable on non-Void distros.",
        "eopkg" => "Solus's binary packages, installable on non-Solus distros.",
        "apk" => "Alpine's packages. They're built for musl, so on glibc only scripts and data install.",
        "gentoo" => "Gentoo's official binary packages, installable on non-Gentoo distros.",
        "gh" => "Apps straight from GitHub releases. gurt picks the file for your system, checks it and keeps it updated.",
        "appimage" => "AppImageHub's catalog. Apps with a GitHub release install and update through gh/.",
        "pip" => "Python apps, each in its own venv, with their commands on your PATH.",
        "npm" => "Node.js command-line apps, each in its own folder.",
        "cargo" => "Rust apps, built on your PC with cargo.",
        "brew" => "Homebrew on Linux: installs as you, so it works on locked-down systems too.",
        "flatpak" => "Flathub apps, sandboxed. gurt sets up flatpak + Flathub for you.",
        "snap" => "Snap Store apps. gurt sets up snapd for you.",
        "nix" => "nixpkgs, into your own nix profile. No Nix yet? gurt sets it up.",
        "nur" => "NUR, the Nix User Repository: people's own nix packages, into your nix profile. No Nix yet? gurt sets it up.",
        "obs" => "The Open Build Service: people's and projects' own builds for your distro. gurt adds the project to your package manager, once you say you trust its key.",
        "dirt" => "DIRT is GURT's mature section (18+). Packages here install with gurt install dirt/<name>.",
        _ => "A repo you added.",
    }
}

pub fn trust(k: &str) -> Option<(ChipKind, &'static str, &'static str)> {
    Some(match k {
        "official" => (ChipKind::Hi, "official repo", "comes from the app maker's own signed repo"),
        "apt" => (ChipKind::Hi, "distro repo", "from Debian's signed repos, checked by gurt"),
        "dnf" => (ChipKind::Hi, "distro repo", "from Fedora's signed repos, checked by gurt"),
        "zypper" => (ChipKind::Hi, "distro repo", "from openSUSE's signed repos, checked by gurt"),
        "pacman" => (ChipKind::Hi, "distro repo", "from Arch's repos (packages checked against the repo's sha256)"),
        "flathub" | "flatpak" => (ChipKind::Hi, "Flathub", "a Flathub app: sandboxed, and Flathub reviews what gets published"),
        "snap" => (ChipKind::Mid, "Snap Store", "from the Snap Store (Canonical's app store)"),
        "prebuilt" => (ChipKind::Mid, "official download", "the app maker's own release download, checked against a checksum pinned in Main GURT"),
        "source" => (ChipKind::Mid, "built from source", "built on your computer from the project's own code, at a pinned version"),
        "gurt" => (ChipKind::Mid, "Main GURT", "a Main GURT recipe (every change is reviewed and CI-tested)"),
        "nix" => (ChipKind::Hi, "nixpkgs", "nixpkgs: every package is reviewed"),
        "nur" => (ChipKind::Lo, "user upload", "NUR: people's own nix packages, nobody reviews them"),
        "obs" => (ChipKind::Lo, "someone's project", "the Open Build Service: anyone can make a project. gurt shows you whose key it is before your package manager trusts it"),
        "aur" => (ChipKind::Lo, "user upload", "the AUR: anyone can upload, nobody reviews it. gurt shows you the build script and checks it for red flags first"),
        "git" => (ChipKind::Lo, "random repo", "built straight from a git repo you picked. gurt checks the build script for red flags first"),
        "file" => (ChipKind::Lo, "your file", "a file you installed yourself"),
        "dirt" => (ChipKind::Lo, "DIRT", "from the DIRT repo"),
        _ => return None,
    })
}

// ── rows: the lists are virtual (only what's on screen gets drawn), so 2,700 apps scroll smoothly ──
pub enum Row {
    Head(String),
    Main(usize),
    Dirt(usize),
    Hit(Hit),
    Gh(usize),
    Inst(usize),
    Outside(String, String),
    Hand(usize),
    Up(usize),
    De(usize),
    Empty(String),
    Lotto,
}

pub struct Card {
    pub icon: String,
    pub name: String,
    pub src: String,
    pub ver: String,
    pub desc: String,
    pub extra: String,
    pub chips: Vec<(String, ChipKind, String)>,
    pub btns: Vec<(String, Kind, Btn)>,
}
#[derive(Clone)]
pub enum Btn {
    Run(Act),
    Cmp(String),
    Pick(String),
    Open(String),
    Done,
}

fn row_h(app: &App, r: &Row) -> f32 {
    let narrow = app.width < 720.0;
    match r {
        Row::Head(_) => 26.0,
        Row::Empty(_) => 44.0,
        Row::Lotto => 96.0,
        Row::Gh(_) => if narrow { 112.0 } else { 58.0 },
        _ => if narrow { 98.0 } else { 46.0 },
    }
}

// ── the page: the list on the left, a 270px column of small boxes on the right (when the window's wide enough) ──
const SIDE: f32 = 270.0;
pub fn wide(app: &App) -> bool {
    app.width >= 940.0
}
/// → (main, side) areas
pub fn columns(ui: &Ui, side: f32) -> (Rect, Rect) {
    let f = ui.available_rect_before_wrap();
    let x = f.right() - side;
    (Rect::from_min_max(f.min, pos2(x - 8.0, f.bottom())), Rect::from_min_max(pos2(x, f.top()), f.max))
}
pub fn column(ui: &mut Ui, r: Rect) -> Ui {
    let mut c = ui.new_child(UiBuilder::new().max_rect(r).layout(egui::Layout::top_down(egui::Align::Min)));
    c.set_clip_rect(r.expand(1.0));
    c.spacing_mut().item_spacing.y = 8.0;
    c
}
/// the part of a box above its list (the search field, buttons)
fn strip<R>(ui: &mut Ui, p: &Pal, add: impl FnOnce(&mut Ui) -> R) -> R {
    let r = egui::Frame::new().inner_margin(egui::Margin::symmetric(9, 8)).show(ui, |ui| {
        ui.set_width(ui.available_width());
        ui.spacing_mut().item_spacing = vec2(6.0, 6.0);
        add(ui)
    });
    let b = r.response.rect;
    ui.painter().line_segment([b.left_bottom(), b.right_bottom()], Stroke::new(1.0, if p.skin == Skin::W95 { hex(0x808080) } else { p.line }));
    r.inner
}
pub fn text(ui: &mut Ui, p: &Pal, t: &str) {
    ui.add(egui::Label::new(egui::RichText::new(t).font(sans(12.5)).color(p.muted)).wrap());
}

pub fn rows(app: &mut App, ui: &mut Ui, rows: &[Row], id: &str) {
    let p = app.pal;
    let heights: Vec<f32> = rows.iter().map(|r| row_h(app, r)).collect();
    let mut tops = Vec::with_capacity(heights.len() + 1);
    let mut y = 0.0;
    for h in &heights {
        tops.push(y);
        y += h;
    }
    let total = y;
    w::list_frame(ui, &p, |ui| {
        egui::ScrollArea::vertical().id_salt(id.to_string()).auto_shrink([false, false]).show_viewport(ui, |ui, vp| {
            ui.set_height(total);
            let origin = ui.max_rect().min;
            let width = ui.available_width();
            let first = tops.partition_point(|t| *t + 60.0 < vp.min.y).saturating_sub(1);
            for i in first..rows.len() {
                if tops[i] > vp.max.y {
                    break;
                }
                let rect = Rect::from_min_size(origin + vec2(0.0, tops[i]), vec2(width, heights[i]));
                let mut child = ui.new_child(UiBuilder::new().max_rect(rect).layout(egui::Layout::top_down(egui::Align::Min)));
                draw_row(app, &mut child, &rows[i], rect, i + 1 < rows.len());
            }
        });
    });
}

fn draw_row(app: &mut App, ui: &mut Ui, row: &Row, rect: Rect, sep: bool) {
    let p = app.pal;
    let card = match row {
        Row::Head(t) => {
            w::list_head(ui, &p, t);
            return;
        }
        Row::Empty(t) => {
            ui.painter().text(pos2(rect.left() + 14.0, rect.center().y), Align2::LEFT_CENTER, t, sans(13.5), p.muted);
            return;
        }
        Row::Lotto => {
            lotto_row(app, ui, rect);
            return;
        }
        Row::Main(i) => {
            let st = app.st.clone();
            let m = &st.main[*i];
            let mut chips = Vec::new();
            if let Some(t) = trust(&m.trust) {
                chips.push((t.1.to_string(), t.0, t.2.to_string()));
            }
            if m.foss == "closed" {
                chips.push(("closed source".into(), ChipKind::Closed, format!("closed source: nobody outside the company can check what's in it (license: {})", m.license)));
            }
            let mut btns = vec![("compare".into(), Kind::Ghost, Btn::Cmp(m.name.clone()))];
            btns.extend(install_btns(app, &m.name));
            Card { icon: m.name.clone(), name: m.name.clone(), src: "gurt".into(), ver: m.ver.clone(), desc: m.desc.clone(), extra: String::new(), chips, btns }
        }
        Row::Dirt(i) => {
            let st = app.st.clone();
            let m = &st.dirtpkgs[*i];
            Card { icon: m.name.clone(), name: m.name.clone(), src: "dirt".into(), ver: m.ver.clone(), desc: m.desc.clone(), extra: String::new(),
                chips: vec![("DIRT".into(), ChipKind::Lo, "from the DIRT repo".into())], btns: install_btns(app, &format!("dirt/{}", m.name)) }
        }
        Row::Hit(h) => {
            let spec = if h.src == "gurt" { h.name.clone() } else { format!("{}/{}", h.src, h.name) };
            let mut chips = Vec::new();
            if let Some(t) = trust(&h.src) {
                chips.push((t.1.to_string(), t.0, t.2.to_string()));
            }
            Card { icon: h.name.clone(), name: h.name.clone(), src: h.src.clone(), ver: h.ver.clone(), desc: h.desc.clone(), extra: String::new(), chips, btns: install_btns(app, &spec) }
        }
        Row::Gh(i) => {
            let st = app.st.clone();
            let a = &st.ghonly[*i];
            let key = format!("gh:{}", a.repo.split('/').nth(1).unwrap_or("").to_lowercase());
            let btns = match st.installed.iter().find(|x| x.key == key) {
                Some(x) => vec![("installed ✓".into(), Kind::Ghost, Btn::Done), ("remove".into(), Kind::Ghost, Btn::Run(verb(&["-y", "remove", &x.spec], "Remove", &x.spec)))],
                None => {
                    let spec = format!("gh/{}", a.repo);
                    vec![("install".into(), Kind::Primary, Btn::Run(verb(&["-y", "install", &spec], "Install", &spec)))]
                }
            };
            Card { icon: a.name.clone(), name: a.name.clone(), src: "gh".into(), ver: String::new(), desc: a.desc.clone(), extra: format!("github.com/{}", a.repo), chips: vec![], btns }
        }
        Row::Inst(i) => {
            let st = app.st.clone();
            let it = &st.installed[*i];
            let (src, tr) = origin(&st, it);
            let mut chips = Vec::new();
            if let Some(t) = trust(&tr) {
                chips.push((t.1.to_string(), t.0, t.2.to_string()));
            }
            if !it.via.is_empty() || it.src == "gurt" {
                chips.push(("Main GURT recipe".into(), ChipKind::Plain, if it.via.is_empty() { "Main GURT recipe".into() } else { format!("Main GURT recipe → {}", it.via) }));
            }
            if it.reason == "dep" {
                chips.push(("dependency".into(), ChipKind::Plain, String::new()));
            }
            if it.held {
                chips.push(("held".into(), ChipKind::Plain, String::new()));
            }
            if let Some(b) = app.sizes.as_ref().and_then(|s| s.get(&it.key)) {
                chips.push((fmt_size(*b), ChipKind::Plain, "space it takes on your disk".into()));
            }
            let s = it.spec.clone();
            let btns = vec![
                if it.held {
                    ("unhold".into(), Kind::Ghost, Btn::Run(verb(&["-y", "unhold", &s], "Unhold", &s)))
                } else {
                    ("hold".into(), Kind::Ghost, Btn::Run(verb(&["-y", "hold", &s], "Hold", &s)))
                },
                ("rollback".into(), Kind::Ghost, Btn::Run(verb(&["-y", "rollback", &s], "Roll back", &s))),
                ("remove".into(), Kind::Danger, Btn::Run(verb(&["-y", "remove", &s], "Remove", &s))),
            ];
            Card { icon: it.name.clone(), name: it.name.clone(), src, ver: it.ver.clone(), desc: it.desc.clone(), extra: String::new(), chips, btns }
        }
        Row::Outside(n, how) => {
            let st = app.st.clone();
            let desc = st.pkg(n).map(|m| m.desc.clone()).unwrap_or_default();
            let src_is = !(how == "on your PATH" || how == "/opt" || how == "AppImage");
            let src = if src_is { how.clone() } else if how == "on your PATH" { "system".into() } else { "by hand".to_string() };
            Card { icon: n.clone(), name: n.clone(), src, ver: String::new(), desc, extra: String::new(),
                chips: if src_is { vec![] } else { vec![(how.clone(), ChipKind::Plain, format!("installed with {}, not with gurt", data::how_label(how)))] }, btns: vec![] }
        }
        Row::Hand(i) => {
            let st = app.st.clone();
            let a = &st.byhand[*i];
            let desc = if a.desc.is_empty() { a.place.clone() } else { a.desc.clone() };
            let btns = if a.run.is_empty() { vec![] } else { vec![("open".into(), Kind::Ghost, Btn::Open(a.run.clone()))] };
            let place = if a.desc.is_empty() { String::new() } else { a.place.clone() };
            Card { icon: if a.icon.is_empty() { a.name.clone() } else { a.icon.clone() }, name: a.name.clone(), src: "by hand".into(), ver: String::new(), desc, extra: String::new(),
                chips: if place.is_empty() { vec![] } else { vec![(place, ChipKind::Plain, "you unpacked this one yourself: gurt can't update it. to get rid of it, delete its folder".into())] }, btns }
        }
        Row::Up(i) => {
            let Some(Ok(ups)) = &app.ups else { return };
            let u = &ups[*i];
            Card { icon: u.name.clone(), name: u.name.clone(), src: u.src.clone(), ver: u.ver.clone(), desc: u.desc.clone(), extra: String::new(), chips: vec![], btns: vec![(u.btn.into(), Kind::Primary, Btn::Run(u.act.clone()))] }
        }
        Row::De(i) => {
            let Some(Ok((des, _))) = &app.desktops else { return };
            let (name, title, desc, ok) = des[*i].clone();
            let btns = if ok { vec![("install".into(), Kind::Primary, Btn::Run(verb(&["-y", "de", "install", &name], "Install the desktop", &name)))] } else { vec![] };
            let chips = if ok { vec![] } else { vec![("not in your distro's repos".into(), ChipKind::Plain, String::new())] };
            Card { icon: title.clone(), name: title, src: name, ver: String::new(), desc, extra: String::new(), chips, btns }
        }
    };
    if let Some(b) = card_ui(app, ui, &card, rect, sep) {
        click(app, b);
    }
}

pub fn click(app: &mut App, b: Btn) {
    match b {
        Btn::Run(a) => app.go(a),
        Btn::Cmp(n) => {
            if let Some(i) = app.cmp.iter().position(|x| *x == n) {
                app.cmp.remove(i);
                app.sound.play("unpick");
            } else if app.cmp.len() < 4 {
                app.cmp.push(n);
                app.sound.play("pick");
            } else {
                app.sound.play("err");
            }
        }
        Btn::Pick(n) => {
            app.picked.insert(n);
            app.sound.play("pick");
        }
        Btn::Open(f) => {
            let dir = std::path::Path::new(&f).parent().map(|d| d.to_path_buf()).unwrap_or_else(data::home);
            let quiet = std::process::Stdio::null;
            if std::process::Command::new(&f).current_dir(dir).stdin(quiet()).stdout(quiet()).stderr(quiet()).spawn().is_err() {
                app.toast(format!("couldn't start {f}"));
            }
        }
        Btn::Done => {}
    }
}

/// where an installed app really came from: a Main GURT recipe that installed a Flathub app is a flatpak
fn origin(st: &data::State, i: &data::Installed) -> (String, String) {
    if !i.via.is_empty() {
        let s = i.via.split('/').next().unwrap_or("").to_string();
        let t = if s == "flatpak" { "flatpak".into() } else if s == "snap" { "snap".into() } else if trust(&s).is_some() { s.clone() } else { "official".into() };
        return (s, t);
    }
    let t = if i.src == "gurt" { st.pkg(&i.name).map(|m| m.trust.clone()).unwrap_or_else(|| "gurt".into()) } else { i.src.clone() };
    (i.src.clone(), t)
}

pub fn install_btns(app: &App, spec: &str) -> Vec<(String, Kind, Btn)> {
    match app.st.inst(spec) {
        Some(InstHit::External(how)) => vec![(format!("installed ✓ ({how})"), Kind::Ghost, Btn::Done)],
        Some(InstHit::Gurt(s)) => vec![("installed ✓".into(), Kind::Ghost, Btn::Done), ("remove".into(), Kind::Ghost, Btn::Run(verb(&["-y", "remove", &s], "Remove", &s)))],
        None => vec![("install".into(), Kind::Primary, Btn::Run(verb(&["-y", "install", spec], "Install", spec)))],
    }
}

pub fn elide(ui: &Ui, text: &str, font: egui::FontId, col: Color32, width: f32, rows: usize) -> std::sync::Arc<egui::Galley> {
    let mut job = egui::text::LayoutJob::simple(text.to_string(), font, col, width.max(10.0));
    job.wrap.max_rows = rows;
    job.wrap.break_anywhere = rows == 1;
    job.wrap.overflow_character = Some('…');
    ui.painter().layout_job(job)
}

/// "aur/ 1.2-1" ("by hand" isn't a source: no slash)
fn origin_line(c: &Card) -> String {
    let slash = if c.src.contains(' ') { "" } else { "/" };
    format!("{}{slash} {}", c.src, c.ver).trim().to_string()
}

/// one row: logo · name src/ ver | what it is | chips | buttons. narrow windows stack it
pub fn card_ui(app: &mut App, ui: &mut Ui, c: &Card, rect: Rect, sep: bool) -> Option<Btn> {
    let p = app.pal;
    let hov = ui.rect_contains_pointer(rect);
    let narrow = app.width < 720.0;
    let (ink, sub) = match (hov, p.hl_ink) {
        (true, Some(hi)) => (hi, hex(0xdfe9ff)),
        _ => (p.ink, p.muted),
    };
    if hov {
        ui.painter().rect_filled(rect, CornerRadius::ZERO, p.hl);
    }
    if sep {
        let y = rect.bottom() - 0.5;
        if p.skin == Skin::Hacker {
            ui.painter().extend(egui::Shape::dashed_line(&[pos2(rect.left(), y), pos2(rect.right(), y)], Stroke::new(1.0, p.line), 3.0, 3.0));
        } else if p.skin == Skin::W95 {
            ui.painter().extend(egui::Shape::dotted_line(&[pos2(rect.left(), y), pos2(rect.right(), y)], hex(0xc0c0c0), 3.0, 0.6));
        } else {
            ui.painter().line_segment([pos2(rect.left(), y), pos2(rect.right(), y)], Stroke::new(1.0, p.line));
        }
    }
    let pad = 10.0;
    let ico = 24.0;
    let name_col = if p.skin == Skin::Vapor { p.accent } else { ink };
    let src_col = if p.skin == Skin::Vapor { crate::skin::VAPOR_CYAN } else { sub };
    let ver_col = if p.skin == Skin::Vapor { crate::skin::VAPOR_YELLOW } else { sub };
    let name_txt = if p.skin == Skin::Hacker { format!("$ {}", c.name) } else { c.name.clone() };
    let desc = data::no_emoji(&c.desc);
    let mut clicked = None;
    let busy = app.busy();
    let cmp = app.cmp.clone();
    // buttons (right side, or their own line when narrow)
    let btn_area = |ui: &mut Ui, r: Rect, clicked: &mut Option<Btn>| {
        let mut child = ui.new_child(UiBuilder::new().max_rect(r).layout(egui::Layout::right_to_left(egui::Align::Center)));
        child.spacing_mut().item_spacing.x = 5.0;
        for (i, (label, kind, b)) in c.btns.iter().rev().enumerate() {
            let on = matches!(b, Btn::Cmp(n) if cmp.contains(n));
            // a calm list: the row under the mouse gets all its buttons (and their colors), the others just the last one
            if !narrow && !hov && i > 0 && !on && !matches!(b, Btn::Done) {
                child.scope(|ui| {
                    ui.set_invisible();
                    w::btn(ui, &p, label, *kind, true);
                });
                continue;
            }
            let calm = Kind::Ghost;
            let kind = if narrow || hov { kind } else { &calm };
            let resp = match b {
                Btn::Done => w::chip(&mut child, &p, label, ChipKind::Ok),
                Btn::Cmp(_) => w::btn_on(&mut child, &p, label, on, true).on_hover_text("compare side by side"),
                _ => w::btn_ex(&mut child, &p, label, *kind, true, false, !busy || matches!(b, Btn::Pick(_))),
            };
            if resp.clicked() && !matches!(b, Btn::Done) {
                *clicked = Some(b.clone());
            }
        }
        child.min_rect().width()
    };
    // XP + 95: a hovered row goes navy/blue, so its chips go white
    let cp = match (hov, p.hl_ink) {
        (true, Some(hi)) => Pal { ink: hi, good: hi, bad: hi, muted: hex(0xdfe9ff), edge: hex(0xdfe9ff), ..p },
        _ => p,
    };
    let chip_area = |ui: &mut Ui, r: Rect| {
        let mut child = ui.new_child(UiBuilder::new().max_rect(r).layout(egui::Layout::left_to_right(egui::Align::Center)));
        child.spacing_mut().item_spacing.x = 4.0;
        for (t, k, tip) in &c.chips {
            let resp = w::chip(&mut child, &cp, t, *k);
            if !tip.is_empty() {
                resp.on_hover_text(tip.as_str());
            }
        }
    };
    if !narrow {
        let cy = rect.center().y;
        let ir = Rect::from_center_size(pos2(rect.left() + pad + ico / 2.0, cy), vec2(ico, ico));
        app.icon(ui, ir, &c.icon, &c.name);
        // buttons first, from the right: they decide how much room is left
        let bw_guess = c.btns.iter().map(|(l, _, _)| 16.0 + 7.4 * l.chars().count() as f32 + if p.skin == Skin::Hacker { 30.0 } else { 0.0 }).sum::<f32>() + 6.0 * c.btns.len() as f32;
        let br = Rect::from_min_max(pos2(rect.right() - pad - bw_guess.max(10.0) - 40.0, rect.top()), pos2(rect.right() - pad, rect.bottom()));
        let used = btn_area(ui, br, &mut clicked);
        let right_edge = rect.right() - pad - if c.btns.is_empty() { 0.0 } else { used + 10.0 };
        let chip_w: f32 = c.chips.iter().map(|(t, _, _)| 14.0 + 6.8 * t.chars().count() as f32).sum::<f32>() + 4.0 * c.chips.len() as f32;
        let chip_x = right_edge - chip_w;
        chip_area(ui, Rect::from_min_max(pos2(chip_x, rect.top()), pos2(right_edge, rect.bottom())));
        // name column: 22% (at least 150px)
        let x0 = ir.right() + 8.0;
        let col_w = (rect.width() * 0.22).max(150.0);
        let g = elide(ui, &name_txt, monob(13.0), name_col, col_w - 8.0, 1);
        ui.painter().galley(pos2(x0, cy - g.size().y + 1.0), g, name_col);
        let g2 = elide(ui, &origin_line(c), mono(11.0), src_col, col_w - 8.0, 1);
        ui.painter().galley(pos2(x0, cy + 2.0), g2, ver_col);
        let dx = rect.left() + pad + ico + 8.0 + col_w + 6.0;
        let dw = (chip_x - dx - 10.0).max(40.0);
        let dg = elide(ui, &desc, sans(13.5), ink, dw, if c.extra.is_empty() { 2 } else { 1 });
        let dh = dg.size().y + if c.extra.is_empty() { 0.0 } else { 16.0 };
        ui.painter().galley(pos2(dx, cy - dh / 2.0), dg.clone(), ink);
        if !c.extra.is_empty() {
            let eg = elide(ui, &c.extra, mono(11.0), sub, dw, 1);
            let er = Rect::from_min_size(pos2(dx, cy - dh / 2.0 + dg.size().y + 2.0), eg.size());
            ui.painter().galley(er.min, eg, sub);
            let r = ui.interact(er, ui.scope_id().with(("link", &c.extra)), Sense::click()).on_hover_cursor(egui::CursorIcon::PointingHand);
            if r.clicked() {
                ui.ctx().open_url(egui::OpenUrl::new_tab(format!("https://{}", c.extra)));
            }
        }
    } else {
        let top = rect.top() + 8.0;
        let ir = Rect::from_min_size(pos2(rect.left() + pad, top), vec2(ico, ico));
        app.icon(ui, ir, &c.icon, &c.name);
        let x0 = ir.right() + 8.0;
        let g = elide(ui, &name_txt, monob(13.0), name_col, rect.width() * 0.6, 1);
        let gw = g.size().x;
        ui.painter().galley(pos2(x0, top + 4.0), g, name_col);
        ui.painter().text(pos2(x0 + gw + 6.0, top + 5.0), Align2::LEFT_TOP, origin_line(c), mono(11.0), src_col);
        let dg = elide(ui, &desc, sans(13.0), ink, rect.width() - 2.0 * pad, 2);
        let dy = top + ico + 6.0;
        let dh = dg.size().y;
        ui.painter().galley(pos2(rect.left() + pad, dy), dg, ink);
        let mut ey = dy + dh + 2.0;
        if !c.extra.is_empty() {
            let eg = elide(ui, &c.extra, mono(11.0), sub, rect.width() - 2.0 * pad, 1);
            ui.painter().galley(pos2(rect.left() + pad, ey), eg, sub);
            ey += 15.0;
        }
        let br = Rect::from_min_max(pos2(rect.left() + pad, ey.min(rect.bottom() - 28.0)), pos2(rect.right() - pad, rect.bottom() - 4.0));
        let used = btn_area(ui, br, &mut clicked);
        chip_area(ui, Rect::from_min_max(br.min, pos2(br.right() - used - 6.0, br.bottom())));
    }
    clicked
}

// ── Discover ──
fn pick_src(app: &mut App, src: &str) {
    if app.src == src {
        return;
    }
    app.sound.play("click");
    if src == "dirt" {
        app.dialog = Some(Dialog::DirtGate);
    } else {
        set_src(app, src);
    }
}
/// GURT's own sources, then the repos you added
fn sources(st: &data::State) -> Vec<(&str, String)> {
    let own = st.repos.iter().map(|(n, t)| (n.as_str(), format!("your {t} repo")));
    SOURCES.into_iter().filter(|s| st.src_ok(s.0)).map(|s| (s.0, s.1.to_string())).chain(own).collect()
}
fn sync_link(ui: &mut Ui, p: &Pal) -> bool {
    w::link(ui, p, "sync").on_hover_text("get the newest list of apps (gurt sync)").clicked()
}

pub fn discover(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    let st = app.st.clone();
    if !wide(app) {
        // the sources in one row you can scroll sideways
        egui::ScrollArea::horizontal().id_salt("srcstrip").scroll_bar_visibility(egui::scroll_area::ScrollBarVisibility::AlwaysHidden).show(ui, |ui| {
            ui.horizontal(|ui| {
                ui.spacing_mut().item_spacing.x = 4.0;
                for (src, sub) in sources(&st) {
                    if w::src_btn(ui, &p, src, &sub, app.src == src, src == "dirt").clicked() {
                        pick_src(app, src);
                    }
                }
            });
        });
        ui.add_space(2.0);
        discover_list(app, ui);
        return;
    }
    let (l, r) = columns(ui, SIDE);
    let mut side = column(ui, r);
    egui::ScrollArea::vertical().id_salt("srcside").show(&mut side, |ui| {
        ui.spacing_mut().item_spacing.y = 8.0;
        let (mut sync, mut add) = (false, false);
        w::box_ex(ui, &p, "Sources", false, |ui| sync = sync_link(ui, &p), |ui| {
            ui.add_space(3.0);
            for (src, sub) in sources(&st) {
                if w::src_row(ui, &p, src, &sub, app.src == src, src == "dirt").clicked() {
                    pick_src(app, src);
                }
            }
            ui.add_space(4.0);
            ui.horizontal(|ui| {
                ui.add_space(12.0);
                add = w::btn(ui, &p, "add a repo", Kind::Ghost, true).clicked();   // (a w::link is title bar white in xp / w95)
            });
            ui.add_space(4.0);
        });
        if sync {
            app.go(Act::new(&["sync"]));
        }
        if add {
            app.dialog = Some(Dialog::AddRepo(String::new()));
        }
        w::boxed(ui, &p, "App lottery", |ui| {
            text(ui, &p, "a random app. spin every day: longer streaks, better odds of a legendary one.");
            if w::btn(ui, &p, "spin", Kind::Primary, false).clicked() {
                if app.src != "gurt" {
                    set_src(app, "gurt");
                }
                spin(app, false);
            }
        });
    });
    let mut main = column(ui, l);
    discover_list(app, &mut main);
}

fn discover_list(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    let main = app.src == "gurt";
    let title = match app.src.as_str() {
        "gurt" => "Main GURT".to_string(),
        "dirt" => "DIRT".into(),
        s => SOURCES.iter().find(|x| x.0 == s).map(|x| x.1.to_string()).unwrap_or_else(|| format!("{s}/")),
    };
    let n = match app.src.as_str() { "gurt" => app.st.main.len(), "dirt" => app.st.dirtpkgs.len(), _ => 0 };
    let (lone, tiny) = (!wide(app), app.width < 500.0);
    let (mut sync, mut lotto, mut add, mut drop) = (false, false, false, false);
    let yours = app.st.repos.iter().any(|r| r.0 == app.src);
    w::box_ex(ui, &p, &title, false, |ui| {
        if yours {
            drop = w::link(ui, &p, "remove repo").clicked();
        }
        if lone {
            sync = sync_link(ui, &p);
            lotto = w::link(ui, &p, "app lottery").clicked();
            add = w::link(ui, &p, "add a repo").clicked();
        }
        if n > 0 && !(lone && tiny) {
            w::note(ui, &p, &format!("{} apps", thousands(n)));
        }
    }, |ui| discover_rows(app, ui, main));
    if sync {
        app.go(Act::new(&["sync"]));
    }
    if add {
        app.dialog = Some(Dialog::AddRepo(String::new()));
    }
    if drop {
        let name = app.src.clone();
        set_src(app, "gurt");
        app.go(Act::new(&["repo", "remove", &name]).ask(format!("Remove the repo {name}?"), "apps you got from it stay installed, they just stop getting updates."));
    }
    if lotto {
        if !main {
            set_src(app, "gurt");
        }
        spin(app, false);
    }
}
fn thousands(n: usize) -> String {
    if n < 1000 { n.to_string() } else { format!("{},{:03}", n / 1000, n % 1000) }
}

fn discover_rows(app: &mut App, ui: &mut Ui, main: bool) {
    let p = app.pal;
    let st = app.st.clone();
    let mut enter = false;
    let hint = if main { "search… (or a full name like aur/yay)".to_string() } else if app.src == "dirt" { "search DIRT…".to_string() } else { format!("search {}/ and hit Enter", app.src) };
    let q = strip(ui, &p, |ui| {
        if !main {
            text(ui, &p, blurb(&app.src));
        }
        ui.horizontal(|ui| ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
            // the button takes what it needs, the field gets the rest
            if main && w::btn_ex(ui, &p, if app.width < 500.0 { "everywhere" } else { "search everywhere" }, Kind::Primary, false, false, !app.busy()).on_hover_text("every source at once (Enter does it too)").clicked() {
                enter = true;
            }
            let te = egui::TextEdit::singleline(&mut app.q).hint_text(hint).font(mono(14.0)).margin(vec2(9.0, 6.0)).desired_width(f32::INFINITY);
            let r = ui.add(te);
            if r.lost_focus() && ui.input(|i| i.key_pressed(egui::Key::Enter)) {
                enter = true;
            }
            if r.changed() && app.q.is_empty() {
                app.all_open = false;
                app.all = None;
            }
            if ui.input(|i| i.key_pressed(egui::Key::Slash)) && !r.has_focus() && app.dialog.is_none() && !ui.ctx().egui_wants_keyboard_input() {
                r.request_focus();
            }
        }));
        // a full name typed in: install it straight away
        let q = app.q.trim().to_string();
        let direct = q.contains('/') && !q.starts_with("http") && data::spec_ok(&q) && q.split('/').next().is_some_and(|s| SOURCES.iter().any(|x| x.0 == s) || s == "gh");
        if direct && w::btn_ex(ui, &p, &format!("install {q}"), Kind::Primary, false, false, !app.busy()).clicked() {
            app.go(verb(&["-y", "install", &q], "Install", &q));
        }
        q
    });
    if enter {
        if main { app.search_all() } else { app.search_src() }
    }
    let mut list: Vec<Row> = Vec::new();
    if app.lotto.as_ref().is_some_and(|l| !l.in_setup) {
        list.push(Row::Lotto);
    }
    let ql = q.to_lowercase();
    match app.src.as_str() {
        "gurt" => {
            if app.all_open {
                list.push(Row::Head("everywhere".into()));
                match &app.all {
                    None => list.push(Row::Empty("searching every source…".into())),
                    Some(Err(e)) => list.push(Row::Empty(e.clone())),
                    Some(Ok(hits)) => list.extend(hits.iter().take(120).cloned().map(Row::Hit)),
                }
                list.push(Row::Head("Main GURT".into()));
            }
            let vk = vibe_key(&ql);
            let vapps: Vec<String> = st.vibes.get(&vk).cloned().unwrap_or_default();
            let mut vhits: Vec<usize> = vapps.iter().filter_map(|n| st.main.iter().position(|m| &m.name == n)).collect();
            vhits.sort_by_key(|i| st.main[*i].foss == "closed");
            let hits: Vec<usize> = (0..st.main.len()).filter(|i| !vapps.contains(&st.main[*i].name) && (ql.is_empty() || st.main[*i].search.contains(&ql))).collect();
            if !vhits.is_empty() {
                list.push(Row::Head(format!("apps like {vk}")));
                list.extend(vhits.into_iter().map(Row::Main));
                if !hits.is_empty() {
                    list.push(Row::Head("everything else that matched".into()));
                }
            }
            if hits.is_empty() && vapps.is_empty() {
                list.push(Row::Empty("nothing in Main GURT matched — try \"search everywhere\" (or \"like photoshop\")".into()));
            }
            list.extend(hits.into_iter().map(Row::Main));
        }
        "dirt" => {
            let ql = ql.trim_start_matches("dirt/").to_string();
            let hits: Vec<Row> = (0..st.dirtpkgs.len()).filter(|i| ql.is_empty() || st.dirtpkgs[*i].search.contains(&ql)).map(Row::Dirt).collect();
            if hits.is_empty() {
                list.push(Row::Empty(if st.dirtpkgs.is_empty() { "DIRT is empty rn".into() } else { "nothing in DIRT matched".into() }));
            }
            list.extend(hits);
        }
        src => match &app.src_res {
            Some(Ok(h)) if !q.is_empty() => list.extend(h.iter().take(120).cloned().map(Row::Hit)),
            Some(Err(e)) if !q.is_empty() => list.push(Row::Empty(e.clone())),
            None if !q.is_empty() && app.busy() => list.push(Row::Empty(format!("searching {src}…"))),
            _ if src == "gh" && !st.ghonly.is_empty() => {
                let mut last = String::new();
                for (i, a) in st.ghonly.iter().enumerate() {
                    if a.cat != last {
                        list.push(Row::Head(format!("only on GitHub: {}", a.cat)));
                        last = a.cat.clone();
                    }
                    list.push(Row::Gh(i));
                }
            }
            _ => list.push(Row::Empty(format!("type something and hit Enter to search {src}"))),
        },
    }
    // the compare tray
    if !app.cmp.is_empty() {
        strip(ui, &p, |ui| ui.horizontal(|ui| {
            ui.label(egui::RichText::new(format!("{}{}", app.cmp.join(" · "), if app.cmp.len() < 2 { "  (pick one more)" } else { "" })).font(mono(12.5)).color(p.ink));
            ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                if w::btn_ex(ui, &p, "compare", Kind::Primary, true, false, app.cmp.len() >= 2).clicked() {
                    if app.sizes.is_none() {
                        app.load_sizes();
                    }
                    app.dialog = Some(Dialog::Compare);
                    let _ = data::gurt_cmd().args(["__achieve", "compare"]).stdout(std::process::Stdio::null()).stderr(std::process::Stdio::null()).spawn();
                }
                if w::btn(ui, &p, "clear", Kind::Ghost, true).clicked() {
                    app.cmp.clear();
                }
            });
        }));
    }
    rows(app, ui, &list, "maingrid");
}

fn vibe_key(q: &str) -> String {
    let mut t = q.trim();
    for pre in ["something ", "apps ", "an app "] {
        t = t.strip_prefix(pre).unwrap_or(t);
    }
    for pre in ["like ", "alternatives to ", "alternative to ", "instead of "] {
        t = t.strip_prefix(pre).unwrap_or(t);
    }
    t.trim().to_string()
}

pub fn set_src(app: &mut App, src: &str) {
    app.src = src.into();
    app.src_res = None;
    app.all_open = false;
    if !app.q.trim().is_empty() && src != "gurt" && src != "dirt" {
        app.search_src();
    }
}

fn export_list(app: &mut App) {
    let out = data::unique_path(&data::downloads_dir(), &format!("gurt-list-{}.txt", today_ymd()));
    let o = out.display().to_string();
    app.go(Act::new(&["export", &o]));
    app.toast(format!("saving your list to {o}. on another computer (any distro): Installed → import a list"));
}
fn import_list(app: &mut App) {
    let Some(f) = pick_file("pick a list you exported") else { return };
    let n = std::fs::read_to_string(&f).unwrap_or_default().lines().filter(|l| !l.split('#').next().unwrap_or("").trim().is_empty()).count();
    if n == 0 {
        app.toast("that list is empty");
        return;
    }
    let name = f.file_name().map(|x| x.to_string_lossy().into_owned()).unwrap_or_default();
    let fp = f.display().to_string();
    app.go(Act::new(&["-y", "import", &fp]).ask(format!("Install {n} package(s) from {name}?"), "gurt installs everything on the list. Already-installed ones get skipped."));
}

fn today_ymd() -> String {
    std::process::Command::new("date").arg("+%Y-%m-%d").output().map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string()).unwrap_or_else(|_| "today".into())
}

/// a file picker (your desktop's own: zenity / kdialog / yad). no picker? drop the file on the window instead
pub fn pick_file(title: &str) -> Option<std::path::PathBuf> {
    let tries: [(&str, Vec<String>); 4] = [
        ("kdialog", vec!["--title".into(), title.into(), "--getopenfilename".into(), data::home().display().to_string()]),
        ("zenity", vec!["--file-selection".into(), format!("--title={title}")]),
        ("qarma", vec!["--file-selection".into(), format!("--title={title}")]),
        ("yad", vec!["--file".into(), format!("--title={title}")]),
    ];
    let kde = std::env::var("XDG_CURRENT_DESKTOP").unwrap_or_default().to_uppercase().contains("KDE");
    let order: Vec<&(&str, Vec<String>)> = if kde { tries.iter().collect() } else { tries.iter().skip(1).chain(tries.iter().take(1)).collect() };
    for (cmd, args) in order {
        if data::has(cmd) {
            let out = std::process::Command::new(cmd).args(args).stderr(std::process::Stdio::null()).output().ok()?;
            let s = String::from_utf8_lossy(&out.stdout).trim().to_string();
            return (!s.is_empty()).then(|| s.into());
        }
    }
    None
}

// ── the app lottery ──
pub fn spin(app: &mut App, in_setup: bool) {
    if app.lotto.as_ref().is_some_and(|l| l.spin_left > 0) || app.st.main.is_empty() {
        return;
    }
    let l = data::lotto_spin();
    let pool = &app.st.main;
    let leg: Vec<&data::Pkg> = pool.iter().filter(|p| data::LEGENDARY.contains(&p.name.as_str())).collect();
    let mut rarity = l.rarity;
    let win = if rarity == "legendary" && !leg.is_empty() {
        leg[data::rand_below(leg.len() as u32) as usize].name.clone()
    } else {
        if rarity == "legendary" {
            rarity = "epic";
        }
        pool[data::rand_below(pool.len() as u32) as usize].name.clone()
    };
    app.lotto = Some(Lotto { win, rarity, streak: l.streak, best: l.best, spin_left: if rarity == "legendary" { 30 } else { 18 }, next: Instant::now(), showing: String::new(), in_setup });
}

fn lotto_row(app: &mut App, ui: &mut Ui, rect: Rect) {
    let p = app.pal;
    let Some(l) = &mut app.lotto else { return };
    if l.spin_left > 0 && Instant::now() >= l.next {
        l.spin_left -= 1;
        let i = data::rand_below(app.st.main.len() as u32) as usize;
        l.showing = app.st.main[i].name.clone();
        l.next = Instant::now() + Duration::from_millis(40 + (30 - l.spin_left.min(30)) as u64 * 6);
        app.sound.play("tick");
        if l.spin_left == 0 {
            let leg = l.rarity == "legendary";
            app.sound.play(if leg { "legendary" } else { "jackpot" });
            let mut ach = vec![];
            if leg {
                ach.push("legendary");
            }
            if l.streak >= 7 {
                ach.push("streak7");
            }
            for a in ach {
                let _ = data::gurt_cmd().args(["__achieve", a]).stdout(std::process::Stdio::null()).stderr(std::process::Stdio::null()).spawn();
            }
        }
        ui.ctx().request_repaint_after(Duration::from_millis(40));
    }
    let l = app.lotto.as_ref().unwrap();
    let pt = ui.painter();
    let legendary = l.rarity == "legendary" && l.spin_left == 0;
    if legendary {
        pt.rect_stroke(rect.shrink(2.0), CornerRadius::same(p.r), Stroke::new(2.0, p.accent), egui::StrokeKind::Inside);
    }
    if l.spin_left > 0 {
        pt.text(rect.center(), Align2::CENTER_CENTER, &l.showing, monob(22.0), p.ink);
        return;
    }
    let (rar, col) = match l.rarity {
        "legendary" => ("LEGENDARY", p.accent),
        "epic" => ("EPIC", p.bad),
        "rare" => ("RARE", p.good),
        _ => ("COMMON", p.muted),
    };
    pt.text(pos2(rect.left() + 12.0, rect.top() + 14.0), Align2::LEFT_CENTER, format!("{rar} · jackpot!"), monob(13.0), col);
    pt.text(pos2(rect.left() + 12.0, rect.bottom() - 12.0), Align2::LEFT_CENTER, format!("{} day streak (best {}) · spin once a day, longer streaks = better odds of a legendary", l.streak, l.best), sans(11.5), p.muted);
    let win = l.win.clone();
    let in_setup = l.in_setup;
    let st = app.st.clone();
    if let Some(m) = st.pkg(&win) {
        let mut btns = install_btns(app, &m.name);
        if in_setup && app.st.inst(&m.name).is_none() {
            btns.push((if app.picked.contains(&m.name) { "added ✓".into() } else { "add to my setup".into() }, Kind::Ghost, Btn::Pick(m.name.clone())));
        }
        let c = Card { icon: m.name.clone(), name: m.name.clone(), src: "gurt".into(), ver: m.ver.clone(), desc: m.desc.clone(), extra: String::new(), chips: vec![], btns };
        let r2 = Rect::from_min_max(pos2(rect.left(), rect.top() + 26.0), pos2(rect.right(), rect.bottom() - 24.0));
        let mut child = ui.new_child(UiBuilder::new().max_rect(r2));
        if let Some(b) = card_ui(app, &mut child, &c, r2, false) {
            if let Btn::Pick(n) = &b {
                if let Some(pk) = st.pkg(n) {
                    app.bcat = cat_of(pk).into();
                }
            }
            click(app, b);
        }
    }
}

// ── Installed: your apps, and next to them the extras (history + achievements) ──
pub fn installed(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    ui.horizontal(|ui| {
        ui.spacing_mut().item_spacing.x = 4.0;
        for (label, ex) in [("apps", false), ("extras", true)] {
            if w::btn_on(ui, &p, label, app.extras == ex, false).clicked() && app.extras != ex {
                app.sound.play("click");
                if ex { app.show_extras() } else { app.extras = false }
            }
        }
    });
    ui.add_space(2.0);
    if app.extras {
        extras(app, ui);
        return;
    }
    if !wide(app) {
        ui.horizontal_wrapped(|ui| {
            for b in ["export my list", "import a list", "free up space"] {
                if w::btn(ui, &p, b, Kind::Ghost, true).clicked() {
                    installed_btn(app, b);
                }
            }
        });
        installed_list(app, ui);
        return;
    }
    let (l, r) = columns(ui, SIDE);
    let mut side = column(ui, r);
    w::boxed(&mut side, &p, "Your list", |ui| {
        text(ui, &p, "every app gurt installed, in one small file. import it on another computer, any distro, and gurt gets them all.");
        ui.horizontal(|ui| {
            for b in ["export my list", "import a list"] {
                if w::btn(ui, &p, b, Kind::Ghost, true).clicked() {
                    installed_btn(app, b);
                }
            }
        });
    });
    w::boxed(&mut side, &p, "Disk", |ui| {
        text(ui, &p, "caches, leftovers and what's biggest on your computer.");
        if w::btn(ui, &p, "free up space", Kind::Ghost, true).clicked() {
            installed_btn(app, "free up space");
        }
    });
    let mut main = column(ui, l);
    installed_list(app, &mut main);
}
fn installed_btn(app: &mut App, b: &str) {
    match b {
        "export my list" => export_list(app),
        "import a list" => import_list(app),
        _ => app.open_dialog(Dialog::Disk(None), || Dialog::Disk(Some(data::disk()))),
    }
}
fn installed_list(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    let by = (app.bysize, app.sizes.is_none());
    let mut flip = false;
    w::box_ex(ui, &p, "Installed apps", false, |ui| {
        let t = match by { (true, true) => "measuring…", (true, false) => "a to z", _ => "biggest first" };
        flip = w::link(ui, &p, t).on_hover_text("sort by how much disk each app takes, or by name").clicked();
    }, |ui| {
        strip(ui, &p, |ui| {
            ui.add(egui::TextEdit::singleline(&mut app.iq).hint_text("filter…").font(mono(14.0)).margin(vec2(9.0, 6.0)).desired_width(f32::INFINITY));
        });
        installed_rows(app, ui);
    });
    if flip {
        app.bysize = !app.bysize;
        if app.bysize && app.sizes.is_none() {
            app.load_sizes();
        }
    }
}

fn extras(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    if wide(app) {
        let (l, r) = columns(ui, 390.0);
        let mut side = column(ui, r);
        achievements(app, &mut side, &p);
        let mut main = column(ui, l);
        history(app, &mut main, &p, true);
    } else {
        egui::ScrollArea::vertical().id_salt("extras").auto_shrink([false, false]).show(ui, |ui| {
            achievements(app, ui, &p);
            ui.add_space(8.0);
            history(app, ui, &p, false);
        });
    }
}
fn history(app: &mut App, ui: &mut Ui, p: &Pal, scroll: bool) {
    let last_tx = app.hist.first().map(|i| i.tx.clone()).unwrap_or_default();
    let mut undo = false;
    let some = !app.hist.is_empty();
    w::box_ex(ui, p, "History", false, |ui| {
        if some {
            undo = w::link(ui, p, "undo last").on_hover_text("take back the last thing gurt did (gurt undo)").clicked();
        }
    }, |ui| {
        w::list_frame(ui, p, |ui| {
            let items = &app.hist[..if scroll { app.hist.len() } else { app.hist.len().min(60) }];
            if items.is_empty() {
                ui.allocate_ui_with_layout(vec2(ui.available_width(), 40.0), egui::Layout::left_to_right(egui::Align::Center), |ui| {
                    ui.add_space(12.0);
                    ui.label(egui::RichText::new("nothing yet: what you install and remove shows up here").font(sans(13.0)).color(p.muted));
                });
                return;
            }
            let line = |ui: &mut Ui, n: usize| {
                let i = &items[n];
                let last = if last_tx.is_empty() { n == 0 } else { i.tx == last_tx };
                let (r, _) = ui.allocate_exact_size(vec2(ui.available_width(), 24.0), Sense::hover());
                let (y, pt) = (r.center().y, ui.painter());
                let sign = if i.what == "install" { "+" } else { "−" };
                pt.text(pos2(r.left() + 16.0, y), Align2::CENTER_CENTER, sign, monob(14.0), if i.what == "install" { p.good } else { p.bad });
                let g = elide(ui, &i.app, monob(12.5), if last { p.link } else { p.ink }, r.width() * 0.42, 1);
                pt.galley(pos2(r.left() + 30.0, y - g.size().y / 2.0), g, p.ink);
                if r.width() > 420.0 {
                    let what = if i.what != "install" { "removed" } else if i.ver.is_empty() { "installed" } else { &i.ver };
                    let g = elide(ui, what, mono(11.5), p.muted, r.width() * 0.25, 1);
                    pt.galley(pos2(r.left() + r.width() * 0.48, y - g.size().y / 2.0), g, p.muted);
                }
                pt.text(pos2(r.right() - 12.0, y), Align2::RIGHT_CENTER, &i.when, mono(11.5), p.muted);
                pt.line_segment([r.left_bottom(), r.right_bottom()], Stroke::new(1.0, p.line));
            };
            if scroll {
                ui.spacing_mut().item_spacing.y = 0.0;
                egui::ScrollArea::vertical().id_salt("hist").auto_shrink([false, true]).show_rows(ui, 24.0, items.len(), |ui, range| range.for_each(|n| line(ui, n)));
            } else {
                (0..items.len()).for_each(|n| line(ui, n));
            }
        });
    });
    if undo {
        app.go(Act::new(&["-y", "undo"]).ask("Undo the last thing gurt did?", "Undo again puts it back."));
    }
}
/// one line each: ✓ what you got, the rest greyed out
fn achievements(app: &App, ui: &mut Ui, p: &Pal) {
    let items = app.achs.as_deref();
    let count = items.map(|a| format!("{}/{}", a.iter().filter(|i| i.got).count(), a.len())).unwrap_or_default();
    w::box_ex(ui, p, &format!("Achievements {count}"), false, |_| {}, |ui| {
        w::list_frame(ui, p, |ui| {
            egui::ScrollArea::vertical().id_salt("achs").max_height(ui.available_height().max(320.0)).auto_shrink([false, true]).show(ui, |ui| {
                ui.spacing_mut().item_spacing.y = 0.0;
                ui.add_space(5.0);
                if items.is_none() {
                    ui.horizontal(|ui| {
                        ui.add_space(12.0);
                        ui.label(egui::RichText::new("counting trophies…").font(sans(13.0)).color(p.muted));
                    });
                }
                // what you have first
                for i in items.unwrap_or_default().iter().filter(|i| i.got).chain(items.unwrap_or_default().iter().filter(|i| !i.got)) {
                    let (r, _) = ui.allocate_exact_size(vec2(ui.available_width(), 21.0), Sense::hover());
                    let (y, pt) = (r.center().y, ui.painter());
                    pt.text(pos2(r.left() + 16.0, y), Align2::CENTER_CENTER, if i.got { "✓" } else { "·" }, monob(12.5), if i.got { p.good } else { p.muted });
                    let ink = if i.got { p.ink } else { p.muted };
                    let g = elide(ui, data::no_emoji(&i.title).trim(), if i.got { sansb(12.5) } else { sans(12.5) }, ink, r.width() * 0.44, 1);
                    let x = r.left() + 28.0;
                    let w1 = g.size().x;
                    pt.galley(pos2(x, y - g.size().y / 2.0), g, ink);
                    let g = elide(ui, data::no_emoji(&i.what).trim(), sans(11.5), p.muted, r.right() - 12.0 - (x + w1 + 10.0), 1);
                    pt.galley(pos2(r.right() - 12.0 - g.size().x, y - g.size().y / 2.0), g, p.muted);
                }
                ui.add_space(5.0);
            });
        });
    });
}

fn installed_rows(app: &mut App, ui: &mut Ui) {
    let st = app.st.clone();
    let q = app.iq.trim().to_lowercase();
    let mut idx: Vec<usize> = (0..st.installed.len()).filter(|i| q.is_empty() || format!("{} {}", st.installed[*i].spec, st.installed[*i].desc).to_lowercase().contains(&q)).collect();
    if app.bysize {
        if let Some(s) = &app.sizes {
            idx.sort_by_key(|i| std::cmp::Reverse(s.get(&st.installed[*i].key).copied().unwrap_or(0)));
        }
    }
    let mut list: Vec<Row> = idx.into_iter().map(Row::Inst).collect();
    if list.is_empty() && q.is_empty() {
        list.push(Row::Empty("nothing installed with gurt yet".into()));
    }
    let mut others: Vec<(&String, &String)> = st.outside.iter().filter(|(n, _)| q.is_empty() || n.to_lowercase().contains(&q)).collect();
    others.sort();
    if !others.is_empty() {
        list.push(Row::Head(format!("on your computer, from somewhere else ({})", others.len())));
        list.extend(others.into_iter().map(|(n, h)| Row::Outside(n.clone(), h.clone())));
    }
    let hand: Vec<usize> = (0..st.byhand.len()).filter(|i| q.is_empty() || st.byhand[*i].name.to_lowercase().contains(&q)).collect();
    if !hand.is_empty() {
        list.push(Row::Head(format!("installed by hand ({})", hand.len())));
        list.extend(hand.into_iter().map(Row::Hand));
    }
    if list.is_empty() {
        list.push(Row::Empty("nothing matched".into()));
    }
    rows(app, ui, &list, "igrid");
}

// ── Updates ──
pub fn updates(app: &mut App, ui: &mut Ui) {
    if !wide(app) {
        updates_list(app, ui);
        return;
    }
    let p = app.pal;
    let (l, r) = columns(ui, SIDE);
    let mut side = column(ui, r);
    w::boxed(&mut side, &p, "In the background", |ui| {
        text(ui, &p, "a notification when updates are waiting (it looks every 6 hours).");
        alert_btn(app, ui);
        ui.add_space(4.0);
        text(ui, &p, "GURTd, the daemon: updates your apps by itself, keeps the lists fresh, offers to install what you download.");
        gurtd_btn(app, ui);
    });
    w::boxed(&mut side, &p, "gurt itself", |ui| {
        text(ui, &p, &format!("you have gurt {}.", app.st.version));
        if w::btn_ex(ui, &p, "update gurt", Kind::Ghost, true, false, !app.busy()).clicked() {
            app.go(verb(&["-y", "self-update"], "Update gurt", ""));
        }
    });
    let mut main = column(ui, l);
    updates_list(app, &mut main);
}
fn alert_btn(app: &mut App, ui: &mut Ui) {
    let (p, n) = (app.pal, app.st.notify);
    if w::btn_on(ui, &p, if n { "alerts on" } else { "alert me" }, n, true).on_hover_text("a desktop notification when updates are waiting (checks every 6 hours)").clicked() {
        app.go(Act::new(&["notify", if n { "off" } else { "on" }]).quiet());
    }
}
fn gurtd_btn(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    if w::btn(ui, &p, "GURTd", Kind::Ghost, true).on_hover_text("GURTd, the background daemon: auto-updates, fresh lists, downloads → install").clicked() {
        app.open_dialog(Dialog::Gurtd(None), || Dialog::Gurtd(Some(crate::dialogs::gurtd_view())));
    }
}
fn updates_list(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    let busy = app.busy();
    w::box_ex(ui, &p, "Updates", false, |_| {}, |ui| {
        strip(ui, &p, |ui| ui.horizontal_wrapped(|ui| {
            if w::btn_ex(ui, &p, "update everything", Kind::Primary, false, false, !busy).on_hover_text("your system and every app").clicked() {
                app.go(verb(&["-y", "upgrade"], "Update everything (your system + apps)", "").then(After::Upgrade));
            }
            if w::btn_ex(ui, &p, "check for updates", Kind::Ghost, false, false, !busy).clicked() {
                app.check(false, false);
            }
            if !wide(app) {
                alert_btn(app, ui);
                gurtd_btn(app, ui);
            }
        }));
        updates_rows(app, ui);
    });
}
fn updates_rows(app: &mut App, ui: &mut Ui) {
    let list: Vec<Row> = match &app.ups {
        None if app.run.as_ref().is_some_and(|r| matches!(r.act.after, After::Check)) => vec![Row::Empty("checking…".into())],
        None => vec![Row::Empty("hit \"check for updates\"".into())],
        Some(Err(e)) => vec![Row::Empty(e.clone())],
        Some(Ok(u)) if u.is_empty() => vec![Row::Empty("everything's up to date, you're chillin".into())],
        Some(Ok(u)) => (0..u.len()).map(Row::Up).collect(),
    };
    rows(app, ui, &list, "ugrid");
}

// ── Desktops ──
pub fn desktops(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    w::box_ex(ui, &p, "Desktops", false, |_| {}, |ui| {
        strip(ui, &p, |ui| text(ui, &p, "Desktop environments come straight from your own distro's repos (never from another distro, that breaks stuff). After installing, log out and pick it on the login screen."));
        desktops_rows(app, ui);
    });
}
fn desktops_rows(app: &mut App, ui: &mut Ui) {
    let mut list: Vec<Row> = match &app.desktops {
        None => vec![Row::Empty("loading desktops…".into())],
        Some(Err(e)) => vec![Row::Empty(e.clone())],
        Some(Ok((des, _))) => (0..des.len()).map(Row::De).collect(),
    };
    if let Some(Ok((_, dm))) = &app.desktops {
        list.push(Row::Empty(format!("your login screen: {}", if dm.is_empty() { "none found" } else { dm })));
    }
    if app.desktops.is_none() && !app.busy() {
        app.go(Act::new(&["de", "list"]).quiet().then(After::Desktops));
    }
    rows(app, ui, &list, "dgrid");
}

// ── Setup: build your setup ──
const CATS: [(&str, &str); 13] = [
    ("browsers", "Browsers"), ("chat", "Chat & email"), ("media", "Media"), ("creative", "Creative"), ("office", "Office & notes"), ("dev", "Dev"),
    ("cli", "Terminal tools"), ("gaming", "Gaming"), ("internet", "Files & remote"), ("system", "System"), ("security", "Security"), ("fun", "Fun"), ("other", "Other"),
];
pub fn cat_of(p: &data::Pkg) -> &'static str {
    CATS.iter().find(|c| c.0 == p.category).map(|c| c.0).unwrap_or("other")
}

pub fn setup(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    let st = app.st.clone();
    if !wide(app) {
        setup_apps(app, ui, &st, true);
        return;
    }
    let (l, r) = columns(ui, SIDE);
    let mut side = column(ui, r);
    w::boxed(&mut side, &p, "App lottery", |ui| {
        text(ui, &p, "can't decide? let luck pick one.");
        if w::btn(ui, &p, "spin", Kind::Primary, false).clicked() {
            spin(app, true);
        }
    });
    setup_extras(app, &mut side, &st);
    let mut main = column(ui, l);
    setup_apps(app, &mut main, &st, false);
}

/// Hotwyr + Android (Linux things: not on Windows)
fn setup_extras(app: &mut App, ui: &mut Ui, st: &data::State) {
    let p = app.pal;
    if st.windows {
        return;
    }
    w::boxed(ui, &p, "Hotwyr", |ui| {
        text(ui, &p, "GURT backs up your package manager: sudo apt install yay → apt can't → GURT offers aur/yay. upgrades, searches and command not found too.");
        let on = st.hook;
        if w::btn_on(ui, &p, if on { "Hotwyr on ✓ (turn off)" } else { "turn on Hotwyr" }, on, true).clicked() {
            app.go(Act::new(&["hotwyr", if on { "off" } else { "on" }]).quiet());
        }
    });
    w::boxed(ui, &p, "Android apps", |ui| {
        text(ui, &p, if st.cros {
            "free software from F-Droid, in your Chromebook's own Android."
        } else {
            "free software from F-Droid, running in Waydroid. gurt sets it up."
        });
        ui.horizontal_wrapped(|ui| {
            if w::btn(ui, &p, "set up Android", Kind::Ghost, true).clicked() {
                app.go(Act::new(&["-y", "android", "setup"]));
            }
            if w::btn(ui, &p, "get F-Droid", Kind::Ghost, true).clicked() {
                app.go(Act::new(&["-y", "android", "fdroid"]));
            }
            if !st.cros && w::btn(ui, &p, "open Android", Kind::Ghost, true).clicked() {
                app.go(Act::new(&["-y", "android", "open"]));
            }
        });
    });
}

fn setup_apps(app: &mut App, ui: &mut Ui, st: &data::State, extras: bool) {
    let p = app.pal;
    egui::ScrollArea::vertical().id_salt("setupscroll").auto_shrink([false, false]).show(ui, |ui| {
        ui.spacing_mut().item_spacing.y = 8.0;
        if app.lotto.as_ref().is_some_and(|l| l.in_setup) {
            w::box_ex(ui, &p, "App lottery", false, |_| {}, |ui| {
                let (r, _) = ui.allocate_exact_size(vec2(ui.available_width(), 96.0), Sense::hover());
                let mut c = ui.new_child(UiBuilder::new().max_rect(r));
                lotto_row(app, &mut c, r);
            });
        }
        w::boxed(ui, &p, "Build your setup", |ui| {
            text(ui, &p, "tick everything you want, hit install once. works the same on every distro.");
        // package packs: one click ticks a whole bunch (gurt pack <id> on the command line)
        if !st.packs.is_empty() {
            ui.add_space(4.0);
            ui.label(egui::RichText::new("packs: a bunch of apps for one thing").font(sansb(13.0)).color(p.ink));
            ui.horizontal_wrapped(|ui| {
                ui.spacing_mut().item_spacing = vec2(4.0, 4.0);
                for pk in &st.packs {
                    // the pack's apps you could still add (in Main GURT, not installed, not closed source in FOSS-only mode)
                    let want: Vec<&String> = pk.apps.iter().filter(|a| st.pkg(a).is_some_and(|m| !(st.fossonly && m.foss == "closed")) && st.inst(a).is_none()).collect();
                    let on = !want.is_empty() && want.iter().all(|a| app.picked.contains(*a));
                    let label = if want.is_empty() { format!("{} ✓", pk.name) } else { format!("{} ({})", pk.name, want.len()) };
                    let tip = format!("{}\n{}\n(command line: gurt pack {})", pk.desc, pk.apps.join(" "), pk.id);
                    if w::btn_ex(ui, &p, &label, if on { Kind::Primary } else { Kind::Ghost }, true, on, !want.is_empty()).on_hover_text(tip).clicked() {
                        for a in want {
                            if on { app.picked.remove(a); } else { app.picked.insert(a.clone()); }
                        }
                        app.sound.play(if on { "unpick" } else { "pick" });
                    }
                }
            });
            ui.add_space(4.0);
        }
            ui.label(egui::RichText::new("show").font(sansb(13.0)).color(p.ink));
        // categories
        let mut have: Vec<&str> = st.main.iter().map(cat_of).collect();
        have.sort_by_key(|c| CATS.iter().position(|x| x.0 == *c));
        have.dedup();
        ui.horizontal_wrapped(|ui| {
            ui.spacing_mut().item_spacing = vec2(4.0, 4.0);
            if w::btn_on(ui, &p, &format!("all ({})", st.main.len()), app.bcat == "all", true).clicked() {
                app.bcat = "all".into();
            }
            for c in &have {
                let label = CATS.iter().find(|x| x.0 == *c).unwrap().1;
                if w::btn_on(ui, &p, label, app.bcat == *c, true).clicked() {
                    app.bcat = c.to_string();
                }
            }
        });
        });
        for (c, label) in CATS {
            if (app.bcat != "all" && app.bcat != c) || !st.main.iter().any(|m| cat_of(m) == c) {
                continue;
            }
            w::boxed(ui, &p, label, |ui| {
            let cols = ((ui.available_width() / 230.0).floor() as usize).max(1);
            let apps: Vec<&data::Pkg> = st.main.iter().filter(|m| cat_of(m) == c).collect();
            egui::Grid::new(("bgrid", c)).num_columns(cols).spacing(vec2(6.0, 4.0)).min_col_width(ui.available_width() / cols as f32 - 6.0).show(ui, |ui| {
                for (i, m) in apps.iter().enumerate() {
                    let done = st.inst(&m.name).is_some();
                    let mut on = done || app.picked.contains(&m.name);
                    let mut d = m.desc.clone();
                    if let Some(x) = d.rfind(" (") {
                        if d.ends_with(')') && (d[x..].contains("Flathub") || d[x..].contains("official repo")) {
                            d.truncate(x);
                        }
                    }
                    let d = d.split_once(" — ").map(|x| x.1.to_string()).unwrap_or(d);
                    let sub = if done { "installed ✓".to_string() } else { data::no_emoji(&d) };
                    let title = if m.foss == "closed" { format!("{} (closed)", m.name) } else { m.name.clone() };
                    ui.scope(|ui| {
                        ui.set_max_width(ui.available_width().min(260.0));
                        if w::check_row(ui, &p, &mut on, &title, &sub.chars().take(60).collect::<String>(), !done) {
                            if on {
                                app.picked.insert(m.name.clone());
                                app.sound.play("pick");
                            } else {
                                app.picked.remove(&m.name);
                                app.sound.play("unpick");
                            }
                        }
                    });
                    if (i + 1) % cols == 0 {
                        ui.end_row();
                    }
                }
            });
            });
        }
        if extras {
            setup_extras(app, ui, st);
        }
        if !app.picked.is_empty() {
            ui.add_space(50.0); // the cart's on top of the end
        }
    });
    // the cart
    if !app.picked.is_empty() {
        let n = app.picked.len();
        let r = ui.max_rect();
        let bar = Rect::from_min_max(pos2(r.left(), r.bottom() - 46.0), r.max);
        let mut child = ui.new_child(UiBuilder::new().max_rect(bar));
        w::panel(&mut child, &p, |ui| {
            ui.horizontal(|ui| {
                let names: Vec<String> = app.picked.iter().cloned().collect();
                ui.label(egui::RichText::new(format!("{n} app{} picked", if n == 1 { "" } else { "s" })).font(monob(12.5)).color(p.ink));
                ui.add(egui::Label::new(egui::RichText::new(names.join(", ")).font(mono(12.0)).color(p.muted)).truncate());
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                    if w::btn_ex(ui, &p, "install them", Kind::Primary, false, false, !app.busy()).clicked() {
                        let mut a = vec!["-y".to_string(), "install".to_string()];
                        a.extend(names.iter().cloned());
                        let refs: Vec<&str> = a.iter().map(|s| s.as_str()).collect();
                        app.go(verb(&refs, "Install", &names.join(" ")));
                        app.picked.clear();
                    }
                    if w::btn(ui, &p, "clear", Kind::Ghost, true).clicked() {
                        app.picked.clear();
                    }
                });
            });
        });
    }
}
