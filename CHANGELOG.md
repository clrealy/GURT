# GURT changelog 🦆

## Not released yet

### New
- **Repos by name 📡**: a folder from `gurt repo publish` on repos.gurtproject.org is added with `gurt repo add <name>`, no address, type or key to look up. The app has **add a repo** under the sources, and the repos you added are in the list there
- **Make a repo in your browser**: [repos.gurtproject.org](https://repos.gurtproject.org) turns your GitHub releases into a signed repo for apt, dnf, pacman and gurt, no gurt needed. Sign in with GitHub, send it, and new releases show up by themselves

### Fixed
- **Redeeming a GURT key said "Is a directory"**: what you unlock and the signing keys gurt trusts were both called `~/.config/gurt/keys`, so whichever came second broke. Unlocks are in `~/.config/gurt/unlocked` now, and the ones you have move over. Skins and music from a key work in the Windows app too
- **Comparing apps** uses the whole window in the app instead of squeezing everything into narrow columns, and `gurt compare` fits your terminal

## 1.7.1: Every list 📋

gurt can grab every source's package list now, openSUSE's downloads again, and Python apps from the AUR build on Debian and Ubuntu.

### New
- **Every package list 📋**: `gurt sync all` and the setup wizard get nixpkgs', NUR's, the Open Build Service's, Homebrew's and AppImageHub's lists too, and the wizard has an **all of them** button. `gurt search nix/…` is instant and doesn't need Nix anymore
- **`gurt search obs/…` works**: every project on the Open Build Service that isn't somebody's own, with the ones built for your distro first, then people's `home:` projects. OBS is in the app now as well: it shows you whose key it is, and only a click says yes
- No Nix yet? Installing something from `nix/` offers to set it up, like `nur/` does

### Fixed
- **openSUSE's package list didn't download**: its server sends you to a mirror near you, and some are behind and don't have today's list (404). gurt gets it from openSUSE's own copy then, packages too, and checks the list's checksum
- **AUR apps written in Python on Debian and Ubuntu** (`aur/woeusb-ng`): gurt asked apt for Arch's names (`python-pip`, `ntfsprogs`), because apt says "fine" to names that don't exist. They become `python3-pip` and `ntfs-3g` now, builds get the `python` command Debian doesn't have, and what they install lands where the recipe expects it

## 1.7.0: Fresh paint 🎨

The app looks new, the Congurter is an actual machine, and gurt can be its own package manager: `gurt standalone` never asks apt, dnf or pacman for anything. openSUSE installs work again, and there's sound everywhere.

### New
- **GURT's app looks new 🖥️**: gray boxes with a title bar, two columns, and calm lists where a row's buttons show up when you point at it. The sources are a list on the right instead of three rows of buttons. **Settings** is its own tab now (skins you can see before you pick them, music, sounds, free software only, real packages, keys, the setup wizard), and Installed has **extras** next to your apps: your history and achievements. Every skin got the same layout in its own style, Hacker's dirt/ included
- **The Congurter™ is a machine now ⚙️**: a hopper on top, a screen, lights, gears that turn while it works, a dial for the format, one big CONGURT button, and a belt your package comes out on
- **Apps you unpacked yourself show up**: a tarball in `/opt` (or `~/opt`, `~/.local/opt`, `~/Applications`), or anything with its own menu entry in your home, is under Installed → installed by hand, with an open button
- **gurt standalone 🧱**: gurt as its own package manager. `gurt standalone on`, and it never asks apt, dnf or pacman for anything again: apps, every library they need, compilers for building from source, python / node / rust for pip/ npm/ cargo/, even the sandbox tool it runs them with, all come straight from the distros' servers, worked out and unpacked by gurt, into Ponds. Your system's own files stay untouched. On a Linux with no package manager at all it turns on by itself.
- **GURT hosts its own basic tools and compiler**: sed, grep, gawk, tar, gzip, bzip2, findutils, diffutils, patch, less, file, make, m4, ncurses, readline, gmp, mpfr, mpc, the Linux headers, binutils and **gcc 16** (C and C++), next to the first 15 (zlib, xz, zstd, lz4, expat, libffi, pcre2, libjpeg-turbo, fribidi, harfbuzz, libcap, libseccomp, bubblewrap, patchelf, jq). All built from upstream's source by GURT's CI for x86_64 and ARM64 and signed. Each is built against GURT's own packages and the build fails if it needs anything from the distro it was built on. Before anything is signed it has to work in an empty root with only GURT's packages, where GURT's gcc builds GNU sed. On your computer they go in a Pond made of GURT's own C library, bash and coreutils.
- **Real packages 📦** (`gurt real on`): what gurt installs becomes a real package of your own package manager. apt, dnf, zypper, pacman, apk and xbps list it, know what it needs, and `sudo apt remove yay` works as well as `gurt remove yay`. Off by default; `gurt real all` turns what you already have into packages
- **`gurt install <app> --version <ver>`** (or `-v`): that version, held there so `gurt upgrade` leaves it alone. Old Arch builds come from the Arch Archive, old Debian ones from snapshot.debian.org (checksum-checked), the AUR builds the PKGBUILD from back then, `gh/` takes that release, `pip/` `npm/` `cargo/` any published version. Fedora's come from Koji, Flathub apps go to the build that was that version (then masked), snaps take the channel that has it (then held), nix/ installs from the nixpkgs revision that had it, Homebrew takes its `name@version` formula. When a source only keeps its newest (Main GURT recipes, openSUSE, Alpine, Void, Solus, Gentoo, OBS), gurt gets that version from one that keeps old ones, your distro's first, and says where.
- **`nur/` and `obs/`**: two new sources. `nur/<user>/<package>` installs from NUR, the Nix User Repository, into your nix profile (`gurt search nur/…` searches it; no Nix yet? gurt offers to install it). `obs/<project>/<package>` finds an Open Build Service project's build for your distro and adds it to your own package manager (zypper, dnf, apt or pacman), but only after showing you the project's signing key and you saying you trust it (`-y` never says it for you). Updates come with your system updates, and removing the project's last package takes its repo and key back out. `gurt obs list` shows what's added.
- **gurtproject.org has a new look 🖥️**: gray boxes, yellow links, two columns, like a Linux distro's site. The front page is short now: Download, Packages and Build your setup have their own pages, and lists load 100 apps at a time. Old links still work
- **gurtproject.org has articles 📖**: every card on the front page (Pond, Hotwyr, convert, undo…) opens a page about it at gurtproject.org/docs, instead of a README on GitHub.
- **Hotwyr on NixOS ⚡** it backs up `nixos-rebuild`: when your `configuration.nix` names something nixpkgs doesn't have (`pkgs.yay`, `with pkgs; [ yay ]`), gurt says "NixOS doesn't have yay, but gurt does: aur/yay", shows the file and line, and the `programs.gurt.apps` line to use instead. And it backs up nix: `nix profile install nixpkgs#yay`, `nix-env -iA nixpkgs.yay` or `nix shell nixpkgs#yay` that nixpkgs doesn't have → gurt offers `aur/yay` (in a Pond), and `nix search` shows gurt's results too. The flake's module turns it on with `programs.gurt.hotwyr = true;`, and `gurt hotwyr on` tells you the config line when home-manager owns your shell config.
- **gurt is gone from macOS 🪦**: the Mac side of gurt, GURT.app, Grape and the Mac installer. On a Mac, gurt and install.sh say so and stop (gurt also says how to take it out). Apps it installed there stay, and Homebrew or MacPorts look after theirs. `gurt convert` still makes `.pkg` installers, and `.dmg` files still go through Darling on Linux.
- AUR packages with signed downloads build: gurt takes the key from the package (`keys/pgp`) or a keyserver, by the exact fingerprint the recipe names. A bad signature always stops the build. Before, it wanted key files AUR packages don't have.
- **A Pond's basic tools don't take over your system's**: `apt/sed` or `apt/tar` in a Pond leaves your own `sed` and `tar` alone (`gurt pond run debian sed` for the Pond's). Before, a Pond's `sed` on your PATH started gurt, which starts with `sed`, forever.
- **`gurt pond run <distro> ./program`** runs a program of yours in a Pond, like one you just built in there.
- FreeBSD: `apt/` apps come from Debian 12 there, whose apps fit its Linux layer's older glibc. An app that needs a newer one is refused with the reason, instead of going in and never starting.
- Faster: a name that isn't a Main GURT recipe is looked up in one go instead of recipe by recipe (6 seconds → a blink).
- **Recipes for an app's own `.flatpak` file** (`via_type=flatpak_bundle`): a download link per CPU (`via_url`, `via_url_aarch64`) with its pinned sha256, for apps that aren't on Flathub. gurt checks the file, installs it with Flatpak, and `gurt upgrade` reinstalls it when the recipe's version goes up.
- **One logo**: the one with the yellow g, on the website, in the app, as the icon and on the badges
- `gurt install skav7` works, for keyboards without a °. So does `gurt install girl`. Well, "works"

