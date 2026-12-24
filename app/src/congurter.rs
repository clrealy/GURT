//! the "Install a file" tab: drop a file to install it, or feed it to The Congurter™ (any package in, any other one out).
//! what it makes waits in the Download Zone™. the machine is painted by hand, in every skin's own colors
use crate::app::{Act, After, App};
use crate::data::{self, fmt_size};
use crate::skin::{hex, mono, monob, sans, sansb, Pal, Skin, VAPOR_CYAN};
use crate::tabs::{column, columns, pick_file, text, wide};
use crate::widgets::{self as w, Kind};
use egui::{pos2, vec2, Align2, Color32, CornerRadius, Pos2, Rect, Sense, Shape, Stroke, StrokeKind, Ui};
use std::time::{Duration, Instant};

const CONV: [(&str, &str, &str); 12] = [
    ("deb", ".deb (Debian, Ubuntu, Mint)", ".deb"), ("rpm", ".rpm (Fedora, openSUSE)", ".rpm"), ("pacman", ".pkg.tar.zst (Arch, CachyOS)", ".pkg.tar.zst"),
    ("apk", ".apk (Alpine)", ".apk"), ("xbps", ".xbps (Void)", ".xbps"), ("eopkg", ".eopkg (Solus)", ".eopkg"), ("stone", ".stone (AerynOS)", ".stone"),
    ("pkg", ".pkg (macOS installer)", ".pkg"), ("appimage", "AppImage (any distro)", ".AppImage"),
    ("gurt", ".gurt", ".gurt"), ("tar.gz", ".tar.gz", ".tar.gz"), ("zip", ".zip", ".zip"),
];
const CURSED: [&str; 5] = ["WHY ARE YOU LIKE THIS", "THE MACHINE HAS SEEN THINGS", "ERROR: TOO CURSED", "THE CONGURTER REFUSES", "THAT'S NOT FOOD"];

fn ext_of(name: &str) -> String {
    let l = name.to_lowercase();
    if let Some(i) = l.find(".pkg.tar.") {
        return l[i + 1..].to_string();
    }
    if let Some(i) = l.find(".tar.") {
        return l[i + 1..].to_string();
    }
    l.rsplit('.').next().unwrap_or("").to_string()
}

impl App {
    pub fn cg_load(&mut self, f: std::path::PathBuf) {
        let name = f.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
        let ext = ext_of(&name);
        if !data::droppable(&name) {
            self.cg_curse(&format!("gurt can't even open {name}"));
            return;
        }
        if ["dmg", "snap", "flatpak", "flatpakref", "7z"].contains(&ext.as_str()) {
            self.cg_curse(&format!("a .{ext} doesn't convert. try a .deb .rpm .pkg.tar.zst AppImage .exe…"));
            return;
        }
        self.sound.play("pop");
        self.cg_screen = format!("{name}\npick a format, hit the button");
        self.cg_state = "loaded";
        self.cg_file = Some(f);
    }
    fn cg_curse(&mut self, msg: &str) {
        self.sound.play("cursed");
        self.cg_state = "cursed";
        self.cg_until = Some(Instant::now() + Duration::from_millis(1500));
        self.cg_screen = format!("{}\n{msg}", CURSED[data::rand_below(CURSED.len() as u32) as usize]);
    }
    fn cg_press(&mut self) {
        let Some(f) = self.cg_file.clone() else { return };
        let name = f.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
        let (fmt, label, ext) = CONV[self.cg_fmt];
        let same = match ext_of(&name).as_str() {
            "deb" => "deb", "rpm" => "rpm", "pkg.tar.zst" => "pacman", "apk" => "apk", "xbps" => "xbps", "eopkg" => "eopkg", "stone" => "stone", "pkg" => "pkg",
            "appimage" => "appimage", "gurt" => "gurt", "tar.gz" => "tar.gz", "zip" => "zip", _ => "",
        };
        let what = label.split(' ').next().unwrap_or(fmt);
        if same == fmt {
            self.cg_curse(&format!("it's ALREADY a {what}. you can't congurt it into itself"));
            return;
        }
        let (stem, _) = data::split_pkg_ext(&name);
        let out = data::unique_path(&crate::app::zone_dir(&self.st), &format!("{stem}-converted{ext}"));
        self.cg_state = "running";
        self.cg_screen = format!("CONGURTING\n→ {what}");
        let (fp, op) = (f.display().to_string(), out.display().to_string());
        self.go(Act::new(&["-y", "convert", &fp, &op]).quiet().then(After::Convert(name)));
    }
}

