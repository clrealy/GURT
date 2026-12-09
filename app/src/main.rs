#![cfg_attr(windows, windows_subsystem = "windows")] // a window, not a console
//! GURT, the app. a native window for the gurt CLI (gurt gui), the GURT Setup Wizard (--wizard) and GURTd (--daemon)
//!   gurt-app [--gurt <path to gurt>] [--wizard [--from-app]] [--daemon] [file to install]
mod app;
mod daemon;
mod data;
mod dialogs;
mod grape;
mod icons;
mod jobs;
#[cfg(target_os = "macos")]
mod maclinks;
mod skin;
#[cfg(unix)]
mod stone;
mod sound;
mod tabs;
mod widgets;
mod wizard;

const ICON: &[u8] = include_bytes!("../../site/assets/apple-touch-icon.png");
const GRAPE_ICON: &[u8] = include_bytes!("../macos/grape.png");

fn usage() -> ! {
    println!("gurt-app {}: GURT's app window\n\n  gurt-app                  open GURT\n  gurt-app --wizard         the GURT Setup Wizard\n  gurt-app --daemon         run GURTd (gurt gurtd on does this for you)\n  gurt-app --grape          Grape: Linux apps on a Mac (Grape.app opens this)\n  gurt-app --stone-pack <tree> <out> <name> <ver> <release> <arch> <summary> [deps]   AerynOS .stone packages\n  gurt-app --stone-unpack <file> <dir> | --stone-info <file>\n  gurt-app <file>           open GURT and install that package\n  gurt-app gpm://…          a GURT link: gpm://install/<app>[,<app>…], gpm://pack/<id>, gpm://setup?apps=…&skin=…\n  --gurt <path>             which gurt to drive (default: gurt on your PATH)", env!("CARGO_PKG_VERSION"));
    std::process::exit(0)
}

