# vendored crates

`stone/` and `astr/` are AerynOS's own crates from https://github.com/AerynOS/os-tools (commit 6f8b446),
under the Mozilla Public License 2.0 (`MPL-2.0.txt`). GURT's app uses them to write and read `.stone` packages
(`gurt-app --stone-pack` / `--stone-unpack`, behind `gurt convert … stone`), so they're exactly what moss installs.
Their source files are unchanged; only their Cargo.toml files are rewritten to build outside the os-tools workspace.