### Fixed
- **openSUSE: GURTSetupWizard.rpm wouldn't install, and gurt couldn't update itself or install .rpm files**: zypper stops at a signature it doesn't know, even when told not to. gurt checks the file and hands it over the way zypper wants it. For the first install, [two commands](https://gurtproject.org/download/#pick-zypper) give zypper GURT's key
- **openSUSE: "System management is locked"**: the software center's helper (PackageKit) sits on zypper's lock. gurt asks it to let go, and waits for anything else that's using zypper instead of giving up. On Debian and Ubuntu gurt waits for apt the same way
- **No sound and no music on Debian-based distros**, in the app or the setup wizard: the app needed `paplay`, `pw-cat` or `aplay`, and not every desktop comes with one. It talks to PulseAudio, PipeWire and ALSA itself now. The music's louder too
- **"No internet" when the internet was fine**: the app said that about anything that went wrong. It shows the real reason now, and so does `gurt gui` when it can't get the app
- White text on white in a few menus of the Windows 11 skin, and the lines under its buttons
- "Download is performed unsandboxed as root" from apt when gurt installs a .deb: gurt hands it over from a folder apt can read
- `gurt remove` could take a library an app still needed, now and then, when that app had more than one dependency
- Void: `gurt remove` left another distro's app's files behind, thinking they were Void's
- gurt could stop halfway through an install without a word, when an app needed a library from another package gurt had installed and there was a big list of files to go through.
- `sys/glibc` couldn't be built: the bot saved its release manager's key without the subkey that signs the releases. The bot checks every key it saves against the signature now.
- `sys/` sources signed by several people were refused when gurt only knew one of them. Someone the recipe trusts has to have signed it, nothing in there may be bad or revoked, and a stranger's extra signature doesn't matter.
- 1.6.0's release had no files to download, because GitHub retired the macOS version its Mac build ran on. The release workflow can be run again for a tag that already exists.
- GURT's own bash, coreutils and util-linux needed libraries of the Ubuntu machine that built them (bash didn't start in a GURT Pond). They need nothing but GURT's C library now, and CI doesn't release a base package that needs more.
- With Python 3.14, every `pip/` app put Python's `𝜋thon` command on your PATH, and removing the app left it there.
- gurt didn't start on FreeBSD (GNU's stat has another name there), and `pip/` on NetBSD couldn't find python3.
- Fedora Ponds broke halfway: two of Fedora's base packages (one with files even their owner can't read, one that is nothing but dependencies) and its language files, which ran into a stand-in gurt keeps there. A Pond gets the small language package now, not every language.
- `install.sh` on NetBSD 11 looked for packages in a folder that doesn't exist (and on ARM, under the wrong CPU name).
- Ponds had no certificates, so https failed in every app in a Debian one (they get your system's now). A library like `liblz4-1` stopped a Pond install halfway. AUR builds in a Pond couldn't find gurt outside NixOS. Offline, an empty Pond counted as ready. Ubuntu 24.04 blocks the sandbox Ponds use: gurt offers to allow it (`gurt pond fix`).
- With no git installed, `gurt sync` / `upgrade` replaced the folder in `GURT_REPO_DIR` even when it was your own checkout. It only replaces copies it made itself now.
- **`gurt hotwyr on` on NixOS** said "gurt didn't find a package manager to hook into" (it only knew apt, dnf, pacman…).
- **`gurt utils` on NixOS asked nixpkgs for packages that don't exist** ("flake does not provide attribute 7zip"): deps.map has nixpkgs' names now (`_7zz`, `libarchive`, `gnumake` …), and a tool already on your PATH counts as there.
- **No sound in GURT's app from the flake on NixOS**: the flake's gurt brings its own sound players (pw-cat, aplay), so the app's sounds and music play.

## 1.6.0: Pond 🦆

Other distros' apps get their own little Linux: a Pond. NixOS joins in (nixpkgs first, a flake with a declarative app list), and so do the BSDs, macOS with Grape, AerynOS and GoboLinux. Plus gpm:// links, the base system as `sys/`, apps that build themselves, and John, GURT's duck.

### New
- **Pond 🦆: other distros' apps, each with its own little Linux.** A Pond is a distro's userland in `/var/lib/pond` (Fedora, Debian/Ubuntu, Arch, openSUSE, Void, Alpine, Solus): an app in one gets every library from that distro (glibc too) and everything else from you (your files, screen, sound, GPU, network, fonts, language), and shows up in your app menu like any other. On NixOS other distros' apps go in one by themselves, so `gurt install dnf/<app>` just works there; anywhere else it's `gurt install --pond dnf/<app>`. AUR apps build inside the Arch Pond with Arch's own gcc, `.deb` / `.rpm` / `.pkg.tar.zst` files go in their distro's Pond, and `gurt remove` takes an app's leftover deps out of the Pond with it. `gurt pond` lists them, `gurt pond shell fedora` opens a shell in one, `gurt upgrade` keeps them up to date.
- **A Nix flake ❄️** `inputs.gurt.url = "github:clrealy/GURT"` + `programs.gurt.enable = true;` installs gurt and GURT's app (built by Nix, no patching) on NixOS, puts /opt/gurt on your PATH and app menu, and turns on Flatpak. `programs.gurt.apps = [ "sober" "apt/htop" … ];` is a declarative app list: `nixos-rebuild switch` installs what's new on it and removes what you took off it. `nix profile install github:clrealy/GURT` / `nix run github:clrealy/GURT` work on any distro with Nix. gurt brings every tool it calls, and writes your profile's gurt (not a /nix/store path) into launchers, menu entries and timers, so they keep working after updates.
- **NixOS ❄️** gurt runs on NixOS. Apps come from nixpkgs first (into your nix profile, no sudo), AppImages run through nixpkgs' appimage-run (gurt gets it for you), and GitHub apps pick their AppImage there. Flatpak, boxes and Waydroid tell you the config line to add, other distros' apps go in a Pond, and `gurt upgrade` runs `nixos-rebuild`. GURT's app gets patched for NixOS by itself (and gets a sound player for its music), and gurt keeps what it installs in /opt/gurt, which install.sh puts on your PATH and app menu. Also new everywhere: `gurt install ./Some.AppImage` (and any file `gurt outsource` takes).
- **GURT links 🔗** `gpm://install/firefox`, `gpm://pack/gaming` and `gpm://setup?apps=…&skin=…` open GURT: an install button on any website, or your whole setup sent to a friend (a setup link opens the GURT Setup Wizard with everything picked). GURT always shows what a link wants and waits for a click. `gurt link` makes them (`gurt link --mine`: your whole setup), `gurt open` opens one in a terminal. The website's Build your setup has "copy setup link" and "open in GURT", and so does every app's page. Works on Linux, the BSDs, Windows and macOS.
- **The BSDs 😈** gurt runs on FreeBSD, GhostBSD, DragonFly, OpenBSD and NetBSD, with each one's own package manager (`pkg`, `pkg_add`, `pkgin`) for deps, `gurt upgrade` (`freebsd-update` + `pkg upgrade`, `syspatch` + `pkg_add -u`, `pkgin full-upgrade`), Hotwyr and the rest. An app your BSD has comes from your BSD first. On FreeBSD, Linux apps (`apt/`, `dnf/`, `aur/`, `.deb` / `.rpm` files) run through FreeBSD's Linux layer: gurt puts them in /compat/linux with their Linux deps, links their commands into /usr/local/bin and their menu entries into your app menu, and turns the Linux layer on the first time (after asking). OpenBSD and NetBSD build from source instead. install.sh sets it all up, and GURT's app builds itself there with Rust.
- **The base system: `sys/` 🧱** the packages a Linux system is made of, built by GURT straight from upstream: `sys/linux-gurt` (kernel.org, `uname -r` says `-gurt`; `:lts` and `:mainline` too), `sys/glibc`, `sys/coreutils`, `sys/bash` (every official patch), `sys/grub` from ftp.gnu.org, `sys/util-linux` from kernel.org and `sys/systemd`. Every download's signature is checked against the recipe's keys, prebuilt packages are signed with GURT's release key (or `--build` compiles it), glibc swaps in atomically and rolls itself back if anything breaks, a new kernel boots once before it becomes the default, and linux-gurt, glibc and systemd can't be removed. A bot checks upstream every week and opens a PR with the new versions.
- **AerynOS and macOS packages 📦** `gurt convert` makes `.stone` (AerynOS's own packages, written with AerynOS's own code so moss reads them like its own) and `.pkg` (macOS installers you double-click; from a Linux package, a `Foo.app` or a zip of one). It reads both too: `.stone` installs through moss on AerynOS (from a local moss repository gurt keeps) and repacks onto any other distro, `.pkg` installs with macOS's own installer and `gurt remove` takes it back out. New downloads: GURTSetupWizard.stone for AerynOS and GURT-macos.pkg (GURT, Grape and the gurt command, one double-click).
- **Grape 🍇: Linux apps, running natively on your Mac.** Mac and Linux are both Unix-like, so Grape builds a Linux app from source as a real Mac app, following its Flathub recipe with Homebrew in place of the Flatpak runtime. It checks every checksum and pinned commit, and gets missing libraries from Homebrew as it goes. You get a `.app` with the app's own icon in Launchpad, using Mac windows, with no VM and no XQuartz. Apps that can't be native (KDE apps, Electron apps, Linux-only libraries) go in gurt's Linux VM instead, and their windows open on your Mac through XQuartz. `gurt grape install <app>`, or the Grape app next to GURT's.
- **GURT on macOS 🍎** `gurt install firefox` on a Mac gets the Mac app from Homebrew (casks, then formulae) or the Mac App Store, and apps that only exist for Linux go in a Linux VM (Lima) that gurt sets up the first time you ask for one. GURT's app runs on Macs too (Apple Silicon and Intel, every skin, its sounds, the XP and 95 skins in their real Tahoma / Arial). Install it with `curl -fsSL https://gurtproject.org/install.sh | sh` (needs Homebrew; no sudo).
- **AerynOS 🌌** gurt runs on AerynOS with moss as your package manager: deps, `gurt utils` and `gurt remove` use `moss pkg add` / `pkg remove` (providers like `binary(gcc)` too), and `gurt sysup` runs `moss sync --update`. moss swaps in a whole new /usr on every update, so gurt keeps itself and everything it installs in /opt/gurt: other distros' packages are moved there (app menu entries, symlinks and libraries follow), and /opt/gurt goes on your PATH, library path and app menu. Packages that hook into the system go in a box.
- **GoboLinux 🐟** gurt runs on GoboLinux. Deps and `gurt utils` come from `InstallPackage` (binary packages) or `Compile` (recipes), `gurt remove` uses `RemoveProgram`, `gurt sysup` runs `UpdateRecipes` and installs what `SuggestUpdates` lists, and the files in /System/Index that link into /Programs count as your distro's, so gurt never overwrites them. `gurt why`, `gurt hogs --all`, `gurt dupes` and the junk cleaner know your programs too.
- **Apps that build themselves 🧱** a `.gurtsrc` file is an app as its source code plus the GURTBUILD that builds it. Double-click one (or `gurt install ./app.gurtsrc`) and GURT compiles it on your computer, then installs it like any `git/` app, so `gurt remove` and `gurt upgrade` work on it. Make one from any folder with a GURTBUILD: `gurt srcpack <folder>`.
- **John 🦆, GURT's duck.** GURT has a mascot: a duck in GURT's yellow with the brand stripe as his scarf. He's at the top of the README and in the website's footer.
- Source tarballs and zips you downloaded get "Open with GURT" too: GURT sees it's source code, finds how it builds (its GURTBUILD, PKGBUILD, CMake, meson, cargo, go or make) and builds it. Your archive app stays their default.

### Changed
- **Windows: your apps live in WSL now 🪟** `gurt` in PowerShell runs Linux gurt inside WSL for everything (install, list, upgrade, convert, the lottery…), and the first app sets WSL up if you don't have it. winget, scoop and Chocolatey are gone from gurt; apps it installed with them before stay, and those tools (or Settings → Apps) update and remove them. GURT's app stays a Windows program: it reads gurt's files in WSL through `\\wsl$`, and sudo's password question pops up as a Windows password box. Recipes' `win_winget=` / `win_scoop=` / `win_choco=` / `win=` are gone.

### Fixed
- **Updates that came with a new epoch got missed.** A version like Debian's `1:5.2.1` (the `1:` outranks everything after it) was compared as plain text, so an update from `5.3` to `1:5.2.1` looked older. gurt reads epochs now.
- **The bump bot never opened a PR.** It found 168 outdated recipes every day, but kept picking the same first 15, whose branches were already pushed, and skipped them forever while the run said it passed. Now it opens one PR with up to 25 updates that moves on to the next batch once merged, lists what it couldn't bump, runs recipes with no tokens around, and fails loudly when GitHub won't let it open the PR.
- **Debian apps on Arch (and Fedora, openSUSE…) dying on a library you already have**, like `claude-desktop` on Arch: "apt/libgdk-pixbuf2.0-common would overwrite files your distro (pacman) owns". gurt now knows Debian's library names for your distro's (`libgdk-pixbuf-2.0-0` is Arch's `gdk-pixbuf2`, `libgtk-3-0` is `gtk3`, `libnotify4` is `libnotify`, `libnss3` is `nss`), sees libraries spelled with `_` (`libgdk_pixbuf-2.0.so.0`), and a dependency whose files your distro already owns is skipped (you have it) instead of stopping the install. An app you asked for still never overwrites your distro's files.

## 1.5.0: Window 🪟

gurt on Windows is real Windows now: winget, scoop and Chocolatey first, WSL only for apps that are Linux-only, and GURT's app as a Windows app. Plus doas, all the way through.

### New
- **GURT on Windows is native now 🪟** `gurt install firefox` on Windows gets the Windows version from winget, then scoop, then Chocolatey. Apps that only exist for Linux go in WSL, and gurt offers to set WSL up the first time you ask for one (no WSL needed before that). `winget/`, `scoop/` and `choco/` are sources you can pick, and `apt/`, `aur/`, `flatpak/`… go to WSL. `gurt list`, `remove`, `update`, `upgrade`, `search`, `info` and `pack` work on all of it.
- **GURT's app runs natively on Windows** (no WSLg), with every skin, its sounds and music, and the Windows skins in their real Windows fonts. The setup wizard and the Setup tab skip what's Linux-only there.
- GURTSetupWizard.exe needs no admin anymore, and doesn't set up WSL until an app needs it.
- Recipes can name an app's Windows package: `win_winget=`, `win_scoop=`, `win_choco=` (or `win=no` for Linux-only apps).
- **doas 🔐** GURT's app can type your doas password now (doas has no askpass like sudo, so it gets a terminal of its own just for the password), Hotwyr wraps `doas apt install …` like `sudo apt install …`, and update alerts auto-update when doas needs no password (`nopass`). Have both sudo and doas? `gurt root doas` picks doas (`gurt root auto` goes back to sudo first; `GURT_SUDO=doas` for one command).
- New in Main GURT: cookie (run Android apps on Linux in their own windows).
- New in Main GURT: mandarin (make the USB stick that installs macOS on a PC, from a terminal or the Mandarin USB Writer window). It builds from source: LLVM 21 or newer, and the first build takes hours.

## 1.4.2: Swap 🔄

One distro in, one out: gurt runs on Gentoo now, and NixOS support is gone. Plus a setup wizard that shows you what it's doing.

### New
- **Gentoo 🐧** gurt works on Gentoo like on any other distro now. Portage does deps, `gurt utils`, `gurt sysup` (`emaint sync` + `emerge -uDN @world`), `gurt remove` (`--deselect` + `--depclean`) and native first (`gurt install gimp` emerges `media-gfx/gimp`). `gurt hogs --all`, `gurt dupes`, `gurt why` and the junk cleaner know your Portage packages, Hotwyr wraps `emerge`, and the Updates tab counts what `emerge -uDN @world` would update. Install it with `curl -fsSL https://gurtproject.org/install.sh | sh`.
- quickrice 0.4.5: GRUB themes show on Fedora, and it checks for Plymouth's script plugin before using it.

### Removed
- **NixOS support.** gurt doesn't do anything special on NixOS anymore (no nixpkgs-first installs, no /etc/profile.local, no nix-ld checks, no `nixos-rebuild` in `gurt sysup`). The `nix/` source stays: `gurt install nix/hello` works on any distro that has nix, and `gurt upgrade` now updates your nix profile too.

### Fixed
- **"destination path '…/gurt/repo' already exists" on every sync** when gurt was installed before `git` was (a fresh Gentoo, a tiny container): its copy of Main GURT was downloaded as a plain folder, and gurt kept trying to `git clone` over it. It swaps the folder for a real clone now. If that folder belongs to root (gurt ran with sudo once), it tells you the `chown` that fixes it.
- **Update alerts on systems without systemd or cron** (Gentoo with OpenRC, Void with runit…): `gurt notify on` said "no systemd user session or cron here". Your desktop starts the check at login now (an autostart entry), and it starts right away too.
- The app knows what Gentoo's Portage installed (for "installed ✓" on apps you got with emerge).
- **The setup wizard's app install looked stuck.** It installed every app you picked as one long step (a Gaming pack is a few GB of Flathub runtimes). Now it's one app at a time ("install steam (7 of 8)"), the bar moves with each one, and the line under it shows what's happening right now, download % included. One app failing doesn't stop the rest anymore.
- `gurt install a b c` stopped at the first app that failed. Each one installs on its own now, and at the end gurt tells you which didn't work.

## 1.4.1: Packed 📦

Whole bunches of apps in one go, your distro's own GIMP and Steam instead of Flathub's, and GURT keys 🔑

### New
- **Package packs 📦** `gurt pack gaming` installs a whole bunch of apps for one thing. 12 packs: gaming, retro gaming, streaming, coding, art and design, music production, video editing, school and office, privacy, watch and listen, terminal setup, 3D printing and making. `gurt pack` lists them, `gurt pack show <name>` shows what's in one, `--skip app,app` leaves some out. The app's Setup tab, the setup wizard's starter apps and the site's Build your setup get pack buttons that tick the whole pack. New achievement: packed up.
- **Native first 🐧** Main GURT apps that come from Flathub or Snap (GIMP, Steam…) install from your distro instead when it has the same app: apt's GIMP on Ubuntu, pacman's Steam on Arch. Flathub / Snap is the fallback, and if your package manager can't install it, gurt uses that build. `gurt native off` always uses the Flathub / Snap build.
- **GURT keys 🔑** Got a key like `GURT-XXXX-XXXX-XXXX`? Redeem it with `gurt redeem <key>` or in the app (look → redeem a key). What it unlocks? That's for you to find out 👀 Some keys get handed out, some are hidden. `gurt redeem list` shows what yours unlocked.
- Dev builds have everything a key unlocks, plus a **make a key** button (look → make a key) that makes a key, says what it redeems, gives you its `keys.map` line, and checks what any key redeems.
- **New in Main GURT:** brrr (printing without CUPS or drivers), Wallpaper Engine on Linux (linux-wallpaperengine + wallpaperx, you need to own it on Steam), nah (nano with normal keys) and yoink (curl that talks like a person).
- `tools/onion.sh` puts gurtproject.org on Tor, as a gurtpm….onion address 🧅

### Removed
- 16 apps Flathub stopped carrying (Notejot, Khronos, Colorway, Countdown, Dot Matrix, Black Box, EasySSH, Luna, Linux Assistant, Processing IDE, PDF Slicer, the Photopea wrapper, TradeSim, vServer, Android Virtual Pen, Al-Quran Tafsir). `gurt install pdf-slicer` gets PDF Arranger now. Already installed one? It keeps working, it just won't get updates.
- Mecalin is called Teclas now: `gurt install teclas` (mecalin still works).

### Fixed
- **Install buttons in the app went grey for minutes** right after opening it: the quiet update check it runs in the background counted as "busy". It still stops for your click like it should, so the buttons stay on now.
- **jacb wouldn't build** (`cd: jacb-0.1.0: No such file or directory`): its recipe cloned into `JACB/` and looked in `jacb-0.1.0/`.
- Recipes with a git tag as their source printed git's whole "detached HEAD" lecture while building. gurt keeps git quiet about it now.

## 1.4.0: Oxidized 🦀

GURT's app is rewritten in Rust: a native window, no python, no webview. Plus 39 apps that only ship on GitHub, installable by name.

### New
- **GURT's app is a native app now 🦀** Rewritten in Rust: one ~10 MB program instead of python + a webview + a local web server. Every tab, all six skins (each still with its own fonts, borders and controls), the setup wizard, the sounds and music, sudo's password asked right in the window, and GURTd too. It opens instantly, runs on X11 and Wayland (and WSLg on Windows), and the GURTSetupWizard packages don't need python anymore. Installed another way? `gurt gui` downloads it for your CPU (x86_64 or aarch64) from the release and checks its sha256.
- **Only on GitHub 🐙** `gurt gh-only` lists 39 free apps that ship their Linux builds on GitHub releases (Vesktop, Zen, PrismLauncher, lazygit, Ollama…), and they install by name: `gurt install gh/vesktop`. The app and gurtproject.org show them on the gh/ tab, and CI checks every one still has a Linux file.

## 1.3.0: Hotwyred ⚡

gurt hooks into the package manager you already type, tries apps without keeping them, finds the ones you have twice, and `gurt self-update` stops looping on Arch.

### New
- **Hotwyr ⚡: gurt backs up your package manager.** `gurt hotwyr on` (or the setup wizard): when `sudo apt install yay` can't find yay, gurt offers aur/yay. `apt upgrade`, `pacman -Syu` and friends also update what gurt installed, `apt search` / `pacman -Ss` show gurt's results too, and a command you don't have gets an "install it with gurt?". Works in bash, zsh and fish, only for what you type, never in scripts.
- **`gurt try` 🧪** Install something, try it in a new shell, type `exit` and it's gone again, deps and all (it asks if you want to keep it). `gurt try pip/cowsay -- cowsay hi` runs one command instead.
- **`gurt dupes` 👯** Finds apps you have more than once: from your distro, Flatpak (user and system), Snap and gurt, like Firefox from pacman *and* Flathub *and* `apt/firefox`.
- **The GURT infomercial 📼** A 30-second retro ad in `promo/` (16:9 and 9:16), rendered from `promo/src`.

### Fixed
- **Debian packages that need Perl or Python modules broke on other distros** (`apt/cowsay` on Void: "Can't locate Text/CharWidth.pm"). Debian keeps those modules where only its own perl/python looks, so gurt now uses your distro's package of the same module (`libtext-charwidth-perl` → Void's `perl-Text-CharWidth`, Arch's `perl-text-charwidth`).
- **Void programs wouldn't start on Debian, Ubuntu and friends.** Void builds its programs to look for their loader at `/lib/ld-linux-x86-64.so.2`, and those distros keep it in `/lib64`. gurt now points programs from other distros at the loader your system has.
- **`gh/` crashed** right after handing a release's package to your distro's package manager.
- **`gurt key trust` on Arch** failed when pacman's keyring had never been set up (fresh installs and containers). gurt sets it up now.
- Gentoo search showed "(no description)": it shows the package's category now when Gentoo leaves the description out.
- **`gurt self-update` looped on Arch, CachyOS and friends** (and on unsigned .deb installs): it said "run `sudo pacman -Syu`", pacman said "nothing to do", and `gurt update` said a new gurt was out. pacman never had a gurt repo to update from. Now `gurt self-update` grabs the newest GURTSetupWizard package from the latest release and has your package manager install it.
- **"gurt X is out" showed up late.** `gurt update` and `gurt upgrade` now ask GitHub for the newest release, so a new gurt shows up right away, even when your package lists were refreshed a little while ago.

## 1.2.0: Repomageddon 🌋

NixOS support, and gurt goes from 12 sources to 20: Void, Solus, Alpine and Gentoo repos, GitHub releases, AppImageHub, PyPI, npm, crates.io and Homebrew.

### New
- **NixOS support ❄️.** gurt spots NixOS and uses nixpkgs as its package manager: `gurt install nix/<attr>`, `gurt search nix/<term>`, `gurt remove nix/<attr>`, all into your own nix profile, no sudo (`nix/` works anywhere nix is installed). Main GURT apps come from nixpkgs when nixpkgs has them. Other distros' packages and `.deb` / `.rpm` / `.pkg.tar.zst` files install straight onto the system (no box) and run through nix-ld, AppImages run with `appimage-run`, `/usr` and `/usr/local` get added to your PATH, and `gurt sysup` runs `nixos-rebuild`. For flatpak, nix-ld and Waydroid, gurt gives you the `configuration.nix` line.
- **Void and Solus repos.** `xbps/` (alias `void/`) and `eopkg/` (alias `solus/`) work like `apt/` and `pacman/` on any distro: search them, install from them, and their deps come along. A musl system gets Void's musl repo. Downloaded `.xbps` and `.eopkg` files now pull their deps from those repos too.
- **Alpine and Gentoo repos.** `apk/` (alias `alpine/`; on glibc only scripts and data install, since Alpine is musl) and `gentoo/` (Gentoo's official binary packages).
- **GitHub releases: `gh/owner/repo`.** gurt picks the file for your system (your distro's package, an AppImage, or a Linux build for your CPU), checks its sha256 and updates it when a new release comes out.
- **AppImageHub and Homebrew.** `appimage/` installs AppImageHub's apps through `gh/`, and `brew/` runs Homebrew on Linux (gurt sets it up for you, as you).
- **pip, npm and cargo apps.** `pip/`, `npm/` and `cargo/` install each app in its own folder with its commands on your PATH, as real gurt packages: history, undo, rollback and remove all work.
- **Signed Void packages 🔏.** Every `.xbps` is checked against Void's signing key, which gurt remembers on the first sync.
- **The AUR on NixOS.** `-bin` packages run through nix-ld, and ones that compile build with nixpkgs' gcc pointed at `/usr` and your nix profile.
- **CI for every source.** Pull requests sync and install from Void, Solus, Alpine, GitHub, PyPI and npm for real, run gurt on Void itself, and test `nix/` and NixOS mode with real nix.

### Fixed
- `gurt list` hung, or printed nothing, when the Main GURT recipes weren't downloaded yet.

### Removed
- **.chrot packages.** `gurt chrot`, installing and removing `.chrot` files, and converting to or from .chrot are gone. ChromeOS support (Chromebrew, /usr/local) stays.

## 1.1.0: GURTd, undo, Android apps and ChromeOS 🐧

A new look, a background daemon, an undo button, Android apps, ChromeOS, and a mostly-free-software Main GURT with 150 more apps.

### New
- **A new look.** Denser and cleaner in every skin: real app logos instead of emoji icons, no more tiny all-caps labels, and the same rules on gurtproject.org.
- **GURTd**, gurt's background daemon (`gurt gurtd on`, `gurt gurtd config`, or Updates → GURTd in the app). It keeps package lists fresh, checks for updates (and auto-updates if you want), asks to install new .deb/.rpm/AppImage downloads, and makes the app open instantly. Saver mode waits on battery or metered data; quiet hours hold its popups.
- **`gurt undo`** takes back the last thing gurt did (installs, removes, upgrades, all as one step). Run it again to redo. In the app: **undo last** in the history dialog.
- **The disk hog finder.** `gurt hogs all` shows everything on your disk, not just gurt's apps. `gurt hogs junk` lists caches, trash, old logs and package downloads, and `gurt hogs clean` tosses them. In the app: **free up space** on the Installed tab.
- **Linux From Scratch support.** gurt detects LFS and builds what it needs from Main GURT recipes.
- **Apps you got without gurt count as installed** (flatpak, snap, your distro, /opt, AppImages), and badges say where each one came from.
- **Real app logos**: Flathub's, then your system's own icon, then a letter tile.
- **Android apps through Waydroid**: `gurt install android/<app>` installs from F-Droid (the only store, so it's all free software). A closed-source .apk you bring still installs, after a heads-up. gurt sets Waydroid up the first time (plain Android, no Google apps). `gurt android` for the rest, or Setup → Android apps in the app.
- **ChromeOS.** In Linux on ChromeOS, apps (flatpaks too) land in the launcher, Android apps go into the Chromebook's own Android, and GURTd watches ChromeOS's Downloads. On ChromeOS itself (developer mode or Brunch, with Chromebrew), gurt lives in `/usr/local` with no sudo, uses `crew` for deps (`crew/` packages too) and moves other distros' packages under `/usr/local`. gurtproject.org has a ChromeOS card.
- **.chrot packages (Tweakium).** `gurt install ./x.chrot`, `gurt remove chrot/x`, `gurt chrot list|build`, and `gurt convert` to and from .chrot. Same database as the chrot tool, chrot dependencies, sus-checked hooks. The app's Install a file tab and GURTd's Downloads watcher know .chrot too.
- **The setup wizard comes first.** Until it's finished, opening GURT opens the GURT Setup Wizard, and `gurt` in a terminal runs it before your first command. Closing the wizard halfway no longer counts as done. Scripts, `-y`, root and GURTd aren't affected (`GURT_NO_WIZARD=1` skips it).
- **GURTd restarts itself after an update**, so the app never opens onto the old version.
- **Mostly free software.** Closed-source apps are labeled, come after the free ones, and `gurt install` suggests free apps like them. `gurt foss on` (or **FOSS only** in the app and on the site) hides and blocks them. The setup wizard's starter apps are free software, except Steam.

### Site
- **Compare** up to 4 apps side by side, and share the comparison with a link.
- Flathub apps were labeled "official repo" on their cards; now they say Flathub.

### For maintainers
- The bump bot now covers recipes with per-arch sources and `_tag=v$pkgver` helpers: 274 recipes instead of 58.

## 1.0.0+hotfix1: the stuff 1.0 should've had 🩹

Same GURT 1.0, plus everything that landed right after it.

### New
- **`gurt uninstall`** takes GURT off your computer. It saves your app list first, asks before removing the apps GURT installed, then removes GURT through your package manager. `gurt uninstall <app>` still just removes that app.
- **Updates through your system.** The `.rpm` adds the GURT repo (gurtproject.org/repo), so `zypper up` / `dnf upgrade` bring new GURT versions. The `.deb` does the same for `apt upgrade` once releases are signed.
- **`gurt run <app>`** starts an app, and offers to install it first.
- **`gurt history`** shows what you installed and removed, and when. It's also under 📜 in the app.
- **`gurt cache`** shows how much space GURT's downloads use, and `gurt cache clean` frees it.
- **"Did you mean…?"** when an app name has a typo: `gurt install fierfox` → firefox.

### The app
- **A cleaner layout.** The everyday stuff stays up front, and the rest lives under **⋯ more**.
- **Updates count themselves.** The Updates tab shows how many are waiting as soon as the app opens.
- **`/` jumps to the search box.**

- **The GURT Setup Wizard is its own app.** It has its own window and its own entry in your app menu, separate from GURT. It opens at your first login, and **🦆 open GURT** on its last page starts GURT. `gurt setup` opens it, and `gurt setup --terminal` runs it in the terminal.
- **A real 404 page on gurtproject.org.** You get a different one every time, with links back to the site.

### Fixed
- **The password prompt.** Installing a file asked for your password twice; now it's once.
- **Crash on close.** Closing the app window left a crash report on some graphics drivers (WebKitGTK + Mesa).
- **The setup wizard.** On the App sources and Extras steps, the checkboxes squished the text off the screen.
- **`gurt self-update`** on a packaged install now tells you to update with your package manager instead of overwriting files.

### Site
- GURT lives at **gurtproject.org** now.

## 1.0.0: GURT 1.0 🎉

No more 0.something. GURT installs any distro's packages on any distro, and 1.0 is where it's grown up enough to say so.

### What's in it
- **2,585 apps in Main GURT.** 282 of them gurt installs itself: official prebuilt downloads with pinned checksums, AppImages, source builds and vendor repos. The rest come from Flathub. No more duplicate entries like `1password-onepassword`.
- **Every source, on every distro:** the AUR, apt, dnf, zypper, pacman, Flathub, the Snap Store, PPAs and your own repos. You can also install any file you downloaded (`.deb` `.rpm` `.pkg.tar.zst` `.apk` `.xbps` `.eopkg` AppImage `.exe` …) or build any git repo.
- **The Congurter™:** turn any Linux package into any other, signed with your own key 🔏

### Trust + safety (new in 1.0)
- `gurt verify`, plus signature checks on install: a package that was changed after it was signed won't install.
- `gurt repo publish`: a folder of packages becomes a signed apt + rpm repo that anyone can add.
- **Sus check:** gurt reads AUR and git build scripts for red flags (`curl | sh`, `rm -rf ~`, reverse shells…) before building. It never runs them to check.
- **Snapshots before system upgrades** on btrfs (snapper, timeshift or a plain btrfs snapshot).
- **Trust badges** on every app in the app, showing where it really comes from.

### Handy (new in 1.0)
- `gurt search "like photoshop"`, `gurt compare`, `gurt why`, `gurt hogs`
- `gurt profile save/load`: your whole setup under a name
- `gurt notify on`: a desktop notification when updates are waiting

### Fun (new in 1.0)
- 19 achievements 🏆, daily lottery streaks 🔥 and legendary pulls 🌈
- Vaporwave and Hacker skins, 4 music tracks, and a cursed Congurter™ 💀

### The look (new in 1.0)
- A sharper logo with a solid shadow instead of the blurry halo, plus a new app icon.
- A retro look in the app and on the website: paper background, ink outlines and hard shadows. No glow.
- Fixed: the app scrolled sideways on mid-size windows and buttons ran off the screen on phones. The look + sound settings now live in the 🎨 menu.
