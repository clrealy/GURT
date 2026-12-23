"use strict";
// /packages/: the sources, Main GURT's list, an app's card, compare, profiles, the upload form
// links: ?q=words  ?app=name (opens its card)  ?src=aur  ?u=github-name  ?compare=a,b
let DPKGS = [], CUR = "gurt", shown = PAGE, aurTimer = 0, aurSeq = 0;
const TREE = () => CUR === "dirt" ? "dirt" : "packages";
const LISTED = () => CUR === "dirt" ? DPKGS : PKGS;
const inDirt = p => DPKGS.includes(p);
const dlg = $("#dlg");
const card = p => `<a class="pkg" href="/packages/?app=${encodeURIComponent(p.pkgname)}" data-n="${esc(p.pkgname)}">${pkgIcon(p)}<span class="name">${esc(p.pkgname)}</span><span class="desc">${closedMark(p)}${esc(noEmoji(p.pkgdesc))}</span><span class="ver">${esc(verOf(p))}</span></a>`;
const plain = (name, ver, desc) => `<div class="pkg"><span class="name">${name}</span><span class="desc">${desc}</span><span class="ver">${ver}</span></div>`;

function render() {
  const t = $("#q").value.trim().toLowerCase(), all = LISTED(), foss = $("#fossonly").checked;
  const rank = p => { const n = p.pkgname.toLowerCase(); return !t || n === t ? 0 : n.startsWith(t) ? 1 : n.includes(t) || (p.alias || []).some(a => a.toLowerCase().includes(t)) ? 2 : 3; };
  const hits = all.filter(p => (!foss || !isClosed(p)) && (!t || words(p).includes(t))).map(p => [t && p.pkgname.toLowerCase() === t ? 0 : 1, +isClosed(p), rank(p), p])
    .sort((a, b) => a[0] - b[0] || a[1] - b[1] || a[2] - b[2] || a[3].pkgname.localeCompare(b[3].pkgname)).map(x => x[3]);
  $("#count").textContent = t || foss ? `${hits.length.toLocaleString("en")} of ${all.length.toLocaleString("en")} packages` : `${all.length.toLocaleString("en")} packages`;
  $("#list").innerHTML = hits.length ? hits.slice(0, shown).map(card).join("")
    : CUR === "dirt" && !all.length ? `<div class="empty">DIRT is empty rn</div>`
    : `<div class="empty">nothing matched womp womp. <a href="https://github.com/${REPO}/blob/${BRANCH}/CONTRIBUTING.md">package it yourself?</a> or look in <a href="?src=aur&q=${encodeURIComponent(t)}">the AUR</a></div>`;
  const left = hits.length - shown;
  $("#more").hidden = left <= 0; $("#more").textContent = `show ${Math.min(PAGE, left)} more (${left.toLocaleString("en")} left)`;
}
$("#more").addEventListener("click", () => { const at = shown; shown += PAGE; render(); const n = $("#list").children[at]; if (n) n.focus({ preventScroll: true }); });

