#!/usr/bin/env python3
"""docs/*.md → site/docs/<name>/index.html: the articles behind the cards on gurtproject.org's front page.

  tools/gen-docs.py            writes them (the pages job does this; site/docs/ isn't in git)
  tools/gen-docs.py --check    only checks: every link and #anchor goes somewhere, every card has its article, no emoji

An article starts with "key: value" lines (title, desc, button: "text | link", row: the card's text, more: the card's
link), then Markdown: ## / ### headings, paragraphs, - and 1. lists, tables, ![pictures](…), **bold**, `code`, [links](…)
and fences: ```sh (commands, with a copy button) or ```term (a terminal: "$ " lines are what you type)."""
import html, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SITE, SRC = ROOT / "site", ROOT / "docs"
ORDER = ["main-gurt", "sources", "pond", "hotwyr", "app", "convert", "safety", "oops", "everywhere"]   # the cards' order
URL = "https://gurtproject.org"
esc = html.escape


def slug(t):
    return re.sub(r"[^a-z0-9]+", "-", re.sub(r"[`*]", "", t).lower()).strip("-")


def inline(t):
    out = []
    for i, part in enumerate(re.split(r"`([^`]+)`", t)):   # code first: nothing in it is markup
        if i % 2:
            out.append(f"<code>{esc(part)}</code>")
            continue
        out.append(esc(part, quote=False))
    t = "".join(out)
    t = re.sub(r"\[([^\]]+)\]\(([^)\s]+)\)", lambda m: f'<a href="{esc(m[2])}">{m[1]}</a>', t)
    return re.sub(r"(?<!\w)\*([^*\s][^*]*)\*(?!\w)", r"<em>\1</em>", re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t))


def fence(lang, lines):
    if lang == "term":
        body = "\n".join(f'<span class="pr">$</span> <b>{esc(l[2:])}</b>' if l.startswith("$ ") else esc(l) for l in lines)
        return f'<pre class="term" tabindex="0">{body}</pre>'
    text = esc("\n".join(lines))
    return f'<div class="cmdbox"><pre tabindex="0">{text}</pre><button type="button" class="copy">copy</button></div>'


def render(md):
    """→ (html, [(id, heading)])"""
    out, toc, lines, i = [], [], md.strip("\n").split("\n"), 0
    while i < len(lines):
        l = lines[i]
        if not l.strip():
            i += 1
        elif l.startswith("```"):
            j = next((k for k in range(i + 1, len(lines)) if lines[k].startswith("```")), None)
            if j is None:
                raise ValueError(f"a ``` that never ends (line {i + 1})")
            out.append(fence(l[3:].strip(), lines[i + 1:j]))
            i = j + 1
        elif m := re.match(r"(##+) (.+)", l):
            n = len(m[1])
            if n == 2:
                toc.append((slug(m[2]), re.sub(r"[`*]", "", m[2])))
            out.append(f'<h{n} id="{slug(m[2])}">{inline(m[2])}</h{n}>')
            i += 1
        elif m := re.fullmatch(r"!\[([^\]]*)\]\(([^)]+)\)", l.strip()):
            out.append(f'<figure><img src="{esc(m[2])}" alt="{esc(m[1])}" loading="lazy" width="1100" height="700"><figcaption>{inline(m[1])}</figcaption></figure>')
            i += 1
        elif l.startswith("|"):
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                rows.append([c.strip() for c in lines[i].strip().strip("|").split("|")])
                i += 1
            if len({len(r) for r in rows}) != 1 or len(rows) < 3:
                raise ValueError(f"a lopsided table (ends on line {i})")
            head = "".join(f"<th>{inline(c)}</th>" for c in rows[0])
            body = "".join("<tr>" + "".join(f"<td>{inline(c)}</td>" for c in r) + "</tr>" for r in rows[2:])
            out.append(f'<div class="tblwrap"><table><thead><tr>{head}</tr></thead><tbody>{body}</tbody></table></div>')
        elif re.match(r"(- |\d+\. )", l):
            tag, items = ("ul" if l.startswith("- ") else "ol"), []
            while i < len(lines) and re.match(r"(- |\d+\. )", lines[i]):
                items.append(re.sub(r"^(- |\d+\. )", "", lines[i]))
                i += 1
            out.append(f"<{tag}>" + "".join(f"<li>{inline(x)}</li>" for x in items) + f"</{tag}>")
        else:
            p = []
            while i < len(lines) and lines[i].strip() and not re.match(r"(```|##|\||!\[|- |\d+\. )", lines[i]):
                p.append(lines[i])
                i += 1
            out.append(f"<p>{inline(' '.join(p))}</p>")
    return "\n".join(out), toc


