"use strict";
// Main GURT's list, for the pages that show it (packages, build your setup)
const PAGE = 100;   // rows at a time: all 2,700 at once made a page as tall as a building
// the people who run GURT get an owner badge next to their name
const OWNERS = ["clrealy"];
// mostly free software: closed-source apps (by their license) get a label and come after the free ones
const CLOSED_RE = /proprietary|^custom$|licenseref-(?!kde-accepted)|sspl|(^|[- ])n[cd]([- ]|$)|sul-1|freeware|shareware/i;
const fossOf = p => { const l = String(p.license || "").trim().toLowerCase(); return !l || l.startsWith("see ") || l === "unknown" || l === "other" ? "unknown" : CLOSED_RE.test(l) ? "closed" : "foss"; };
const isClosed = p => fossOf(p) === "closed";
const noEmoji = t => String(t || "").replace(/[\p{Extended_Pictographic}\uFE0F\u200D]/gu, "").replace(/\s{2,}/g, " ").trim();   // recipes' text can have emoji; the site shows none
const isOwner = u => OWNERS.includes(String(u || "").toLowerCase());
const ownerBadge = u => isOwner(u) ? ` <span class="owner" title="runs GURT">owner</span>` : "";
const ago = t => { const d = (Date.now()/1000 - t)/86400; return d < 1 ? "today" : d < 2 ? "yesterday" : d < 60 ? Math.floor(d)+" days ago" : new Date(t*1000).toLocaleDateString(); };

// app logos: Flathub's / the recipe's icon, else its first letter
const pkgIcon = p => p.icon ? `<span class="ico" data-n="${esc(p.pkgname)}"><img alt="" loading="lazy" src="${esc(p.icon)}"></span>`
  : `<span class="ico letter" aria-hidden="true">${esc((p.pkgname || "?")[0].toUpperCase())}</span>`;
document.addEventListener("error", e => {
  const im = e.target; if (!(im instanceof HTMLImageElement) || !im.parentElement || !im.parentElement.classList.contains("ico")) return;
  const box = im.parentElement; box.classList.add("letter"); box.textContent = (box.dataset.n || "?")[0].toUpperCase();
}, true);
const CATS = {browsers:"Browsers", chat:"Chat & email", media:"Media", creative:"Creative", office:"Office & notes",
  dev:"Dev", cli:"Terminal tools", gaming:"Gaming", internet:"Files & remote", system:"System", security:"Security", fun:"Fun", other:"Other"};
const catOf = p => CATS[p.category] ? p.category : "other";
let PKGS = [];
const loadPkgs = () => fetch("/packages.json").then(r => r.json()).then(d => { PKGS = d.packages; return PKGS; });
const words = p => (p.pkgname + " " + (p.pkgdesc || "") + " " + (p.alias || []).join(" ")).toLowerCase();
const closedMark = p => isClosed(p) ? `<i class="closed" title="closed source (license: ${esc(p.license)})">closed source</i>` : "";
const verOf = p => p.via_type === "flatpak" ? "Flathub" : p.via_type === "snap" ? "Snap Store" : p.via_repo ? "official repo" : `${p.pkgver}-${p.pkgrel}`;