async function showPkg(name) {
  const p = LISTED().find(x => x.pkgname === name) || PKGS.find(x => x.pkgname === name); if (!p) return;
  const tree = inDirt(p) ? "dirt" : "packages", pre = tree === "dirt" ? "dirt/" : "";
  $("#dname").textContent = p.pkgname + (p.via_repo ? "" : " " + p.pkgver + "-" + p.pkgrel);
  $("#ddesc").textContent = noEmoji(p.pkgdesc); $("#dicon").outerHTML = pkgIcon(p).replace('<span class="ico', '<span id="dicon" class="ico');
  $("#dcmd").textContent = "gurt install " + pre + p.pkgname;
  $("#dopen").href = "gpm://install/" + encodeURIComponent(pre + p.pkgname).replace(/%2F/g, "/");
  $("#dcmp").dataset.n = p.pkgname; cmpLabel();
  const row = (k, v) => v ? `<tr><td>${k}</td><td>${v}</td></tr>` : "";
  $("#dtable").innerHTML =
    row("website", p.url ? `<a href="${esc(p.url)}" rel="noopener">${esc(p.url)}</a>` : "") +
    row("comes from", p.via_url ? `${esc(p.via_url)} <span class="mono">(key ${esc((p.via_fingerprint || "").replace(/(.{4})/g, "$1 ").trim())})</span>` : p.via_repo ? esc(verOf(p)) : "") +
    row("also installs as", esc((p.alias || []).map(a => "gurt install " + pre + a).join(" · "))) +
    row("license", p.license ? esc(p.license) + closedMark(p) : "") +
    row("maintainer", p.maintainer ? `<span class="who" data-u="${esc(p.maintainer)}">${esc(p.maintainer)}</span>${ownerBadge(p.maintainer)}` : "") +
    row("updated", p.updated ? ago(p.updated) : "") +
    row("runs on", esc((p.arch || []).join(", "))) + row("needs", esc((p.depends || []).join(", "))) + row("to build", esc((p.makedepends || []).join(", "))) +
    row("recipe", `<a href="https://github.com/${REPO}/tree/${BRANCH}/${tree}/${encodeURIComponent(p.pkgname)}">${tree}/${esc(p.pkgname)}</a>`);
  $("#dsrc").textContent = "loading GURTBUILD…";
  $("#dflag").href = `https://github.com/${REPO}/issues/new?` + new URLSearchParams({
    title: `[out of date] ${pre}${p.pkgname}`, labels: "out-of-date",
    body: `**${p.pkgname}** looks out of date on GURT.\n\nGURT has: ${p.via_repo ? "official repo" : p.pkgver + "-" + p.pkgrel}\nNewest upstream version: \nUpstream: ${p.url || ""}\n`,
  });
  $("#dedit").href = `https://github.com/${REPO}/edit/${BRANCH}/${tree}/${encodeURIComponent(p.pkgname)}/GURTBUILD`;
  loadComments(pre + p.pkgname);
  if (!dlg.open) dlg.showModal();
  dlg.scrollTop = 0;
  let src;
  try {
    const r = await fetch(`https://raw.githubusercontent.com/${REPO}/${BRANCH}/${tree}/${encodeURIComponent(p.pkgname)}/GURTBUILD`);
    src = r.ok ? await r.text() : "couldn't load the GURTBUILD";
  } catch { src = "couldn't load the GURTBUILD"; }
  if ($("#dcmp").dataset.n === p.pkgname) $("#dsrc").textContent = src;
}
$("#copy").addEventListener("click", () => copyText($("#copy"), $("#dcmd").textContent));
const openCard = e => { const b = e.target.closest("a.pkg"); if (!b || e.ctrlKey || e.metaKey || e.shiftKey || e.button) return; e.preventDefault(); showPkg(b.dataset.n); };
$("#list").addEventListener("click", openCard); $("#plist").addEventListener("click", openCard);

// ── accounts: GitHub is your GURT account ──
// votes + comments = giscus (GitHub Discussions). fill in categoryId after turning on Discussions + installing giscus (see README)
const GISCUS = { repo: REPO, repoId: "R_kgDOUtoT3g", category: "Packages", categoryId: "DIC_kwDOUtoT3s4DGfTO" };
function loadComments(name) {
  const box = $("#giscus"); box.innerHTML = "";
  if (!GISCUS.categoryId) { box.innerHTML = `<p class="hint">votes + comments with your GitHub account are coming soon.</p>`; return; }
  const sc = document.createElement("script");
  Object.entries({ src: "https://giscus.app/client.js", "data-repo": GISCUS.repo, "data-repo-id": GISCUS.repoId,
    "data-category": GISCUS.category, "data-category-id": GISCUS.categoryId, "data-mapping": "specific", "data-term": `pkg/${name}`,
    "data-strict": "1", "data-reactions-enabled": "1", "data-emit-metadata": "0", "data-input-position": "top",
    "data-theme": document.documentElement.dataset.theme === "light" ? "light" : "dark_dimmed", "data-lang": "en", "data-loading": "lazy", crossorigin: "anonymous" })
    .forEach(([k, v]) => sc.setAttribute(k, v));
  sc.async = true; box.appendChild(sc);
}

