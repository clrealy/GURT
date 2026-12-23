title: Runs everywhere
desc: What gurt does on each distro, on Windows, on a Chromebook, on the BSDs and on NixOS.
button: download | /#get
row: Every Linux distro (Gentoo, GoboLinux, AerynOS, NixOS and ChromeOS included), Windows (apps in WSL, GURT's app as a Windows program), and the BSDs (pkg, pkg_add, pkgin, and Linux apps through FreeBSD's Linux layer). Android apps through Waydroid or your Chromebook's own Android.
more: where gurt runs

gurt is the same command everywhere, but it isn't blind to what it's running on. It uses your system's own package manager for what your system should handle, and only does the rest itself.

## Linux

Debian, Ubuntu, Mint, Fedora, RHEL, Arch, Manjaro, openSUSE, Alpine, Void, Solus, Gentoo, and whatever is built on one of those. [Download the Setup Wizard](/#get) as your distro's own kind of package and open it like any other app.

`gurt upgrade` updates everything in one go: first your system, the way your distro does it, then what gurt installed.

| on | your system gets updated with |
|---|---|
| Debian, Ubuntu, Mint | `apt-get full-upgrade` |
| Fedora | `dnf upgrade` |
| Arch, Manjaro | `pacman -Syu` |
| openSUSE Tumbleweed | `zypper dup` |
| Silverblue, Bazzite | `rpm-ostree upgrade` |
| Gentoo | `emerge -uDN @world` |

Want only gurt's part? `gurt upgrade --no-system`.

## The unusual ones

- **AerynOS** swaps out all of `/usr` on every update, so anything gurt put there would vanish. Everything lives in `/opt/gurt` instead.
- **GoboLinux** gives every program its own folder in `/Programs`. gurt works with that and never writes over them.
- **Gentoo** compiles what comes from its own repos. Apps from other distros and Flathub come prebuilt.
- **Linux From Scratch** has no package manager on purpose. gurt builds what it can, and tells you which BLFS page has the rest.

## NixOS

Programs from other distros don't start on NixOS, because nothing is where they expect it. So gurt looks in nixpkgs first, runs AppImages through nixpkgs' own runner, and puts everything else in a [Pond](/docs/pond/).

With gurt's flake, your apps can be part of your config:

```nix
programs.gurt.enable = true;
programs.gurt.apps = [ "discord" "apt/htop" "aur/yay" ];
```

`nixos-rebuild switch` installs what's new on that list and removes what you took off it. The setup steps are on the [front page](/#pick-nixos), under NixOS.

## Bell

Bell is a new distro where gurt **is** the package manager. Its base system and its repo are built, signed and hosted by GURT. It's young, so what its own repo doesn't have yet comes from other distros.

## Windows

Your apps live in WSL, which is Linux inside Windows, and their windows open on your desktop like any other. Type `gurt install firefox` in PowerShell and gurt handles the Linux part. If you don't have WSL, the first install offers to set it up.

GURT's app is a normal Windows program with a Start menu entry.

## Chromebooks

There are two ways. The easy one is ChromeOS's own Linux environment: turn it on in Settings, open GURT's .deb, and your apps land in the launcher.

The other one is for developer mode, or Brunch on a regular PC. gurt then runs on ChromeOS itself, together with Chromebrew, and keeps everything in `/usr/local`, the only place ChromeOS lets you write.

## The BSDs

FreeBSD, GhostBSD, DragonFly, OpenBSD and NetBSD. gurt uses each one's own packages first.

FreeBSD can also run Linux programs, so `apt/`, `dnf/` and `aur/` apps work there. gurt turns on FreeBSD's Linux layer for you, after asking, and keeps those apps in `/compat/linux`. OpenBSD and NetBSD can't run Linux programs, so there gurt builds from source.

## Android apps

```sh
gurt install android/<app>
```

These come from F-Droid, so they're free software. On regular Linux they run in Waydroid, which gurt sets up. On a Chromebook they go into the Android it already has.

## Not macOS

It used to. It doesn't anymore.
