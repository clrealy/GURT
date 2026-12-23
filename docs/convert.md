title: Convert anything
desc: Turn a .deb into an .rpm, an AppImage into a pacman package, or a folder of packages into a signed repo.
button: get GURT | /#get
row: A .deb into an .rpm, an AppImage into a pacman package, a folder into a signed repo. Every file comes out signed.
more: how gurt convert works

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

## Make your own repo

Put your packages in a folder and gurt turns it into a repo that apt, dnf and pacman can use:

```sh
gurt convert Cool.AppImage deb -o ~/myrepo
gurt repo publish ~/myrepo
```

Upload that folder to any web server, GitHub Pages is fine, and give people the address and the `gurt-key.asc` that's in it. They don't need gurt to use it.

## In the app

It's called **the Congurter**, in the Install a file tab. Drop a package in the top, pick a format, press the big button.
