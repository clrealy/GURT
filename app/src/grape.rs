//! 🍇 Grape: Linux apps on a Mac, like Mac apps. a window over `gurt grape`: set it up, see your Linux apps,
//! open them (their windows show up through XQuartz), put them in Launchpad, get more from any gurt source.
//! everything it does is a gurt command, same as GURT's app.
use crate::app::{parse_search, Hit};
use crate::data;
use crate::jobs::{self, Job};
use crate::skin::{self, mono, monob, sans, sansb, Pal, Skin};
use crate::widgets::{self as w, Kind};
use egui::{vec2, Align2, CornerRadius, Sense, Stroke, StrokeKind, Ui};
use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::mpsc::{channel, Receiver};
use std::sync::Arc;

pub struct LinuxApp {
    pub id: String,
    pub name: String,
    pub what: String,
    pub native: bool, // built for macOS (its own .app); false = runs in the Linux VM
}

/// what a finished job means for the window
#[derive(PartialEq, Clone, Copy)]
enum Then {
    Reload,
    Search,
    Nothing,
}

pub struct Grape {
    skin: Skin,
    pal: Pal,
    applied: Option<(Skin, bool)>,
    theme: String,
    status: HashMap<String, String>,
    apps: Vec<LinuxApp>,
    loaded: bool,
    loader: Option<Receiver<(HashMap<String, String>, Vec<LinuxApp>)>>,
    job: Option<(Arc<Job>, Then)>,
    log: Vec<String>,
    log_title: String,
    pw: String,
    q: String,
    filter: String,
    hits: Option<Vec<Hit>>,
}

fn state_dir() -> PathBuf {
    std::env::var_os("XDG_DATA_HOME").map(PathBuf::from).unwrap_or_else(|| data::home().join(".local/share")).join("gurt/grape")
}

fn load() -> (HashMap<String, String>, Vec<LinuxApp>) {
    let status: HashMap<String, String> =
        data::gurt_out(&["grape", "status"]).lines().filter_map(|l| l.split_once('=')).map(|(k, v)| (k.trim().to_string(), v.trim().to_string())).collect();
    let mut apps = Vec::new();
    for l in data::gurt_out(&["grape", "__apps"]).lines() {
        let f: Vec<&str> = l.split('\t').collect();
        if f.len() >= 2 && !f[0].is_empty() {
            let native = f.get(4).copied() == Some("native");
            apps.push(LinuxApp { id: f[0].into(), name: data::no_emoji(f[1]), what: data::no_emoji(f.get(2).copied().unwrap_or("")), native });
        }
    }
    apps.sort_by_key(|a| (!a.native, a.name.to_lowercase()));
    (status, apps)
}

impl Grape {
    pub fn new(cc: &eframe::CreationContext<'_>) -> Grape {
        egui_extras::install_image_loaders(&cc.egui_ctx);
        let ctx = cc.egui_ctx.clone();
        let _ = jobs::REPAINT.set(Box::new(move || ctx.request_repaint()));
        let skin = Skin::from_id(&data::conf_str("skin").unwrap_or_default());
        let theme = data::conf_str("theme").unwrap_or_else(|| "dark".into());
        let mut g = Grape {
            skin,
            pal: skin::pal(skin, true),
            applied: None,
            theme,
            status: HashMap::new(),
            apps: Vec::new(),
            loaded: false,
            loader: None,
            job: None,
            log: Vec::new(),
            log_title: String::new(),
            pw: String::new(),
            q: String::new(),
            filter: String::new(),
            hits: None,
        };
        g.reload();
        g
    }

    fn reload(&mut self) {
        let (tx, rx) = channel();
        self.loader = Some(rx);
        std::thread::spawn(move || {
            let _ = tx.send(load());
            if let Some(r) = jobs::REPAINT.get() {
                r();
            }
        });
    }

    fn st(&self, k: &str) -> &str {
        self.status.get(k).map(|s| s.as_str()).unwrap_or("")
    }
    fn ready(&self) -> bool {
        self.loaded
    }
    fn vm_ready(&self) -> bool {
        self.st("vmready") == "yes"
    }
    /// an Intel Mac: building apps natively needs Homebrew's libraries, so everything goes in the VM
    fn vm_only(&self) -> bool {
        self.st("vmonly") == "yes"
    }
    fn busy(&self) -> bool {
        self.job.is_some()
    }
    fn linked(&self, id: &str) -> bool {
        state_dir().join("links").join(id).is_file()
    }