pub fn files(app: &mut App, ui: &mut Ui) {
    if let Some(t) = app.cg_until {
        if Instant::now() >= t {
            app.cg_until = None;
            if app.cg_state == "cursed" {
                app.cg_state = if app.cg_file.is_some() { "loaded" } else { "jam" };
            }
        } else {
            ui.ctx().request_repaint_after(Duration::from_millis(60));
        }
    }
    if wide(app) {
        let (l, r) = columns(ui, 344.0);
        let mut side = column(ui, r);
        egui::ScrollArea::vertical().id_salt("machine").show(&mut side, |ui| machine_box(app, ui));
        let mut main = column(ui, l);
        install_box(app, &mut main);
        zone_box(app, &mut main);
    } else {
        egui::ScrollArea::vertical().id_salt("filescroll").auto_shrink([false, false]).show(ui, |ui| {
            ui.spacing_mut().item_spacing.y = 8.0;
            install_box(app, ui);
            machine_box(app, ui);
            zone_box(app, ui);
        });
    }
}

fn install_box(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    w::boxed(ui, &p, "Install a file", |ui| {
        let (r, resp) = ui.allocate_exact_size(vec2(ui.available_width(), 74.0), Sense::click());
        let hot = resp.hovered() || (!app.cg_hover && ui.ctx().input(|i| !i.raw.hovered_files.is_empty()));
        let (fill, ink) = if p.skin == Skin::W95 { (Color32::WHITE, hex(0x000000)) } else if hot { (p.hl, p.hl_ink.unwrap_or(p.ink)) } else { (p.panel, p.ink) };
        ui.painter().rect_filled(r, CornerRadius::same(p.r), fill);
        let pts = [r.left_top(), r.right_top(), r.right_bottom(), r.left_bottom(), r.left_top()].map(|x| x + vec2(0.5, 0.5));
        ui.painter().extend(Shape::dashed_line(&pts, Stroke::new(1.0, if hot { p.accent } else { p.edge }), 5.0, 4.0));
        ui.painter().text(r.center() - vec2(0.0, 10.0), Align2::CENTER_CENTER, "drop a file here, or click to pick one", sansb(14.5), ink);
        ui.painter().text(r.center() + vec2(0.0, 11.0), Align2::CENTER_CENTER, "gurt works out what it is and installs it", sans(12.5), if hot { ink } else { p.muted });
        if resp.on_hover_cursor(egui::CursorIcon::PointingHand).clicked() {
            if let Some(f) = pick_file("pick a package to install") {
                app.install_file(f);
            } else if !data::has("zenity") && !data::has("kdialog") {
                app.toast("no file picker here: drop the file on the window instead");
            }
        }
        ui.add(egui::Label::new(egui::RichText::new(".deb .rpm .pkg.tar.zst .AppImage .flatpak .snap .apk .xbps .eopkg .stone .gurt .tar.gz .zip .7z .exe .msi .dmg").font(mono(11.5)).color(p.muted)).wrap());
        text(ui, &p, "from any distro, straight onto yours. in a terminal it's gurt outsource ./file.deb. only install files you trust.");
    });
}

