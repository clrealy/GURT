title: Hotwyr
desc: Keep typing apt, dnf or pacman. When it can't find something, gurt steps in.
button: get GURT | /#get
row: Your package manager with gurt as its backup: sudo apt install yay can't find yay, so gurt offers aur/yay. Upgrades, searches and "command not found" include gurt too.
more: how Hotwyr works

You've typed `sudo apt install` a thousand times. Hotwyr lets you keep doing that. Your package manager goes first, like always, and gurt only shows up when it can't find what you asked for.

```term
$ sudo apt install yay
E: Unable to locate package yay

==> Hotwyr: apt doesn't have yay, but gurt does: aur/yay
:: install with gurt? [Y/n]
```

Turn it on once, and it's in every new terminal:

```sh
gurt hotwyr on
```

It works in bash, zsh and fish. `gurt hotwyr off` takes it back out.

## What it does

- **Installing.** When your package manager can't find an app, gurt says where it can get it and asks. If you asked for three apps and one was missing, the other two still come from your package manager.
- **Upgrading.** After `sudo apt upgrade`, `sudo pacman -Syu` or `sudo dnf upgrade` is done, gurt updates the apps it installed. One command, everything's up to date.
- **Searching.** `apt search` and `pacman -Ss` show gurt's results under their own.
- **Command not found.** Type a program you don't have, and if gurt knows it, it offers to install it and then runs it.

## What it doesn't do

It never replaces your package manager. The real one always runs first, with exactly the options you typed. If it works, Hotwyr stays quiet.

It only watches what **you** type in a terminal. Scripts, installers and other programs get the plain package manager, so nothing that depends on apt can be surprised by gurt.

And it always asks before it installs something.

## Which package managers

apt, apt-get, dnf, yum, zypper, pacman, apk, xbps, eopkg, emerge, the BSDs' pkg, pkg_add and pkgin, and nix. With `sudo` or `doas` in front, or without.

On **NixOS** it helps with your config too. Put something in `configuration.nix` that nixpkgs doesn't have, and when `nixos-rebuild` stops on it, gurt tells you which line it was and what to write instead. With gurt's NixOS module, turn it on in your config:

```nix
programs.gurt.hotwyr = true;
```

## Skipping it

```sh
command apt install foo     # just this once, straight to apt
GURT_HOTWYR=0 apt search x  # same, for one command
gurt hotwyr off             # gone
```

## How it works

There's no trick in the system. `gurt hotwyr on` adds one line to your shell's startup file, which loads a few small functions named `apt`, `dnf`, `sudo` and so on. They run the real command and look at how it went. That's also why scripts don't notice: they don't load your shell's functions.
