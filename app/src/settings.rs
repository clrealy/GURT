//! the Settings tab: how GURT looks and sounds, where apps come from, and GURT itself
use crate::app::{open_wizard_app, Act, App, Dialog, KeyGenView, KEY_UNLOCKS};
use crate::skin::{self, hex, mono, monob, sansb, Pal, Skin};
use crate::sound;
use crate::tabs::{column, columns, text, wide};
use crate::widgets::{self as w, Kind};
use egui::{pos2, vec2, Align2, CornerRadius, Rect, Response, Sense, Stroke, StrokeKind, Ui};

pub fn settings(app: &mut App, ui: &mut Ui) {
    if wide(app) {
        let (l, r) = columns(ui, 360.0);
        let mut side = column(ui, r);
        egui::ScrollArea::vertical().id_salt("setside").show(&mut side, |ui| {
            ui.spacing_mut().item_spacing.y = 8.0;
            sound_box(app, ui);
            gurt_box(app, ui);
        });
        let mut main = column(ui, l);
        egui::ScrollArea::vertical().id_salt("setmain").show(&mut main, |ui| {
            ui.spacing_mut().item_spacing.y = 8.0;
            look_box(app, ui);
            apps_box(app, ui);
        });
    } else {
        egui::ScrollArea::vertical().id_salt("setall").auto_shrink([false, false]).show(ui, |ui| {
            ui.spacing_mut().item_spacing.y = 8.0;
            look_box(app, ui);
            sound_box(app, ui);
            apps_box(app, ui);
            gurt_box(app, ui);
        });
    }
}
fn label(ui: &mut Ui, p: &Pal, t: &str) {
    ui.label(egui::RichText::new(t).font(sansb(13.0)).color(p.ink));
}

/// a skin, in its own colors
fn swatch(ui: &mut Ui, now: &Pal, s: Skin, name: &str, on: bool, width: f32) -> Response {
    let q = skin::pal(s, now.dark);
    let (r, resp) = ui.allocate_exact_size(vec2(width, 46.0), Sense::click());
    let pt = ui.painter();
    let rr = CornerRadius::same(q.r);
    pt.rect_filled(r, rr, q.bg);
    let bar = Rect::from_min_size(r.min, vec2(r.width(), 13.0));
    pt.rect_filled(bar, CornerRadius { nw: q.r, ne: q.r, sw: 0, se: 0 }, if q.header == q.panel { q.tag } else { q.header });
    pt.rect_filled(Rect::from_min_size(r.min + vec2(9.0, 5.0), vec2(26.0, 3.0)), CornerRadius::ZERO, if s == Skin::Xp { hex(0x3c8d0d) } else if s == Skin::W95 { hex(0xc0c0c0) } else { q.accent });
    let ink = if s == Skin::W95 { egui::Color32::WHITE } else { q.ink };
    pt.text(pos2(r.left() + 9.0, r.top() + 30.0), Align2::LEFT_CENTER, name, if matches!(s, Skin::Hacker | Skin::Vapor) { monob(12.5) } else { sansb(12.5) }, ink);
    if on {
        pt.text(pos2(r.right() - 10.0, r.top() + 30.0), Align2::RIGHT_CENTER, "✓", monob(13.0), ink);
    }
    let col = if on { now.accent } else if resp.hovered() { now.ink } else { now.edge };
    pt.rect_stroke(r, rr, Stroke::new(if on { 2.0 } else { 1.0 }, col), StrokeKind::Inside);
    resp.on_hover_cursor(egui::CursorIcon::PointingHand)
}

fn look_box(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    w::boxed(ui, &p, "Look", |ui| {
        let all: Vec<_> = skin::SKINS.into_iter().filter(|(s, id, _)| *s != Skin::Gold || app.st.has(&format!("skin:{id}"))).collect(); // 🔑
        let cols = (ui.available_width() / 150.0).floor().max(2.0);
        let each = ((ui.available_width() - 6.0 * (cols - 1.0)) / cols).floor().min(220.0);
        for line in all.chunks(cols as usize) {
            ui.horizontal(|ui| {
                for (s, _, name) in line {
                    if swatch(ui, &p, *s, name, app.skin == *s, each).clicked() && app.skin != *s {
                        app.set_skin(*s);
                    }
                }
            });
        }
        ui.add_space(4.0);
        if app.skin.fixed_theme().is_some() {
            text(ui, &p, "this skin only comes one way, like the real thing.");
        } else {
            ui.horizontal(|ui| {
                for (id, name) in [("dark", "dark"), ("light", "light"), ("auto", "match my system")] {
                    if w::btn_on(ui, &p, name, app.theme == id, true).clicked() {
                        app.set_theme(id);
                    }
                }
            });
        }
    });
}

