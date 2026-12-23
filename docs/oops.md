title: Oops buttons
desc: Undo the last thing, go back a version, stop an app from updating, and take your apps to a new computer.
button: get GURT | /#get
row: Undo, roll back an update, hold a version, see your history, and take your whole app list to a new PC.
more: undo and rollback

Installed the wrong thing? Update broke your favorite app? These are the commands for that.

## Undo

`gurt undo` takes back the last thing gurt did, whatever it was: an install, a remove, or a whole upgrade.

```term
$ gurt remove btop
==> btop removed
$ gurt undo
  -> put btop 1.4.5-1 back
==> installing btop 1.4.5-1
==> btop installed
==> undone (changed your mind? gurt undo again puts it back)
```

It works on the whole step. If an app brought five libraries along, they leave with it. Run it a second time and you've redone it.

## Go back a version

When an update breaks something, `gurt rollback` puts the version from before back:

```term
$ gurt rollback btop
==> installing btop 1.4.4-1
==> btop installed
  -> held at 1.4.4-1 so gurt upgrade won't undo it (gurt unhold btop when you want updates again)
```

That last line matters. Without it, your next upgrade would bring the broken version right back.

gurt keeps the last three versions of what it installs, so this works offline too. Apps that Flatpak, Snap, nix or Homebrew look after have to be rolled back with those.

## Hold

```sh
gurt hold btop      # upgrades skip it
gurt unhold btop    # back to normal
```

For an older version you never had, name it: `gurt install btop --version 1.4.4`. That holds it too.

## History

```term
$ gurt history
  2026-12-23 03:47  + add   btop 1.4.4-1
  2026-12-23 03:47  + add   btop 1.4.5-1
```

What came in, what left, and when. `gurt history firefox` shows one app.

Wondering why something is even there? `gurt why libfoo` says whether you installed it or which app wanted it.

## Take your apps with you

```sh
gurt export gurt-list.txt   # on the old computer
gurt import gurt-list.txt   # on the new one
```

The list has the apps you picked, not the libraries they pulled in. It's a plain text file, and the new computer can run a different distro: gurt works out what each app needs there.

`gurt profile save gaming` does the same and adds your gurt settings and the app's look.

## Just trying something

```sh
gurt try aur/btop
```

That installs it, gives you a shell to play with it, and removes it again when you type `exit`, libraries included.

## What gurt can't undo

Your distro's own updates aren't gurt's to take back. If you're on btrfs, gurt takes a [snapshot](/docs/safety/#snapshots) before big system upgrades, and that's your way back.

Undo also doesn't touch what an app saved in your home folder. Your settings and files stay where they are.