// profiles: ?u=<github handle>
function showProfile(u, push = true) {
  const mine = PKGS.filter(p => (p.maintainer || "").toLowerCase() === u.toLowerCase());
  $("#pav").src = `https://github.com/${encodeURIComponent(u)}.png?size=192`;
  const setName = t => { $("#pname").innerHTML = esc(t) + ownerBadge(u); };
  setName(u);
  $("#pmeta").textContent = `${mine.length} package${mine.length === 1 ? "" : "s"} on Main GURT`;
  $("#plink").href = `https://github.com/${encodeURIComponent(u)}`; $("#plink").textContent = `github.com/${u}`;
  const some = n => { $("#plist").innerHTML = mine.length ? mine.slice(0, n).map(card).join("") : `<div class="empty">no packages yet</div>`; $("#pmore").hidden = mine.length <= n; $("#pmore").textContent = `show ${Math.min(PAGE, mine.length - n)} more (${(mine.length - n).toLocaleString("en")} left)`; $("#pmore").onclick = () => some(n + PAGE); };
  some(PAGE);
  fetch(`https://api.github.com/users/${encodeURIComponent(u)}`).then(r => r.ok ? r.json() : null).then(d => { if (d && d.name) setName(`${d.name} (${u})`); }).catch(() => {});
  $("#browse").hidden = true; $("#profile").hidden = false; if (dlg.open) dlg.close();
  if (push) try { history.pushState({ u }, "", "?u=" + encodeURIComponent(u)); } catch {}
  scrollTo(0, 0);
}
function hideProfile(push = true) {
  $("#profile").hidden = true; $("#browse").hidden = false;
  if (push) try { history.pushState({}, "", location.pathname); } catch {}
}
document.addEventListener("click", e => { const w = e.target.closest("[data-u]"); if (w) { e.preventDefault(); e.stopPropagation(); showProfile(w.dataset.u); } }, true);
$("#pback").addEventListener("click", () => hideProfile());
addEventListener("popstate", () => { const u = new URLSearchParams(location.search).get("u"); u ? showProfile(u, false) : hideProfile(false); });

