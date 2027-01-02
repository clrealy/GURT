title: Every distro's repos
desc: The 22 places gurt installs from, how a Fedora package ends up working on Debian, and when it doesn't.
button: search the packages | /packages/

Put a source in front of a name and gurt gets the app from there, whatever distro you're on:

```sh
gurt install aur/yay
gurt install dnf/htop
gurt install gh/neovim/neovim
gurt install pip/black
```

No prefix means [Main GURT](/docs/main-gurt/). `gurt search -a <word>` looks through all of them at once, and `gurt install gimp --scanrepos` finds every place that has gimp and lets you pick.

## The sources

| prefix | where it comes from | what gurt does |
|---|---|---|
| `gurt/` | Main GURT | follows the recipe |
| `aur/` | Arch User Repository | builds the real PKGBUILD |
| `apt/` | Debian or Ubuntu | unpacks the .deb |
| `dnf/` | Fedora | unpacks the .rpm |
| `zypper/` | openSUSE Tumbleweed | unpacks the .rpm |
| `pacman/` | Arch | unpacks the package |
| `xbps/` | Void | unpacks the package |
| `eopkg/` | Solus | unpacks the package |
| `apk/` | Alpine | unpacks it (its programs need a musl system) |
| `gentoo/` | Gentoo's prebuilt packages | unpacks the package |
| `gh/` | GitHub releases | picks the file that fits your system |
| `appimage/` | AppImageHub | installs the AppImage |
| `pip/` | PyPI | gives the app its own venv |
| `npm/` | npm | gives the app its own folder |
| `cargo/` | crates.io | builds it with cargo |
| `flatpak/` | Flathub | runs Flatpak for you |
| `snap/` | Snap Store | runs snap for you |
| `brew/` | Homebrew on Linux | runs brew for you |
| `nix/` | nixpkgs | puts it in your nix profile |
| `nur/` | Nix User Repository | puts it in your nix profile |
| `obs/` | Open Build Service | adds the project to your package manager |
| `android/` | F-Droid | installs it in [Android](/docs/everywhere/#android-apps) |

Searching a source the first time downloads its package list. `gurt sync all` gets every list at once, nixpkgs, NUR and the Open Build Service included, and so does the setup wizard.

They're all handled the same way afterwards: `gurt list`, `gurt remove`, `gurt upgrade`, no matter where an app came from.

## How a Fedora app works on Debian

A Linux program is mostly the same everywhere. What changes between distros is the libraries it needs and what they're called. So when a package from another distro asks for something, gurt goes through this list:

1. **Do you have it already?** gurt looks for the actual library file, not just the name. Debian's `libncurses6` is there if `libncurses.so.6` is, whatever your distro calls the package.
2. **Does your distro have it?** Then it comes from your own package manager, under your distro's name for it.
3. **Neither?** Then it comes from the same place as the app.

Some things gurt never takes from another distro: the C library, systemd, the shell, the package manager, kernels and bootloaders. Another distro's copy of those would wreck your system, so gurt says no.

It also never writes over a file your distro owns.

## When it won't work

Building from source (`aur/` and most Main GURT tools) works nearly everywhere, because the app is made on your system.

Prebuilt packages can be pickier. A program built on a distro with a newer C library than yours won't start. gurt checks what it installed and tells you if something's missing. When that happens you have two good options: the `aur/` version, or a [Pond](/docs/pond/), which gives the app its own distro's libraries.

Install scripts inside other distros' packages don't run. They expect their own distro around them.

## System tools go in a box

Some packages aren't really apps: package managers, system services, distro settings tools. Those need their own distro around them, so gurt puts them in a real container of it (with distrobox) and adds them to your menu from there.

```sh
gurt install --box dnf/dnfdragora
```

## A certain version

```sh
gurt install btop --version 1.4.4
```

If the source only keeps the newest version, gurt looks in the places that keep old ones: the Arch Archive, snapshot.debian.org, Fedora's build system, the AUR's history. The app stays on that version until you say `gurt unhold btop`.

## Add your own repo

PPAs, Fedora COPRs, a company's own repo: add it once and install from it on any distro.

```sh
gurt repo add myrepo
gurt repo add ppa:fastfetch/stable
gurt repo add mycopr rpm 'https://download.copr.fedorainfracloud.org/results/owner/project/fedora-44-$arch' --key <key-url>
gurt repo list
```

A name on its own is a repo on repos.gurtproject.org, made with [gurt repo publish](/docs/convert/#make-your-own-repo). The app has **add a repo** under the sources.

With a key, gurt checks the repo's signature every time. Without one it still checks each package against the repo's own list, and warns you that nobody signed the list.
