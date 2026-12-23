<p align="center"><img src="assets/gurt-logo.png" alt="gurt" width="360"></p>

# gurt 🦆

<img src="assets/john.png" alt="John, GURT's duck" width="96" align="right">

Say hi to **John** 🦆, GURT's duck.

**GURT 1.6.0 is out 🎉** ([what's new](CHANGELOG.md))

**G**URT **U**niversal **R**epository **T**hingy. With it, you can install **any distro's packages on any distro**, and use **Main GURT**, a community repo of its own.

```sh
gurt install btop           # Main GURT: community recipes, built for your distro
gurt install claude-desktop # Main GURT: official vendor apps from their signed repos 🔏
gurt install aur/yay        # the AUR... on Mint
gurt install apt/cowsay     # Debian's apt repos... on openSUSE
gurt install zypper/htop    # openSUSE's repos... on Red Star OS, if you're brave
gurt install dnf/fastfetch  # Fedora's repos... on Arch
gurt install pacman/btop    # Arch's official repos... on Ubuntu
gurt install flatpak/gimp   # Flathub, flatpak set up for you
gurt install snap/spotify   # you're a weirdo if you do this
```

A specific version? `--version` (or `-v`) installs that one and holds it there, so `gurt upgrade` leaves it alone (`gurt unhold <app>` lets it update again):

```sh
gurt install pacman/firefox --version 128.0   # from the Arch Archive (every build Arch ever made)
gurt install apt/htop -v 3.2.2                # from snapshot.debian.org (every Debian upload)
gurt install aur/yay -v 12.3.5                # the PKGBUILD from back then, built from source
gurt install gh/neovim/neovim -v 0.10.0       # that release
gurt install pip/black -v 24.1.0              # pip / npm / cargo: any published version
gurt install dnf/htop -v 3.2.2                # from Koji, Fedora's archive of every build
gurt install flatpak/gimp -v 2.10.38          # the Flathub build that was 2.10.38 (then masked)
gurt install snap/node -v 20.11.1             # the channel that has it (then held in snapd)
gurt install nix/nodejs -v 18.19.0            # nixpkgs from back when it was 18.19.0 (nixhub finds the revision)
gurt install brew/python -v 3.11              # Homebrew's own versioned formula, python@3.11
gurt install firefox -v 128.0                 # Main GURT's recipe is newer? gurt finds 128.0 elsewhere
```

When a source's own list only has the newest (Main GURT recipes, openSUSE, Alpine, Void, Solus, Gentoo, Bell, OBS), gurt looks where old versions are kept, your distro's archive first (the Arch Archive, snapshot.debian.org, Koji, the AUR's history), and says where it got it.

Prefer flags? `--repo` works too, and `aur/yay` and `yay --repo aur` do the exact same thing:

```sh
gurt install yay --repo aur
gurt install htop --repo apt
gurt search fetch --repo fedora
gurt remove htop --repo apt
```

It works on Debian, Ubuntu, Mint, Fedora, RHEL, Arch, Manjaro, openSUSE, Alpine, Void, Gentoo, GoboLinux, AerynOS, NixOS, Bell, Solus, Devuan and anything else built on those, plus ChromeOS, the BSDs (FreeBSD, GhostBSD, DragonFly, OpenBSD, NetBSD), Windows (in WSL), and natively on macOS (where [Grape](#grape--linux-apps-running-natively-on-your-mac) builds Linux apps as real Mac apps).

## Sources

| prefix | what it is | how it installs |
|---|---|---|
| *(none)* or `gurt/` | **Main GURT**: community recipes ([`packages/`](packages)) | builds from source into `/usr/local` |
| `aur/` | the **Arch User Repository** | runs the real PKGBUILD (makepkg-compatible) |
| `apt/` `debian/` `ubuntu/` | **Debian** (or Ubuntu) repos | downloads the `.deb`, checks it, unpacks it |
| `dnf/` `fedora/` | **Fedora** repos | downloads the `.rpm`, checks it, unpacks it |
| `zypper/` `suse/` | **openSUSE Tumbleweed** repos | downloads the `.rpm`, checks it, unpacks it |
| `pacman/` `arch/` | **Arch** official repos | downloads the `.pkg.tar.zst`, checks it, unpacks it |
| `xbps/` `void/` | **Void Linux** repos (musl systems get Void's musl repo) | downloads the `.xbps`, checks its signature, unpacks it |
| `eopkg/` `solus/` | **Solus** repos | downloads the `.eopkg`, checks it, unpacks it |
| `apk/` `alpine/` | **Alpine** repos (main + community) | downloads the `.apk`, checks it, unpacks it. Alpine is musl, so on glibc only scripts and data install (`--force` to override) |
| `gentoo/` | **Gentoo**'s official binary packages | downloads the `.gpkg.tar`, checks it, unpacks it |
| `gh/` `github/` | **GitHub releases**: `gh/owner/repo` | picks the file that fits your system, checks its sha256, installs it, updates on new releases |
| `appimage/` | **AppImageHub**'s catalog | installs through `gh/`, AppImage first |
| `pip/` `pypi/` | **PyPI** (Python apps) | its own venv in `/usr/local/lib/gurt-pip/<name>`, commands in `/usr/local/bin` |
| `npm/` | **npm** (Node.js apps) | its own folder in `/usr/local/lib/gurt-npm/<name>`, commands in `/usr/local/bin` |
| `cargo/` `crates/` | **crates.io** (Rust apps) | builds it with cargo into `/usr/local/lib/gurt-cargo/<name>` |
| `brew/` `homebrew/` | **Homebrew** on Linux | runs `brew install` for you, as you (sets up Homebrew the first time) |
| `flatpak/` `flathub/` | **Flathub** | runs `flatpak install` for you (sets up flatpak + Flathub the first time) |
| `snap/` | **Snap Store** | runs `snap install` for you (sets up snapd the first time; asks before `--classic`) |
| `nix/` `nixpkgs/` | **nixpkgs** (anywhere nix is installed) | installs into your own nix profile, no sudo |
| `nur/` | **NUR**, the Nix User Repository: `nur/<user>/<package>` (`gurt search nur/<name>`) | `nix profile install github:nix-community/NUR#repos.<user>.<package>`, into your nix profile. No Nix yet? gurt offers to install it |
| `obs/` | **Open Build Service** projects: `obs/<project>/<package>` | finds the project's build for your distro, adds it to zypper / dnf / apt / pacman (a repo file + its signing key, only after you say you trust it: `-y` never does), then your package manager installs it and keeps it updated. Removing the project's last package takes its repo + key back out. `gurt obs list` shows what's added |

Mirrors and releases are set in [`gurt.conf`](gurt.conf), so apt can point at Ubuntu instead of Debian, for example.

### Hotwyr: gurt backs up your package manager ⚡

```sh
gurt hotwyr on      # bash, zsh and fish (gurt hotwyr off takes it back out)
```

Then your package manager has gurt as its backup:

- `sudo apt install yay` → apt can't find it → "apt doesn't have yay, but gurt does: aur/yay. install with gurt?"
- `sudo apt upgrade` / `sudo pacman -Syu` / `sudo dnf upgrade` → when it's done, gurt updates what it installed
- `apt search` / `pacman -Ss` → gurt's results underneath
- a command you don't have (`yazi`) → "gurt has it: pacman/yazi. install it, then run yazi?" (your distro's own "command not found" suggestions still work for what gurt doesn't know)

It only wraps the commands you type in a terminal (apt, apt-get, dnf, yum, zypper, pacman, apk, xbps-install, xbps-query, eopkg, and `sudo` in front of them). Scripts still get the real package manager. `GURT_HOTWYR=0` turns it off for a moment, `command apt …` skips it once. The setup wizard asks about it too.

### GitHub releases: `gh/` 🐙

```sh
gurt install gh/neovim/neovim      # the newest release, the right file for your system
gurt info gh/BurntSushi/ripgrep    # which file gurt would pick, and its sha256
gurt search gh/terminal            # repos, most stars first
```

gurt picks your distro's own package if the release has one, else an AppImage, else a Linux tarball for your CPU (musl systems skip glibc builds). It checks GitHub's sha256 for the file (or the release's checksum file), and `gurt upgrade` installs new releases. GitHub allows 60 lookups an hour; set `GITHUB_TOKEN` (or `GH_TOKEN`) for more.

### pip, npm and cargo apps 🐍

`pip/`, `npm/` and `cargo/` apps become real gurt packages: each one gets its own folder (a venv, an npm prefix or a cargo root), its commands go on your PATH, and `list`, `history`, `undo`, `rollback` and `remove` work like for anything else. `gurt upgrade` checks PyPI, npm and crates.io. Their install scripts would run as root, so gurt won't do these as root; run it as you.

### Signed Void packages 🔏

Void signs every package. The first `gurt sync xbps` remembers the key from Void's repo (`~/.config/gurt/keys/void-xbps.pem`), every `.xbps` gets checked against it, and if the repo ever shows a different key gurt stops cold.

### System tools go in a box automatically 📦

Regular `apt/` `dnf/` `zypper/` `pacman/` `xbps/` installs are for **apps**. **System utilities automatically go in a box**, which is a real container of their distro. gurt boxes a package when:

- it's a package manager, a frontend for one, or a distro config tool (dnfdragora, synaptic, yast, mintupdate…)
- it depends on package-manager internals (libdnf, libzypp, libapt-pkg, python3-apt…)
- it installs system services or hooks (systemd units, udev rules, PAM, polkit helpers…)
- it would overwrite files your distro owns

If your own distro packages the same system tool (like flatpak, podman or cron), gurt installs **your distro's version** instead of boxing it, since that's always better. Kernels, bootloaders and init systems are **refused**, because those have to come from your own distro. If you already have a package from your distro, gurt just tells you. `--box` forces a box, and `--no-box` turns auto-boxing off.

```sh
gurt install --box dnf/dnfdragora      # real Fedora, in a container
gurt install --box apt/synaptic        # real Debian
gurt install --box zypper/yast2        # real openSUSE
```

gurt installs podman + [distrobox](https://distrobox.it) if you need them, creates the box (`gurt-fedora`, `gurt-debian`, `gurt-opensuse`, `gurt-arch`), installs with the **real** package manager inside it, and puts the app in your menu and its commands in `~/.local/bin`. `gurt upgrade` updates the boxes, and `gurt remove` cleans up the exports too.

Things inside a box manage **the box**, not your host. dnfdragora in `gurt-fedora` manages Fedora packages inside that box, and your Arch/Mint system stays untouched 🛡️

### Got a `.deb` or `.rpm` file? Just install it 📥

(For AppImages, tarballs, `.exe`s, `.dmg`s and more, see [`gurt outsource`](#outsource-any-file-you-downloaded-).)

```sh
gurt install ./google-chrome-stable_current_amd64.deb   # on Fedora, Arch, openSUSE, whatever
gurt install ~/Downloads/some-app.rpm                   # on Debian/Ubuntu/Mint
gurt install ./thing-1.0-1-x86_64.pkg.tar.zst           # Arch packages too
gurt install ./thing-1.0-1-1-x86_64.stone               # AerynOS packages too (through moss, on AerynOS)
gurt install https://example.com/app.deb                # urls work
```

gurt reads the name, version and deps out of the file, repacks it and installs it **straight onto your system — no box**. It shows up as `file/<name>` (`gurt remove file/<name>`, `gurt info file/<name>`). Deps get resolved the same way as below: your system first, then your distro, then the distro the file was made for. If the file is already your distro's own kind (a `.deb` on Ubuntu, an `.rpm` on Fedora), gurt just hands it to your package manager. The same safety rails apply: it won't install something built for a different CPU, it refuses kernels/bootloaders/core system packages, and it never overwrites files your distro owns. To update one, install the newer file.

### How cross-distro deps work

When a foreign package needs something, gurt looks in this order:

1. **Does your system already have it?** It checks package names, commands and **shared libraries by soname**. For example, Debian's `libncurses6` counts as installed if `libncurses.so.6` is on your system, whatever your distro calls the package.
2. **Can your distro install it?** It translates the name through [`deps.map`](deps.map) and installs it with your own package manager.
3. **Otherwise it pulls the dep from the same foreign source.** For the AUR, it tries Arch's official repos first and then the AUR.

It **never** pulls another distro's glibc, systemd, bash, coreutils, package manager or other core stuff, because that would wreck your install 💀

### The honest part

Main GURT and `aur/` build from source, so they work pretty much everywhere. Binary sources (`apt/` `dnf/` `zypper/` `pacman/` `xbps/` `eopkg/`) are **vibes-based**. A binary built for a distro with a newer glibc than yours won't run.

gurt checks every binary after installing it and tells you if something is missing. If it says your glibc is too old, try the `aur/` version, which builds on your system.

Maintainer scripts (postinst, .install hooks) are **not** run.

## Tested in the wild ✅

| what | where | how |
|---|---|---|
| **Claude Desktop** (Debian/Ubuntu-only app) | Arch Linux + niri + DankMaterialShell | `gurt repo add claude-desktop apt https://downloads.claude.ai/claude-desktop/apt/stable stable main --key https://downloads.claude.ai/claude-desktop/key.asc` then `gurt install claude-desktop --repo claude-desktop` |

Got something working on a weird setup? PR it into this table 🙏

## Official-repo recipes 🔏

Some Main GURT packages aren't built by gurt at all. They point straight at the vendor's **official signed repo**, and the key fingerprint is pinned in the recipe:

```sh
gurt install claude-code      # Anthropic's apt repo
gurt install claude-desktop   # Anthropic's apt repo (Linux beta)
```

gurt adds the repo, refuses if the key's fingerprint doesn't match the pinned one, checks the repo signature, then installs. Updates come straight from the vendor with `gurt upgrade`.

To make one, write a GURTBUILD with `via_repo`, `via_type`, `via_url`, `via_suite`, `via_components`, `via_key` and `via_fingerprint` instead of a `package()` function. See [`packages/claude-desktop`](packages/claude-desktop/GURTBUILD).

**An app that ships its own `.flatpak` file** (a download link, not on Flathub) gets a recipe like this, one link per CPU, each with its sha256 (`sha256sum app.flatpak`):

```sh
pkgname=myapp
pkgver=1.2.0
pkgdesc="what it does"
url="https://example.org"
license="GPL-3.0-or-later"
arch=(x86_64 aarch64)
via_repo=bundle
via_type=flatpak_bundle
via_pkg=org.example.MyApp            # its Flatpak app id
via_url=https://example.org/MyApp-x86_64.flatpak
via_sum=<sha256 of that file>
via_url_aarch64=https://example.org/MyApp-aarch64.flatpak
via_sum_aarch64=<sha256 of that one>
```

`gurt install myapp` downloads the one for your CPU, refuses it if the sha256 doesn't match, and installs it with Flatpak (its runtime comes from Flathub). New version: bump `pkgver`, the links and the sums, and `gurt upgrade` reinstalls it. Just once, without a recipe: `gurt install https://example.org/MyApp.flatpak`.

## Add your own repos

PPAs, vendor apt repos, Fedora COPRs, custom pacman repos: add them once and install from them on **any** distro.

```sh
# an Ubuntu PPA (gurt finds the signing key itself)
gurt repo add ppa:fastfetch/stable

# any apt repo, with its signing key
gurt repo add claude apt https://downloads.claude.ai/claude-code/apt/stable stable main \
  --key https://downloads.claude.ai/keys/claude-code.asc
gurt install claude-code --repo claude

# rpm repos (Fedora, openSUSE, COPR…) and pacman repos work too
gurt repo add mycopr rpm 'https://download.copr.fedorainfracloud.org/results/owner/project/fedora-44-$arch' --key <key-url>
gurt repo add chaotic pacman 'https://cdn-mirror.chaotic.cx/$repo/$arch' chaotic-aur

gurt repo list            # everything gurt knows about
gurt repo remove claude
```

- 🔏 **With `--key`:** gurt checks the repo's GPG signature (apt `InRelease`, rpm `repomd.xml.asc`) and makes sure the package index matches it. A bad signature or a tampered index gets refused, and the repo isn't added. Pacman repo signatures aren't checked yet
- ⚠️ **Without a key:** packages are still checked against the repo's own checksums, but gurt warns you that the index itself isn't signature-verified
- 🧩 **Deps:** anything a custom repo's package needs but doesn't ship gets pulled from its parent distro. A PPA's missing libs come from Ubuntu/Debian, for example
- Repo files live in `~/.config/gurt/repos.d/` (or `/etc/gurt/repos.d/` for everyone on the machine)

## Accounts 👤

Your **GitHub account is your GURT account**. There are no new passwords, and GURT never sees your login.

- **Profiles:** every maintainer gets a page at `gurtproject.org/?u=<github-username>` with their packages. The `maintainer=` field in a recipe is a GitHub username
- **Votes 👍 + comments 💬:** every package has them. You sign in with GitHub through [giscus](https://giscus.app), and everything is stored in this repo's GitHub Discussions
- **🚩 Flag out of date:** opens a pre-filled GitHub issue

**Maintaining packages 🛠️**
- Every package popup on the site has a **✏️ edit this package** button, which opens its GURTBUILD in GitHub's editor. Non-owners automatically get a fork + pull request
- `.github/CODEOWNERS` is generated from each recipe's `maintainer=`, so any PR touching a package **automatically asks its maintainer to review**. The repo owner can always approve too
- To make a maintainer's approval **required**: repo → Settings → Branches → add a rule for `main` → ✅ *Require a pull request* + ✅ *Require review from Code Owners*. Maintainers need to be repo collaborators for GitHub to count them

**Turning on votes + comments (one-time, repo owner):**
1. Repo → **Settings** → **General** → **Features**, then check **Discussions**
2. **Discussions** tab → add a category called **Packages** (type: *Announcement*, so only giscus creates threads)
3. Install the giscus app on this repo: <https://github.com/apps/giscus>
4. On <https://giscus.app>, enter `clrealy/GURT` and pick the **Packages** category. Copy the `data-category-id` into `GISCUS.categoryId` in `site/index.html`

## Install 🧙

**Download the GURT Setup Wizard** from the [latest release](https://github.com/clrealy/GURT/releases/latest) and open it:

| your system | file |
|---|---|
| Windows | `GURTSetupWizard.exe` |
| Debian, Ubuntu, Mint, Pop!_OS… | `GURTSetupWizard.deb` |
| Fedora, openSUSE, RHEL… | `GURTSetupWizard.rpm` |
| Arch, CachyOS, Manjaro… | `GURTSetupWizard.pkg.tar.zst` |
| Alpine · Void · Solus | `GURTSetupWizard.apk` · `.xbps` · `.eopkg` |
| AerynOS | `GURTSetupWizard.stone` (`gurt install ./GURTSetupWizard.stone` from an install.sh gurt, or put it in a local moss repo) |
| macOS | `GURT-macos.pkg` (double-click: GURT, Grape and the `gurt` command) |

On Linux, your software center installs it like any other app. Then open **GURT Setup Wizard** from your app menu (it also opens by itself at your next login). It's its own app, separate from GURT, and walks you through the rest: a system check, where apps come from, your look, a few starter apps (or 📥 import your list from your old PC), and update alerts. GURT made these files itself with `gurt convert`.

The setup wizard comes first: until you've finished it, opening GURT opens the wizard, and finishing it opens GURT. Closing it halfway doesn't count, so it comes back next time. In a terminal, `gurt` runs the wizard before your first command too (in the terminal when there's no desktop). Scripts, pipes, `-y`, root and GURTd are never stopped; `GURT_NO_WIZARD=1` skips it.

`gurt setup` opens the wizard again anytime (`gurt setup --terminal` asks the same questions right in the terminal, and 🎨 → 🧙 setup wizard in GURT opens it too). Picked apps on the website's 🧰 Build your setup? Hit 📄 save as a list, then 📥 import it in the wizard.

**Updates:** the GURTSetupWizard `.deb` and `.rpm` add the GURT repo (`gurtproject.org/repo`), so new versions of GURT come with your normal system updates: `sudo apt upgrade`, `sudo zypper up` / `dup`, `sudo dnf upgrade`. On Arch, add it to `/etc/pacman.conf` yourself, as below. `gurt self-update` tells you the right command.

**Uninstall:** `gurt uninstall`. It saves your app list to `~/gurt-apps-<date>.txt`, asks whether to remove the apps gurt installed too, then takes gurt off (through your package manager if you used a GURTSetupWizard package). `gurt uninstall <app>` still just removes that app.

Making the installers yourself: `tools/make-setup-wizard.sh` (Linux packages) and `tools/win/build-exe.sh` (the `.exe`, needs `nsis`). Pushing a `v*` tag makes a GitHub release with all of them attached (`.github/workflows/release.yml`). Add a `GURT_SIGNING_KEY` secret and they're all signed with the same key every release.

You need `bash`, `git`, GNU `tar`, and `curl` or `wget`. The foreign sources also need:

- `python3` for AUR search and rpm repos
- `zstd` for Fedora, openSUSE and Arch
- `ar` or `bsdtar` for `.deb` files

`gurt doctor` shows which sources are ready on your system.

### On Windows 🪟

On Windows 10 / 11 your apps live in **WSL** (Linux inside Windows), and their windows open right on your desktop (WSLg). Run `GURTSetupWizard.exe` from the [latest release](https://github.com/clrealy/GURT/releases/latest) (no admin needed), or in PowerShell: `irm https://raw.githubusercontent.com/clrealy/GURT/main/install.ps1 | iex`.

- **`gurt` in PowerShell or cmd runs Linux gurt inside WSL**, every command of it: `gurt install firefox`, `apt/cowsay`, `aur/yay`, `flatpak/…`, `gurt list`, `upgrade`, `convert`, the lottery. Their apps show up in your Start menu.
- **No WSL yet?** The first `gurt install` offers to set up WSL + Ubuntu (Windows asks for admin once and might want a reboot), then installs gurt in there. From GURT's app too.
- **GURT's app is a Windows program**, with every skin (the Windows 11, XP and 95 skins in their real fonts 🪟). It reads gurt's files in WSL through `\\wsl$`, and when sudo in WSL wants your Linux password, a Windows password box asks.
- Want a different WSL distro than your default? Set `GURT_WSL_DISTRO=Debian`.
- Apps gurt installed with winget, scoop or Chocolatey before (gurt 1.5.0) stay where they are: update or remove them with those, or in Settings → Apps.

### On macOS 🍎

**Apple Silicon:** get [Homebrew](https://brew.sh) first (gurt's command runs on its bash and GNU tools). Then either:

- **double-click `GURT-macos.pkg`** from the [latest release](https://github.com/clrealy/GURT/releases/latest): GURT.app and Grape.app go in /Applications and `gurt` in /usr/local/bin (macOS asks for your password once), or
- in Terminal, `curl -fsSL https://gurtproject.org/install.sh | sh`: `gurt` next to Homebrew's commands and both apps in ~/Applications, no sudo.

**Intel Macs:** Homebrew's installer refuses them now, so gurt uses [MacPorts](https://www.macports.org) there. In Terminal, `curl -fsSL https://gurtproject.org/install.sh | sh` sets it all up: MacPorts if you don't have it (its signed installer), gurt in /usr/local/bin and both apps in ~/Applications. It asks for your password.

- Mac apps (`gurt install firefox`) come straight from their makers: gurt reads Homebrew's public cask list for the download and its sha256, checks it, and puts the app in Applications. An app you put there yourself is never replaced. `gurt upgrade` and `gurt remove` work on them too.
- Command-line tools come from MacPorts: `gurt install port/<name>`, or just the name.
- Grape can't build apps natively there (it needs Homebrew's libraries), so Linux apps go in the Linux VM: `gurt grape setup` (or the button in Grape) sets it up, then `gurt grape install <app>`.

- `gurt install firefox` gets the Mac app: a Homebrew cask first, then a formula (command-line tools), then the Mac App Store when a recipe names one (`mac_mas=<id>`, needs [mas](https://github.com/mas-cli/mas) and you signed in). Main GURT's Flathub recipes find their Mac version on their own (org.gimp.GIMP is the `gimp` cask); recipes can pin it with `mac_cask=` / `mac_brew=`, or say `mac=no`.
- **Apps that only exist for Linux** go to Grape 🍇 (below): it builds them from source as real Mac apps. `aur/`, `apt/`… go in gurt's Linux VM ([Lima](https://lima-vm.io), Debian, with Linux gurt inside), which gurt sets up the first time you ask for one, in Terminal (it's a few GB, so it asks first). `gurt vm <anything>` runs Linux gurt in it.
- `gurt list`, `remove`, `search`, `info`, `update`, `upgrade` (all of Homebrew, App Store apps and the VM) and `pack` work on all of it.
- gurt runs on macOS's own bash too: it hands itself to Homebrew's bash 5 with GNU's tools (install.sh gets them).
- `.pkg` installers you downloaded: `gurt install ./Thing.pkg` runs macOS's own installer and remembers it as `pkg/<id>`, so `gurt remove` takes every file back out.
- GURT's apps aren't notarized (that needs a paid Apple account). install.sh and `gurt gui` download them so macOS opens them right away; if you downloaded GURT-macos.pkg or .zip in a browser and macOS refuses, right-click → Open the first time.

### Grape 🍇: Linux apps, running natively on your Mac

Mac and Linux are both Unix-like, and GTK, GLib and libadwaita run natively on macOS. So Grape doesn't emulate anything: it **builds the Linux app from source as a real Mac app**. Every Flathub app publishes its full build recipe (its manifest: each library it needs and the app itself, with sources, checksums and build system). Grape follows that recipe on your Mac, with Homebrew standing in for the Flatpak runtime.

```sh
gurt grape install gnome-text-editor          # a Main GURT app with a Flathub recipe
gurt grape install flatpak/org.gnome.Calculator   # any Flathub app id
gurt grape                                    # Grape's window: your Linux apps, search, open, remove
```

- What you get is a `.app` in `~/Applications/Grape` with the app's own icon, name and Dock entry. It uses Mac windows (GTK's macOS backend), not XQuartz, and runs without a VM. It shows up in Launchpad and Spotlight.
- Every download's sha256 from the recipe is checked, git sources have to be at the commit it pins, and patches from the app's Flathub repo (and `flathub/shared-modules`) are applied. A library a module can't find gets installed from Homebrew, and the module is built again.
- meson, cmake, autotools, qmake and `simple` build commands work. `/app` becomes the app's own folder (`~/.local/share/gurt/grape/native/<id>`), and Python apps use Homebrew's Python with PyGObject.
- **Can't be native?** KDE apps (KDE Frameworks aren't on Homebrew yet), Electron apps that ship Linux builds of Electron, and apps that need Linux-only libraries (Wayland, systemd, PipeWire…) go in gurt's Linux VM, if you say yes. Their windows show up through XQuartz, and each one gets a `.app` in `~/Applications/Grape` too. `gurt grape setup --vm` sets the VM up ahead of time.
- `gurt install <app>` on a Mac tries Homebrew and the App Store first. A Linux-only app goes to Grape, and `flatpak/<id>` always does.
- `gurt upgrade` (or `gurt grape upgrade`) rebuilds a native app when its Flathub recipe changes.
- The first build of a GNOME app takes a while: Homebrew installs GTK 4 and libadwaita once, then the app's own libraries build. Building can still fail on a Mac where the recipe assumes Linux. When it does, Grape says which module failed and why, and the build log is in `~/.local/share/gurt/grape/logs/`.

### FreeBSD, OpenBSD, NetBSD 😈

gurt runs on the BSDs too, with each one's own package manager: **pkg** on FreeBSD, GhostBSD and DragonFly, **pkg_add** on OpenBSD (doas works), **pkgin** on NetBSD. Install it with `fetch -o - https://gurtproject.org/install.sh | sh` (FreeBSD; `ftp -o -` on OpenBSD and NetBSD), as root or with sudo / doas. install.sh gets bash, GNU's tools, git, curl and python3 from your BSD's packages first (on NetBSD it sets up pkgin if you don't have it).

- **`gurt install <app>`** gets your BSD's own package of it first, even for a Main GURT recipe (most of those are made for Linux). `native_pkg=` / `native_pkg_add=` / `native_pkgin=` in a recipe name it when it's called something else; `gurt native off` turns that off.
- **Linux apps on FreeBSD** run through FreeBSD's Linux layer (the "Linuxulator"). `gurt install apt/<app>` (or `dnf/`, `pacman/`, `aur/`, a `.deb` or `.rpm` file, a Main GURT recipe that ships a Linux program) puts it in `/compat/linux`, links its commands into `/usr/local/bin` and its app menu entry into `/usr/local/share/applications`, and gets its deps from the same Linux repo, never from pkg (FreeBSD's libraries don't fit a Linux program). The first one turns the Linux layer on (`linux_enable=YES`, Rocky Linux 9's userland from `linux_base-rl9`), after asking.
- **OpenBSD and NetBSD** have no Linux layer (anymore), so Linux packages are refused there, with a pointer to building it from source: Main GURT recipes, pip / npm / cargo apps and `gurt outsource <git url>` build on your BSD.
- **Flatpak, Snap, Homebrew, nix, AppImages, Waydroid and boxes** are Linux-only. gurt says so, and GURT's app and the setup wizard don't offer them there.
- **`gurt upgrade`** runs `freebsd-update fetch install` + `pkg upgrade` (FreeBSD), `syspatch` + `pkg_add -u` (OpenBSD) or `pkgin full-upgrade` (NetBSD), then updates what gurt installed. **Hotwyr** wraps `pkg`, `pkg_add` and `pkgin` like apt or pacman.
- gurt never touches your base system: everything outside `/usr/local` (and `/usr/pkg`, pkgsrc's) is your BSD's, and files a package owns there are its.
- **GURT's app** gets built on your BSD the first time you run `gurt gui` (it needs Rust: `pkg install rust`, `pkg_add rust`, `pkgin install rust`).
- Under the hood: gurt runs on pkg's bash with GNU's tools from your BSD's packages (they're called `gsed`, `gtar`… there, so gurt links the plain names in `~/.cache/gurt/gnubin`), and `uname -m` says `x86_64` / `aarch64` like Linux, so Linux repos hand gurt the right packages.

### NixOS ❄️

NixOS has no `/usr/lib` and no `/lib64/ld-linux…`, so other distros' programs don't run on it as they are. gurt works with that:

**Install it with the flake** (gurt, GURT's app built by Nix, and everything gurt calls):

```nix
# flake.nix of your NixOS config
inputs.gurt.url = "github:clrealy/GURT";
inputs.gurt.inputs.nixpkgs.follows = "nixpkgs";

# in nixosSystem { modules = [ … ]; }
gurt.nixosModules.default
{
  programs.gurt.enable = true;      # programs.gurt.flatpak = false; skips turning Flatpak on
  programs.gurt.apps = [ "sober" "discord" "apt/htop" "aur/yay" ];
}
```

`programs.gurt.apps` is your app list, kept by gurt: `nixos-rebuild switch` installs what's new on it and **removes what you took off it** (anything `gurt install` takes: Main GURT names, `apt/`, `dnf/`, `aur/`, `flatpak/`, `gh/` …). They're system-wide (Flatpak's system installation, gurt's own nix profile in `/nix/var/nix/profiles/gurt`, `/opt/gurt`, the Ponds), installed right after the switch by the `gurt-apps` service (`journalctl -u gurt-apps`). Apps you installed yourself stay yours until you list them; a listed app can only leave through the list (`gurt remove` tells you so). `gurt upgrade` updates them with everything else.

Then `sudo nixos-rebuild switch`, and GURT is in your app menu. The module puts `/opt/gurt` on your PATH and app menu and turns on Flatpak (for Flathub apps). Updates come with `nix flake update` + `nixos-rebuild switch` (`gurt self-update` says so). Without a NixOS config: `nix profile install github:clrealy/GURT`, or try it with `nix run github:clrealy/GURT -- search firefox`. It's a flake for any distro with Nix, and macOS too (gurt itself; GURT's app is Linux-only there). On a distro other than NixOS, `gurt gui` uses the release's app (Nix's own looks for graphics drivers where NixOS keeps them).

- **nixpkgs first.** `gurt install firefox` (any Main GURT app) gets nixpkgs' package into your nix profile, as you, no sudo, and `gurt list` / `remove` / `upgrade` handle it like everything else. A recipe can name its nixpkgs package with `native_nixos=` (or `native=no`). `nix/<attr>` picks any nixpkgs package.
- **AppImages run through `appimage-run`** (nixpkgs' runner, which gives an AppImage the normal distro layout it expects). gurt gets appimage-run into your profile the first time, so `gurt install ./Some.AppImage`, `appimage/…` and `gh/…` apps (which prefer the AppImage on NixOS) just run. No config change, no rebuild.
- **Flatpak, boxes and Waydroid** need a system service, so gurt tells you the line to add to `/etc/nixos/configuration.nix` (`services.flatpak.enable = true;` and so on) and to run `sudo nixos-rebuild switch`.
- **Other distros' apps go in a [Pond](#pond--a-little-linux-for-other-distros-apps) 🦆** by themselves: `gurt install dnf/<app>` on NixOS just works, with Fedora's own libraries, and so do `aur/` apps and `.deb` / `.rpm` files. Only Gentoo's packages can't.
- **Hotwyr** wraps `nixos-rebuild` too: put something in `configuration.nix` that nixpkgs doesn't have (`pkgs.yay`), and when the rebuild stops on it, gurt says "NixOS doesn't have yay, but gurt does: aur/yay", where it is (file:line), and the `programs.gurt.apps` line to put instead.
- **Hotwyr** wraps nix: `nix profile install nixpkgs#yay`, `nix-env -iA nixpkgs.yay` or `nix shell nixpkgs#yay` that nixpkgs doesn't have → gurt offers `aur/yay` (in a Pond); `nix search` shows gurt's results too. With the flake: `programs.gurt.hotwyr = true;` (a home-manager shell config is read-only, so `gurt hotwyr on` tells you that line instead).
- **`gurt upgrade`** runs `nixos-rebuild switch --upgrade` (or `nix flake update` + `nixos-rebuild switch` when `/etc/nixos/flake.nix` is there), then your nix profile and everything gurt installed.
- **GURT's app** gets nixpkgs' loader and window libraries patched into a copy of it, once per version (patchelf, like nixpkgs' autoPatchelf), so `gurt gui` opens on NixOS too. No `paplay` / `pw-cat` / `aplay` on your PATH (a stock NixOS has none)? gurt gets the one that fits your sound server from nixpkgs, just for the app, so its sounds and music play.
- gurt and what it installs outside nixpkgs live in `/opt/gurt` (not `/usr/local`: appimage-run gives apps a `/usr` of their own, which would hide it). install.sh adds it to your PATH and app menu (a marked block in `/etc/profile.local`, plus environment.d; the flake's module does it the NixOS way instead). No git yet? `nix-shell -p git curl --run 'sh install.sh'`.

### Bell 🔔

Bell is its own distro, and gurt is its package manager. Its base is GURT's `sys/` (kernel, glibc, coreutils, bash, systemd, grub …), and everything else comes from **Bell's repo, which GURT hosts**: recipes in [`bell/`](bell/), built by CI, each package signed with GURT's release key (`sys/release-key.gpg`) and released on GitHub (`bell-<name>-<version>-<rel>`), with signed package lists on the `bell-repo` release (`bell-x86_64.tsv`, `bell-aarch64.tsv`, `bell-any.tsv`). gurt checks the list's signature on every sync and every package's sha256 against it; anything off is refused.

- `gurt install bell/<name>` (or a name a package provides), `gurt search`, `gurt upgrade`: all from Bell's repo.
- **Other distros' apps** (`apt/…`, `dnf/…`, `aur/…`, a .deb or .rpm) go straight onto Bell, like on any distro: each library they need comes from Bell's repo when it has it (Debian's `libfoo1`, Fedora's `foo-libs` → Bell's `foo`), and only what Bell's repo doesn't have yet comes from the app's own distro. Want one kept apart anyway? `--pond` puts it in a [Pond](#pond--a-little-linux-for-other-distros-apps).
- **Desktops:** `gurt de install kde` installs Plasma from Bell's repo (`plasma-desktop konsole dolphin`), then sets it up: login-screen users, sysusers + tmpfiles, GLib schemas, icon caches, menus, fonts, ldconfig. No login screen yet? It offers one and turns it on. `gurt de remove kde` takes it back out. More desktops land as Bell's repo grows.
- **Bell's base is safe:** every file on disk that no gurt package put there counts as Bell's. gurt never overwrites one, and a dependency whose files are already there is Bell's own copy, so gurt uses that.
- **On other distros too:** `gurt install bell/jq` puts it in the GURT Pond, a little Linux made only of what GURT hosts (its own C library, bash and coreutils from `sys/`). There's a whole toolchain in it: `gurt install bell/gcc bell/make`, then `gurt pond run bell make`. Basic tools your system has too (sed, tar, gcc …) stay in the Pond instead of taking over yours. Recipes are in [`bell/`](bell/), built in dependency order with `tools/bell-build.sh <out dir>`, which fails any package that needs a library GURT doesn't host.
- Another mirror of Bell's repo: `BELL_REPO=https://…` in `/etc/gurt.conf` (it's still checked against GURT's key).

### Standalone 🧱: gurt without your package manager

```sh
gurt standalone on            # or: on fedora / arch / opensuse (whose tools gurt uses for itself, Debian's by default)
gurt install apt/gimp dnf/htop pip/black
gurt standalone off
```

gurt is its own package manager then: apt, dnf, pacman & co. on your computer are never asked for anything. It reads the distros' package lists, works out the dependencies and unpacks everything itself, into [Ponds](#pond--a-little-linux-for-other-distros-apps), glibc included. No system files change, and it works the same on every distro.

- **No package manager at all?** It turns on by itself. What has to be there: bash, coreutils, sed, grep, awk, find, tar, gzip, xz (GNU's) and curl or wget.
- **gurt's own tools** (bubblewrap, zstd, gpgv …) come from the Pond too.
- **Building from source:** a Main GURT recipe that needs a compiler or libraries you don't have gets them, and is built and kept in the Pond. Same for pip/ npm/ cargo/ with no python, node or rust here.
- **Flathub apps** need flatpak. When it isn't there, gurt installs Debian's package of the same name, if it has one.
- **Not in standalone:** `obs/` (it adds a repo to your package manager), and `gurt de install`, because a desktop is part of your system and comes from its package manager.
- `gurt upgrade` updates what gurt installed. Your system's own updates: `gurt sysup`.
- It takes more disk: the libraries are a second copy (about 100 MB to start with).

### Pond 🦆: a little Linux for other distros' apps

A Pond is a whole distro's userland in a folder, `/var/lib/pond/<source>` (`dnf` is Fedora, `apt` Debian/Ubuntu, `pacman` Arch, `zypper` openSUSE, `xbps` Void, `apk` Alpine, `eopkg` Solus). Not a VM and not a container you log into: an app in a Pond gets **everything it needs from that distro** (glibc too), and **everything else is yours**: your home folder, other disks, your screen (Wayland / X11), sound, the GPU, the network, your fonts and your language. It's in your app menu and on your PATH like any other app.

- On NixOS it's automatic: `gurt install dnf/hello` puts Fedora's `hello` in the Fedora Pond.
- Anywhere else, ask for it: `gurt install --pond dnf/<app>`. A Pond never touches your distro's files, so a Fedora app's libraries can't fight your Arch ones. Once an app is in a Pond, its updates go there too.
- `gurt pond` lists your Ponds and their apps, `gurt pond shell fedora` opens a shell in one (its programs, your files), `gurt pond run fedora <command>` runs one thing, `gurt pond remove fedora` deletes a whole Pond. `gurt remove <app>` takes an app out of its Pond, `gurt upgrade` updates what's inside every Pond.
- **AUR apps** build inside the Arch Pond, with Arch's gcc and libraries (gurt brings Arch's build tools into the Pond the first time), so `gurt install aur/<app>` works on NixOS and on any distro with `--pond`.
- **Package files** go in the Pond of the distro they were made for: a `.deb` in Debian's, an `.rpm` in Fedora's (openSUSE's when the file says it's openSUSE's, or pick one: `--pond=opensuse`), `.pkg.tar.zst` in Arch's. Their deps come from that distro.
- `gurt remove` takes the deps an app brought into its Pond with it, when nothing else there needs them. The Pond's base and build tools stay.
- Each Pond starts with that distro's shell, basic commands, a font and certificates (apps' launch scripts and HTTPS need them). Apps run through bubblewrap (gurt gets it from your distro, or nixpkgs on NixOS), as you, with no extra rights. An app's own options go straight to it (`jq -r …`).

### Linux From Scratch 🐧

LFS has no package manager on purpose, so gurt fills in: it spots LFS (`/etc/lfs-release`) and handles deps itself.

- **Deps with a Main GURT recipe** get built from source right there (`gurt install btop` builds btop like any recipe).
- **Python modules** (`python3-yaml`…) go through pip, the way BLFS does it.
- **Anything else** gurt can't build, it names and points you at its BLFS page. Build it, then run the same command again (or `--nodeps` if you know you have it).
- **"Is it installed?"** has no package database to ask, so gurt looks for the program, the library (`ldconfig`), a pkg-config module or the python module. The LFS book's own base (kernel headers, glibc, gcc) always counts.
- **`gurt sysup`** points you at the LFS + BLFS advisories, since LFS updates by rebuilding. Everything gurt installed still updates with `gurt upgrade`.

Before you start, build `git`, `curl` (or `wget`) and `sudo` from BLFS. Then download [install.sh](https://gurtproject.org/install.sh) and run `sh install.sh`.

### Gentoo 🐧

gurt runs on Gentoo like on any distro: `curl -fsSL https://gurtproject.org/install.sh | sh` (there's no ebuild for it yet).

- **Portage is your package manager** for everything gurt knows: deps, `gurt utils`, `gurt sysup` (`emaint sync` + `emerge -uDN @world`), `gurt remove` (`emerge --deselect` + `--depclean`, so nothing another package needs goes), and native first (`gurt install gimp` emerges `media-gfx/gimp` instead of the Flathub build). Bare names become `category/name` for you.
- **Fast:** gurt reads `/var/db/pkg` and `/var/db/repos` directly to see what's installed and what your repos have, so it never waits on `equery`.
- **`gurt hogs --all`, `gurt dupes`, `gurt why` and `gurt hogs junk`** (old distfiles, through `eclean-dist` if you have gentoolkit) know your Portage packages too.
- **Hotwyr** wraps `emerge`: `sudo emerge -av yay` can't find it → gurt offers aur/yay; `emerge -s` shows gurt's results too; `emerge -uDN @world` updates what gurt installed after.
- Heads up: anything from your own repos compiles unless you've set up the [binary package host](https://wiki.gentoo.org/wiki/Gentoo_Binary_Host_Quickstart), so a big app can take a while. Other distros' packages and Flathub apps install prebuilt.

### icontd

icontd is Arch-based (`ID=icontd`, `ID_LIKE=arch` in /etc/os-release), so gurt uses pacman there. What's different:

- **pacman and gurt live in `/usr/lib/icontd/bin`, off PATH.** gurt finds pacman as `$PACMAN`, then `/usr/lib/icontd/bin/pacman`, then `pacman` on PATH, and always runs it by its full path (sudo too). gurt runs fine by its full path, and `gurt self-update` replaces the gurt that's running, wherever it is.
- **Installing it:** `arch-chroot /mnt bash -c "curl -fsSL https://gurtproject.org/install.sh | sh"` puts gurt in `/usr/bin/gurt` (icontd moves it), its files in `/usr/share/gurt` and the app in `/usr/lib/gurt`. It asks nothing, starts no services and needs no session.
- **From scripts:** with no terminal on stdin, gurt says yes to everything (same as `-y` / `--yes`), shows no colors and never pages. Any failure exits non-zero, including a failed system update inside `gurt upgrade`.
- **Commands to rely on:** `gurt install <pkg>`, `gurt remove <pkg>`, `gurt update` (what's waiting), `gurt upgrade` (installs it), and `gurt list --installed`: one name per line, exactly what `gurt remove` takes (`firefox`, `aur/yay`, `flatpak/org.gimp.GIMP`).
- **GURT's app:** installs, removes and updates run as `pkexec /usr/lib/icontd/bin/gurt …` (icontd's polkit rule asks for the password). Browsing and search never ask: Main GURT's list comes from gurtproject.org/packages.json (cached for when you're offline). Since those jobs run as root, Flathub apps from the app install system-wide. AUR/source builds and pip/npm/cargo apps never run as root, so the app tells you to install those from a terminal (`gurt install aur/yay`).  also I made icontd btw

### AerynOS 🌌

gurt runs on AerynOS: `curl -fsSL https://gurtproject.org/install.sh | sh`.

- **moss is your package manager** for deps, `gurt utils`, `gurt remove` and native first (`moss pkg add` / `pkg remove`, and providers like `binary(gcc)` or `pkgconfig(gtk4)` for build deps). `gurt sysup` runs `moss sync --update`, so every system update is a new moss state you can boot back to.
- **Everything gurt installs lives in /opt/gurt**, gurt itself too. moss swaps in a whole new /usr on every install and update (/usr/local included), so anything else in there would vanish. Other distros' packages get moved over when they install: `/usr/bin/x` becomes `/opt/gurt/bin/x`, and their app menu entries, symlinks and libraries follow. gurt puts /opt/gurt on your PATH, library path and app menu (`/etc/profile.d`, `/etc/ld.so.conf.d`, `/etc/environment.d`), so open a new terminal (or log in again for the menu) after the first one.
- A package that hooks into the system (services, udev rules, PAM) goes in a box instead (`--box`), since those only work from /usr.
- Heads up: an app with /usr paths baked into it might not find its files from /opt/gurt. Flathub, AppImage and `gh/` apps don't care, so they're the safest picks on AerynOS.
- **`.stone` files** (AerynOS's own packages) install through moss: moss only installs from a repository, so gurt keeps a local one (`/var/lib/gurt/moss-local`, repo `gurt-local`), indexes the file there and has moss add it by name. `gurt convert <any package> stone` makes them (below).

### GoboLinux 🐟

gurt runs on GoboLinux too: `curl -fsSL https://gurtproject.org/install.sh | sh`.

- **GoboLinux's own tools do your distro's part:** deps and `gurt utils` use `InstallPackage` when there's a binary package and `Compile` (its recipes) when there isn't, `gurt remove` runs `RemoveProgram`, and `gurt sysup` runs `UpdateRecipes` and then installs what `SuggestUpdates` says is newer.
- **Your /Programs are safe:** files in /usr (/System/Index) that link into `/Programs/<Name>/` belong to GoboLinux, and gurt never writes over them. `gurt why`, `gurt hogs --all`, `gurt dupes` and the junk cleaner (Compile's old source archives) know your programs.
- Program names are GoboLinux's (`Curl`, `GCC`), and case doesn't matter: `gurt utils` finds `curl` as `Curl`.

### ChromeOS 💻

Two ways, and gurt knows which one it's in.

**In Linux on ChromeOS** (the Linux development environment, Crostini). Turn it on in Settings → About ChromeOS → Developers, download `GURTSetupWizard.deb`, open it in Files and hit **Install with Linux**. It's Debian underneath, so everything works, plus:

- apps land in the ChromeOS launcher (flatpaks too: gurt tells ChromeOS where to find them)
- Android apps (`gurt install android/<app>`) go into your Chromebook's own Android over adb, not Waydroid. Turn on Settings → Linux → Develop Android apps once
- GURTd watches ChromeOS's Downloads once you share it with Linux (Files → right-click Downloads → Share with Linux)
- `gurt de` and the app's Desktops tab sit out: ChromeOS is your desktop

**On ChromeOS itself** (developer mode, or Brunch on a regular PC) with [Chromebrew](https://chromebrew.github.io). ChromeOS won't run a script file from your home folder (`Refusing to exec … from noexec mount`), so pipe it into bash, in the shell:

```sh
curl -fsSL https://gurtproject.org/install.sh | bash
```

No git needed (it grabs a tarball when git's missing). Then:

- everything lives in `/usr/local`, the one place ChromeOS lets you write and run things: gurt itself, its database (`/usr/local/var/lib/gurt`), its cache and temp files (`/usr/local/var/cache/gurt`, `/usr/local/tmp/gurt`) and every app. No sudo
- Chromebrew is the package manager: deps come from `crew`, `gurt install crew/<pkg>` and `gurt search crew/<term>` work, `gurt sysup` runs `crew update` + `crew upgrade`
- other distros' packages work: `gurt install ./thing.deb` (or .rpm, .pkg.tar.zst…) moves its `/usr`, `/etc` and `/opt` files under `/usr/local` and fixes its menu entry
- flatpak, snap and Waydroid need a real Linux, so for those gurt points you at Linux on ChromeOS
- `gurt gui` prints a link to open in Chrome, and `gurt gurtd on` runs until you restart (ChromeOS doesn't start your stuff at login)

## The base system: `sys/` 🧱

`sys/` is a separate tree of the packages a Linux system is made of, built by GURT straight from upstream: no distro in between. They only install when you ask for `sys/<name>` (a bare `gurt install glibc` never touches them), and on a distro whose package manager already owns those files gurt stops, same as always. They're for systems with no package manager owning the base (Linux From Scratch style).

| package | from | |
|---|---|---|
| `sys/linux-gurt` | kernel.org | `uname -r` says `<version>-gurt`. `sys/linux-gurt:lts` and `sys/linux-gurt:mainline` are the newest longterm and Linus' newest (rc included), side by side as `linux-gurt-lts` / `linux-gurt-mainline` |
| `sys/glibc` | ftp.gnu.org | laid out like Debian / Ubuntu (`/usr/lib/<arch>-linux-gnu`) |
| `sys/coreutils` `sys/bash` `sys/grub` | ftp.gnu.org | bash with every official patch |
| `sys/util-linux` | kernel.org | login / su / chsh are left to your PAM setup |
| `sys/systemd` | github.com/systemd | |

```sh
gurt search sys/                  # what's there
gurt install sys/linux-gurt:lts   # the longterm kernel
gurt install --build sys/bash     # compile it here even when there's a prebuilt one
```

- **Every download is checked.** Versions and sha256s are pinned in the recipes, and each upstream signature (GNU's `.sig`, kernel.org's `.sign` over the `.tar`) has to come from a key in the recipe's `validpgpkeys` (shipped in `sys/<name>/keys/`). systemd doesn't sign its releases, so its tarball's sha256 is the check.
- **Prebuilt or from source.** GURT builds each one for x86_64 and aarch64 and signs it with GURT's release key (`sys/release-key.gpg`). gurt installs a prebuilt one only when that signature checks out, a bad one stops the install, and with no prebuilt (or `--build`) gurt builds it from the recipe.
- **Core packages stay.** `linux-gurt`, `glibc` and `systemd` are `core=yes`: `gurt remove` won't, not even with `--force`. The one exception is a kernel you're not running while another one is installed.
- **glibc swaps in atomically.** A broken C library means nothing runs, bash included, so `gurt-sysswap` (static, inside the glibc package) runs programs with the new library before touching anything, swaps each file in with `rename(2)`, runs them again, and puts the old library back if any of that fails. gurt never installs an older glibc than yours.
- **A new kernel boots once first.** Its files all have new names, so the running kernel is never touched. gurt makes the initramfs (dracut, update-initramfs or mkinitcpio, when you have one), regenerates GRUB's menu (`GRUB_DEFAULT=saved`), and boots the new kernel once. When that boot gets all the way up, `gurt-kernel-ok.service` makes it the default. If it doesn't come up, restart and you're on the old one. Upgrades keep the kernel before it to fall back on. gurt never runs `grub-install`.
- **Your config stays yours.** A file in /etc you already have is kept, and the package's version lands next to it as `.gurt-new`. Files the old base system had (no package owns them) are backed up in `/var/lib/gurt/sys-backup/` before they're replaced.
- **They maintain themselves.** Every week the sys-update bot (`tools/sys-bump.py`) checks kernel.org, ftp.gnu.org and systemd's releases, checks the signatures, and opens a PR pinning the new versions. A signing key the recipe doesn't know yet is called out in bold for a human to check. Once it's merged, `sys-build` builds, signs and releases the prebuilt packages. `gurt upgrade` picks them up like everything else.

## Update your whole system 🐧

gurt isn't just an installer: `gurt upgrade` updates **everything**. First your system, using your distro's own package manager the right way, then everything gurt installed, then flatpaks + snaps.

| your distro | what `gurt upgrade` runs |
|---|---|
| Arch, CachyOS, EndeavourOS, Manjaro… | `pacman -Syu` |
| openSUSE Tumbleweed / Slowroll / MicroOS | `zypper refresh` + `zypper dup` (the rolling way) |
| openSUSE Leap | `zypper refresh` + `zypper update` |
| Debian, Ubuntu, Mint, Pop… | `apt-get update` + `apt-get full-upgrade` |
| Fedora, RHEL-likes | `dnf upgrade --refresh` |
| Fedora Atomic (Silverblue, Kinoite, Bazzite…) | `rpm-ostree upgrade` |
| Alpine | `apk upgrade -U` |
| Void | `xbps-install -Su` (xbps itself first) |
| Solus | `eopkg upgrade` |
| Gentoo | `emerge --sync` + `emerge -uDN @world` |
| GoboLinux | `UpdateRecipes`, then `InstallPackage` / `Compile` for what `SuggestUpdates` lists |
| AerynOS | `moss sync --update` (a new state you can boot back to) |
| NixOS | `nixos-rebuild switch --upgrade` (flakes: `nix flake update` + `nixos-rebuild switch`), a new generation you can boot back to |
| FreeBSD, GhostBSD, DragonFly | `freebsd-update fetch install` (FreeBSD releases) + `pkg upgrade` |
| OpenBSD | `syspatch` + `fw_update` + `pkg_add -u` |
| NetBSD | `pkgin update` + `pkgin full-upgrade` |

```sh
gurt update               # what's waiting (system + gurt + gurt itself), installs nothing
gurt upgrade             # system + everything gurt installed
gurt upgrade --no-system # only gurt's stuff
gurt sysup               # only the system
```

In the app, the Updates tab shows a 🐧 "your system" card with how many distro updates are waiting.

## GURTd: the background daemon 🐧

`gurt gurtd on` starts it (a systemd user service, or an autostart entry without systemd), and `gurt gurtd config` opens a little menu to change what it does. The app has the same settings: Updates → **GURTd**. Its log starts with "Linus sees you. Starting GURTd btw".

- **Keeps package lists fresh** every 3 hours, so searches and update checks are instant (`gurt update` skips the refresh when it just happened; `--force` refreshes anyway).
- **Checks for updates** every 6 hours and sends a notification. It replaces the old 6-hour alert timer.
- **Auto-update** (off unless you turn it on): updates your GURT apps by itself when that needs no password; flatpaks always can. Apps that need your password, and your system's own packages, wait for you, with a notification.
- **Watches Downloads**: a new .deb, .rpm, AppImage… gets an "Install with GURT?" notification.
- **GURT opens instantly**: the app's server stays running, so `gurt gui` just opens a window onto it. A tray icon too, where your desktop has AppIndicator.
- **Saver** (on by default): no update checks or auto-updates while you're on battery or a metered connection (a phone hotspot). They run as soon as you're plugged in or back on normal Wi-Fi.
- **Quiet hours** (`gurt gurtd quiet 22-8`): GURTd still checks and auto-updates, but its popups wait until quiet hours end. "Install with GURT?" for a fresh download still pops up, since you're clearly awake.

`gurt gurtd status` · `gurt gurtd log` · `gurt gurtd autoupdate|watch|fresh|saver on|off` · `gurt gurtd quiet 22-8|off` · `gurt gurtd off`

## Android apps: Waydroid 🤖

GURT runs Android apps in [Waydroid](https://waydro.id), a full Android in a container that shows its apps as normal windows. The store is [F-Droid](https://f-droid.org) only, so everything you install by name is free software, and Android itself is the plain LineageOS image without Google's apps. A closed-source .apk you got somewhere else still installs, after a heads-up and a "you sure?" (`gurt foss on` says no to those).

```sh
gurt search android/firefox          # search F-Droid (fdroid/ and waydroid/ work too)
gurt install android/fennec          # install by name or by package id (org.mozilla.fennec_fdroid)
gurt install ./NewPipe.apk           # a .apk you brought: on F-Droid = free software; not on it = closed source, gurt asks first
gurt android setup                   # just set up Waydroid (install it, download Android, start it)
gurt android fdroid                  # the F-Droid store app itself, inside Android
gurt android list · open · stop      # what's in Android · its full screen · stop it
gurt remove android/<package.id>     # gurt undo works on these too
```

The first time, gurt installs Waydroid from your distro (Debian/Ubuntu without it get Waydroid's own repo, Arch the AUR), downloads Android (about 1 GB, once) and starts it. Downloads from F-Droid are checked against F-Droid's sha256. A .apk file and Alpine's `.apk` packages share an extension; gurt tells them apart by what's inside. In the app: Setup → **Android apps**, or drop a .apk on the window. Waydroid needs a Wayland session.

## Mostly free software 🔓

Main GURT is mostly FOSS. An app's license decides: closed-source apps (proprietary, source-available like SSPL, or non-commercial-only) still install, but they're labeled **closed source**, come after the free ones in search, Discover and Build your setup, and `gurt install` tells you which free apps are like it:

```
$ gurt install discord
==> heads up: discord is closed source 🔒 · free ones like it: vesktop webcord
```

`gurt foss on` turns on FOSS-only mode: closed-source apps (and Android apps F-Droid doesn't have) are hidden and won't install. `gurt foss off` turns it back off. In the app it's **FOSS only** in the look menu, and on gurtproject.org there's a **FOSS only** box next to the search. The setup wizard's starter apps are free software (Steam's the one exception), and new Flathub apps only join Main GURT if they're free software.

## Utilities apps need: `gurt utils` 🔧

Most apps need a few tools to install: flatpak for Flathub apps, `ar`/bsdtar/zstd/7zip/rpm2cpio to unpack `.deb`, `.rpm`, `.pkg.tar.zst`, `.dmg` and `.exe` files, git + a compiler + make + pkg-config for source builds, plus curl, unzip, gnupg, patchelf and xdg-utils. One command grabs all of them from your distro and sets up Flathub:

```sh
gurt utils        # install whatever's missing
gurt utils list   # see what you've got (gurt doctor shows it too)
```

**Donk OS 🫏** (basically worse Ubuntu) runs on gurt, so there gurt does this by itself: the installer sets up the utilities right away, and `gurt self-update` makes sure they're still there. On every other distro nothing extra gets installed until you run `gurt utils` (gurt still grabs single tools when an install needs one).

## Build your setup + the app lottery 🧰🎰

Main GURT has **2,500+ apps**: 280+ that GURT installs itself (official prebuilt releases with pinned checksums, AppImages, source builds, official repos) and the rest from Flathub. `tools/gen-flathub.py` adds Flathub's most popular apps that GURT doesn't have yet.

**Native first 🐧** When your distro has the same app, that's the one you get: `gurt install gimp` on Ubuntu installs apt's GIMP, `gurt install steam` on Arch installs pacman's Steam, and Flathub / Snap is the fallback. gurt knows it's the same app from your distro's AppStream catalog (the same Flathub id), the recipe (`native_apt=steam-installer`), or the same name from the same project (org.gimp.GIMP ↔ gimp.org), so an unrelated app that happens to share the name never gets swapped in. It updates with your system, and `gurt remove gimp` takes it off through your package manager. Want the Flathub builds instead? `gurt native off`.

**sudo or doas 🔐** gurt asks for root with sudo, or doas when there's no sudo, and only for the parts that need it. Have both? `gurt root doas` (`gurt root auto` undoes it). GURT's app asks for your doas password in its own window too, and Hotwyr backs up `doas apt install …`.

The [website](https://gurtproject.org/) has a **Build your setup** picker (like tuxmate, but gurt): tick the apps you want, grouped by category, and copy one `gurt install …` command that works on every distro. Tick "I don't have gurt yet" and the command installs gurt first.

**Package packs 📦** A bunch of apps for one thing, in one go: `gurt pack gaming` installs Steam, Heroic, Lutris, Bottles, ProtonUp-Qt, GOverlay, Vesktop and Prism Launcher. `gurt pack` lists them all (gaming, retro, streaming, coding, art, music, video, school, privacy, media, terminal, makers), `gurt pack show coding` shows what's inside, and `gurt pack music --skip reaper` leaves some out. Apps you already have get skipped, and one app failing doesn't stop the rest. In the app and on the site, the packs sit at the top of Build your setup: one click ticks the whole pack. Want a new pack? Add a line to `packs.map` and open a PR.

Can't decide? Spin for one:

```sh
gurt lottery          # 🎰 a random app from Main GURT, asks before installing
gurt lottery gaming   # only from one category (browsers chat media creative office dev cli gaming internet system security fun)
```

The site and the app have a 🎰 button too.

## GURT links: `gpm://` 🔗

A link that opens GURT. Put one behind an "install with GURT" button on your site, or send a friend your whole setup:

| link | what it does |
|---|---|
| `gpm://install/firefox` · `gpm://install/gimp,flatpak/org.gnome.Boxes` | installs those apps |
| `gpm://pack/gaming` | a package pack |
| `gpm://setup?apps=gimp,krita&packs=coding&srcs=flatpak&skin=xp` | the GURT Setup Wizard, with all of that already picked |

A link never installs anything by itself. GURT's app shows what it wants and where each app comes from, and only a click says yes (not Enter, so a page can't rush you). Anything odd in a link (an option like `--force`, `..`, an unknown kind, more than 60 apps) and GURT ignores the link. A setup link opens the wizard with its apps ticked and its look on, and you click through it like always.

- `gurt link firefox gimp` makes a link, `gurt link --setup gimp krita` a setup link, `gurt link --mine` a setup link with every app you installed on purpose, `gurt link --pack gaming` a pack's.
- `gurt open gpm://…` does the same in a terminal (it asks too).
- On the website, "Build your setup" has **copy setup link** (`gurtproject.org/#setup=apps=…`: whoever opens it gets your apps picked, with an "open in GURT" button) and **open in GURT**, and every app's page has an **open in GURT** button.
- Linux and the BSDs: GURT's desktop entry handles `gpm://` (`x-scheme-handler/gpm`). Windows: install.ps1 registers it for you (no admin). macOS: GURT.app does.

## Aliases + hidden packages

In a GURTBUILD:
```bash
aliases=(code visual-studio-code)   # gurt install code  → installs vscode
hidden=true                         # not listed on the site or in gurt search, still installable by exact name
```
The linter makes sure aliases never collide with other packages or aliases.

## Desktop environments 🖥️

```sh
gurt de list            # what your distro can install: kde, gnome, xfce, cinnamon, mate, lxqt, budgie, cosmic, hyprland, niri, sway, i3
gurt de install gnome   # installs it from YOUR distro's repos, then tells you how to pick it at login
gurt de remove gnome    # deletes a desktop (never the one you're logged into, keeps your login screen)
```

Desktops are system software, so gurt **only** installs them from your own distro's repos, never from another distro (that's how systems break). It uses the real group or pattern for each distro: `plasma-meta` on Arch, `@kde-desktop-environment` on Fedora, `pattern:kde` on openSUSE, `kde-plasma-desktop` on Debian/Ubuntu. On Arch it comes with a full `-Syu` (no partial upgrades). It's also in the app under the **🖥️ Desktops** tab.

## GURT app 🖥️

```sh
gurt gui
```

Opens GURT as an app: browse Main GURT, search every source, install or remove with one click, and see updates, holds and rollbacks, with gurt's output live at the bottom. When something needs sudo, it asks for your password in the app. After the first run, **GURT** is in your app menu (with its icon 🦆). The ☀️/🌙 button up top flips between light and dark. It starts on your system theme and remembers what you pick (`~/.config/gurt/gui.json`).

It's a native app written in Rust (`app/`, with egui): one ~10 MB program, no browser, no python, no server. The GURTSetupWizard packages bring it for x86_64 and aarch64. Installed with `install.sh` or from a git checkout? `gurt gui` downloads the one for your CPU from GURT's GitHub release and checks it against the release's `SHA256SUMS` (no release file for your version yet: it builds it with cargo). `gurt gui --setup` also installs the few libraries a window needs (EGL and xkbcommon) if your system doesn't have them. It runs X11 and Wayland, on Windows it's a native Windows app (`gurt-app-windows-x86_64.exe`, which GURTSetupWizard.exe brings), and on macOS it's GURT.app (one program for Apple Silicon and Intel), with Grape.app next to it.

**Sound effects 🔊**: clicks, lottery ticks + a jackpot jingle, a chime when something finishes (a buzz if it fails). The 🔊 button mutes them, and the app and the website both remember it. In the app, every skin has its own sound set: Windows 11 is soft and round, XP gets bells and a big swelly startup-style chord, and 95 is chunky square waves with a brassy ta-da. Switching skins plays its "startup" sound. They're all homemade synth lookalikes, not Microsoft's actual sound files. The website has its own 🌙/☀️ dark mode button too.

**Background music 🎵**: a chill, original shop-style bossa loop (chords, walking bass, a vibraphone-ish tune and shakers), synthesized live, no audio files. The 🎵 button pauses it and GURT remembers. It's on by default in the app and off by default on the website.

**No sound?** The app plays its sounds through `paplay` (PulseAudio / PipeWire), `pw-cat` or `aplay`, whichever you have.

**Drop in files 📥**: drag a `.deb`, `.rpm`, `.pkg.tar.zst`, `.stone`, AppImage, `.tar.gz`, `.zip`, `.flatpak`, `.exe` or `.dmg` anywhere onto the app (or open the **📥 Install a file** tab and click the big box) and gurt installs it, same as `gurt outsource <file>`. It asks first. On a narrow window the tab hides itself and a 📥 button shows up next to the Discover search instead.

**Skins 🪟**: next to the light/dark button there's a skin picker: 🦆 GURT, Windows 11, Windows XP (Luna blue + the green start button), Windows 95 (grey bevels on teal), 🌴 Vaporwave and 💻 Hacker. It remembers what you pick, and Grape uses the same one.

## Build any git repo: `gurt outsource` 🛠️

Instead of `git clone … && cd … && make && sudo make install`:

```sh
gurt outsource https://github.com/Cyanidenjoyers/Crosshair-W
gurt outsource Cyanidenjoyers/Crosshair-W     # GitHub user/repo works too
```

gurt clones it and builds it with the repo's own **GURTBUILD**, then its **PKGBUILD**, and otherwise guesses from **make / cmake / meson / autotools / cargo / go**. It pulls in build deps (using `-dev`/`-devel` packages on non-Arch distros), shows you the recipe and asks before running anything, then installs it as `git/<name>`, so `gurt remove git/<name>` removes it cleanly and `gurt upgrade` rebuilds it when the repo gets new commits.

⚠️ This runs code from whatever repo you point it at. Only outsource repos you trust.

### Outsource any file you downloaded 📥

`gurt outsource` also takes **files** (or links to them). Whatever you downloaded, on whatever distro you run, **no box**:

```sh
gurt outsource ./google-chrome-stable_current_amd64.deb   # on Fedora? sure
gurt outsource ~/Downloads/Some-App-2.1.0-linux-x64.tar.gz
gurt outsource https://example.com/cool-thing.AppImage
gurt outsource ./Photoshop.dmg                            # yes, we went that far 🍎
```

| you give it | what gurt does |
|---|---|
| `.deb` `.rpm` `.pkg.tar.zst` `.apk` (Alpine) `.xbps` (Void) `.eopkg` (Solus) `.stone` (AerynOS) | reads the name/version/deps out of it, repacks it and installs it straight onto your system. If it's your own distro's format, your package manager does it |
| `.pkg` (macOS) | on a Mac: macOS's own installer puts it in, and `gurt remove pkg/<id>` takes every file back out (pkgutil knows them). On Linux: it says it's a Mac installer (`gurt convert` it to see inside) |
| `.tar.gz` `.tar.xz` `.tar.zst` `.zip` `.7z` … with **source code** inside | builds it like a git repo (make / cmake / meson / cargo / go / GURTBUILD / PKGBUILD), keeping the tarball's version |
| `.tar.*` `.zip` `.7z` `.zst` … with a **prebuilt app** inside, or a lone program | puts it in `/usr/local/lib/gurt-apps/<name>`, links its programs into `/usr/local/bin` and adds a menu entry |
| `.AppImage` | installs it with its own menu entry + icon (runs even without FUSE 2) |
| `.snap` `.flatpak` `.flatpakref` | hands it to snap / flatpak |
| `.exe` `.msi` 🪟 | Wine. Installers (`setup.exe`, `.msi`) run in Wine; portable `.exe`s get installed with a launcher + menu entry |
| `.dmg` 🍎 | pulls the `.app` out with 7-Zip and gives it a launcher that runs it through [Darling](https://darlinghq.org). Real talk: Darling mostly runs command-line Mac apps; GUI ones usually don't work yet |

Everything tracked shows up as `file/<name>` (`gurt remove file/<name>`). Same safety rails as always: files for another CPU get refused, so do Alpine/musl builds on a glibc system, kernels/bootloaders/core packages, and anything that would overwrite files your distro owns. `gurt install ./thing.deb` works too for package files.

## Convert packages: `gurt convert` 🔁

Got an `.rpm` but you're on Debian? Turn it into a `.deb`. Any Linux package format goes into any other, AerynOS's `.stone` included, and into a macOS `.pkg` installer too:

```sh
gurt convert app.rpm deb                 # → app_1.0-1_amd64.deb
gurt convert app.deb pacman              # → .pkg.tar.zst for Arch/CachyOS
gurt convert thing.xbps app.pkg.tar.zst  # or just name the file you want
gurt convert Cool.AppImage rpm           # an AppImage wrapped up as a real package
gurt convert app.deb appimage            # the other way too
gurt convert game.exe deb                # a package that runs it with Wine 🍷
gurt convert app.deb stone               # → .stone for AerynOS (moss installs it)
gurt convert Cool.app pkg                # a Mac app (or a zip of one) → a .pkg installer for /Applications
gurt convert app.rpm deb -o ~/Downloads  # pick where it goes
```

| reads | makes |
| --- | --- |
| `.deb` `.rpm` `.pkg.tar.*` `.apk` (Alpine) `.xbps` `.eopkg` `.stone` (AerynOS) `.pkg` (macOS) `Foo.app` `.gurt` `.gurtsrc` (built from source) AppImage `.tar.gz`/`.zip` (laid out like `usr/…`), `.exe`/`.msi` (runs through Wine) | `deb` `rpm` `pacman` `apk` `xbps` `eopkg` `stone` `pkg` `appimage` `gurt` `tar.gz` `zip` |

The files go across as-is. Dependencies get translated through `deps.map`, and any gurt doesn't know the new names for get listed instead of guessed. gurt writes `.deb`, `.rpm`, `.apk`, `.xbps`, `.eopkg` and `.pkg` itself (no rpmbuild, dpkg or a Mac needed), and `.stone` with AerynOS's own stone code, built into GURT's app (`gurt-app --stone-pack`), so moss reads it like one of its own.

- **`.stone`** (AerynOS): moss only installs into /usr, so `/etc` goes to `/usr/share/defaults/etc` (`/etc/xdg` → `/usr/share/xdg`), `/opt` → `/usr/lib/opt` (links and menu entries follow), `/bin`, `/lib`… → `/usr/…`. Deps are translated to moss's names (`binary(…)`, `soname(…)` work too).
- **`.pkg`** (macOS): a real installer, the one you double-click (product archive: Distribution + PackageInfo + Bom + Payload). macOS only lets installers into /usr/local, so `usr/…` → `usr/local/…`, and a `Foo.app` goes to /Applications (its name and version come from its Info.plist). On a Mac gurt uses Apple's `pkgbuild`; anywhere else it writes the package itself. Linux programs inside one still won't run on a Mac: gurt warns when it sees them.

Making AppImages uses appimagetool, which gurt downloads for you. In the app it's **The Congurter™** (📥 Install a file tab): drop a package in the hopper, pick a format, smash the 🔘, and it drops into the **Download Zone™** as `<file>-converted.<ext>`. Hit ⬇️ retrieve to put it in your Downloads.

**Double-click a `.gurt` file** and it opens in GURT, ready to install. GURT registers the file type the first time you open the app.

**Apps that build themselves 🧱** A `.gurtsrc` is an app as its source code plus its GURTBUILD. Double-click it and GURT compiles it on your computer, then installs it (as `git/<name>`, so `gurt remove` / `gurt upgrade` work). Make one: `gurt srcpack ./myapp` → `myapp-1.0.gurtsrc`. A downloaded source `.tar.gz` / `.zip` works too: right-click → Open with GURT, and it figures out the build (GURTBUILD, PKGBUILD, CMake, meson, cargo, go, make).

What it won't do: make a `.dmg`, `.exe` or `.msi`. And while it makes `.pkg` installers, a Linux program inside one still doesn't run on a Mac, no matter what box it's in 💀 (for that there's Grape, which builds the app for macOS).

### Signed 🔏

Everything gurt convert makes is signed with your own key. gurt makes the key the first time you convert and keeps it in `~/.local/share/gurt/signing`. Each format gets the kind of signature its own package manager checks:

| format | signature |
|---|---|
| `.rpm` | inside the package, the same as `rpmsign` makes (`rpm -K` checks it) |
| `.deb` | inside, as a debsigs `_gpgorigin` member |
| `.apk` | inside, the way `abuild-sign` does it |
| AppImage | inside, made by appimagetool |
| `.pkg.tar.zst` | `.sig` next to it, which `pacman -U` checks |
| `.xbps` | `.sig2` next to it, like `xbps-rindex --sign-pkg` makes |
| `.gurt` `.eopkg` `.stone` `.pkg` `.tar.gz` `.zip` | `.asc` next to it (`gpg --verify`) |

```sh
gurt key               # your key's fingerprint and where it's kept
gurt key trust         # make this computer's rpm / pacman / apk trust it (then no --nogpgcheck or --allow-untrusted)
gurt key export        # the public keys, to give to other computers (gurt-key.asc + an .rsa.pub for Alpine/Void)
gurt convert app.deb rpm --no-sign   # skip signing
```

The key has no passphrase, so anyone who can read your files can sign with it. Back up that folder: losing it means new conversions get signed with a new key, which computers that trusted the old one won't know. In the app, the Download Zone™ shows 🔏 on signed files, and ⬇️ retrieve brings the `.sig`/`.asc` along.

## Trust + safety 🔏🚨

```sh
gurt verify app.rpm          # signed? by a key you trust? (works on .rpm .deb .apk AppImage, and .sig/.sig2/.asc files)
gurt key import friend.asc   # trust someone else's key (or a repo's)
gurt sus aur/some-pkg        # check a build script for red flags without building it
gurt snapshots               # the snapshots gurt took before system upgrades
```

- **Installs check signatures by themselves.** A package with a bad signature (changed after it was signed) won't install. One signed by a key you don't trust gets a heads up. Unsigned ones install like before.
- **Sus check:** before gurt builds anything from the AUR or a git repo, it scans the build scripts for scary stuff. 🔴 red flags: `curl | sh`, `rm -rf ~`, hidden base64 code, reverse shells, touching sudo/SSH/cron. 🟡 yellow flags: `sudo` in a build, `chmod 777`, plain-http downloads, downloads with no checksum. With red flags, gurt asks again, and with `-y` it stops unless you add `--force`. It only reads the scripts, it never runs them to check.
- **Snapshots before system upgrades** when `/` is btrfs: snapper if it's set up, else timeshift, else a read-only btrfs snapshot in `/.gurt-snapshots` (gurt keeps the newest 3). `GURT_SNAPSHOTS=0` turns it off.
- **Trust badges** on every app card in the app: 🟢 signed or reviewed sources (official repos, distro repos, Flathub), 🟡 checksum-pinned downloads and source builds, 🟠 anyone-can-upload (AUR, random git repos). Hover one for why.

### Your own signed repo 📡

```sh
gurt convert Cool.AppImage deb -o ~/myrepo
gurt repo publish ~/myrepo                 # writes signed apt + rpm indexes and gurt-key.asc
gurt repo add myrepo apt file://$HOME/myrepo stable main --key ~/myrepo/gurt-key.asc
```

It handles `.deb`, `.rpm` and `.pkg.tar.zst` files: apt and rpm indexes, plus a pacman repo (`<name>.db`) where every package is signed. Put the folder on any web server (GitHub Pages works) and give people the `https://` address plus `gurt-key.asc`. It works with plain `apt`, `dnf` and `pacman` too. For pacman, add the key with `pacman-key`, then add `[<name>]`, `SigLevel = Required` and `Server = <url>` to `/etc/pacman.conf`.

## Handy stuff 🧰

```sh
gurt search "like photoshop"   # apps like it: gimp krita pinta darktable…  (vibes.map)
gurt compare gimp krita pinta  # side by side: where it comes from, version, license, size
gurt why libfoo                # who wanted this? you, or which app needs it
gurt hogs                      # the apps gurt installed that eat the most disk
gurt hogs all                  # everything on your disk: distro packages, flatpaks, snaps, AppImages
gurt hogs junk                 # caches, trash, old logs, crash dumps + package downloads you can toss
gurt hogs clean                # toss them (asks about each) · gurt hogs clean trash pm-cache: just those
gurt profile save gaming       # your apps + gurt settings + the app's look, under a name
gurt profile load gaming       # …on any computer (copy the file over)
gurt notify on                 # a desktop notification when updates are waiting (every 6 hours)
gurt run btop                  # start an app gurt installed (not installed yet? it offers to install it first)
gurt history                   # what you installed + removed, and when (gurt history firefox · gurt history 100)
gurt cache                     # how much space gurt's downloads use · gurt cache clean frees it
gurt install fierfox           # typo? gurt asks "did you mean: firefox?"
gurt try aur/btop              # install it, try it in a new shell, type exit and it's gone again (deps too) 🧪
gurt try pip/cowsay -- cowsay hi   # …or just run one command with it
gurt dupes                     # apps you have more than once: firefox from your distro AND flatpak AND gurt 👯
gurt gh-only                   # free apps that ship on GitHub releases · gurt install gh/vesktop 🐙
```

In the app: type "like discord" in the search, hit **compare** on up to 4 cards to see them side by side, **biggest first** on the Installed tab sorts by size and **free up space** shows the junk with a toss button for each, **alert me** on the Updates tab turns alerts on, and `/` jumps to the search box.

On gurtproject.org: **compare** on an app's card adds it to the compare tray (up to 4), and **copy link** shares that comparison (`gurtproject.org/?compare=gimp,krita,pinta`). Rows where the apps differ get the accent edge. The everyday stuff stays up front; the rest lives under **⋯ more** (install a file, convert, the app lottery on Discover; export/import, history, achievements on Installed). The Updates tab checks by itself when the app opens and shows how many are waiting.

## Fun 🎮

- **Achievements 🏆:** 22 of them (and maybe a few more 👀), like baby steps, night owl, time traveler, why tho (turning a Windows .exe into a .deb) and legendary pull. `gurt achievements`, or 🏆 on the Installed tab. They pop up as you unlock them.
- **Lottery streaks:** spin once a day to keep your 🔥 streak. Every spin rolls a rarity (⚪ common, 💙 rare, 💜 epic, 🌈 legendary), and legendary pulls come from a pool of extra weird apps. Legendary odds start at 1% and go up 0.5% per streak day, up to 5%. The app and `gurt lottery` share one streak.
- **Skins + music:** 🌴 Vaporwave and 💻 Hacker skins join GURT, Windows 11, XP and 95, each with its own sound effects. The 🎵 picker next to them has 4 tracks (🛍️ shop, 🌧️ lofi, 👾 chiptune, 🌆 synthwave), or auto, which matches the skin. Every track is synthesized live, no audio files.
- **GURT keys 🔑:** got a key (`GURT-XXXX-XXXX-XXXX`)? `gurt redeem <key>`, or look → redeem a key in the app. What it unlocks? That's for you to find out 👀 Some keys get handed out, some are hidden. `gurt redeem list` shows what you've unlocked.
- **Cursed Congurter™:** feed it a `.dmg`, or ask it to turn a `.deb` into a `.deb`, and it shakes, smokes and glitches out 💀 An `.exe` still converts, but it'll let you know it's cursed.

## Oops buttons: undo, rollback, hold, export/import ⏪

In the app, the **Installed** tab has 📤 export my list (saves `gurt-list-<date>.txt` to your Downloads) and 📥 import a list.

```sh
gurt undo                 # take back the last thing gurt did: an install, a remove, an upgrade (all of it, as one step)
gurt undo                 # …again = redo
gurt rollback btop        # update broke it? go back to the version before (and hold it there)
gurt hold btop            # upgrade skips it
gurt unhold btop          # back to getting updates
gurt export gurt-list.txt # everything you installed on purpose
gurt import gurt-list.txt # …reinstalled on a new PC in one go
```

gurt keeps the last 3 versions of each package it installs in `~/.cache/gurt/rollback/` (change with `GURT_ROLLBACK_KEEP`). Undo uses those too, and your history: every gurt command gets an id, so the deps an install pulled in come off with it. In the app it's **undo last** in the history dialog. Your system's own packages aren't gurt's to undo; for those, gurt takes a snapshot before system upgrades (`gurt snapshots`).

## Tab completion ⌨️

bash and fish set themselves up the first time you run gurt; open a new terminal and `gurt install bt<TAB>` just works. zsh: add `eval "$(gurt completions zsh)"` to your `~/.zshrc`.

## Bump bot 🤖

Every day `.github/workflows/bump.yml` runs `tools/bump.py`, which checks every recipe with a GitHub source that uses `$pkgver`, also through a helper like `_tag=v$pkgver` and in per-arch `source_x86_64=()` arrays. When upstream has newer releases, it opens **one PR** (`bot/bump`) with up to 25 of them (`GURT_BUMP_MAX`): new pkgver, pkgrel reset to 1, every download fetched and its checksum pinned (every `sha256sums_<arch>` too), `.gurtinfo` regenerated, and a table of what changed. A bump it can't do (a file missing from the new release…) is listed in the PR for a human instead of stopping the rest. Merge it and the next run brings the next batch. Recipes are evaluated in a bare environment (no tokens), and if GitHub won't let Actions open the PR, the run fails and says which setting to turn on. Add `nobump=true` to a recipe to opt out. Run it yourself with `python3 tools/bump.py` (dry run) or `--write`; `tools/bump-selftest.sh` tests it against a pretend GitHub.

## Desktop shortcuts 🖥️

Put `desktop_icon=true` in a GURTBUILD and gurt copies the package's `.desktop` file onto your desktop when it installs (and cleans it up on `gurt remove`). Don't want that? `--no-desktop` or `GURT_DESKTOP_ICONS=0`.

`gurt remove` plays the Wilhelm scream when it deletes something 😱 (uses whatever you have: `pw-play`, `paplay`, `mpg123`, `ffplay` or `mpv`). Too much? `--quiet-yeet` or `GURT_SOUNDS=0`.

## Not sure where to get something? `--scanrepos` 🔍

```sh
gurt install gimp --scanrepos
```
```
found gimp in 3 place(s):
   1) gurt/gimp                  flathub-1          Main GURT (official flatpak)
   2) gimp (your pacman)         3.0.6-1            your distro's own package — usually the best pick
   3) flatpak/org.gimp.GIMP      3.0.6              Flathub — sandboxed
:: pick one [1-3] (enter = 1, q = cancel):
```

It checks Main GURT, your own distro, Flathub, the AUR, apt/dnf/zypper/pacman/xbps/eopkg, your custom repos and the Snap Store, then lets you pick. With `-y` it takes the top one.

## DIRT 🔞 (opt-in mature section)

`dirt/` is a separate, **off-by-default** section for 18+ stuff. (Not on macOS: Mac users can afford better.) On the website it's the dark `dirt/` tab behind an "Are you sure?" 18+ gate. In the CLI, normal/`-a` searches skip it.

```sh
gurt dirt on              # confirm you're 18+ (per-user, ~/.config/gurt/dirt-enabled)
gurt dirt list
gurt install dirt/<name>
gurt dirt off
```

Rules are in [`dirt/README.md`](dirt/README.md) — legal, labeled, and **nothing involving minors you sick fuck**

## Usage

```sh
gurt sync                 # pull the latest Main GURT recipes
gurt sync all             # + download the apt/dnf/zypper/pacman/xbps/eopkg indexes
gurt search fetch         # search Main GURT
gurt search aur/fetch     # search one source
gurt search -a fetch      # search EVERYTHING
gurt info apt/htop        # details
gurt install aur/yay      # shows you the PKGBUILD, asks, builds, installs
gurt update               # refresh package lists + show what's outdated (installs nothing)
gurt upgrade              # actually install the new versions, from every source
gurt self-update          # update gurt itself
gurt remove yay           # clean uninstall (say aur/yay if it's in 2 sources)
gurt autoremove           # yeet deps nothing needs anymore
gurt list                 # what you've installed
gurt files apt/htop       # what files a package owns
gurt owns /usr/bin/htop
```

Flags: `-r`/`--repo SRC` (pick the source), `-y` (don't ask), `-f` (force), `-a` (all sources), `--nodeps`, `--nocheck`, `--keep` (keep build dir), `--root DIR` (install into a chroot/test dir).

⚠️ **AUR PKGBUILDs and GURTBUILDs are user-submitted. Read them before you hit `y`.** gurt shows them to you on purpose.

## Safety rails

- **Nothing gets overwritten.** gurt refuses to overwrite any file it didn't install, including files owned by your distro or by a package from another source.
- **It builds as your user, never as root.**
- **Checksums are checked for everything it downloads.**
- **Core system packages from other distros are blocked.**
- **Every file is tracked**, so `remove` takes out exactly what went in.

## Repo layout

```
gurt                  the CLI (one bash script, Linux + macOS)
gurt.ps1              gurt on Windows (PowerShell)
install.sh            the Linux / macOS / ChromeOS installer (install.ps1 for Windows)
deps.map              generic dep name → every distro's package names
packages/<name>/      Main GURT, one folder per package
  GURTBUILD           the recipe
  .gurtinfo           generated metadata (so search/info never run recipe code)
dirt/<name>/          DIRT, the opt-in 18+ section
sys/<name>/           the base system (sys/linux-gurt, sys/glibc…): pinned, signature-checked, kept current by tools/sys-bump.py
site/                 the package-browser website (GitHub Pages)
app/                  GURT's app (Rust + egui): gurt gui, the setup wizard, GURTd, Grape (grape.rs), .stone files (stone.rs)
  vendor/             AerynOS's stone + astr crates (MPL-2.0), for .stone packages
  macos/              the Mac icons (GURT.icns, Grape.icns)
tools/build-app.sh    builds the app for x86_64 + aarch64 (glibc 2.28, cargo-zigbuild) and Windows
tools/make-setup-wizard.sh   every GURTSetupWizard package (.deb .rpm .pkg.tar.zst .apk .xbps .eopkg .stone)
tools/make-mac-app.sh GURT.app + Grape.app → GURT-macos.zip + GURT-macos.pkg (on a Mac)
tools/lint.sh         recipe checks (CI runs these on every PR)
tools/gen-index.py    builds site/packages.json
tools/bump.py         the bump bot (Main GURT recipes); tools/sys-bump.py for sys/
tools/*-selftest.sh   Grape's and the .stone / .pkg formats' end-to-end tests (CI runs them)
```

## Releasing (maintainers) 📦
Push a tag like `v1.0.1` and the release workflow builds every GURTSetupWizard (the Linux packages, `.stone` for AerynOS, the Windows `.exe`), GURT's app for each CPU, and GURT.app + Grape.app on a macOS runner (`GURT-macos.zip` and the `GURT-macos.pkg` installer), attaches them all to a GitHub release with their `SHA256SUMS`, then refreshes the stable repo on gurtproject.org. Bump `GURT_VERSION` in `gurt` and the top of `CHANGELOG.md` first, since the tag has to match.

**The signing key (one time).** Releases and the repos are signed with the `GURT_SIGNING_KEY` repo secret. Without it they're unsigned, and apt users don't get updates. Make the key on your own computer:
```sh
GURT_SIGN_DIR=~/gurt-release-key/signing GURT_SIGN_UID="GURT Project <noreply@gurtproject.org>" gurt key show
tar czf - -C ~/gurt-release-key signing | base64 -w0 > ~/gurt-signing-secret.txt
```
- Paste the contents of `gurt-signing-secret.txt` into GitHub → Settings → Secrets and variables → Actions → **New repository secret**, named `GURT_SIGNING_KEY`. Then delete the txt file.
- **Back up `~/gurt-release-key` somewhere safe and private.** If it's lost, everyone has to trust a new key.
- Never commit it or share it. Only the public half (`gurt-key.asc`, published on the site) is meant for other people.

**Arch users** add the repo to `/etc/pacman.conf`:
```
[gurt]
SigLevel = Required
Server = https://gurtproject.org/repo
```
Then trust the key: `curl -sO https://gurtproject.org/repo/gurt-key.asc && sudo pacman-key --add gurt-key.asc && sudo pacman-key --lsign-key <fingerprint>` (see `gurt-key.asc`).

## Hosting your own

Fork it, then set `GURT_REPO_URL` in `/etc/gurt.conf` to your fork. Turn on GitHub Pages with the source set to "GitHub Actions" and the site deploys every time you push to `main`.

## gurtproject.org on Tor 🧅

`tools/onion.sh` puts the site on Tor as a `gurtpm….onion` address. Run it once, as root, on a computer that stays on (a VPS, a Raspberry Pi, a home server; Debian, Ubuntu, Fedora, Arch or openSUSE):

```sh
curl -fsSL https://raw.githubusercontent.com/clrealy/GURT/main/tools/onion.sh | sudo bash
```

It installs Tor, mines an address that starts with `gurtpm` (a few minutes, once), builds the site from this repo, serves it to Tor and rebuilds it every 6 hours. It prints the address and an install line for Tor (`torsocks curl -fsSL http://<address>/install.sh | sh`). The address's secret key stays on that computer (`/var/lib/tor/gurt-onion`): back it up, never commit it. Running it again keeps the address and updates everything.

## "Get now on GURT" badge 🏷️

Got an app in Main GURT? Put the badge on your site or README, like "Get it on Flathub". Swap `YOURAPP` for your package's name: the link opens gurtproject.org right on your app's card, with its install command.

<a href="https://gurtproject.org/?app=firefox"><img src="site/assets/get-on-gurt.svg" alt="Get now on GURT" width="240"></a>

```html
<a href="https://gurtproject.org/?app=YOURAPP"><img src="https://gurtproject.org/assets/get-on-gurt.svg" alt="Get now on GURT" width="240"></a>
```

```markdown
[![Get now on GURT](https://gurtproject.org/assets/get-on-gurt.svg)](https://gurtproject.org/?app=YOURAPP)
```

On dark pages use `get-on-gurt-dark.svg` (light text). PNGs too: `get-on-gurt.png`, `get-on-gurt-dark.png`. For a GitHub README that follows light/dark mode:

```html
<a href="https://gurtproject.org/?app=YOURAPP"><picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://gurtproject.org/assets/get-on-gurt-dark.svg">
  <img src="https://gurtproject.org/assets/get-on-gurt.svg" alt="Get now on GURT" width="240">
</picture></a>
```

The badge is made by `tools/make-badge.py` from the icon and the logo (`node tools/render-logo.js` makes the PNGs).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Make a recipe, open a PR, and CI builds it on Debian, Fedora, Arch, Alpine and openSUSE. Adding lines to `deps.map` makes the cross-distro dep matching smarter for everyone 🙏

## Disclaimer

GURT is an independent project and is **not affiliated with, endorsed by, or sponsored by** Arch Linux, the AUR, Debian, Ubuntu/Canonical, Fedora/Red Hat, openSUSE/SUSE, or any other distro. Their names are only used to say which repos gurt can talk to, and all trademarks belong to their owners. Packages from other sources are downloaded straight from those projects' official mirrors and keep their original licenses.

MIT © clearly124

Co-Authored-By: Claude Opus 5.5
