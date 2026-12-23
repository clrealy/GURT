"use strict";
// /setup/: tick apps, copy one command. #setup=apps=a,b opens somebody's shared setup
const PICKED = new Set();
let BCAT = "all", room = PAGE, PACKS = [];
const order = Object.keys(CATS);
try { (sessionStorage.getItem("gurt-picks") || "").split(",").filter(Boolean).forEach(a => PICKED.add(a)); } catch {}   // a look at another page doesn't lose them
const fossOnly = () => $("#fossonly").checked;

function renderApps() {
  const t = $("#bq").value.trim().toLowerCase(), have = order.filter(c => PKGS.some(p => catOf(p) === c));
  $("#bcats").innerHTML = ["all", ...have].map(c => `<button type="button" class="chip${BCAT === c ? " on" : ""}" data-c="${c}" aria-pressed="${BCAT === c}">${c === "all" ? "everything" : CATS[c]}</button>`).join("");
  const apps = PKGS.filter(p => (BCAT === "all" || catOf(p) === BCAT) && (!t || words(p).includes(t)) && !(fossOnly() && isClosed(p)))
    .sort((a, b) => order.indexOf(catOf(a)) - order.indexOf(catOf(b)) || isClosed(a) - isClosed(b) || a.pkgname.localeCompare(b.pkgname));
  $("#bcount").textContent = `${apps.length.toLocaleString("en")} app${apps.length === 1 ? "" : "s"}`;
  let html = "", last = "";
  for (const p of apps.slice(0, room)) {
    const c = catOf(p); if (c !== last) { html += (last ? "</div>" : "") + `<h3 class="cat">${esc(CATS[c])}</h3><div class="bgrid">`; last = c; }
    const on = PICKED.has(p.pkgname), desc = noEmoji(p.pkgdesc).replace(/\s*\((Flathub|official repo[^)]*)\)\s*$/, "").replace(/^[^—]*—\s*/, "");
    html += `<label class="bapp${on ? " on" : ""}" title="${esc(noEmoji(p.pkgdesc))}"><input type="checkbox" data-n="${esc(p.pkgname)}"${on ? " checked" : ""}>${pkgIcon(p)}<span><b>${esc(p.pkgname)}</b><small>${isClosed(p) ? "closed source · " : ""}${esc(desc)}</small></span></label>`;
  }
  $("#bgroups").innerHTML = html ? html + "</div>" : `<div class="empty">nothing matched womp womp</div>`;
  const left = apps.length - room;
  $("#bmore").hidden = left <= 0; $("#bmore").textContent = `show ${Math.min(PAGE, left)} more (${left.toLocaleString("en")} left)`;
  renderPacks();
}
// package packs (packs.map): a bunch of apps for one thing; a click ticks them all (gurt pack <id> does the same)
const packApps = k => k.apps.filter(a => { const p = PKGS.find(x => x.pkgname === a); return p && !(fossOnly() && isClosed(p)); });
function renderPacks() {
  $("#packbox").hidden = !PACKS.length || !PKGS.length;
  $("#bpacks").innerHTML = PACKS.map(k => {
    const apps = packApps(k), on = apps.length > 0 && apps.every(a => PICKED.has(a));
    return `<button type="button" class="chip${on ? " on" : ""}" data-pack="${esc(k.id)}" aria-pressed="${on}" title="${esc(k.desc + ": " + apps.join(" ") + "  (gurt pack " + k.id + ")")}">${esc(k.name)}<small>${apps.length}</small></button>`;
  }).join("");
}
function renderCart() {
  const names = [...PICKED].sort();
  try { sessionStorage.setItem("gurt-picks", names.join(",")); } catch {}
  $("#cart").classList.toggle("nothing", !names.length); document.body.classList.toggle("carted", names.length > 0);
  $("#cartnone").hidden = names.length > 0; $("#cartfull").hidden = !names.length;
  $("#cartn").textContent = names.length ? `${names.length} app${names.length === 1 ? "" : "s"}` : "";
  $("#cartcmd").textContent = `gurt install ${names.join(" ")}`;
  $("#cartnames").innerHTML = names.map(n => `<button class="chip" type="button" data-drop="${esc(n)}" title="take it out">${esc(n)} ×</button>`).join("");
  $("#cartopen").href = "gpm://setup?apps=" + names.map(encodeURIComponent).join(",");
}
const redo = () => { renderApps(); renderCart(); };
$("#bpacks").addEventListener("click", e => {
  const b = e.target.closest("[data-pack]"); if (!b) return;
  const apps = packApps(PACKS.find(x => x.id === b.dataset.pack)), on = apps.every(a => PICKED.has(a));
  apps.forEach(a => on ? PICKED.delete(a) : PICKED.add(a)); redo();
});
$("#bcats").addEventListener("click", e => { const b = e.target.closest("[data-c]"); if (!b) return; BCAT = b.dataset.c; room = PAGE; renderApps(); });
$("#bgroups").addEventListener("change", e => {
  const n = e.target.dataset.n; if (!n) return;
  e.target.checked ? PICKED.add(n) : PICKED.delete(n); e.target.closest(".bapp").classList.toggle("on", e.target.checked);
  SFX.play(e.target.checked ? "pick" : "unpick"); renderCart(); renderPacks();
});
$("#bmore").addEventListener("click", () => { room += PAGE; renderApps(); });
$("#bq").addEventListener("input", () => { room = PAGE; renderApps(); });
$("#fossonly").addEventListener("change", () => { room = PAGE; renderApps(); });
$("#cartnames").addEventListener("click", e => { const b = e.target.closest("[data-drop]"); if (b) { PICKED.delete(b.dataset.drop); redo(); } });
$("#cartclear").addEventListener("click", () => { PICKED.clear(); redo(); });
$("#cartcopy").addEventListener("click", () => copyText($("#cartcopy"), $("#cartcmd").textContent));
$("#cartlink").addEventListener("click", () => copyText($("#cartlink"), `${location.origin}/setup/#setup=apps=${[...PICKED].sort().map(encodeURIComponent).join(",")}`));
// no GURT yet? save the picks as a list: the setup wizard's import puts them in its install
$("#cartsave").addEventListener("click", () => {
  const txt = `# my gurt apps — from ${location.host || "the GURT site"}, ${new Date().toISOString().slice(0, 10)}\n# get GURT (download the GURT Setup Wizard), then import this list in its starter apps step\n` + [...PICKED].sort().join("\n") + "\n";
  const a = document.createElement("a"); a.href = URL.createObjectURL(new Blob([txt], {type: "text/plain"})); a.download = "my-gurt-apps.txt";
  document.body.appendChild(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(a.href), 2000);
  flash($("#cartsave"), "saved ✓");
});