    fn run(&mut self, args: &[&str], then: Then) {
        if self.busy() {
            return;
        }
        let args: Vec<String> = std::iter::once("-y").chain(args.iter().copied()).map(String::from).collect();
        let job = jobs::start(args, None);
        self.log_title = job.title.clone();
        self.log.clear();
        self.job = Some((job, then));
    }

    fn poll(&mut self) {
        if let Some(rx) = &self.loader {
            if let Ok((s, a)) = rx.try_recv() {
                self.status = s;
                self.apps = a;
                self.loaded = true;
                self.loader = None;
            }
        }
        let mut finished = None;
        if let Some((job, then)) = &self.job {
            let raw: Vec<String> = job.lines().iter().skip(1).map(|l| data::strip_ansi(l.rsplit('\r').next().unwrap_or(l))).collect();
            self.log = raw.iter().map(|l| data::no_emoji(l)).filter(|l| !l.trim().is_empty()).collect();
            if job.done() {
                finished = Some((*then, raw));
            }
        }
        if let Some((then, raw)) = finished {
            self.job = None;
            match then {
                Then::Reload => self.reload(),
                Then::Search => self.hits = Some(parse_search(&raw)),
                Then::Nothing => {}
            }
        }
    }

    fn apply_look(&mut self, ctx: &egui::Context) {
        let dark = self.skin.fixed_theme().unwrap_or_else(|| match self.theme.as_str() {
            "light" => false,
            "auto" => ctx.system_theme().map(|t| t == egui::Theme::Dark).unwrap_or(true),
            _ => true,
        });
        if self.applied == Some((self.skin, dark)) {
            return;
        }
        if self.applied.map(|a| a.0) != Some(self.skin) {
            ctx.set_fonts(skin::fonts(self.skin));
        }
        self.applied = Some((self.skin, dark));
        self.pal = skin::pal(self.skin, dark);
        let theme = if dark { egui::Theme::Dark } else { egui::Theme::Light };
        ctx.set_theme(theme);
        ctx.set_style_of(theme, skin::style(&self.pal, &ctx.global_style()));
    }