fn zone_box(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    let mut open = false;
    w::box_ex(ui, &p, "Download Zone™", false, |ui| {
        open = w::link(ui, &p, "open Downloads").clicked();
    }, |ui| {
        let msg = app.zone_msg.clone();
        egui::Frame::new().inner_margin(egui::Margin::symmetric(11, 7)).show(ui, |ui| text(ui, &p, &msg));
        let zd = crate::app::zone_dir(&app.st);
        let mut act: Option<(bool, String)> = None;
        w::list_frame(ui, &p, |ui| {
            ui.set_width(ui.available_width());
            if app.zone.is_empty() {
                ui.horizontal(|ui| {
                    ui.add_space(11.0);
                    ui.label(egui::RichText::new("empty… for now").font(mono(12.5)).color(p.muted));
                });
                ui.add_space(8.0);
            }
            for it in &app.zone {
                ui.horizontal(|ui| {
                    ui.add_space(10.0);
                    ui.set_min_height(34.0);
                    ui.vertical(|ui| {
                        ui.spacing_mut().item_spacing.y = 0.0;
                        ui.add(egui::Label::new(egui::RichText::new(&it.name).font(monob(12.5)).color(p.ink)).truncate());
                        let s = match &it.signed {
                            Some(x) => format!("{} · signed with your gurt key ({x} next to it)", fmt_size(it.size)),
                            None => fmt_size(it.size),
                        };
                        ui.label(egui::RichText::new(s).font(mono(11.0)).color(p.muted));
                    });
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                        ui.add_space(8.0);
                        if w::btn(ui, &p, "toss", Kind::Ghost, true).on_hover_text("delete it").clicked() {
                            act = Some((false, it.name.clone()));
                        }
                        if w::btn(ui, &p, "save", Kind::Primary, true).clicked() {
                            act = Some((true, it.name.clone()));
                        }
                    });
                });
            }
        });
        match act {
            Some((true, n)) => {
                let src = zd.join(&n);
                let dst = data::unique_path(&data::downloads_dir(), &n);
                match std::fs::copy(&src, &dst) {
                    Ok(_) => {
                        for e in [".sig", ".sig2", ".asc"] {
                            let s = zd.join(format!("{n}{e}"));
                            if s.exists() {
                                let _ = std::fs::copy(s, format!("{}{e}", dst.display()));
                            }
                        }
                        app.zone_msg = format!("saved to {}", dst.display());
                        app.sound.play("ok");
                    }
                    Err(e) => {
                        app.zone_msg = format!("couldn't copy it: {e}");
                        app.sound.play("err");
                    }
                }
            }
            Some((false, n)) => {
                let _ = std::fs::remove_file(zd.join(&n));
                for e in [".sig", ".sig2", ".asc"] {
                    let _ = std::fs::remove_file(zd.join(format!("{n}{e}")));
                }
                app.sound.play("unpick");
                app.load_zone();
            }
            None => {}
        }
    });
    if open {
        let _ = std::process::Command::new("xdg-open").arg(data::downloads_dir()).stdout(std::process::Stdio::null()).stderr(std::process::Stdio::null()).spawn();
    }
}

fn machine_box(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    w::boxed(ui, &p, "The Congurter™", |ui| {
        let (r, _) = ui.allocate_exact_size(vec2(ui.available_width(), 376.0), Sense::hover());
        let wd = r.width().min(322.0);
        machine(app, ui, Rect::from_center_size(r.center(), vec2(wd, r.height())));
    });
}

// ── the machine: a hopper on top, a screen, lights, gears, a dial, one big button, and a belt it comes out on ──
struct Paint {
    metal: Color32,
    line: Color32, // the edges of its parts
    dark: Color32, // inside things: the screen, the gear window (dark in light mode too)
    glow: Color32, // what the screen writes in
}
fn paint_of(p: &Pal) -> Paint {
    let (metal, dark, glow) = match p.skin {
        Skin::Gurt => (p.tag, hex(0x232529), hex(0xffcf4a)),
        Skin::Win11 => (p.tag, hex(0x1c1c1c), hex(0xffffff)),
        Skin::Xp => (hex(0xece9d8), hex(0x10243f), hex(0xcfe0ff)),
        Skin::W95 => (hex(0xc0c0c0), hex(0x000000), hex(0xc0c0c0)),
        Skin::Vapor => (p.tag, p.code, VAPOR_CYAN),
        Skin::Hacker => (p.panel, p.code, p.accent),
        Skin::Gold => (p.tag, p.code, p.accent),
    };
    let line = if p.skin == Skin::Win11 { crate::skin::mix(p.edge, p.muted, 0.35) } else { p.edge };
    Paint { metal, line, dark, glow }
}
/// an edge around a part: raised (a plate) or sunk in (a window)
fn edge(ui: &Ui, p: &Pal, c: &Paint, r: Rect, sunk: bool) {
    match p.skin {
        Skin::W95 => w::bevel(ui, r, sunk),
        Skin::Hacker => w::dashed_rect(ui, r, p.edge),
        _ => {
            ui.painter().rect_stroke(r, CornerRadius::same(p.r), Stroke::new(1.0, c.line), StrokeKind::Inside);
        }
    }
}
fn gear(pt: &egui::Painter, c: Pos2, r: f32, teeth: usize, turn: f32, col: Color32, hole: Color32) {
    for i in 0..teeth {
        let a = turn + i as f32 * std::f32::consts::TAU / teeth as f32;
        let (d, n) = (egui::Vec2::angled(a), egui::Vec2::angled(a + std::f32::consts::FRAC_PI_2));
        let half = r * 1.6 / teeth as f32;
        let (o, i) = (c + d * (r + 4.0), c + d * (r - 2.0));
        pt.add(Shape::convex_polygon(vec![i - n * half * 1.25, o - n * half * 0.8, o + n * half * 0.8, i + n * half * 1.25], col, Stroke::NONE));
    }
    pt.circle_filled(c, r, col);
    pt.circle_filled(c, r * 0.38, hole);
}
/// a package: a taped-up box
fn parcel(pt: &egui::Painter, r: Rect, p: &Pal) {
    let (box_, line) = if p.skin == Skin::Hacker { (p.panel, p.accent) } else { (hex(0xc79a5b), hex(0x7a5a2e)) };
    pt.rect_filled(r, CornerRadius::ZERO, box_);
    pt.rect_stroke(r, CornerRadius::ZERO, Stroke::new(1.0, line), StrokeKind::Inside);
    pt.rect_filled(Rect::from_center_size(r.center(), vec2(r.width(), 3.0)), CornerRadius::ZERO, line);
}

