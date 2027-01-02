title: Convert anything
desc: Turn a .deb into an .rpm, an AppImage into a pacman package, or a folder of packages into a signed repo.
button: get GURT | /download/

Someone only ships a .deb and you're on Fedora. Installing it doesn't need a conversion, `gurt install ./app.deb` works on any distro. But when you want a real .rpm, to keep, to share or to install with dnf, that's `gurt convert`:

```term
$ gurt convert btop-1.4.5-1-any.gurt deb
==> opening btop-1.4.5-1-any.gurt
==> btop-1.4.5-1-any.gurt → btop_1.4.5-1_all.deb (btop 1.4.5-1, all)
==> made btop_1.4.5-1_all.deb (4.0K)
  -> signed (debsigs-style _gpgorigin inside the .deb) · install: sudo apt install ./btop_1.4.5-1_all.deb
```

First the file, then the format you want, or the name of the file you want:

```sh
gurt convert app.deb pacman
gurt convert thing.xbps app.pkg.tar.zst
gurt convert Cool.AppImage rpm
gurt convert app.deb appimage
gurt convert app.rpm deb -o ~/Downloads
```

## From what, to what

| format | reads it | makes it |
|---|---|---|
| .deb, .rpm, .pkg.tar.zst | yes | yes |
| .apk (Alpine), .xbps, .eopkg, .stone, .gurt | yes | yes |
| AppImage, .tar.gz, .zip | yes | yes |
| .pkg (macOS) | yes | yes |
| .exe, .msi | yes, the result runs it with Wine | no |

It doesn't need the other distro's tools. gurt writes the .deb and .rpm files itself, so you can make an .rpm on a computer that has never heard of rpm.

## What changes in the file

The app's own files go across as they are. What needs translating is the list of what it depends on, since every distro has its own names. gurt knows the common ones, and tells you about the ones it doesn't know instead of guessing.

A conversion can't make a program run somewhere it couldn't before. If it needs a newer C library than you have, it still will. A [Pond](/docs/pond/) can help with that.

## Signed with your key

Everything you convert gets signed, so package managers can tell nobody changed it since. gurt makes you a key the first time, and signs each format the way its own package manager checks it: inside the file for .rpm, .deb and Alpine's .apk, in a small file next to it for pacman and Void.

```sh
gurt key          # your key, and where it's kept
gurt key trust    # make this computer trust it
gurt key export   # the public half, for other computers
```

Back up the folder it's in. The key has no password, so anyone who can read your files can sign with it.

## Every app a real package

You can also have gurt do this for everything it installs, without converting anything yourself:

```term
$ gurt real on
==> real packages on: what gurt installs is a real apt package now: apt lists it, and removing it with apt or gurt is the same thing

$ gurt install pip/pyfiglet
==> installing pip/pyfiglet 1.0.4-1
  -> it's a real apt package: pyfiglet 1.0.4-1
==> pip/pyfiglet installed
```

From then on your package manager knows about it. `apt list --installed` shows it, and `sudo apt remove pyfiglet` takes it off, with gurt forgetting it too. It works with apt, dnf, zypper, pacman, apk and xbps.

- If your distro already has a package with that name, gurt's is called `gurt-<name>`, so the two never get mixed up.
- What you installed before turns real with its next update. `gurt real all` does them all now.
- `gurt real` lists them, and `gurt real off` goes back to gurt unpacking new apps itself.

## Make your own repo

Put your packages in a folder and gurt turns it into a repo that apt, dnf and pacman can use:

```sh
gurt convert Cool.AppImage deb -o ~/myrepo
gurt repo publish ~/myrepo
```

Upload that folder to any web server, GitHub Pages is fine, and give people the address and the `gurt-key.asc` that's in it. They don't need gurt to use it.

### Without gurt, in your browser

[repos.gurtproject.org](https://repos.gurtproject.org) makes one out of your project's releases on GitHub. Type the project's name, sign in with GitHub, and send it. The packages are signed and hosted there, and new releases show up by themselves.

A repo on that site is added by its name, on any distro. gurt finds out what kind it is and gets its key:

```sh
gurt repo add myrepo
gurt install myrepo/coolapp
```

In the app that's **add a repo**, under the sources.

## In the app

It's called **the Congurter**, in the Install a file tab. Drop a package in the top, turn the dial to a format, press the big button.

![The Congurter: a hopper, a screen, gears, a dial and one big button](/assets/docs/congurter.png)
