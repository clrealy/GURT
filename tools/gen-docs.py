#!/usr/bin/env python3
"""gurtproject.org's pages: docs/*.md → site/docs/<name>/index.html, and what every page shares.

  tools/gen-docs.py            writes the articles (the pages job does this; site/docs/ isn't in git)
  tools/gen-docs.py --sync     site/index.html's bar, footer and <head> → the other hand-written pages (PAGES), the list of
                               articles → the front page, and a new ?v= on a stylesheet or script that changed. run it after
                               touching any of those
  tools/gen-docs.py --check    only checks: every link and #anchor goes somewhere, --sync has nothing to do, no emoji

An article starts with "key: value" lines (title, desc, button: "text | link"), then Markdown: ## / ### headings,
paragraphs, - and 1. lists, tables, ![pictures](…), **bold**, `code`, [links](…) and fences: ```sh (commands, with a copy
button) or ```term (a terminal: "$ " lines are what you type)."""
import hashlib, html, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SITE, SRC = ROOT / "site", ROOT / "docs"
ORDER = ["main-gurt", "sources", "pond", "hotwyr", "app", "convert", "safety", "oops", "everywhere"]   # how they're listed
PAGES = {"/": "index.html", "/download/": "download/index.html", "/packages/": "packages/index.html", "/setup/": "setup/index.html", "/404": "404.html"}
URL = "https://gurtproject.org"
esc = html.escape


def png_size(src):   # so the page doesn't jump when the picture arrives
    f = SITE / src.lstrip("/")
    if not f.is_file(): return ""
    b = f.read_bytes()[16:24]
    return f' width="{int.from_bytes(b[:4], "big")}" height="{int.from_bytes(b[4:], "big")}"'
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
            out.append(f'<figure><img src="{esc(m[2])}" alt="{esc(m[1])}" loading="lazy"{png_size(m[2])}><figcaption>{inline(m[1])}</figcaption></figure>')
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
    missing = {"title", "desc", "button"} - set(a)
    if missing:
        raise ValueError(f"docs/{name}.md: no {', '.join(sorted(missing))} at the top")
    a["name"] = name
    a["html"], a["toc"] = render(body)
    return a


def versioned(t):
    """/assets/x.css → /assets/x.css?v=<its hash>: a changed file is never mixed with an old one from somebody's cache"""
    return re.sub(r'(/assets/([\w-]+\.(?:css|js)))(?:\?v=\w+)?(?=")', lambda m: f"{m[1]}?v={hashlib.sha256((SITE / 'assets' / m[2]).read_bytes()).hexdigest()[:8]}", t)


def part(text, name):
    m = re.search(f"<!--{name}-->(.*?)<!--/{name}-->", text, re.S)
    if not m:
        raise ValueError(f"no <!--{name}--> … <!--/{name}-->")
    return m[1]


def frame(path):
    """→ (head, bar, footer) for the page at path: the front page's, with this page marked in the bar"""
    front = versioned((SITE / "index.html").read_text(encoding="utf-8"))
    top = part(front, "top").replace(' aria-current="page"', "")
    top = re.sub(r'(<nav.*?<a href="%s")' % re.escape("/docs/" if path.startswith("/docs/") else path), r'\1 aria-current="page"', top, flags=re.S)
    return part(front, "head"), top, part(front, "foot")


def synced(path, arts):
    """a hand-written page, the way --sync leaves it"""
    text = versioned((SITE / PAGES[path]).read_text(encoding="utf-8"))
    for name, new in zip(("head", "top", "foot"), frame(path)):
        part(text, name)
        text = re.sub(f"(<!--{name}-->).*?(<!--/{name}-->)", lambda m: m[1] + new + m[2], text, flags=re.S)
    if path == "/":
        items = "".join(f'<li><a href="/docs/{a["name"]}/">{esc(a["title"], quote=False)}</a></li>' for a in arts)
        part(text, "docs")
        text = re.sub("(<!--docs-->).*?(<!--/docs-->)", lambda m: m[1] + items + m[2], text, flags=re.S)
    return text


def page(path, title, desc, main, aside):
    head, top, foot = frame(path)
    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{esc(title)} · GURT</title>