fn sound_box(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    w::boxed(ui, &p, "Sound", |ui| {
        label(ui, &p, "music");
        ui.horizontal_wrapped(|ui| {
            for (id, name) in sound::TRACKS {
                if sound::track_locked(id) && !app.st.has(&format!("track:{id}")) {
                    continue; // 🔑
                }
                let r = w::btn_on(ui, &p, name, app.sound.music_on && app.sound.track == id, true);
                if (if id == "auto" { r.on_hover_text("each skin's own tune") } else { r }).clicked() {
                    app.sound.set_track(id);
                }
            }
            if w::btn_on(ui, &p, "off", !app.sound.music_on, true).clicked() {
                app.sound.set_music(false);
            }
        });
        ui.add_space(2.0);
        label(ui, &p, "sound effects");
        ui.horizontal(|ui| {
            for (on, name) in [(true, "on"), (false, "off")] {
                if w::btn_on(ui, &p, name, app.sound.sfx_on == on, true).clicked() {
                    app.sound.set_sfx(on);
                    app.sound.play("pop");
                }
            }
        });
        let how = sound::how();
        if !how.is_empty() {
            text(ui, &p, &format!("playing through {how}."));
        } else if app.sound.quiet() {
            ui.add(egui::Label::new(egui::RichText::new("nothing here plays sound: PulseAudio, PipeWire and ALSA didn't answer. installing pipewire-pulse, or pulseaudio, usually fixes it.").font(skin::sans(12.5)).color(p.bad)).wrap());
        }
    });
}

fn apps_box(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    let st = app.st.clone();
    w::boxed(ui, &p, "Apps", |ui| {
        let busy = app.busy();
        let mut flip = |ui: &mut Ui, on: bool, title: &str, sub: &str, cmd: &str| {
            let mut v = on;
            if w::check_row(ui, &p, &mut v, title, sub, !busy) {
                app.go(Act::new(&[cmd, if on { "off" } else { "on" }]).quiet());
            }
        };
        flip(ui, st.fossonly, "free software only", "hides closed-source apps and won't install them", "foss");
        if !st.windows && !st.nixos {
            flip(ui, st.native, "your distro first", "an app your distro has comes from your distro, Flathub and Snap only when it doesn't", "native");
        }
        if let Some(r) = st.real {
            flip(ui, r, "real packages", &format!("what gurt installs from now on becomes a real {} package, so your package manager sees it too", st.pm), "real");
        }
    });
}

fn gurt_box(app: &mut App, ui: &mut Ui) {
    let p = app.pal;
    w::boxed(ui, &p, "GURT", |ui| {
        let sys = if app.st.wsl || app.st.windows { " · Windows" } else if app.st.cros { " · ChromeOS" } else { "" };
        ui.label(egui::RichText::new(format!("gurt {} · {}{sys}", app.st.version, app.st.pm)).font(mono(12.0)).color(p.muted));
        ui.horizontal_wrapped(|ui| {
            if w::btn(ui, &p, "setup wizard", Kind::Ghost, true).on_hover_text("walk through setting GURT up again").clicked() {
                open_wizard_app(app);
            }
            if w::btn(ui, &p, "redeem a key", Kind::Ghost, true).on_hover_text("a GURT key unlocks secret apps, skins, music and achievements").clicked() {
                app.dialog = Some(Dialog::Redeem(String::new(), vec![], false));
            }
            if app.st.dev == "ok" && w::btn(ui, &p, "make a key", Kind::Ghost, true).on_hover_text("dev builds: make a GURT key").clicked() {
                app.dialog = Some(Dialog::KeyGen(KeyGenView { picks: vec![false; KEY_UNLOCKS.len()], ..Default::default() }));
            }
        });
        ui.horizontal_wrapped(|ui| {
            for (name, url) in [("website", "https://gurtproject.org/"), ("docs", "https://gurtproject.org/docs/"), ("something's broken", "https://github.com/clrealy/GURT/issues")] {
                if w::btn(ui, &p, name, Kind::Ghost, true).on_hover_text(url).clicked() {
                    ui.ctx().open_url(egui::OpenUrl::new_tab(url));
                }
            }
        });
    });
}