    // ── the parts ──
    fn top(&mut self, ui: &mut Ui) {
        let p = self.pal;
        ui.horizontal(|ui| {
            w::heading(ui, &p, "Grape", 22.0);
            if ui.available_width() > 620.0 {
                ui.add_space(6.0);
                w::hint(ui, &p, if self.vm_only() { "Linux apps, on your Mac" } else { "Linux apps, running natively on your Mac" });
            }
            ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                let vm = self.st("vm").to_string();
                if !self.vm_ready() {
                    return; // no VM: everything's native, nothing to show here
                }
                if vm == "Running" {
                    if w::btn_ex(ui, &p, "stop VM", Kind::Ghost, true, false, !self.busy()).clicked() {
                        self.run(&["grape", "stop"], Then::Reload);
                    }
                } else if vm == "Stopped" && w::btn_ex(ui, &p, "start VM", Kind::Ghost, true, false, !self.busy()).clicked() {
                    self.run(&["grape", "start"], Then::Reload);
                }
                let (col, txt) = match vm.as_str() {
                    "Running" => (p.good, "Linux VM running"),
                    "Stopped" => (p.muted, "Linux VM asleep"),
                    "" if !self.loaded => (p.muted, "checking…"),
                    _ => (p.bad, "no Linux VM yet"),
                };
                if ui.available_width() > 150.0 {
                    ui.label(egui::RichText::new(txt).font(mono(12.0)).color(p.muted));
                }
                w::dot(ui, col);
            });
        });
        let r = ui.available_rect_before_wrap();
        ui.painter().line_segment([r.left_top(), r.right_top()], Stroke::new(1.0, p.line));
        ui.add_space(8.0);
    }

    /// the Linux VM: only for apps that can't be built for a Mac (KDE apps, Electron apps, Linux-only libraries)
    fn vm_panel(&mut self, ui: &mut Ui) {
        let p = self.pal;
        w::panel(ui, &p, |ui| {
            w::heading(ui, &p, "Linux VM", 15.0);
            ui.add_space(2.0);
            w::hint(ui, &p, if self.vm_only() {
                "On an Intel Mac, Linux apps run in here. Set it up once, then get apps. Their windows show up through XQuartz."
            } else {
                "For apps that can't run natively (KDE apps, Electron apps, Linux-only libraries). Their windows show up through XQuartz."
            });
            ui.add_space(6.0);
            let rows = [
                ("XQuartz", "its installer asks for your password once", self.st("xquartz") == "yes"),
                ("Lima", "Debian, a few GB, asleep when unused", !self.st("vm").is_empty() && self.st("vm") != "none"),
                ("X11", "the VM's windows go to XQuartz", self.st("x11") == "yes"),
            ];
            for (name, what, ok) in rows {
                ui.horizontal_wrapped(|ui| {
                    ui.label(egui::RichText::new(if ok { "✓" } else { "·" }).font(monob(13.0)).color(if ok { p.good } else { p.muted }));
                    ui.label(egui::RichText::new(name).font(monob(12.5)).color(p.ink));
                    ui.label(egui::RichText::new(what).font(sans(12.0)).color(p.muted));
                });
            }
            ui.add_space(6.0);
            if w::btn_ex(ui, &p, "Set up the VM", Kind::Ghost, true, false, !self.busy() && self.loaded).clicked() {
                self.run(&["grape", "setup", "--vm"], Then::Reload);
            }
        });
    }

    fn app_list(&mut self, ui: &mut Ui) {
        let p = self.pal;
        ui.horizontal(|ui| {
            w::heading(ui, &p, "Your Linux apps", 17.0);
            ui.label(egui::RichText::new(format!("{}", self.apps.len())).font(mono(12.0)).color(p.muted));
            ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                if w::btn_ex(ui, &p, "refresh", Kind::Ghost, true, false, !self.busy()).clicked() {
                    self.run(&["grape", "relink"], Then::Reload);
                }
                ui.add(egui::TextEdit::singleline(&mut self.filter).hint_text("filter").font(mono(12.5)).desired_width(160.0));
            });
        });
        ui.add_space(4.0);
        let f = self.filter.to_lowercase();
        let mut act: Option<(&'static str, String)> = None;
        w::list_frame(ui, &p, |ui| {
            egui::ScrollArea::vertical().id_salt("grape-apps").auto_shrink([false, false]).show(ui, |ui| {
                if self.apps.is_empty() {
                    ui.add_space(10.0);
                    ui.horizontal(|ui| {
                        ui.add_space(10.0);
                        w::hint(ui, &p, if !self.loaded {
                            "looking…"
                        } else if self.vm_only() && !self.vm_ready() {
                            "No Linux apps yet. Set up the Linux VM first, then get one."
                        } else if self.vm_only() {
                            "No Linux apps yet. Get one on the right: it goes in the Linux VM."
                        } else {
                            "No Linux apps yet. Get one on the right: Grape builds it from source as a real Mac app."
                        });
                    });
                }
                for a in self.apps.iter().filter(|a| f.is_empty() || a.name.to_lowercase().contains(&f) || a.id.to_lowercase().contains(&f)) {
                    let linked = !a.native && self.linked(&a.id);
                    let (row, _) = ui.allocate_exact_size(vec2(ui.available_width(), 44.0), Sense::hover());
                    ui.painter().line_segment([row.left_bottom(), row.right_bottom()], Stroke::new(1.0, p.line));
                    let ir = egui::Rect::from_min_size(row.left_top() + vec2(10.0, 8.0), vec2(28.0, 28.0));
                    let icon = state_dir().join("icons").join(format!("{}.png", a.id));
                    if icon.is_file() {
                        egui::Image::new(format!("file://{}", icon.display())).paint_at(ui, ir);
                    } else {
                        w::letter_tile(ui, &p, ir, &a.name);
                    }
                    let tx = ir.right() + 10.0;
                    let fit = |t: &str, px: f32| -> String {
                        let max = ((row.width() - 280.0) / px).max(6.0) as usize; // the buttons + chip take ~240px on the right
                        if t.chars().count() > max { t.chars().take(max - 1).collect::<String>() + "…" } else { t.to_string() }
                    };
                    ui.painter().text(egui::pos2(tx, row.top() + 13.0), Align2::LEFT_CENTER, fit(&a.name, 7.8), sansb(13.5), p.ink);
                    let sub = fit(&if a.what.is_empty() { a.id.clone() } else { format!("{} · {}", a.id, a.what) }, 7.0);
                    ui.painter().text(egui::pos2(tx, row.top() + 30.0), Align2::LEFT_CENTER, sub, mono(11.5), p.muted);
                    // the buttons, right-aligned in the row
                    let mut bui = ui.new_child(egui::UiBuilder::new().max_rect(row.shrink2(vec2(10.0, 10.0))).layout(egui::Layout::right_to_left(egui::Align::Center)));
                    if a.native {
                        if w::btn_ex(&mut bui, &p, "Remove", Kind::Ghost, true, false, self.job.is_none()).clicked() {
                            act = Some(("remove", a.id.clone()));
                        }
                    } else if linked {
                        if w::btn_ex(&mut bui, &p, "× Launchpad", Kind::Ghost, true, false, !self.job.is_some()).clicked() {
                            act = Some(("unlink", a.id.clone()));
                        }
                    } else if w::btn_ex(&mut bui, &p, "+ Launchpad", Kind::Ghost, true, false, !self.job.is_some()).clicked() {
                        act = Some(("link", a.id.clone()));
                    }
                    if w::btn(&mut bui, &p, "Open", Kind::Primary, true).clicked() {
                        act = Some(("run", a.id.clone()));
                    }
                    w::chip(&mut bui, &p, if a.native { "native" } else { "VM" }, if a.native { w::ChipKind::Ok } else { w::ChipKind::Lo });
                }
            });
        });
        if let Some((verb, id)) = act {
            let then = if verb == "run" { Then::Nothing } else { Then::Reload };
            self.run(&["grape", verb, &id], then);
        }
    }

    fn side(&mut self, ui: &mut Ui, with_vm: bool) {
        let p = self.pal;
        let vm_first = with_vm && self.vm_only() && !self.vm_ready() && self.loaded && self.job.is_none();
        if vm_first {
            self.vm_panel(ui);
            ui.add_space(10.0);
        }
        w::heading(ui, &p, "Get a Linux app", 15.0);
        ui.add_space(2.0);
        w::hint(ui, &p, if self.vm_only() {
            "It goes in the Linux VM and shows up in Launchpad."
        } else {
            "Grape builds it from its Flathub recipe as a real Mac app. Apps that can't be native go in the Linux VM."
        });
        ui.add_space(4.0);
        let mut go = false;
        let ready = self.ready();
        let busy = self.busy();
        ui.allocate_ui_with_layout(vec2(ui.available_width(), 26.0), egui::Layout::right_to_left(egui::Align::Center), |ui| {
            go |= w::btn_ex(ui, &p, "search", Kind::Ghost, true, false, ready && !busy).clicked();
            let r = ui.add_enabled(ready, egui::TextEdit::singleline(&mut self.q).hint_text("gimp, inkscape, kdenlive…").font(mono(12.5)).desired_width(ui.available_width()));
            go |= r.lost_focus() && ui.input(|i| i.key_pressed(egui::Key::Enter));
        });
        if go && !self.q.trim().is_empty() && !self.busy() {
            let q = self.q.trim().to_string();
            self.hits = None;
            self.run(&["grape", "search", &q], Then::Search);
        }
        let mut install = None;
        if let Some(h) = &self.hits {
            ui.add_space(4.0);
            w::list_frame(ui, &p, |ui| {
                egui::ScrollArea::vertical().id_salt("grape-hits").max_height(260.0).auto_shrink([false, true]).show(ui, |ui| {
                    if h.is_empty() {
                        ui.add_space(6.0);
                        w::hint(ui, &p, "  nothing found");
                        ui.add_space(6.0);
                    }
                    for hit in h.iter().take(40) {
                        ui.horizontal(|ui| {
                            ui.add_space(6.0);
                            ui.vertical(|ui| {
                                ui.spacing_mut().item_spacing.y = 0.0;
                                ui.label(egui::RichText::new(format!("{}/{}", hit.src, hit.name)).font(monob(12.5)).color(p.ink));
                                if !hit.desc.is_empty() {
                                    ui.add(egui::Label::new(egui::RichText::new(&hit.desc).font(sans(12.0)).color(p.muted)).truncate());
                                }
                            });
                            ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                                if w::btn_ex(ui, &p, "Install", Kind::Primary, true, false, !self.job.is_some()).clicked() {
                                    install = Some(format!("{}/{}", hit.src, hit.name));
                                }
                            });
                        });
                        let r = ui.available_rect_before_wrap();
                        ui.painter().line_segment([r.left_top(), r.right_top()], Stroke::new(1.0, p.line));
                    }
                });
            });
        }
        if let Some(spec) = install {
            let spec = if spec.starts_with("gurt/") { spec[5..].to_string() } else { spec };
            self.run(&["grape", "install", &spec], Then::Reload);
        }
        ui.add_space(10.0);
        self.activity(ui);
        if with_vm && !vm_first && !self.vm_ready() && self.loaded && self.job.is_none() {
            ui.add_space(10.0);
            self.vm_panel(ui);
        }
    }

    fn activity(&mut self, ui: &mut Ui) {
        let p = self.pal;
        if self.log.is_empty() && self.job.is_none() {
            return;
        }
        ui.horizontal(|ui| {
            w::dot(ui, if self.job.is_some() { p.accent } else { p.good });
            ui.label(egui::RichText::new(&self.log_title).font(monob(12.0)).color(p.ink));
            if let Some((job, _)) = &self.job {
                if w::btn(ui, &p, "cancel", Kind::Ghost, true).clicked() {
                    job.cancel();
                }
            }
        });
        // sudo (XQuartz's installer) asks for your Mac password here
        let ask = self.job.as_ref().and_then(|(j, _)| j.ask());
        if let Some(prompt) = ask {
            ui.label(egui::RichText::new(data::no_emoji(&prompt)).font(sans(12.5)).color(p.ink));
            ui.horizontal(|ui| {
                let r = ui.add(egui::TextEdit::singleline(&mut self.pw).password(true).desired_width(180.0));
                let enter = r.lost_focus() && ui.input(|i| i.key_pressed(egui::Key::Enter));
                if (w::btn(ui, &p, "OK", Kind::Primary, true).clicked() || enter) && !self.pw.is_empty() {
                    if let Some((j, _)) = &self.job {
                        j.answer(Some(std::mem::take(&mut self.pw)));
                    }
                }
            });
        }
        let (rect, _) = ui.allocate_exact_size(vec2(ui.available_width(), ui.available_height().clamp(120.0, 320.0)), Sense::hover());
        ui.painter().rect_filled(rect, CornerRadius::same(p.r), p.code);
        ui.painter().rect_stroke(rect, CornerRadius::same(p.r), Stroke::new(1.0, p.edge), StrokeKind::Inside);
        let mut cui = ui.new_child(egui::UiBuilder::new().max_rect(rect.shrink(6.0)));
        egui::ScrollArea::vertical().id_salt("grape-log").stick_to_bottom(true).auto_shrink([false, false]).show(&mut cui, |ui| {
            for l in &self.log {
                ui.add(egui::Label::new(egui::RichText::new(l).font(mono(11.5)).color(p.ink)).wrap());
            }
        });
    }
}