def load(name):
    text = (SRC / f"{name}.md").read_text(encoding="utf-8")
    head, _, body = text.partition("\n\n")
    a = dict(l.split(": ", 1) for l in head.split("\n"))
    missing = {"title", "desc", "button", "row", "more"} - set(a)
    if missing:
        raise ValueError(f"docs/{name}.md: no {', '.join(sorted(missing))} at the top")
    a["name"] = name
    a["html"], a["toc"] = render(body)
    return a


def tokens():
    """the site's colors, so there's one place to change them (index.html)"""
    css = (SITE / "index.html").read_text(encoding="utf-8")
    return css[css.index(":root{"):css.index("*{box-sizing")]


CSS = """
*{box-sizing:border-box}
html{scroll-padding-top:60px}
body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.6 var(--sans)}
code,pre{font-family:var(--mono);font-variant-ligatures:none}
.wrap{max-width:1080px;margin:0 auto;padding:0 16px}
.topnav{position:sticky;top:0;z-index:10;background:#0b0c0e;border-bottom:1px solid #26272c}
.navin{display:flex;align-items:center;gap:14px;height:48px}
.navbrand{font:800 15px var(--mono);color:#fff;text-decoration:none}
.navlinks{display:flex;gap:2px;flex:1;min-width:0;overflow-x:auto;scrollbar-width:none}
.navlinks a{color:#b8b8c0;text-decoration:none;font:600 13px var(--mono);padding:6px 9px;border-radius:var(--r);white-space:nowrap}
.navlinks a:hover,.navlinks a:focus-visible,.navlinks a[aria-current]{color:#fff;background:#1c1d21;outline:none}
#themebtn{flex:none;height:30px;padding:0 8px;font:600 12px var(--mono);background:#16171a;border:1px solid #2f3036;border-radius:var(--r);color:#e7e7ea;cursor:pointer}
#themebtn:hover{border-color:#6b6b74}
.cols{display:grid;grid-template-columns:minmax(0,1fr) 230px;gap:44px;align-items:start;padding-top:30px;padding-bottom:44px}
article{min-width:0;max-width:720px}
h1{font:800 34px/1.15 var(--sans);letter-spacing:-.02em;margin:0 0 8px}
.lead{margin:0 0 22px;color:var(--muted);font-size:17px}
h2{font:800 21px/1.25 var(--sans);margin:34px 0 8px}
h3{font:700 17px var(--sans);margin:22px 0 6px}
p{margin:0 0 14px}
ul,ol{margin:0 0 14px;padding-left:22px}li{margin:5px 0}
article a{color:inherit;text-decoration:underline;text-decoration-color:var(--accent);text-decoration-thickness:2px;text-underline-offset:3px}
article a:hover{background:var(--hl)}
p code,li code,td code,h2 code{font-size:.87em;background:var(--tag);padding:1px 5px;border-radius:var(--r);overflow-wrap:anywhere}
pre{margin:0;padding:11px 13px;font-size:13.5px;line-height:1.55;overflow-x:auto}
.cmdbox{position:relative;margin:0 0 16px;background:var(--code);border:1px solid var(--edge);border-radius:var(--r)}
.cmdbox pre{padding-right:66px}
.copy{position:absolute;top:6px;right:6px;font:600 12px var(--mono);padding:4px 8px;background:var(--panel);color:var(--ink);border:1px solid var(--edge);border-radius:var(--r);cursor:pointer}
.copy:hover,.copy:focus-visible{border-color:var(--accent);outline:none}
.term{margin:0 0 16px;background:#0b0c0e;color:#b8b8c0;border:1px solid var(--edge);border-radius:var(--r);white-space:pre-wrap;overflow-wrap:anywhere}
.term .pr{color:#7fdc7f}.term b{color:#fff;font-weight:600}
.tblwrap{overflow-x:auto;margin:0 0 16px;border:1px solid var(--edge);border-radius:var(--r)}
table{border-collapse:collapse;width:100%;font-size:14.5px}
th,td{text-align:left;vertical-align:top;padding:7px 11px;border-top:1px solid var(--line)}
th{border-top:0;background:var(--tag);font:700 13px var(--mono)}
td:first-child{white-space:nowrap}
@media (max-width:600px){td:first-child{white-space:normal}th,td{padding:7px 8px}}
figure{margin:4px 0 20px}
figure img{display:block;width:100%;height:auto;border:1px solid var(--edge);border-radius:var(--r)}
figcaption{margin-top:5px;font-size:13.5px;color:var(--muted)}
aside{position:sticky;top:78px;font-size:14px}
aside h2{font:700 13px var(--mono);margin:20px 0 4px;padding-bottom:5px;border-bottom:1px solid var(--edge)}
aside a.link{display:block;padding:4px 8px;margin-left:-8px;color:var(--muted);text-decoration:none;border-left:2px solid transparent}
aside a.link:hover,aside a.link:focus-visible{color:var(--ink);background:var(--tag);outline:none}
aside a.link[aria-current]{color:var(--ink);border-left-color:var(--accent);font-weight:600}
.btn{display:inline-block;font:700 13.5px var(--mono);padding:9px 13px;background:var(--accent);color:var(--accent-ink);border:1px solid var(--accent);border-radius:var(--r);text-decoration:none}
.btn:hover,.btn:focus-visible{border-color:var(--ink);outline:none}
.next{display:flex;justify-content:space-between;gap:12px;flex-wrap:wrap;margin-top:36px;padding-top:14px;border-top:1px solid var(--edge);font:600 14px var(--mono)}
.edit{margin:18px 0 0;font-size:13.5px;color:var(--muted)}
.rows{border:1px solid var(--edge);border-radius:var(--r)}
.rows a{display:grid;grid-template-columns:170px minmax(0,1fr);gap:14px;padding:10px 12px;border-top:1px solid var(--edge);text-decoration:none;color:var(--ink)}
.rows a:first-child{border-top:0}.rows a:hover,.rows a:focus-visible{background:var(--tag);outline:none}
.rows b{font:700 14px/1.6 var(--mono)}.rows span{color:var(--muted);font-size:15px}
footer{background:#0b0c0e;color:#9a9aa3;border-top:4px solid;border-image:linear-gradient(90deg,var(--c-red) 0 25%,var(--accent) 25% 50%,var(--c-green) 50% 75%,var(--c-blue) 75%) 1;padding:18px 0;font-size:13.5px}
footer .wrap{display:flex;gap:16px;flex-wrap:wrap;align-items:center}footer a{color:#b8b8c0}footer img{display:block}
@media (max-width:860px){.cols{grid-template-columns:minmax(0,1fr);gap:28px;padding-top:22px}aside{position:static;border-top:1px solid var(--edge);padding-top:16px}h1{font-size:28px}aside .toc{display:none}}
@media (max-width:560px){.rows a{grid-template-columns:minmax(0,1fr);gap:0}}
"""