// setup links: /setup/#setup=apps=a,b → those apps picked here, one click from GURT's wizard
const SPEC_OK = s => s.length <= 200 && /^[A-Za-z0-9][A-Za-z0-9._+°:@\/-]*$/.test(s) && !s.includes("..");
function openSetupLink() {
  const m = location.hash.match(/^#setup=(.*)$/); if (!m) return;
  const apps = (new URLSearchParams(m[1]).get("apps") || "").split(",").map(a => a.trim()).filter(SPEC_OK).slice(0, 60);
  if (!apps.length) return;
  apps.forEach(a => PICKED.add(a));
  const other = apps.filter(a => !PKGS.some(p => p.pkgname === a)).length;
  $("#setupnote").innerHTML = `Someone shared a setup with you: <b>${apps.length} app${apps.length === 1 ? "" : "s"}</b>${other ? ` (${other} from other sources)` : ""}, picked below. <a href="gpm://setup?apps=${apps.map(encodeURIComponent).join(",")}">open it in GURT</a>, or <a href="/download/">get GURT first</a>.`;
  $("#setupnote").hidden = false;
}
addEventListener("hashchange", () => { openSetupLink(); redo(); });

// ── app lottery ──
let spinning = false;
$("#lotto").addEventListener("click", () => {
  if (spinning || !PKGS.length) return;
  const pool = BCAT === "all" ? PKGS : PKGS.filter(p => catOf(p) === BCAT), pick = () => pool[Math.floor(Math.random() * pool.length)];
  const win = pick(), box = $("#lottowin");
  box.hidden = false; spinning = true; let i = 0;
  const tick = () => {
    if (i++ < 18) { SFX.play("tick"); box.innerHTML = `<div class="spin">${esc(pick().pkgname)}</div>`; return setTimeout(tick, 40 + i * 6); }
    spinning = false; SFX.play("jackpot");
    box.innerHTML = `<div class="spin">${esc(win.pkgname)}</div><p>${esc(noEmoji(win.pkgdesc))}</p><p class="row2"><button class="btn small" id="lwadd" type="button">${PICKED.has(win.pkgname) ? "in your setup ✓" : "add it"}</button><a class="btn ghost small" href="/packages/?app=${encodeURIComponent(win.pkgname)}">what's this?</a></p>`;
    $("#lwadd").onclick = () => { PICKED.add(win.pkgname); redo(); $("#lwadd").textContent = "added ✓"; };
    $("#lotto").textContent = "spin again";
  };
  tick();
});

fetch("/packs.map").then(r => r.ok ? r.text() : "").then(t => {
  PACKS = t.split("\n").filter(l => l && !l.startsWith("#") && l.includes("|")).map(l => {
    const [id, name, desc, apps] = l.split("|"); return { id, name, desc, apps: (apps || "").trim().split(/\s+/).filter(Boolean) };
  });
  renderPacks();
}).catch(() => {});
renderCart();
loadPkgs().then(() => { openSetupLink(); redo(); }).catch(() => { $("#bcount").textContent = "couldn't load the list. try again in a bit"; });