fn machine(app: &mut App, ui: &mut Ui, r: Rect) {
    let p = app.pal;
    let c = paint_of(&p);
    let t = ui.input(|i| i.time) as f32;
    let (running, cursed) = (app.cg_state == "running", app.cg_state == "cursed");
    let r = r.translate(vec2(if cursed { (t * 60.0).sin() * 3.0 } else if running { (t * 50.0).sin() * 0.7 } else { 0.0 }, 0.0));
    if running || cursed {
        ui.ctx().request_repaint_after(Duration::from_millis(33));
    }
    let cx = r.center().x;
    let pt = ui.painter().clone();
    let border = Stroke::new(1.0, if p.skin == Skin::W95 { hex(0x000000) } else { c.line });

    // the hopper: a rim, a funnel, a neck into the machine
    let rim = Rect::from_min_max(pos2(r.left() + 26.0, r.top()), pos2(r.right() - 26.0, r.top() + 9.0));
    let mouth = rim.shrink2(vec2(5.0, 0.0));
    let (top, bottom) = (rim.bottom(), r.top() + 88.0);
    let hop = Rect::from_min_max(rim.min, pos2(rim.right(), bottom));
    let hresp = ui.interact(hop, ui.scope_id().with("hopper"), Sense::click()).on_hover_cursor(egui::CursorIcon::PointingHand);
    app.cg_hover = ui.ctx().pointer_hover_pos().is_some_and(|pos| hop.contains(pos)) || hresp.hovered();
    let hot = app.cg_hover;
    let funnel = vec![pos2(mouth.left(), top), pos2(mouth.right(), top), pos2(cx + 58.0, bottom), pos2(cx - 58.0, bottom)];
    pt.add(Shape::convex_polygon(funnel.clone(), if hot && p.hl_ink.is_none() { crate::skin::mix(c.metal, p.accent, 0.18) } else { c.metal }, if p.skin == Skin::Hacker { Stroke::NONE } else { border }));
    if p.skin == Skin::Hacker {
        pt.extend(Shape::dashed_line(&[funnel[3], funnel[0], funnel[1], funnel[2]], Stroke::new(1.0, p.accent), 4.0, 3.0));
    }
    pt.rect_filled(rim, CornerRadius::same(p.r), c.metal);
    edge(ui, &p, &c, rim, false);
    let (big, small) = match &app.cg_file {
        Some(f) => (f.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default(), "click to swap it"),
        None => ("drop a package in".to_string(), "or click to pick one"),
    };
    let mut hy = top + 12.0;
    if app.cg_file.is_some() {
        parcel(&pt, Rect::from_center_size(pos2(cx, top + 15.0), vec2(24.0, 17.0)), &p);
        hy = top + 33.0;
    } else {
        hy += 10.0;
    }
    let ink = if p.skin == Skin::Xp || p.skin == Skin::W95 { hex(0x000000) } else { p.ink };
    let g = crate::tabs::elide(ui, &big, sansb(13.0), ink, 178.0, 1);
    pt.galley(pos2(cx - g.size().x / 2.0, hy - g.size().y / 2.0), g, ink);
    pt.text(pos2(cx, hy + 17.0), Align2::CENTER_CENTER, small, sans(11.5), p.muted);
    if hresp.clicked() {
        if let Some(f) = pick_file("pick a package to convert") {
            app.cg_load(f);
        }
    }

    // the cabinet
    let body = Rect::from_min_max(pos2(r.left(), bottom), pos2(r.right(), r.bottom() - 34.0));
    pt.rect_filled(body, CornerRadius::same(p.r), c.metal);
    edge(ui, &p, &c, body, false);
    for q in [body.left_top() + vec2(9.0, 9.0), body.right_top() + vec2(-9.0, 9.0), body.left_bottom() + vec2(9.0, -9.0), body.right_bottom() + vec2(-9.0, -9.0)] {
        pt.circle_filled(q, 2.5, c.line);
    }
    let inside = body.shrink2(vec2(20.0, 14.0));

    // the screen
    let scr = Rect::from_min_size(inside.min, vec2(inside.width(), 72.0));
    pt.rect_filled(scr, CornerRadius::same(p.r), c.dark);
    edge(ui, &p, &c, scr, true);
    let ink = if matches!(app.cg_state, "jam" | "cursed") { if p.dark { p.bad } else { hex(0xff8f85) } } else { c.glow };
    let mut job = egui::text::LayoutJob::simple(app.cg_screen.clone(), monob(12.5), ink, scr.width() - 18.0);
    job.halign = egui::Align::Center;
    job.wrap.max_rows = 4;
    job.wrap.overflow_character = Some('…');
    let g = ui.painter().layout_job(job);
    pt.with_clip_rect(scr).galley(pos2(cx, scr.center().y - g.size().y / 2.0), g, ink);

    // lights
    let n = 15;
    let lights = Rect::from_min_size(pos2(inside.left(), scr.bottom() + 9.0), vec2(inside.width(), 7.0));
    let step = (lights.width() + 3.0) / n as f32;
    for i in 0..n {
        let on = match app.cg_state {
            "running" => { let h = (t * 14.0) as usize % (n + 4); i <= h && i + 4 > h }
            "loaded" => i < 5,
            "done" | "jam" | "cursed" => true,
            _ => false,
        };
        let col = match app.cg_state { "done" => p.good, "jam" | "cursed" => p.bad, _ => p.accent };
        let l = Rect::from_min_size(pos2(lights.left() + i as f32 * step, lights.top()), vec2(step - 3.0, 7.0));
        pt.rect_filled(l, CornerRadius::ZERO, if on { col } else { c.dark });
        if !on && p.skin != Skin::W95 {
            pt.rect_stroke(l, CornerRadius::ZERO, Stroke::new(1.0, p.line), StrokeKind::Inside);
        }
    }

    // the gears, behind glass
    let row = Rect::from_min_size(pos2(inside.left(), lights.bottom() + 11.0), vec2(inside.width(), 66.0));
    let win = Rect::from_min_size(row.min, vec2(98.0, row.height()));
    pt.rect_filled(win, CornerRadius::same(p.r), c.dark);
    let a = if running { t * 2.6 } else { 0.35 };
    let gp = pt.with_clip_rect(win.shrink(1.0));
    let gcol = if p.skin == Skin::Hacker { p.accent } else { crate::skin::mix(c.line, Color32::WHITE, 0.3) };
    gear(&gp, win.min + vec2(33.0, 37.0), 17.0, 10, a, gcol, c.dark);
    gear(&gp, win.min + vec2(69.5, 26.0), 12.5, 8, -a * 10.0 / 8.0 + 0.32, if running { p.accent } else { crate::skin::mix(gcol, c.dark, 0.3) }, c.dark);
    edge(ui, &p, &c, win, true);

    // the dial: ◀ what it makes ▶
    let dial = Rect::from_min_max(pos2(win.right() + 14.0, row.top()), row.max);
    let ink = if p.skin == Skin::Xp || p.skin == Skin::W95 { hex(0x000000) } else { p.ink };
    let (name, who) = CONV[app.cg_fmt].1.split_once(" (").map(|(a, b)| (a, b.trim_end_matches(')'))).unwrap_or((CONV[app.cg_fmt].1, "gurt's own, or any distro"));
    pt.text(pos2(dial.center().x, dial.top() + 6.0), Align2::CENTER_CENTER, "turn it into", sans(11.5), p.muted);
    let bar = Rect::from_min_size(pos2(dial.left(), dial.top() + 17.0), vec2(dial.width(), 28.0));
    for (left, x) in [(true, bar.left()), (false, bar.right() - 26.0)] {
        let b = Rect::from_min_size(pos2(x, bar.top()), vec2(26.0, bar.height()));
        let resp = ui.interact(b, ui.scope_id().with(("dial", left)), Sense::click()).on_hover_cursor(egui::CursorIcon::PointingHand);
        pt.rect_filled(b, CornerRadius::same(p.r), if resp.hovered() { p.hl } else { c.metal });
        edge(ui, &p, &c, b, resp.is_pointer_button_down_on());
        let (m, d) = (b.center(), if left { -4.0 } else { 4.0 });
        let ink = if resp.hovered() { p.hl_ink.unwrap_or(p.accent) } else { ink };
        pt.add(Shape::convex_polygon(vec![m + vec2(d, 0.0), m + vec2(-d, -5.5), m + vec2(-d, 5.5)], ink, Stroke::NONE));
        if resp.clicked() && !running {
            app.cg_fmt = (app.cg_fmt + if left { CONV.len() - 1 } else { 1 }) % CONV.len();
            app.sound.play("tick");
        }
    }
    let mid = Rect::from_min_max(pos2(bar.left() + 30.0, bar.top()), pos2(bar.right() - 30.0, bar.bottom()));
    pt.rect_filled(mid, CornerRadius::same(p.r), c.dark);
    edge(ui, &p, &c, mid, true);
    pt.text(mid.center(), Align2::CENTER_CENTER, name, monob(12.5), c.glow);
    let g = crate::tabs::elide(ui, who, sans(11.5), p.muted, dial.width(), 1);
    pt.galley(pos2(dial.center().x - g.size().x / 2.0, dial.bottom() - 15.0), g, p.muted);

    // the button
    let can = app.cg_file.is_some() && !running && !app.busy();
    let b = Rect::from_min_max(pos2(inside.left(), row.bottom() + 12.0), inside.max);
    let resp = ui.interact(b, ui.scope_id().with("congurt"), if can { Sense::click() } else { Sense::hover() });
    let down = resp.is_pointer_button_down_on() || running;
    pt.rect_filled(b, CornerRadius::same(p.r), c.dark); // the well it sits in
    edge(ui, &p, &c, b, true);
    let cap = b.shrink(4.0).translate(vec2(0.0, if down { 1.0 } else { 0.0 }));
    let (fill, ink) = if can || running { (if resp.hovered() { crate::skin::mix(p.accent, Color32::WHITE, 0.2) } else { p.accent }, p.accent_ink) } else { (c.metal, p.muted) };
    pt.rect_filled(cap, CornerRadius::same(p.r), fill);
    edge(ui, &p, &c, cap, down);
    pt.text(cap.center(), Align2::CENTER_CENTER, "CONGURT", monob(15.0), ink);
    if can && resp.on_hover_cursor(egui::CursorIcon::PointingHand).clicked() {
        app.cg_press();
    }

    // the belt, and what comes out on it
    let belt = Rect::from_min_max(pos2(r.left() + 8.0, r.bottom() - 13.0), pos2(r.right() - 8.0, r.bottom()));
    let slot = Rect::from_min_max(pos2(cx - 24.0, body.bottom()), pos2(cx + 24.0, body.bottom() + 5.0));
    pt.rect_filled(slot, CornerRadius::ZERO, c.dark);
    pt.rect_stroke(slot, CornerRadius::ZERO, Stroke::new(1.0, c.line), StrokeKind::Inside);
    pt.rect_filled(belt, CornerRadius::same(6), c.dark);
    pt.rect_stroke(belt, CornerRadius::same(6), Stroke::new(1.0, c.line), StrokeKind::Inside);
    let roll = if running { (t * 40.0) % 18.0 } else { 0.0 };
    let rp = pt.with_clip_rect(belt.shrink(2.0));
    let mut x = belt.left() + 9.0 - roll;
    while x < belt.right() + 9.0 {
        rp.circle_filled(pos2(x, belt.center().y), 3.5, c.line);
        x += 18.0;
    }
    let out = ui.ctx().animate_value_with_time(ui.scope_id().with("out"), if app.cg_state == "done" { 1.0 } else { 0.0 }, 0.9);
    if app.cg_state == "done" {
        let x = egui::lerp(cx..=belt.left() + 26.0, out);
        parcel(&pt, Rect::from_center_size(pos2(x, belt.top() - 8.0), vec2(24.0, 16.0)), &p);
    }
    // a little smoke when it's cursed
    if cursed {
        for k in 0..6 {
            let x = cx + (k as f32 - 2.5) * 22.0;
            let y = bottom - ((t * 40.0 + k as f32 * 13.0) % 70.0);
            pt.circle_filled(pos2(x, y), 6.0 + (k % 3) as f32 * 2.0, Color32::from_gray(140).gamma_multiply(0.35));
        }
    }
}