JS = """
const root = document.documentElement, tb = document.getElementById("themebtn");
const label = () => { tb.textContent = root.dataset.theme === "light" ? "dark" : "light"; tb.setAttribute("aria-label", tb.textContent + " mode"); };
tb.onclick = () => { root.dataset.theme = root.dataset.theme === "light" ? "dark" : "light"; try { localStorage.setItem("gurt-theme", root.dataset.theme); } catch {} label(); };
label();
document.querySelectorAll(".copy").forEach(b => b.onclick = async () => {
  try { await navigator.clipboard.writeText(b.previousElementSibling.textContent); b.textContent = "copied"; } catch { b.textContent = "select it"; }
  setTimeout(() => { b.textContent = "copy"; }, 1500);
});
"""


def page(path, title, desc, main, aside):
    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{esc(title)} · GURT</title>
<meta name="description" content="{esc(desc)}">
<link rel="canonical" href="{URL}{path}">
<meta property="og:type" content="article"><meta property="og:site_name" content="GURT"><meta property="og:url" content="{URL}{path}">
<meta property="og:title" content="{esc(title)}"><meta property="og:description" content="{esc(desc)}"><meta property="og:image" content="{URL}/assets/social-card.png">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" type="image/svg+xml" href="/assets/favicon.svg?v=4"><link rel="icon" type="image/png" href="/assets/favicon.png?v=4">
<link rel="apple-touch-icon" href="/assets/apple-touch-icon.png?v=4">
<script>document.documentElement.dataset.theme = "dark"; try {{ const t = localStorage.getItem("gurt-theme"); if (t === "light" || t === "dark") document.documentElement.dataset.theme = t; }} catch {{}}</script>
<style>
{tokens()}{CSS}</style>
</head>
<body>
<nav class="topnav" aria-label="Site"><div class="wrap navin">
  <a class="navbrand" href="/">GURT</a>
  <div class="navlinks"><a href="/#get">Download</a><a href="/#packages">Packages</a><a href="/#builder">Build your setup</a><a href="/docs/" aria-current="true">Docs</a><a href="https://github.com/clrealy/GURT">GitHub</a></div>
  <button id="themebtn" type="button"></button>