<meta name="description" content="{esc(desc)}">
<link rel="canonical" href="{URL}{path}">
<meta name="theme-color" content="#34363c">
<meta property="og:type" content="article"><meta property="og:site_name" content="GURT"><meta property="og:url" content="{URL}{path}">
<meta property="og:title" content="{esc(title)}"><meta property="og:description" content="{esc(desc)}"><meta property="og:image" content="{URL}/assets/social-card.png">
<meta name="twitter:card" content="summary_large_image">
{head.strip()}
</head>
<body>
{top.strip()}
<main class="page">
<div>
{main}
</div>
<div>
{aside}
</div>
</main>
{foot.strip()}
</body>
</html>
"""


def build():
    arts, pages = [load(n) for n in ORDER], {}
    extra = {p.stem for p in SRC.glob("*.md")} - set(ORDER)
    if extra:
        raise ValueError(f"not in ORDER (tools/gen-docs.py): {', '.join(sorted(extra))}")
    def box(title, body):
        return f'<section class="box"><h2>{title}</h2><div class="l links">{body}</div></section>'
    def nav(cur):
        return box("all articles", "".join(f'<a href="/docs/{a["name"]}/"{" aria-current=page" if a["name"] == cur else ""}>{esc(a["title"])}</a>' for a in arts))
    for i, a in enumerate(arts):
        label, _, href = a["button"].partition(" | ")
        nxt = arts[(i + 1) % len(arts)]
        main = (f'<article class="box"><h2><span><a href="/docs/">docs</a> / {esc(a["title"]).lower()}</span></h2><div>\n<h1 class="title">{esc(a["title"])}</h1>\n<p class="lead">{inline(a["desc"])}</p>\n{a["html"]}\n'
                f'<div class="next"><a class="btn" href="{esc(href)}">{esc(label)}</a><a href="/docs/{nxt["name"]}/">next: {esc(nxt["title"])}</a></div>\n</div></article>')
        toc = box("on this page", "".join(f'<a href="#{s}">{esc(t)}</a>' for s, t in a["toc"]))
        fix = box("something wrong?", f'<a href="https://github.com/clrealy/GURT/edit/main/docs/{a["name"]}.md">Fix this page on GitHub</a>')
        pages[f"/docs/{a['name']}/"] = page(f"/docs/{a['name']}/", a["title"], a["desc"], main, toc + nav(a["name"]) + fix)
    main = ('<section class="box"><h1>docs</h1><div><dl class="arts">' +
            "".join(f'<dt><a href="/docs/{a["name"]}/">{esc(a["title"])}</a></dt><dd>{inline(a["desc"])}</dd>' for a in arts) + "</dl></div></section>")
    more = box("everything else", '<a href="https://github.com/clrealy/GURT#readme">The full README</a><a href="https://github.com/clrealy/GURT/blob/main/CHANGELOG.md">What\'s new</a><a href="https://github.com/clrealy/GURT/blob/main/CONTRIBUTING.md">Make a package</a>')
    more += '<section class="box"><h2>in a terminal</h2><div><p><code>gurt help</code> has the short version of all of this, and <code>gurt doctor</code> checks your setup.</p></div></section>'
    pages["/docs/"] = page("/docs/", "Docs", "What gurt can do, one thing at a time: Main GURT, every distro's repos, Pond, Hotwyr, the app and more.", main, more)
    return arts, pages


def check(arts, pages):
    bad, smap = [], (SITE / "sitemap.xml").read_text(encoding="utf-8")
    hand = {p: (SITE / f).read_text(encoding="utf-8") for p, f in PAGES.items()}
    pages = pages | hand
    ids = {p: set(re.findall(r'\bid="([^"]+)"', h)) for p, h in pages.items()}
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
        body = re.sub(r"<script>.*?</script>", "", h[h.index("<body>"):], flags=re.S)
        for href in re.findall(r'(?<![-\w])(?:href|src|action)="([^"]+)"', body):
            link(p, html.unescape(href))
        if e := re.findall("[\U0001F000-\U0001FAFF\u2600-\u27BF\uFE0F]", body):
            bad.append(f"{p}: emoji ({' '.join(sorted(set(e)))}): the site has none")
        if p != "/404" and f"<loc>{URL}{p}</loc>" not in smap:
            bad.append(f"site/sitemap.xml: no {URL}{p}")
    for p in hand:
        if synced(p, arts) != hand[p]:
            bad.append(f"site/{PAGES[p]}: its bar, footer, article list or ?v= is behind: run tools/gen-docs.py --sync")
    return bad


if __name__ == "__main__":
    arts, pages = build()
    if "--sync" in sys.argv:
        for p, f in PAGES.items():
            new = synced(p, arts)
            if new != (SITE / f).read_text(encoding="utf-8"):
                (SITE / f).write_text(new, encoding="utf-8")
                print(f"site/{f} synced")
        arts, pages = build()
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
