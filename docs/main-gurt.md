title: Main GURT
desc: gurt's own list of about 2,700 apps: what a recipe is, where the apps really come from, and how to add one.
button: browse the packages | /#packages
row: 2,500+ community recipes built for your distro: official vendor repos, prebuilt downloads with pinned checksums, Flathub apps.
more: how Main GURT works

When you type `gurt install firefox` with no prefix, gurt looks in Main GURT. It's a list of about 2,700 apps that lives in the same place as gurt itself, and anyone can add to it.

Main GURT doesn't host the apps. Each one is a small text file, a **recipe**, that says where the app really comes from and how to get it onto your system safely.

## Where the apps come from

- **Flathub**, for most of them. The recipe names the Flathub app, and gurt installs it with Flatpak (setting Flatpak up the first time if you don't have it).
- **Built from source**, for a lot of command-line tools. gurt fetches the project's own code, builds it on your computer and installs it into `/usr/local`.
- **The project's own download**, with its sha256 written into the recipe. If the file changes, the checksum stops matching and gurt refuses it.
- **The maker's own repo**, for a few apps like Claude Desktop. The recipe pins the fingerprint of the repo's signing key, so a swapped key doesn't get in.

## Your distro goes first

If your distro already packages an app, that's usually the best copy to have: it fits your system and updates with it. So when a recipe points at Flathub and your distro has the same app, gurt installs your distro's package instead.

It has to really be the same app, not just the same name. gurt goes by the recipe, your distro's app catalog, or a matching homepage. Want the Flathub one anyway? `gurt native off`.

## What a recipe looks like

This is the real one for fastfetch, minus a few lines:

```sh
pkgname=fastfetch
pkgver=2.69.0
pkgdesc="Shows your system info next to your distro's logo"
license="MIT"
makedepends=(cc cmake git)
source=("git+https://github.com/fastfetch-cli/fastfetch.git#tag=$pkgver")

build() {
  cmake -S fastfetch -B build -DCMAKE_INSTALL_PREFIX="$prefix"
  cmake --build build
}

package() {
  DESTDIR="$pkgdir" cmake --install build
}
```

If you've seen an Arch PKGBUILD, that's on purpose. The difference is the dependencies: `cc` is a generic name, and gurt turns it into `build-essential` on Debian, `base-devel` on Arch, and so on. One recipe works everywhere.

gurt shows you the recipe before it builds, and the build runs as you, never as root.

## Who keeps it up to date

A bot checks the recipes that build from GitHub every day. When a project has a new release, it updates the version, downloads the files, pins their new checksums and opens a pull request for a person to look over. When a recipe changes in a pull request, it gets built on several distros before it's merged.

## Mostly free software

Main GURT is mostly free and open source. Closed-source apps are allowed, but they're labeled and listed after the free ones. If you want none of them, `gurt foss on` blocks them completely.

## Add your own

Hit **upload a package** in the [package browser](/#packages). It writes the recipe with you and opens the pull request, no git needed. In a terminal, `gurt new` starts one. The rules are in [CONTRIBUTING.md](https://github.com/clrealy/GURT/blob/main/CONTRIBUTING.md).

Looking for something Main GURT doesn't have? It's probably in [another distro's repos](/docs/sources/).