</div></nav>
<div class="wrap cols">
<article>
{main}
</article>
<aside>
{aside}
</aside>
</div>
<footer><div class="wrap"><img src="/assets/john.svg" alt="John, GURT's duck" width="34" height="38"><a href="/">gurtproject.org</a><a href="https://github.com/clrealy/GURT">source code</a><a href="https://github.com/clrealy/GURT/issues">report a bug</a></div></footer>
<script>{JS}</script>
</body>
</html>
"""


def build():
    arts, pages = [load(n) for n in ORDER], {}
    extra = {p.stem for p in SRC.glob("*.md")} - set(ORDER)
    if extra:
        raise ValueError(f"not in ORDER (tools/gen-docs.py): {', '.join(sorted(extra))}")
    def nav(cur):
        return "<h2>All articles</h2>" + "".join(f'<a class="link" href="/docs/{a["name"]}/"{" aria-current=page" if a["name"] == cur else ""}>{esc(a["title"])}</a>' for a in arts)
    for i, a in enumerate(arts):
        label, _, href = a["button"].partition(" | ")
        nxt = arts[(i + 1) % len(arts)]
        main = (f'<h1>{esc(a["title"])}</h1>\n<p class="lead">{inline(a["desc"])}</p>\n{a["html"]}\n'
                f'<div class="next"><a href="/#features">back to the front page</a><a href="/docs/{nxt["name"]}/">next: {esc(nxt["title"])}</a></div>\n'
                f'<p class="edit">Something wrong or missing here? <a href="https://github.com/clrealy/GURT/edit/main/docs/{a["name"]}.md">Fix this page on GitHub</a>.</p>')
        toc = '<div class="toc"><h2>On this page</h2>' + "".join(f'<a class="link" href="#{s}">{esc(t)}</a>' for s, t in a["toc"]) + "</div>"
        pages[f"/docs/{a['name']}/"] = page(f"/docs/{a['name']}/", a["title"], a["desc"], main, f'<a class="btn" href="{esc(href)}">{esc(label)}</a>{toc}{nav(a["name"])}')
    rows = '<div class="rows">' + "".join(f'<a href="/docs/{a["name"]}/"><b>{esc(a["title"])}</b><span>{inline(a["desc"])}</span></a>' for a in arts) + "</div>"
    main = ('<h1>Docs</h1>\n<p class="lead">What gurt can do, one thing at a time.</p>\n' + rows +
            '\n<h2>Everything else</h2>\n<p>The <a href="https://github.com/clrealy/GURT#readme">full README</a> has every command, every setting and the parts for people who make packages. In a terminal, <code>gurt help</code> has the short version.</p>')
    pages["/docs/"] = page("/docs/", "Docs", "What gurt can do, one thing at a time: Main GURT, every distro's repos, Pond, Hotwyr, the app and more.", main, '<a class="btn" href="/#get">get GURT</a>')
    return arts, pages


def check(arts, pages):
    bad, front, smap = [], (SITE / "index.html").read_text(encoding="utf-8"), (SITE / "sitemap.xml").read_text(encoding="utf-8")
    ids = {p: set(re.findall(r'\bid="([^"]+)"', h)) for p, h in pages.items()}
    ids["/"] = set(re.findall(r'\bid="([^"]+)"', front))
    def link(where, href):
        if re.match(r"(https?|gpm|mailto):", href) or href.startswith("data:"):
            if "github.com/clrealy/GURT/" in href and "/main/" in href and not (ROOT / href.split("/main/")[1].split("#")[0]).exists():
                bad.append(f"{where}: {href} isn't in the repo")
            return
        path, _, anchor = href.partition("#")
        path = path.split("?")[0] or where
        if path in ids:
            if anchor and anchor not in ids[path]:
                bad.append(f"{where}: {href}: no #{anchor} there")
        elif not (SITE / path.lstrip("/")).is_file():
            bad.append(f"{where}: {href} goes nowhere")
    for p, h in pages.items():
        body = h[h.index("<body>"):]
        for href in re.findall(r'\b(?:href|src)="([^"]+)"', body):
            link(p, html.unescape(href))
        if e := re.findall("[\U0001F000-\U0001FAFF\u2600-\u27BF\uFE0F]", body):
            bad.append(f"{p}: emoji ({' '.join(sorted(set(e)))}): the site has none")
        if f"<loc>{URL}{p}</loc>" not in smap:
            bad.append(f"site/sitemap.xml: no {URL}{p}")
    for href in re.findall(r'href="(/?docs/[^"]*)"', front):
        link("/", "/" + href.lstrip("/"))
    want = [(f"docs/{a['name']}/", a["title"], a["row"], a["more"]) for a in arts]
    have = [tuple(map(html.unescape, m)) for m in re.findall(r'<a class="frow" href="([^"]+)"><b>(.*?)</b><span>(.*?)</span><i>(.*?) →</i></a>', front)]
    if have != want:
        bad.append("site/index.html: the feature cards don't match docs/*.md (tools/gen-docs.py --cards prints them)")
    return bad


def cards(arts):
    return "\n".join(f'      <a class="frow" href="docs/{a["name"]}/"><b>{esc(a["title"], quote=False)}</b><span>{esc(a["row"], quote=False)}</span><i>{esc(a["more"], quote=False)} →</i></a>' for a in arts)


if __name__ == "__main__":
    arts, pages = build()
    if "--cards" in sys.argv:
        print(cards(arts))
        sys.exit()
    bad = check(arts, pages)
    for b in bad:
        print(f"::error::{b}")
    if bad:
        sys.exit(1)
    if "--check" not in sys.argv:
        for p, h in pages.items():
            d = SITE / p.strip("/")
            d.mkdir(parents=True, exist_ok=True)
            (d / "index.html").write_text(h, encoding="utf-8")
    print(f"{len(arts)} articles ok")