// ── the sources ──
const SRC = {
  gurt:   { title: "Main GURT packages" },
  aur:    { title: "AUR", blurb: "The Arch User Repository — PKGBUILDs gurt builds from source on your machine, on any distro. Results load live from the AUR",
            web: t => `https://aur.archlinux.org/packages?K=${encodeURIComponent(t)}`, webName: "the AUR site" },
  apt:    { title: "apt · Debian / Ubuntu", blurb: "Debian's binary packages (point it at Ubuntu in gurt.conf). gurt downloads the .deb, checks it, and uses your own distro's libs when it can.",
            web: t => `https://packages.debian.org/search?keywords=${encodeURIComponent(t)}`, webName: "packages.debian.org" },
  dnf:    { title: "dnf · Fedora", blurb: "Fedora's binary packages. gurt downloads the .rpm, checks it, and installs it on whatever you run.",
            web: t => `https://packages.fedoraproject.org/search?query=${encodeURIComponent(t)}`, webName: "packages.fedoraproject.org" },
  zypper: { title: "zypper · openSUSE", blurb: "openSUSE Tumbleweed's binary packages — yes, even on Red Star OS (good luck).",
            web: t => `https://software.opensuse.org/search?q=${encodeURIComponent(t)}`, webName: "software.opensuse.org" },
  pacman: { title: "pacman · Arch", blurb: "Arch's official binary packages, installable on non-Arch distros.",
            web: t => `https://archlinux.org/packages/?q=${encodeURIComponent(t)}`, webName: "archlinux.org" },
  xbps:   { title: "xbps · Void", blurb: "Void Linux's binary packages, installable on non-Void distros. musl systems get Void's musl repo.",
            web: t => `https://voidlinux.org/packages/?arch=x86_64&q=${encodeURIComponent(t)}`, webName: "voidlinux.org" },
  eopkg:  { title: "eopkg · Solus", blurb: "Solus's binary packages, installable on non-Solus distros (x86_64 only).",
            web: t => `https://github.com/search?q=${encodeURIComponent("repo:getsolus/packages path:packages/ " + t)}&type=code`, webName: "Solus's package recipes on GitHub" },
  apk:    { title: "apk · Alpine", blurb: "Alpine's binary packages. They're built for musl, so on a glibc distro only scripts and data install (programs need a musl system).",
            web: t => `https://pkgs.alpinelinux.org/packages?name=${encodeURIComponent("*" + t + "*")}`, webName: "pkgs.alpinelinux.org" },
  gentoo: { title: "gentoo · Gentoo", blurb: "Gentoo's official binary packages (its binhost), installable on non-Gentoo distros.",
            web: t => `https://packages.gentoo.org/packages/search?q=${encodeURIComponent(t)}`, webName: "packages.gentoo.org" },
  gh:     { title: "gh · GitHub releases", blurb: "Any project's newest GitHub release: gurt picks the file for your system (your distro's package, an AppImage, or a Linux build for your CPU), checks its sha256 and keeps it updated. Use owner/repo: gurt install gh/neovim/neovim.",
            web: t => `https://github.com/search?q=${encodeURIComponent(t)}&type=repositories`, webName: "github.com" },
  appimage:{ title: "appimage · AppImageHub", blurb: "AppImageHub's catalog. Apps with a GitHub release install and update through gh/.",
            web: t => `https://appimage.github.io/apps/`, webName: "appimage.github.io" },
  pip:    { title: "pip · PyPI", blurb: "Python apps, each in its own venv, with their commands on your PATH. Removing one takes all of it.",
            web: t => `https://pypi.org/search/?q=${encodeURIComponent(t)}`, webName: "pypi.org" },
  npm:    { title: "npm · npm", blurb: "Node.js command-line apps, each in its own folder, with their commands on your PATH.",
            web: t => `https://www.npmjs.com/search?q=${encodeURIComponent(t)}`, webName: "npmjs.com" },
  cargo:  { title: "cargo · crates.io", blurb: "Rust apps, built on your PC with cargo (gurt gets Rust for you).",
            web: t => `https://crates.io/search?q=${encodeURIComponent(t)}`, webName: "crates.io" },
  brew:   { title: "brew · Homebrew", blurb: "Homebrew on Linux: it installs as you into /home/linuxbrew, so it works on immutable and locked-down systems. gurt sets it up the first time.",
            web: t => `https://formulae.brew.sh/formula/${encodeURIComponent(t)}`, webName: "formulae.brew.sh" },
  flatpak:{ title: "flatpak · Flathub", blurb: "Flathub apps, sandboxed. gurt installs flatpak + adds Flathub for you the first time. Use the app id or just the name (gurt install flatpak/gimp).",
            web: t => `https://flathub.org/apps/search?q=${encodeURIComponent(t)}`, webName: "flathub.org" },
  dirt:   { title: "DIRT · mature section" },
  snap:   { title: "snap · Snap Store", blurb: "Snap Store apps. gurt sets up snapd for you (on Mint it tells you how to unblock snaps first).",
            web: t => `https://snapcraft.io/search?q=${encodeURIComponent(t)}`, webName: "snapcraft.io" },
};
const remember = () => {   // the address bar keeps up, so a search can be shared
  const s = new URLSearchParams(), t = (CUR === "gurt" ? $("#q") : $("#sq")).value.trim();
  if (CUR !== "gurt" && CUR !== "dirt") s.set("src", CUR);
  if (t && CUR !== "dirt") s.set("q", t);
  try { history.replaceState(null, "", location.pathname + (String(s) && "?" + s)); } catch {}
};
function setSrc(src) {
  CUR = src; shown = PAGE;
  $$(".src").forEach(b => { const on = b.dataset.src === src; b.classList.toggle("on", on); b.setAttribute("aria-pressed", on); });
  const main = src === "gurt" || src === "dirt";
  document.documentElement.classList.toggle("dirt", src === "dirt");
  $(".lg").src = src === "dirt" ? "/assets/dirt-logo.png" : "/assets/site-logo.svg";
  $("#dirtnote").hidden = src !== "dirt";
  $("#secttitle").textContent = SRC[src].title;
  $("#q").placeholder = src === "dirt" ? "search DIRT…" : "search Main GURT…";
  if (!$("#profile").hidden) hideProfile(false);
  $("#mainlist").hidden = !main; $("#srcpanel").hidden = main; $("#list").hidden = !main; $("#slist").innerHTML = ""; if (main) render(); else $("#more").hidden = true;
  if (!main) { $("#srcblurb").textContent = SRC[src].blurb; $("#sq").placeholder = `search ${src}/…`; srcUpdate(); }
}
function srcUpdate() {
  const t = $("#sq").value.trim(), c = SRC[CUR];
  $("#scmd").textContent = t ? `gurt search ${CUR}/${t}` : `gurt search ${CUR}/<name>`;
  $("#slink").innerHTML = t ? `or browse it on <a href="${esc(c.web(t))}" target="_blank" rel="noopener">${esc(c.webName)}</a>` : "";
  $("#slist").innerHTML = "";
  if (CUR === "aur") { clearTimeout(aurTimer); if (t.length >= 2) aurTimer = setTimeout(() => aurSearch(t), 300); }
  if (CUR === "gh") ghShelf(t);
}
// the gh/ tab: free apps that ship their Linux builds on GitHub releases (gh-only.map, copied here by CI), by category
let GHONLY = null;
async function ghShelf(t) {
  if (!GHONLY) {
    try { GHONLY = (await (await fetch("/gh-only.map")).text()).split("\n").filter(l => l && l[0] !== "#").map(l => l.split("|")).filter(p => p.length >= 4)
            .map(([cat, repo, name, ...d]) => ({cat, repo, name, desc: d.join("|")})); } catch { GHONLY = []; }
    }
  if (CUR !== "gh") return;
  t = (t || "").toLowerCase();
  let last = "";
  $("#slist").innerHTML = GHONLY.filter(a => !t || (a.name + " " + a.repo + " " + a.desc).toLowerCase().includes(t))
    .map(a => (a.cat !== last ? `<h3 class="cat">${t ? "" : "only on GitHub: "}${esc((last = a.cat))}</h3>` : "") +
      plain(esc("gh/" + a.name), `<a href="https://github.com/${esc(a.repo)}" target="_blank" rel="noopener">${esc(a.repo)}</a>`, esc(a.desc))).join("");
}
async function aurSearch(t) {
  const seq = ++aurSeq;
  $("#slist").innerHTML = `<div class="empty">searching the AUR…</div>`;
  try {
    const r = await fetch(`https://aur.archlinux.org/rpc/v5/search/${encodeURIComponent(t)}?by=name-desc`);
    const d = await r.json(); if (seq !== aurSeq || CUR !== "aur") return;
    const res = (d.results || []).sort((a, b) => (b.Popularity || 0) - (a.Popularity || 0)).slice(0, 40);
    $("#slist").innerHTML = res.length ? res.map(p => plain(esc("aur/" + p.Name), esc(p.Version), esc(p.Description || "") + (p.OutOfDate ? ` <i class="closed">out of date</i>` : ""))).join("") : `<div class="empty">nothing on the AUR matched</div>`;
  } catch { if (seq === aurSeq && CUR === "aur") $("#slist").innerHTML = `<div class="empty">couldn't reach the AUR from here, use the command above</div>`; }
}
// DIRT is behind an "Are you sure?" gate every time you open it
const gate = $("#gate");
$$(".src").forEach(b => b.addEventListener("click", () => {
  if (b.dataset.src === "dirt" && CUR !== "dirt") { gate.showModal(); $("#gnah").focus(); return; }
  setSrc(b.dataset.src); remember();
}));
$("#gnah").addEventListener("click", () => gate.close());
$("#gyeah").addEventListener("click", () => {
  gate.close(); setSrc("dirt"); remember();
  if (!DPKGS.loaded) fetch("/dirt.json").then(r => r.json()).then(d => { DPKGS = d.packages; }).catch(() => {}).finally(() => { DPKGS.loaded = true; if (CUR === "dirt") render(); });
});
$("#q").addEventListener("input", () => { shown = PAGE; render(); remember(); });
$("#sq").addEventListener("input", () => { srcUpdate(); remember(); });
$("#mainsearch").addEventListener("submit", e => e.preventDefault());
$("#fossonly").addEventListener("change", () => { shown = PAGE; render(); });
$("#scopy").addEventListener("click", () => copyText($("#scopy"), $("#scmd").textContent));