impl eframe::App for Grape {
    fn ui(&mut self, ui: &mut Ui, _frame: &mut eframe::Frame) {
        let ctx = ui.ctx().clone();
        self.apply_look(&ctx);
        self.poll();
        if self.job.is_some() || self.loader.is_some() {
            ctx.request_repaint_after(std::time::Duration::from_millis(200));
        }
        let p = self.pal;
        egui::CentralPanel::default().frame(egui::Frame::new().fill(p.bg).inner_margin(12.0)).show(ui, |ui| {
            self.top(ui);
            let narrow = ui.available_width() < 760.0;
            if narrow {
                egui::ScrollArea::vertical().id_salt("grape-narrow").show(ui, |ui| {
                    let vm_first = self.vm_only();
                    if vm_first && !self.vm_ready() && self.loaded && self.job.is_none() {
                        self.vm_panel(ui);
                        ui.add_space(10.0);
                    }
                    self.side(ui, false);
                    ui.add_space(10.0);
                    ui.allocate_ui(vec2(ui.available_width(), 320.0), |ui| self.app_list(ui));
                    if !vm_first && !self.vm_ready() && self.loaded && self.job.is_none() {
                        ui.add_space(10.0);
                        self.vm_panel(ui);
                    }
                });
            } else {
                let side_w = 330.0;
                let full = ui.available_rect_before_wrap();
                let main = egui::Rect::from_min_max(full.min, egui::pos2(full.right() - side_w - 12.0, full.bottom()));
                let side = egui::Rect::from_min_max(egui::pos2(full.right() - side_w, full.top()), full.max);
                let mut mui = ui.new_child(egui::UiBuilder::new().max_rect(main).layout(egui::Layout::top_down(egui::Align::Min)));
                self.app_list(&mut mui);
                ui.painter().line_segment([egui::pos2(side.left() - 6.0, side.top()), egui::pos2(side.left() - 6.0, side.bottom())], Stroke::new(1.0, p.line));
                let mut sui = ui.new_child(egui::UiBuilder::new().max_rect(side).layout(egui::Layout::top_down(egui::Align::Min)));
                self.side(&mut sui, true);
            }
        });
    }
}
