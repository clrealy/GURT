title: The GURT app
desc: Every source in one window: search, install, update, undo. In Windows 95 grey if you want.
button: download | /download/

Everything `gurt` does in a terminal, in a window. Search every distro at once, click install, and see your updates in one place.

![GURT's app: Main GURT's list, with every source next to it](/assets/docs/app-gurt.png)

It comes with the GURT Setup Wizard, so if you [installed GURT](/download/) that way it's in your app menu already. From a terminal, `gurt gui` opens it.

## What's in it

- **Discover** is the search. The list on the right picks a source, and **search everywhere** looks through all of them. Every app says where it comes from, and hovering that label tells you how far to trust it. **compare** (it shows up when you point at an app) puts up to four side by side.
- **Installed** is everything gurt put on your computer, whichever source it came from. Point at an app and its buttons show up, roll back and hold too. You can sort the list by size and save it for a new computer. Apps from somewhere else are in there as well: your distro's, Flatpaks, and the ones you unpacked into `/opt` yourself. **extras** has your history, with an undo, and your achievements.
- **Updates** checks when the app opens and shows how many are waiting, your distro's own included.
- **Setup** is for a fresh computer: tick what you want, hit install once. There are ready-made packs for things like gaming, streaming and coding.
- **Desktops** installs KDE, GNOME, Hyprland and others from your own distro's repos.
- **Install a file** takes anything you downloaded: a .deb, an .rpm, an AppImage, a .tar.gz. Dropping the file anywhere on the window works too. Next to it is [The Congurter](/docs/convert/), the machine that turns one kind of package into another.
- **Settings** has the skins, music and sounds, free software only, real packages, and the setup wizard.

What gurt is doing shows up live at the bottom, the same lines you'd see in a terminal. If something needs your password, the app asks for it.

## Skins

There are six, in **Settings**: GURT, Windows 11, Windows XP, Windows 95, Vaporwave and Hacker. They're not just colors. Each one draws its own buttons and has its own fonts and sounds.

![The same window as Windows 95: grey buttons on teal](/assets/docs/app-w95.png)

![And as Windows XP](/assets/docs/app-xp.png)

There's background music too, made live by the app instead of played from a file. Yes, you can turn it off.

## GURTd

The app only checks for updates while it's open. If you want to hear about them anyway, turn on GURTd, gurt's background helper, in the Updates tab or with `gurt gurtd on`.

It keeps the package lists fresh, sends a notification when updates are waiting, and asks if you want to install a package you just downloaded. It stays quiet on battery and on a phone hotspot, and you can give it quiet hours. Updating by itself is off unless you turn it on.

## What it's made of

One native program of about 10 MB, written in Rust. No browser inside, no web server. It runs `gurt` for everything, so the app and the terminal always agree on what's installed.

On Windows it's a real Windows program, and your apps live in WSL. On the BSDs it's built on your computer the first time you open it.