// ── upload a package ──
const up = $("#up"), R = $("#recipe");
let recipeTouched = false;
const TPL = {
  make:   { md: "cc make", b: d => `build() {\n  cd "${d}"\n  make PREFIX="$prefix"\n}`, p: d => `package() {\n  cd "${d}"\n  make PREFIX="$prefix" DESTDIR="$pkgdir" install\n}` },
  cmake:  { md: "cc cmake", b: d => `build() {\n  cmake -S "${d}" -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$prefix"\n  cmake --build build\n}`, p: () => `package() {\n  DESTDIR="$pkgdir" cmake --install build\n}` },
  meson:  { md: "cc meson ninja pkg-config", b: d => `build() {\n  meson setup build "${d}" --prefix="$prefix" --buildtype=release\n  meson compile -C build\n}`, p: () => `package() {\n  meson install -C build --destdir "$pkgdir"\n}` },
  cargo:  { md: "rust", b: d => `build() {\n  cd "${d}"\n  cargo build --release --locked\n}`, p: d => `package() {\n  cd "${d}"\n  install -Dm755 "target/release/$pkgname" "$pkgdir$prefix/bin/$pkgname"\n}` },
  go:     { md: "go", b: d => `build() {\n  cd "${d}"\n  go build -trimpath -o "$pkgname" .\n}`, p: d => `package() {\n  cd "${d}"\n  install -Dm755 "$pkgname" "$pkgdir$prefix/bin/$pkgname"\n}` },
  script: { md: "", b: () => "", p: (d, f) => `package() {\n  install -Dm755 "$srcdir/${f}" "$pkgdir$prefix/bin/$pkgname"\n}` },
};
const val = id => $(id).value.trim();
const q = v => `"${v.replace(/(["\\`])/g, "\\$1")}"`;
function genRecipe() {
  const t = TPL[$("#u-tpl").value], name = val("#u-name") || "my-app", ver = val("#u-ver") || "1.0.0";
  const src = val("#u-src"), arch = [...document.querySelectorAll(".u-arch:checked")].map(c => c.value);
  let dir = "$pkgname-$pkgver", file = "$pkgname";
  if (src.startsWith("git+")) { dir = src.replace(/#.*/, "").replace(/\/$/, "").split("/").pop().replace(/\.git$/, ""); }
  else if (src) { file = src.replace(/#.*/, "").split("/").pop(); }
  let md = val("#u-mdep") || t.md;
  if (src.startsWith("git+") && !/\bgit\b/.test(md)) md = (md + " git").trim();
  const lines = [
    `# GURTBUILD for ${name} — made with the upload form on the GURT site`,
    `pkgname=${name}`, `pkgver=${ver}`, `pkgrel=1`,
    `pkgdesc=${q(val("#u-desc") || "describe it in one line")}`,
    `url=${q(val("#u-url"))}`, `license=${q(val("#u-lic") || "unknown")}`, `maintainer=${q(val("#u-me") || "your-handle")}`,
    `arch=(${(arch.length ? arch : ["x86_64"]).join(" ")})`,
    `depends=(${val("#u-dep")})`, `makedepends=(${md})`,
    ...(val("#u-alias") ? [`aliases=(${val("#u-alias")})`] : []),
    ...($("#u-hidden").checked ? ["hidden=true"] : []),
    src ? `source=(${q(src)})` : `source=()`,
    src ? `sha256sums=(${q(val("#u-sum") || "SKIP")})` : `sha256sums=()`, "",
  ];
  const b = t.b(dir); if (b) lines.push(b, "");
  lines.push(t.p(dir, file));
  return lines.join("\n") + "\n";
}
function refresh() { if (!recipeTouched) R.value = genRecipe(); check(); }
function check() {
  const txt = R.value, name = (txt.match(/^pkgname=["']?([^"'\s]+)/m) || [])[1] || "";
  const ver = (txt.match(/^pkgver=["']?([^"'\s]+)/m) || [])[1] || "";
  let e = "";
  if (!/^[a-z0-9][a-z0-9._+-]*$/.test(name)) e = "package name: lowercase letters, digits, . _ + - only";
  else if (!/^[A-Za-z0-9._+~]+$/.test(ver)) e = "version: no dashes or spaces";
  else if (!/^package\(\)|^via_repo=/m.test(txt)) e = "needs a package() function";
  else if (/\b(sudo|doas)\b/.test(txt)) e = "recipes can't use sudo/doas";
  else if (/curl[^|\n]*\|\s*(ba)?sh/.test(txt)) e = "no curl | sh in recipes";
  else if (LISTED().some(p => p.pkgname === name)) e = `heads up: ${name} already exists — this will be an update to it`;
  $("#u-err").textContent = e;
  return { name, ok: !e || e.startsWith("heads up") };
}
$("#upbtn").addEventListener("click", () => { refresh(); up.showModal(); });
$("#upx").addEventListener("click", () => up.close());
$$(".tab").forEach(b => b.addEventListener("click", () => {
  $$(".tab").forEach(x => x.classList.toggle("on", x === b));
  $("#t-make").hidden = b.dataset.t !== "make"; $("#t-file").hidden = b.dataset.t !== "file";
}));
["#u-tpl","#u-name","#u-ver","#u-lic","#u-desc","#u-url","#u-me","#u-src","#u-sum","#u-dep","#u-mdep","#u-alias"].forEach(id => $(id).addEventListener("input", refresh));
document.querySelectorAll(".u-arch").forEach(c => c.addEventListener("change", refresh));
$("#u-hidden").addEventListener("change", refresh);
R.addEventListener("input", () => { recipeTouched = true; check(); });
function loadFile(f) {
  if (!f) return;
  if (f.size > 64 * 1024) { $("#u-err").textContent = "that file's way too big for a GURTBUILD"; return; }
  f.text().then(t => { R.value = t; recipeTouched = true; check(); });
}
$("#u-file").addEventListener("change", e => loadFile(e.target.files[0]));
const drop = $("#drop");
["dragenter","dragover"].forEach(ev => drop.addEventListener(ev, e => { e.preventDefault(); drop.classList.add("hot"); }));
["dragleave","drop"].forEach(ev => drop.addEventListener(ev, e => { e.preventDefault(); drop.classList.remove("hot"); }));
drop.addEventListener("drop", e => loadFile(e.dataTransfer.files[0]));
$("#u-send").addEventListener("click", () => {
  const c = check(); if (!c.ok) return;
  const url = `https://github.com/${REPO}/new/${BRANCH}?filename=${encodeURIComponent(`${TREE()}/${c.name}/GURTBUILD`)}&value=${encodeURIComponent(R.value)}`;
  if (url.length > 7500) { $("#u-err").textContent = "recipe's too long to send through the browser — download it and open a PR by hand"; return; }
  window.open(url, "_blank", "noopener");
});
$("#u-dl").addEventListener("click", () => {
  const a = document.createElement("a");
  a.href = URL.createObjectURL(new Blob([R.value], { type: "text/plain" })); a.download = "GURTBUILD"; a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
});


// ── compare: pick up to 4 apps (the button on an app's card), then see them side by side ──
const CMP = [];
const findPkg = n => PKGS.find(x => x.pkgname === n) || DPKGS.find(x => x.pkgname === n) || null;
function cmpLabel() {
  const b = $("#dcmp"), on = CMP.includes(b.dataset.n);
  b.textContent = on ? "comparing ✓" : CMP.length >= 4 ? "compare (4 max)" : "compare"; b.disabled = !on && CMP.length >= 4;
}
function renderCmp() {
  $("#cmptray").hidden = !CMP.length;
  $("#cmpnames").innerHTML = CMP.map(n => `<button class="chip" type="button" data-uncmp="${esc(n)}" title="take it out">${esc(n)} ×</button>`).join("");
  $("#cmpgo").disabled = CMP.length < 2;
  $("#cmpgo").textContent = CMP.length < 2 ? "pick one more" : `compare ${CMP.length}`;
  if ($("#dcmp").dataset.n) cmpLabel();
  document.body.style.paddingBottom = CMP.length ? $("#cmptray").offsetHeight + 8 + "px" : "";
}
function showCmp() {
  const ps = CMP.map(findPkg).filter(Boolean); if (ps.length < 2) return;
  const from = p => p.via_type === "flatpak" ? "Flathub" : p.via_type === "snap" ? "Snap Store" : p.via_repo ? "official repo"
    : (p.source || []).some(x => /^git\+/.test(x)) ? "built from source" : (p.source || []).length ? "official download" : "Main GURT recipe";
  const rows = [
    ["", p => `${pkgIcon(p)}<b class="mono">${esc(p.pkgname)}</b>`, false],
    ["what it is", p => esc(noEmoji(p.pkgdesc)), false],
    ["version", p => p.via_repo ? "latest" : `<span class="mono">${esc(p.pkgver)}-${esc(p.pkgrel)}</span>`],
    ["comes from", from],
    ["category", p => esc(CATS[p.category] || p.category || "–")],
    ["license", p => esc(p.license || "–")],
    ["free software", p => ({foss: "yes", closed: "no, closed source", unknown: "unknown"})[fossOf(p)]],
    ["runs on", p => esc((p.arch || []).join(", ") || "–")],
    ["needs", p => (p.depends || []).length ? esc(p.depends.join(", ")) : "nothing extra"],
    ["maintainer", p => p.maintainer ? esc(p.maintainer) + ownerBadge(p.maintainer) : "–"],
    ["recipe updated", p => p.updated ? ago(p.updated) : "–", false],
    ["website", p => p.url ? `<a href="${esc(p.url)}" rel="noopener">${esc(p.url.replace(/^https?:\/\/(www\.)?/, "").replace(/\/$/, ""))}</a>` : "–", false],
    ["install", p => `<code>gurt install ${inDirt(p) ? "dirt/" : ""}${esc(p.pkgname)}</code>`, false],
  ];
  $("#cmptable").innerHTML = rows.map(([label, f, mark = true], i) => {
    const cells = ps.map(f), differs = mark && new Set(cells).size > 1;   // rows where they differ get the accent edge
    return `<tr${i ? "" : ' class="hd"'}><td>${label}</td>${cells.map(c => `<td${differs ? ' class="diff"' : ""}>${c}</td>`).join("")}</tr>`;
  }).join("");
  $("#cmpcmd").textContent = "gurt install " + ps.map(p => (inDirt(p) ? "dirt/" : "") + p.pkgname).join(" ");
  if (dlg.open) dlg.close();
  if (!$("#cmpdlg").open) $("#cmpdlg").showModal();
}
$("#dcmp").addEventListener("click", () => {
  const n = $("#dcmp").dataset.n, i = CMP.indexOf(n);
  if (i >= 0) CMP.splice(i, 1); else if (CMP.length < 4) CMP.push(n);
  renderCmp();
});
$("#cmpnames").addEventListener("click", e => { const b = e.target.closest("[data-uncmp]"); if (!b) return; CMP.splice(CMP.indexOf(b.dataset.uncmp), 1); renderCmp(); });
$("#cmpclear").addEventListener("click", () => { CMP.length = 0; renderCmp(); });
$("#cmpgo").addEventListener("click", showCmp);
$("#cmpcopy").addEventListener("click", () => copyText($("#cmpcopy"), $("#cmpcmd").textContent));
$("#cmplink").addEventListener("click", () => copyText($("#cmplink"), `${location.origin}/packages/?compare=${CMP.map(encodeURIComponent).join(",")}`));

// ── what the link asked for ──
(() => {
  const sp = new URLSearchParams(location.search), src = sp.get("src") || "", t = sp.get("q") || "";
  if (src && src !== "dirt" && Object.hasOwn(SRC, src)) { $("#sq").value = t; setSrc(src); } else $("#q").value = t;
  loadPkgs().then(() => {
    if (CUR === "gurt") render();
    const u = sp.get("u"); if (u) return showProfile(u, false);
    const cmp = (sp.get("compare") || "").split(",").map(n => n.trim().toLowerCase()).filter(Boolean);
    if (cmp.length) {
      for (const n of cmp) { const p = PKGS.find(x => x.pkgname.toLowerCase() === n); if (p && !CMP.includes(p.pkgname) && CMP.length < 4) CMP.push(p.pkgname); }
      renderCmp(); return showCmp();
    }
    // the "Get now on gurt" badge links to ?app=NAME; older ones used ?q=NAME#packages
    const want = (sp.get("app") || (location.hash === "#packages" ? t : "")).trim().toLowerCase(); if (!want) return;
    const p = PKGS.find(x => x.pkgname.toLowerCase() === want) || PKGS.find(x => (x.alias || []).some(a => a.toLowerCase() === want));
    if (p) showPkg(p.pkgname); else if (sp.get("app")) { $("#q").value = sp.get("app"); render(); }
  }).catch(() => { $("#count").textContent = "couldn't load the list. try again in a bit"; });
})();