fn main() {
    let mut args = std::env::args().skip(1);
    let (mut wizard, mut from_app, mut daemon_mode, mut file, mut gurt, mut size) = (false, false, false, None, None, None);
    let mut link: Option<data::Link> = None;
    // Grape.app is this same program: inside it (or with --grape) it opens Grape
    let mut grape_mode = std::env::current_exe().map(|p| p.to_string_lossy().contains("/Grape.app/")).unwrap_or(false);
    while let Some(a) = args.next() {
        match a.as_str() {
            "--askpass" => {
                // sudo runs us like this (see jobs.rs): hand it the password you type in the window
                let prompt: Vec<String> = args.collect();
                std::process::exit(jobs::askpass_main(prompt.join(" ")));
            }
            // .stone (AerynOS): gurt convert / gurt install hand these to us
            "--stone-pack" | "--stone-unpack" | "--stone-info" => {
                let rest: Vec<String> = args.collect();
                #[cfg(unix)]
                let r = if a == "--stone-pack" { stone::pack(&rest) } else { stone::unpack(&rest) };
                #[cfg(not(unix))]
                let r: Result<(), String> = { let _ = rest; Err(".stone packages are for AerynOS".into()) };
                if let Err(e) = r {
                    eprintln!("==> nah: {e}");
                    std::process::exit(1);
                }
                std::process::exit(0);
            }
            "--wizard" => wizard = true,
            "--from-app" => from_app = true,
            "--daemon" => daemon_mode = true,
            "--grape" => grape_mode = true,
            "--gurt" => gurt = args.next(),
            "--size" => size = args.next(), // for screenshots: WxH
            "--probe" => {
                // there's always a native window now
                println!("native");
                std::process::exit(0);
            }
            "-h" | "--help" => usage(),
            "--version" => {
                println!("gurt-app {}", env!("CARGO_PKG_VERSION"));
                return;
            }
            "--browser" | "--no-window" | "--attach" => {} // the old app's flags: nothing to do anymore
            // 🔗 gpm:// links (the desktop and browsers hand them over); one that isn't right is just ignored
            u if u.starts_with("gpm:") => {
                link = data::parse_link(u);
                if link.is_none() {
                    eprintln!("==> nah: that isn't a GURT link GURT can read: {u}");
                }
            }
            f if !f.starts_with("--") => {
                let f = f.strip_prefix("file://").unwrap_or(f).to_string();
                let p = std::path::PathBuf::from(&f);
                file = p.is_file().then(|| std::fs::canonicalize(&p).unwrap_or(p));
            }
            _ => {}
        }
    }
    // Windows: gurt is gurt.ps1, where install.ps1 puts it
    #[cfg(windows)]
    let gurt = gurt.or_else(|| std::env::var_os("LOCALAPPDATA").map(|d| std::path::Path::new(&d).join("gurt").join("bin").join("gurt.ps1").to_string_lossy().into_owned()));
    #[cfg(target_os = "macos")]
    let gurt = gurt.or_else(|| ["/opt/homebrew/bin/gurt", "/usr/local/bin/gurt"].iter().find(|p| std::path::Path::new(p).exists()).map(|p| p.to_string()));
    let _ = data::GURT.set(gurt.unwrap_or_else(|| "gurt".into()));
    if daemon_mode {
        std::process::exit(daemon::main());
    }
    if grape_mode {
        jobs::setup_askpass(); // XQuartz's installer asks for your Mac password through sudo
        let (w, h) = size.as_deref().and_then(|s| s.split_once('x').and_then(|(a, b)| Some((a.parse().ok()?, b.parse().ok()?)))).unwrap_or((1000.0, 680.0));
        let mut vp = egui::ViewportBuilder::default().with_title("Grape").with_app_id("grape").with_inner_size([w, h]).with_min_inner_size([360.0, 420.0]);
        if let Ok(img) = image::load_from_memory(GRAPE_ICON) {
            let rgba = img.to_rgba8();
            let (iw, ih) = rgba.dimensions();
            vp = vp.with_icon(egui::IconData { rgba: rgba.into_raw(), width: iw, height: ih });
        }
        let r = eframe::run_native("Grape", eframe::NativeOptions { viewport: vp, ..Default::default() }, Box::new(|cc| Ok(Box::new(grape::Grape::new(cc)))));
        jobs::cleanup_askpass();
        if let Err(e) = r {
            eprintln!("Grape couldn't open its window: {e}");
            std::process::exit(1);
        }
        return;
    }
    // a setup link opens the GURT Setup Wizard, with everything it lists already picked
    if link.as_ref().is_some_and(|l| l.kind == "setup") {
        wizard = true;
    }
    // until the setup wizard is finished, opening GURT opens the wizard
    if !wizard && data::conf_str("wizard").as_deref() != Some("done") {
        wizard = true;
    }
    jobs::setup_askpass();
    #[cfg(target_os = "macos")]
    maclinks::install();
    let (title, w, h, id) = if wizard { ("GURT Setup Wizard", 900.0, 640.0, "gurt-setup") } else { ("GURT", 1100.0, 760.0, "gurt") };
    let (w, h) = size.and_then(|s| s.split_once('x').and_then(|(a, b)| Some((a.parse().ok()?, b.parse().ok()?)))).unwrap_or((w, h));
    let mut vp = egui::ViewportBuilder::default().with_title(title).with_app_id(id).with_inner_size([w, h]).with_min_inner_size([360.0, 420.0]);
    if let Ok(img) = image::load_from_memory(ICON) {
        let rgba = img.to_rgba8();
        let (iw, ih) = rgba.dimensions();
        vp = vp.with_icon(egui::IconData { rgba: rgba.into_raw(), width: iw, height: ih });
    }
    let opts = eframe::NativeOptions { viewport: vp, ..Default::default() };
    let r = eframe::run_native(title, opts, Box::new(move |cc| Ok(Box::new(app::App::new(cc, wizard, from_app, file, link)))));
    jobs::cleanup_askpass();
    if let Err(e) = r {
        eprintln!("GURT couldn't open its window: {e}");
        std::process::exit(1);
    }
}
