"""The pages. build.py runs the examples; this turns content.py and the saved outputs into HTML."""
import html, json, pathlib, re, subprocess, sys

from content import SOURCES, GROUPS, E

WEB = pathlib.Path(__file__).resolve().parent
REPO = WEB.parent
OUT = WEB / "outputs"
esc = lambda s: html.escape(s, quote=False)


def err(id, title, r, st):
    e = E(id, title, r, st, "live")
    e["error"] = True
    return e


# examples of the pages that are not about one source
EXTRA = [
    E("x_first", "Collect and look",
      'library(gleanly)\nd <- gleanly("hackernews", search = "spreadsheet", limit = 20, pseudonymize = TRUE)\ndim(d)\nd$short <- substr(d$text, 1, 40)\nhead(d[, c("date", "author", "short")], 3)',
      'gleanly hackernews, search(spreadsheet) limit(20) pseudonymize clear\ncount\nlist date author text if _n <= 3, string(40)'),
    E("x_count", "Count before you read",
      'd <- gleanly("hackernews", search = "spreadsheet", limit = 20, pseudonymize = TRUE)\nsum(grepl("spreadsheet", d$text, ignore.case = TRUE))\nd$type <- ifelse(d$replyto == "", "story", "comment")\ntable(d$type)\nwrite.csv(d, "spreadsheet.csv", row.names = FALSE)',
      'gleanly hackernews, search(spreadsheet) limit(20) pseudonymize clear\ncount if strpos(lower(text), "spreadsheet")\ngenerate type = cond(replyto == "", "story", "comment")\ntabulate type\nexport delimited using spreadsheet.csv, replace'),
    E("x_keep", "Keep, look, update, reload",
      'd <- gleanly("hackernews", search = "spreadsheet", limit = 10, saving = "job")\ngly_status("job")$posts\nd <- gly_update("job", limit = 10)\nd <- gly_read("job", pseudonymize = TRUE)\nnrow(d)',
      'gleanly hackernews, search(spreadsheet) limit(10) saving(job) clear\ngleanly status job\ngleanly update job, limit(10)\ngleanly read job, clear pseudonymize\ncount'),
    E("x_resume", "Stop at a limit and resume",
      'd <- gleanly("bluesky", account = "bsky.app", saving = "bsky", limit = 20)\nd <- gleanly("bluesky", account = "bsky.app", saving = "bsky", limit = 40, resume = TRUE)\nattr(d, "gleanly")$collected',
      'gleanly bluesky, account(bsky.app) saving(bsky) limit(20) clear\ngleanly bluesky, account(bsky.app) saving(bsky) limit(40) resume clear\ndisplay r(n)'),
    E("x_period", "A period",
      'd <- gleanly("federalregister", search = "water", since = "2026-03-01", until = "2026-03-31", limit = 5)\nrange(d$date)',
      'gleanly federalregister, search(water) since(2026-03-01) until(2026-03-31) limit(5) clear\nsummarize date, format'),
    E("x_accounts", "One row per account",
      'd <- gleanly("hackernews", search = "spreadsheet", limit = 20, pseudonymize = TRUE)\nhead(gly_attributes(d)[, c("author", "nposts", "replies_sent")], 3)',
      'gleanly hackernews, search(spreadsheet) limit(20) pseudonymize clear\ngleanly attributes\nlist author nposts replies_sent if _n <= 3'),
    E("x_server", "Look up an account and a server",
      'gly_lookup("mastodon", "Mastodon@mastodon.social")[c("acct", "followers", "posts")]\ngly_instance("mastodon.social")[c("title", "users")]',
      'gleanly lookup mastodon Mastodon@mastodon.social\ngleanly instance mastodon, server(mastodon.social)'),
    E("x_install", "Install the Stata package", None, 'net install gleanly, from("{REPO}/stata") replace\ngleanly version'),
    err("e_source", "A source that does not exist", 'library(gleanly)\ngleanly("imdb", movie = "Inception")', 'gleanly imdb, movie(Inception) clear'),
    err("e_two", "Two things to collect at once", 'library(gleanly)\ngleanly("hackernews", search = "x", account = "y")', 'gleanly hackernews, search(x) account(y) clear'),
    err("e_offer", "Something this source does not offer", 'library(gleanly)\ngleanly("steam", movie = "Inception")', 'gleanly steam, movie(Inception) clear'),
    err("e_key", "A key that is not set", 'library(gleanly)\ngleanly("guardian", search = "climate")', 'gleanly guardian, search(climate) clear'),
    err("e_server", "Mastodon without a server", 'library(gleanly)\ngleanly("mastodon", hashtag = "rstats")', 'gleanly mastodon, hashtag(rstats) clear'),
    err("e_resume", "Resume where it is not possible", 'library(gleanly)\ngleanly("steam", product = "949230", saving = "job", resume = TRUE)', 'gleanly steam, product(949230) saving(job) resume clear'),
]
BY_ID = {e["id"]: e for e in EXTRA}

# Stata option, R argument, default, meaning
OPTIONS = [
    ("How much", [
        ("limit(#)", "limit", "100; all of it for bundestag, parlamint, ungd, manifesto; social conversations are collected whole", "at most this many texts"),
        ("since(date), until(date)", "since, until", "none", "only texts of these days (UTC): 2026-03-01 or 1mar2026"),
        ("maxtime(#)", "maxtime", "0 (no limit)", "social networks: stop after this many minutes"),
        ("pause(#)", "pause", "1", "seconds between requests; do not lower it"),
        ("norateLimit", "ratelimit", "wait", "do not wait when a service says few requests are left")]),
    ("What is kept", [
        ("notext", "notext", "off", "drop texts and titles"),
        ("pseudonymize", "pseudonymize", "off", "replace account names; see the data protection page"),
        ("seed(#)", "seed", "20261221", "order of the pseudonyms"),
        ("mapping(file)", "mapping", "not written", "write names and pseudonyms to a file; keep it apart or destroy it"),
        ("reposts", "reposts", "off", "keep what an account shared but did not write"),
        ("clear", "(not needed)", "", "Stata: replace the data in memory"),
        ("append", "append (a data frame)", "off", "add only new texts to earlier ones; not with pseudonymize")]),
    ("Keeping a collection", [
        ("saving(folder)", "saving", "not kept", "keep every answer in a folder"),
        ("resume", "resume", "off", "social networks: continue a stopped collection"),
        ("update", "update", "off", "fetch what is new into the folder"),
        ("noload", "load = FALSE", "load", "keep in the folder only"),
        ("keyfile(file)", "keyfile", "~/.gleanly/keys.txt", "another file of keys")]),
    ("Social networks", [
        ("server(host)", "server", "from the link or name", "Mastodon, Lemmy, Discourse: the server to ask"),
        ("site(name)", "site (or server)", "stackoverflow", "Stack Exchange: the site"),
        ("public", "public", "", "Mastodon, Lemmy: the public timeline"),
        ("local", "local", "off", "with public: only the server's own accounts"),
        ("home (or timeline)", "home", "", "your own timeline (needs a login)"),
        ("token (or login)", "token", "off", "Mastodon: send your token"),
        ("frontpage", "frontpage", "", "Hacker News: the front page")]),
    ("Particular sources", [
        ("language(name)", "language", "Steam english; Switzerland de; Wikipedia en", "language of reviews, debates or the Wikipedia"),
        ("country(code)", "country", "us", "App Store country"),
        ("sittings(#)", "sittings", "1", "how many of the newest sittings"),
        ("sitting(#)", "sitting", "", "Bundestag: one sitting"),
        ("term(#)", "term", "21", "Bundestag, Austria: parliamentary term"),
        ("house(name)", "house", "both (Austria: nr)", "UK: commons or lords; Austria: nr or br"),
        ("year(#)", "year", "this year", "European Parliament, Finland, central banks"),
        ("form(name)", "form", "10-K", "SEC: kind of filing"),
        ("version(name)", "version", "2025-1", "Manifesto Project corpus version")]),
]
TARGETS = ["account", "author", "thread", "search", "hashtag", "latest", "followers", "following", "reposters", "likers", "quotes",
           "findaccounts", "listmembers", "listposts", "packmembers", "feed", "community", "repository", "history", "product",
           "movie", "tv", "party", "company", "folder"]

COLUMNS = [
    ("platform", "the source"), ("id", "identifier of the text"), ("author", "account or speaker"), ("name", "display name or role"),
    ("date", "date and time, UTC"), ("text", "the text, without pictures"), ("replyto", "id of the text it answers"), ("url", "address of the text"),
    ("likes", "likes, points, votes or signatures at the moment of collection"), ("reposts", "reposts or boosts"), ("replies", "number of replies"),
    ("language", "language, where the source says"), ("repost", "shared by the account, written by someone else"), ("rating", "rating given with a review"),
    ("party", "party or group of a speaker"), ("title", "what it is about: headline, film, market, debate"),
    ("category", "what a source groups by that is not a party: document type, section, journal, court, country")]
SOCIAL = [("replyto_author", "who wrote the text answered"), ("repost_of, repost_of_author", "what was reposted, and by whom written"),
          ("quote_of, quote_of_author", "what is quoted"), ("mentions", "accounts mentioned"), ("hashtags", "hashtags"), ("urls", "links in the text"),
          ("quotes", "number of quotes"), ("author_id", "number of the account")]
ACCOUNTS = [("platform, author, name", "source and account"), ("date", "when the account was made"), ("text", "the profile text"),
            ("followers, following, statuses", "counts"), ("url, urls, author_id", "addresses and number"), ("from, to, target", "the tie: who follows, likes or reposts whom, and what was asked for")]

NAV = [("Start", [("index.html", "Overview"), ("stata-r.html", "Stata and R"), ("install.html", "Install"), ("start.html", "First collection")]),
       ("Guides", [("sources.html", "Sources"), ("keys.html", "Keys and logins"), ("limits.html", "Limits and rate limits"),
                   ("ethics.html", "Terms and data protection"), ("troubleshooting.html", "Troubleshooting")]),
       ("Reference", [("reference.html", "Commands and functions"), ("options.html", "Options and arguments"), ("data.html", "Columns returned"),
                      ("licence.html", "Licence")])]
PAGES = {}


def table(head, rows):
    return ('<div class="scroll"><table><tr>' + "".join("<th>%s</th>" % h for h in head) + "</tr>" +
            "".join("<tr>" + "".join("<td>%s</td>" % c for c in r) + "</tr>" for r in rows) + "</table></div>")


def code(s):
    return "<code>%s</code>" % esc(s)


def block(text, label="", kind="code"):
    head = '<div class="label">%s</div>' % label if label else ""
    return '%s<pre class="%s"><code>%s</code></pre>' % (head, kind, esc(text))


def status():
    f = OUT / "status.json"
    return json.loads(f.read_text()) if f.exists() else {}


def output(ex, lang):
    st = status().get("%s.%s" % (ex["id"], lang))
    if not st or ex["mode"] != "live":
        return ""
    text = (OUT / ("%s.%s.txt" % (ex["id"], lang))).read_text()
    text = re.sub(r"<<<FILLED>>>.*\n?", "", text).rstrip()
    if not st["ok"]:
        return '<p class="note">This did not give a result when it was run on %s.</p>' % st["date"]
    if len(text) > 3500:
        text = text[:3500].rsplit("\n", 1)[0] + "\n..."
    return block(text, "Output, run on %s" % st["date"], "out")


def example(ex):
    out = ["<h3 id=\"%s\">%s</h3>" % (ex["id"], esc(ex["title"]))]
    if ex["mode"] == "mock":
        out.append('<p class="note">No output is shown: this needs a key, a login, a download or permission. The commands were checked against made-up answers, not against the service.</p>')
    for lang, label in (("st", "Stata"), ("r", "R")):
        if ex[lang] is None:
            continue
        shown = ex[lang].replace("{REPO}", "/path/to/gleanly")
        out.append('<div class="lang lang-%s">%s%s</div>' % (lang, block(shown, label), output(ex, "stata" if lang == "st" else "r")))
    return "\n".join(out)


def page(name, title, body, toc=True):
    PAGES[name] = (title, body, toc)


def write_page(name, title, body, toc):
    up = "../" * name.count("/")
    logo_file = WEB / "img" / "logo.svg"
    logo = ('<img class="logo" src="%simg/logo.svg" alt="">' % up) if logo_file.exists() else '<span class="logo-slot" aria-hidden="true">logo</span><!-- artwork: put img/logo.svg here and rebuild -->'
    nav = "".join('<div class="group">%s</div>' % g + "".join('<a href="%s%s"%s>%s</a>' % (up, href, ' class="here"' if href == name else "", t) for href, t in items)
                  for g, items in NAV)
    heads = re.findall(r'<h2 id="([^"]+)">(.*?)</h2>', body)
    contents = ('<nav class="toc">On this page: ' + " · ".join('<a href="#%s">%s</a>' % h for h in heads) + "</nav>") if toc and len(heads) > 2 else ""
    if contents:
        body = body.replace('<h2 id="', contents + '<h2 id="', 1)
    doc = """<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>%s - gleanly</title><link rel="stylesheet" href="%sstyle.css"></head>
<body>
<header class="top"><a class="brand" href="%sindex.html">%s<span>gleanly</span></a><button class="menu" aria-expanded="false">Menu</button></header>
<div class="frame"><nav class="side">%s</nav>
<main>
%s
<footer>Thomas U. Grund, RWTH Aachen University. Free software under GPL-3. Not released yet.</footer>
</main></div>
<script src="%scopy.js"></script>
</body></html>
""" % (esc(title), up, up, logo, nav, body, up)
    (WEB / name).parent.mkdir(exist_ok=True)
    (WEB / name).write_text(doc)


def rd_reference():
    script = r'''
for (f in sort(list.files(commandArgs(TRUE)[1], full.names = TRUE))) {
  cat("<<<", basename(f), ">>>\n", sep = "")
  tools::Rd2HTML(f, fragment = TRUE)
}'''
    p = subprocess.run(["Rscript", "-e", script, str(REPO / "r" / "man")], capture_output=True, text=True, check=True)
    out = {}
    for part in p.stdout.split("<<<")[1:]:
        name, body = part.split(">>>\n", 1)
        body = re.sub(r"<a href=\"[^\"]*\">(.*?)</a>", r"\1", body, flags=re.S)
        body = re.sub(r"<(/?)h2", r"<\1h4", body)
        body = re.sub(r"<(/?)h3", r"<\1h4", body)
        body = re.sub(r" (id|class|data-mini-rdoc)=\"[^\"]*\"", "", body)
        body = re.sub(r"<table", '<div class="scroll"><table', body).replace("</table>", "</table></div>")
        out[name[:-3]] = body
    return out


def filled(sid):
    s = next(x for x in SOURCES if x["id"] == sid)
    for ex in s["examples"]:
        f = OUT / ("%s.r.txt" % ex["id"])
        if ex["mode"] == "live" and f.exists():
            m = re.search(r"<<<FILLED>>> (.*)", f.read_text())
            if m:
                return ex["title"], m.group(1).split()
    return None


def source_pages():
    for s in SOURCES:
        b = ['<p class="crumb"><a href="../sources.html">Sources</a> / %s</p><h1>%s</h1>' % (esc(s["name"]), esc(s["name"])),
             "<p>%s</p>" % esc(s["about"]),
             table(["Source name", "One row is", "Key or login"], [[code(s["id"]), esc(s["row"]), esc(s["key"]["need"]) if s["key"] else "None"]])]
        b.append('<h2 id="what">What you can collect</h2><p>Give exactly one of these. In Stata it is an option, <code>thread(...)</code>; in R an argument, <code>thread = ...</code>. Switches are written <code>latest</code> and <code>latest = TRUE</code>.</p>')
        b.append(table(["What", "Meaning"], [[code(w), esc(m)] for w, m in s["what"]]))
        b.append('<h2 id="key">Key or login</h2>')
        if s["key"]:
            k = s["key"]
            b.append("<p>%s The entry in the keys file is <code>%s</code>.</p><ol>%s</ol>" % (esc(k["need"]), esc(k["entry"]), "".join("<li>%s</li>" % esc(x) for x in k["steps"])))
            b.append('<p>Then: <code>gleanly keys</code> (Stata) or <code>gly_keys()</code> (R) opens the file; paste the value after the = sign and save. <a href="../keys.html">More on keys</a>.</p>')
        else:
            b.append("<p>None needed.</p>")
        b.append('<h2 id="examples">Examples</h2>' + "".join(example(e) for e in s["examples"]))
        f = filled(s["id"])
        b.append('<h2 id="columns">Columns</h2>')
        if f:
            b.append('<p>Every source returns the <a href="../data.html">same columns</a>. In the run of "%s" above, these held values: %s. The others were empty.</p>' % (esc(f[0]), ", ".join(code(c) for c in f[1])))
        else:
            b.append('<p>Every source returns the <a href="../data.html">same columns</a>; what a source does not give stays empty.</p>')
        b.append('<h2 id="limits">Limits and notes</h2><ul>')
        b.append("<li>Default limit: %s.</li>" % ("none, everything is kept" if s["id"] in ("bundestag", "parlamint", "ungd", "manifesto") else "100 texts"))
        if s["limits"]:
            b.append("<li>%s</li>" % esc(s["limits"]))
        if s["notes"]:
            b.append("<li>%s</li>" % esc(s["notes"]))
        b.append('<li>All <a href="../options.html">options and arguments</a>.</li></ul>')
        b.append('<h2 id="terms">Terms of use and data protection</h2><p>%s</p>' % esc(s["terms"] or "Read the terms of the service before you collect."))
        b.append('<p>These notes summarise what was read in December 2026. They are not legal advice and terms change%s. See <a href="../ethics.html">terms and data protection</a>.</p>' %
                 (': read them at <a href="%s">%s</a>' % (s["url"], s["url"].split("//")[1].rstrip("/")) if s["url"] else ""))
        b.append('<h2 id="errors">If it does not work</h2><p>See <a href="../troubleshooting.html">troubleshooting</a>. A service can change or refuse requests at any time.</p>')
        page("sources/%s.html" % s["id"], s["name"], "\n".join(b))


def key_cell(s):
    return "none" if not s["key"] else ("optional" if s["key"]["need"].startswith("Optional") else ("some uses" if s["key"]["need"].startswith("Only") else "required"))


def live_cell(s):
    st = status()
    runs = [st.get("%s.%s" % (e["id"], l)) for e in s["examples"] if e["mode"] == "live" for l in ("r", "stata")]
    if not runs:
        return "no"
    if all(x and x["ok"] for x in runs):
        return "R and Stata"
    return "partly" if any(x and x["ok"] for x in runs) else "no"


def key_template():
    src = (REPO / "r" / "R" / "keys.R").read_text()
    body = src[src.index("key_template <- c(") + 18:src.index("\n\n#' Keys and logins")].rstrip().rstrip(")")
    return "\n".join(re.findall(r'"((?:[^"\\]|\\.)*)"', body))


def build_pages():
    hero = '<img class="hero-art" src="img/hero.svg" alt="">' if (WEB / "img" / "hero.svg").exists() else '<div class="hero-slot" aria-hidden="true">artwork</div><!-- artwork: put img/hero.svg here and rebuild -->'
    page("index.html", "Texts from the web as data", """
<div class="hero"><div><h1>Texts from the web as data, in Stata and in R</h1>
<p>Posts, comments, reviews, speeches, news and research abstracts from %d sources arrive as one table, with the same column names whatever the source.</p>
<p><a class="button" href="start.html">Make a first collection</a> <a href="install.html">Install</a> · <a href="sources.html">Sources</a></p></div>%s</div>
%s
<h2 id="how">How it works</h2>
<p>You name a <b>source</b> and exactly <b>one thing</b> to collect from it: an account, a thread, a search, the latest speeches. Options say how much and what to keep.</p>
<h2 id="next">Where to go</h2>
<div class="cards">
<a class="card" href="stata-r.html"><b>Stata or R?</b><span>What the two packages share and where they differ.</span></a>
<a class="card" href="start.html"><b>First collection</b><span>From installation to a saved file, step by step.</span></a>
<a class="card" href="sources.html"><b>Sources</b><span>One page for each: what you get, keys, examples, terms.</span></a>
<a class="card" href="ethics.html"><b>Before you collect</b><span>Terms of use and data protection.</span></a>
</div>
<p class="note">gleanly is not released. Its repository is private; install from a copy. It is not affiliated with or endorsed by any of the services it reads.</p>
""" % (len(SOURCES), hero, '<div class="lang-st">%s</div><div class="lang-r">%s</div>' % (
        block("gleanly hackernews, search(spreadsheet) limit(20) clear", "Stata"), block('d <- gleanly("hackernews", search = "spreadsheet", limit = 20)', "R"))), False)

    page("stata-r.html", "Stata and R", """
<h1>The Stata package and the R package</h1>
<p>They are two programs with the same job. They share the source names, the column names and the C++ code that reads the answers of most services. You do not need one to use the other.</p>
%s
<h2 id="names">From one to the other</h2>
<p>An option <code>name(value)</code> of Stata is the argument <code>name = "value"</code> in R; a bare option such as <code>latest</code> is <code>latest = TRUE</code>.</p>
<div class="lang-st">%s</div><div class="lang-r">%s</div>
""" % (table(["", "Stata", "R"], [
        ["Needs", "Stata 17 or later and the curl program of your system", "R 4.1 or later; curl, jsonlite, Rcpp; a C++17 compiler"],
        ["Call", code("gleanly source, what options"), code('gleanly("source", ...)')],
        ["Result", "the dataset in memory (say <code>clear</code> or <code>append</code>)", "a data frame"],
        ["Dates", "a Stata datetime, UTC", "POSIXct, UTC"],
        ["Keys file", "<code>~/.gleanly/keys.txt</code>", "the same file"],
        ["Saved folders", "cannot be read by R", "cannot be read by Stata"],
        ["Pseudonyms", "own numbering", "own numbering: the two do not match"],
        ["Tried on", "macOS; Windows and Linux plugins compile but have not been run in Stata", "tests run on macOS, Linux and Windows against made-up answers"]]),
        block("gleanly hansard, search(housing) house(commons) limit(50) clear", "Stata"), block('d <- gleanly("hansard", search = "housing", house = "commons", limit = 50)', "R")), False)

    page("install.html", "Install", """
<h1>Install</h1>
<p class="note">gleanly is not released and its repository is private, so there is no download address yet. Both packages install from a copy of the repository on your computer. Replace <code>/path/to/gleanly</code> with where that copy is.</p>
<h2 id="stata">Stata</h2>
<p>Stata 17 or later.</p>
%s
<p>Then <code>help gleanly</code> opens the help file. To update, take a new copy and run <code>net install</code> again. gleanly asks some services through the <code>curl</code> program that comes with macOS, Windows 10 and later, and most Linux systems.</p>
<p><code>tx install</code>, of the separate text analysis suite tx, also installs gleanly when the two folders lie side by side.</p>
<h2 id="r">R</h2>
<p>R 4.1 or later. The package compiles C++ code: on a Mac install the command line tools (<code>xcode-select --install</code> in a terminal), on Windows install Rtools, on Linux a C++ compiler.</p>
<p>First the packages it uses, once, in R:</p>
%s
<p>Then, in a terminal:</p>
%s
<p>In R:</p>
%s
""" % (example(BY_ID["x_install"]), block('install.packages(c("curl", "jsonlite", "Rcpp"))', "R"), block("R CMD INSTALL /path/to/gleanly/r", "Terminal"), block('library(gleanly)\nhead(gly_sources())\n?gleanly', "R")))

    page("start.html", "First collection", """
<h1>A first collection</h1>
<p>Hacker News needs no key and no account. After <a href="install.html">installing</a>, these steps take you from nothing to a file on your disk. What you get on another day will differ.</p>
<p>Before you start: write down your question. It decides the source, the words and the period. Read <a href="ethics.html">terms and data protection</a>.</p>
<h2 id="collect">1. Collect and look</h2>
<p><code>search</code> names what to collect, <code>limit</code> how much, <code>pseudonymize</code> replaces account names. A row is one story or one comment.</p>
%s
<h2 id="check">2. Check what you have, and export it</h2>
<p>Read some rows before you count anything. The search is made by the service: check that the texts contain your word.</p>
%s
<h2 id="keep">3. Keep the collection</h2>
<p>With <code>saving</code> the answers stay in a folder, so that you can reload them later without asking again, and fetch what is new. The folder holds real names, whatever you ask for when you load it.</p>
%s
<h2 id="resume">4. Stop and resume</h2>
<p>Collections from social networks can be continued with a higher limit.</p>
%s
<h2 id="period">5. A period</h2>
<p>Some services search the period themselves; for most, gleanly receives the newest texts and drops those outside it, so an old period may need a large limit.</p>
%s
<h2 id="accounts">6. From posts to accounts</h2>
%s
<p>For replies, mentions and reposts as networks in Stata, see <code>nwgleanly</code> of nwcommands.</p>
<h2 id="report">What to report</h2>
<p>The source, the exact command, the date of collection, the number of rows and what you dropped.</p>
""" % tuple(example(BY_ID[i]) for i in ("x_first", "x_count", "x_keep", "x_resume", "x_period", "x_accounts")))

    groups = ""
    for g in GROUPS:
        groups += '<h2 id="g%d">%s</h2>' % (GROUPS.index(g), g) + table(["Source", "One row is", "Key or login", "Live example"],
            [['<a href="sources/%s.html">%s</a><br>%s' % (s["id"], esc(s["name"]), code(s["id"])), esc(s["row"]), key_cell(s), live_cell(s)] for s in SOURCES if s["group"] == g])
    page("sources.html", "Sources", '<h1>Sources</h1><p>%d sources. "Live example" says whether the example on the page was run against the service when this site was built.</p>' % len(SOURCES) +
         '<p><label>Filter: <input type="search" id="filter" placeholder="name, parliament, review, ..."></label></p>' + groups +
         '<p>Short forms: <code>hn</code>, <code>ep</code> (or <code>eu</code>), <code>us</code>, <code>ch</code>, <code>at</code>, <code>no</code>, <code>fi</code>, <code>ca</code>, <code>uk</code>, <code>se</code>, <code>de</code>.</p>' +
         '<h2 id="not">Not offered</h2><p>Amazon product reviews and IMDb (collecting their pages is not allowed; TMDB offers film reviews), Kalshi (no comments in its interface), X, Reddit, TikTok, Facebook and Instagram (access is paid, needs approval or goes through research programmes).</p>')
    source_pages()

    keyed = [s for s in SOURCES if s["key"]]
    body = """<h1>Keys and logins</h1>
<p>Most sources need nothing. For the others, the key comes from the service, and all keys go into one text file that only you can read: <code>~/.gleanly/keys.txt</code> (on Windows in your user folder). Both packages read it.</p>
<h2 id="file">Make and fill the file</h2>
<ol><li>Run <code>gleanly keys</code> (Stata) or <code>gly_keys()</code> (R). The file is made and opened.</li><li>Put each value after its <code>=</code> sign. No quotes needed.</li><li>Save, and run the same command again: it names the entries that are filled in, never the values.</li></ol>
<div class="lang-st">%s</div><div class="lang-r">%s</div>
<p>Folders whose name starts with a dot are hidden; use the command to open the file. Do not copy it into a project folder or share it. A value can also be given in an environment variable, <code>GLEANLY_</code> and the name in capitals, such as <code>GLEANLY_YOUTUBE</code>. Keys are sent only to their own service and are not written into data or saved folders.</p>
<p>The file as it is created:</p>%s""" % (block("gleanly keys", "Stata"), block("gly_keys()", "R"), block(key_template(), "keys.txt", "out"))
    for s in keyed:
        k = s["key"]
        body += '<h2 id="%s">%s</h2><p>%s Entry: <code>%s</code>. <a href="sources/%s.html">Source page</a>.</p><ol>%s</ol>' % (
            s["id"], esc(s["name"]), esc(k["need"]), esc(k["entry"]), s["id"], "".join("<li>%s</li>" % esc(x) for x in k["steps"]))
    page("keys.html", "Keys and logins", body)

    page("limits.html", "Limits and rate limits", """
<h1>Limits and rate limits</h1>
<h2 id="yours">Your limits</h2>
<p><code>limit</code> is the largest number of texts (default 100; everything for the Bundestag, ParlaMint, the UN General Debate and the Manifesto Project). <code>maxtime</code> stops a social network collection after some minutes. <code>pause</code> is the time between requests (default 1 second).</p>
<h2 id="theirs">Limits of the services</h2>
%s
<p>These figures were read in December 2026 and change. gleanly waits when a service says that few requests are left. Do not work around a limit: a refused request means stop, or try later.</p>
<h2 id="old">Going back in time</h2>
<p><code>latest</code> starts from the newest. Hansard, the Federal Register, the Guardian and the New York Times are given <code>since</code> and <code>until</code>; for the European Parliament and Congress they choose the days read; for most other sources older texts are dropped after they arrive.</p>
""" % table(["Source", "Limit"], [['<a href="sources/%s.html">%s</a>' % (s["id"], esc(s["name"])), esc(s["limits"])] for s in SOURCES if s["limits"]]))

    page("ethics.html", "Terms and data protection", """
<h1>Terms of use and data protection</h1>
<p>Public does not mean free to use. The people who wrote these texts did not agree to take part in your study. This page is orientation, not legal advice.</p>
<h2 id="first">Ask first</h2>
<p>Ask your ethics board and data protection officer before you collect. In the European Union, names, handles and texts that can be traced to a person are personal data. Article 89 GDPR asks for safeguards in research, among them data minimisation and, where the purpose allows, pseudonymisation. Political opinions, health, religion and similar (Article 9) need particular care.</p>
<h2 id="terms">Terms of service</h2>
<p>They differ, and some forbid automated access even to public pages. A command that works is not a permission. Read the terms of each source; its page summarises what was read in December 2026.</p>
<h2 id="minimise">Minimise, store, delete</h2>
<ul><li>Only the items, period and variables your question needs.</li><li><code>pseudonymize</code> when you do not need names; <code>notext</code> when you only need counts.</li><li>Keep data off shared drives and repositories, set a date of deletion, respect a source's retention rule.</li><li>Report aggregates. Do not quote a private person word for word: the quotation can be searched.</li><li>Do not share collected texts unless terms and law allow it. News and research texts are usually under copyright.</li></ul>
<h2 id="pseudo">What pseudonymize does, and does not</h2>
<p>Account names become p000001, p000002, ...; display names and links are removed; post ids are renumbered. In texts and titles it replaces @names and e-mail addresses, the names of accounts in the collection, and names of others where the writing shows that they are names. It cannot find every name: a first name, a nickname, a misspelling or a person without an account in the data stays. It does not make data anonymous. A folder kept with <code>saving</code> holds the real names.</p>
<h2 id="sample">What your sample is</h2>
<ul><li>People who use that service and chose to post: not "the public".</li><li>A search, a hashtag or a front page is a selection by the service's own rules.</li><li>Newest first: a limit gives you the most recent texts.</li><li>Deleted and moderated texts are missing. A few accounts may write much of the text. Some accounts are automated.</li><li>Likes and counts are those of the moment of collection.</li></ul>
""")

    errs = "".join(example(e) for e in EXTRA if e.get("error"))
    page("troubleshooting.html", "Troubleshooting", """
<h1>Troubleshooting</h1>
<h2 id="messages">Common messages</h2>
<p>These commands are wrong on purpose. None of them sends a request.</p>
%s
<h2 id="more">Other situations</h2>
%s
""" % (errs, table(["What you see", "What to do"], [
        ["<i>host did not answer</i>", "Check the name or address asked for and the connection. A server also refuses when asked too often: try later, or with a longer pause. A status such as 403 means the service refused: do not try to get around it."],
        ["<i>no posts found</i>", "The search or period may be empty. For sources that are filtered after download, raise limit. For an account that mostly reposts, add reposts."],
        ["Fewer rows than limit", "Reposts and duplicates are dropped; the service may have no more."],
        ["<i>no; data in memory would be lost</i> (Stata)", "Add <code>clear</code>, or <code>append</code> to add to the data."],
        ["<i>already holds a collection</i>", "Add <code>resume</code> or <code>update</code>, or name another folder."],
        ["<i>the keys file can be read by other users</i>", "Make it readable by you only: <code>chmod 600 ~/.gleanly/keys.txt</code> (Stata: <code>shell chmod 600 ...</code>)."],
        ["<i>needs your Bluesky login</i>", "Search, hashtag and home on Bluesky need an app password: see <a href=\"keys.html#bluesky\">keys</a>."],
        ["<i>the plugin ... was not found</i> (Stata)", "Install again. On Windows and Linux the plugins have not been tried in Stata."],
        ["R: compilation fails on installation", "Install the compiler (see <a href=\"install.html#r\">install</a>) and the Rcpp package."],
        ["Accented or other characters look wrong in a spreadsheet", "The data are UTF-8; choose UTF-8 when you open the file."]])))

    body = "<h1>Columns returned</h1><p>One row is one text. Every source gives these columns; what a source does not give stays empty (empty string, or missing number).</p><h2 id=\"all\">All sources</h2>"
    body += table(["Column", "Meaning"], [[code(a), esc(b)] for a, b in COLUMNS])
    body += '<h2 id="social">Social networks add</h2>' + table(["Column", "Meaning"], [[code(a), esc(b)] for a, b in SOCIAL])
    body += '<h2 id="lists">Lists of accounts</h2><p>followers, following, reposters, likers, findaccounts, listmembers, packmembers give one account per row.</p>' + table(["Column", "Meaning"], [[code(a), esc(b)] for a, b in ACCOUNTS])
    body += '<h2 id="meta">About the collection</h2><p>R: <code>attr(d, "gleanly")</code> holds <code>platform</code>, <code>requests</code>, <code>state</code> (done or partial), <code>collected</code>, <code>added</code> and <code>folder</code>. Stata: <code>return list</code> shows <code>r(N)</code>, <code>r(n)</code>, <code>r(added)</code>, <code>r(requests)</code>, <code>r(state)</code>, <code>r(platform)</code> and <code>r(folder)</code>.</p>'
    page("data.html", "Columns returned", body)

    body = "<h1>Options and arguments</h1><p>What to collect is on each <a href=\"sources.html\">source page</a>: %s. These say how.</p>" % ", ".join(code(t) for t in TARGETS)
    for i, (title, rows) in enumerate(OPTIONS):
        body += '<h2 id="o%d">%s</h2>' % (i, title) + table(["Stata option", "R argument", "Default", "Meaning"], [[code(a), code(b), esc(c), esc(d)] for a, b, c, d in rows])
    page("options.html", "Options and arguments", body)

    rd = rd_reference()
    stata_cmds = [("gleanly source, what [options]", "collect"), ("gleanly keys [, keyfile(file)]", "make and open the keys file; name what is filled in"),
        ("gleanly read folder, clear [reposts pseudonymize seed(#) notext]", "the posts of a saved folder as data"), ("gleanly update folder [, limit(#)]", "fetch what is new"),
        ("gleanly status folder", "what a folder holds"), ("gleanly lookup platform name [, server(host) token]", "the profile of one account (bluesky, mastodon)"),
        ("gleanly instance mastodon, server(host) [trends activity]", "facts about a Mastodon server"), ("gleanly login bluesky", "a Bluesky session for this Stata session"),
        ("gleanly logout", "end that session"), ("gleanly attributes", "one observation per account, from the posts in memory"), ("gleanly version", "the version"),
        ("help gleanly", "the help file")]
    body = '<h1>Commands and functions</h1><h2 id="stata">Stata</h2>' + table(["Command", "What it does"], [[code(a), esc(b)] for a, b in stata_cmds])
    body += '<p>The options are listed under <a href="options.html">options and arguments</a>.</p>'
    body += '<h3 id="x_server_h">Examples of lookup and instance</h3>' + example(BY_ID["x_server"])
    body += '<h2 id="rfun">R</h2>' + table(["Function", "What it does"], [['<a href="#f_%s">%s</a>' % (n, code(n + "()")), esc(d)] for n, d in [
        ("gleanly", "collect"), ("gly_sources", "the sources and their keys"), ("gly_keys", "make and open the keys file"), ("gly_read", "read a saved folder; also gly_status and gly_update"),
        ("gly_lookup", "look up an account"), ("gly_instance", "facts about a Mastodon server"), ("gly_attributes", "one row per account"), ("gly_pseudonymize", "replace names"),
        ("gly_logout", "end the Bluesky session")]])
    for name in ["gleanly", "gly_sources", "gly_keys", "gly_read", "gly_lookup", "gly_instance", "gly_attributes", "gly_pseudonymize", "gly_logout"]:
        body += '<details id="f_%s"%s><summary><code>%s()</code></summary><div class="rd">%s</div></details>' % (name, " open" if name == "gleanly" else "", name, rd.get(name, ""))
    page("reference.html", "Commands and functions", body, False)

    page("licence.html", "Licence", """
<h1>Licence</h1>
<p>gleanly is free software under the GNU General Public License, version 3 or later. The Stata package carries an additional permission to combine it with Stata (<code>COPYING.exception</code>). Third-party code keeps its own licence: the JSON library by Niels Lohmann (MIT) and StataCorp's plugin interface files (<code>stata/gleanly_thirdparty.txt</code>).</p>
<p>The licence covers the software, not the texts you collect: those stay under the terms of their sources and the rights of their authors.</p>
<p>To cite: Grund, Thomas U. gleanly, version 1.0.0 (not yet released).</p>
""")


def check():
    from html.parser import HTMLParser

    class P(HTMLParser):
        def __init__(s):
            super().__init__(); s.ids = []; s.refs = []; s.stack = []; s.bad = []

        def handle_starttag(s, t, a):
            a = dict(a)
            if "id" in a:
                s.ids.append(a["id"])
            for k in ("href", "src"):
                if k in a:
                    s.refs.append(a[k])
            if t not in ("meta", "link", "img", "br", "input", "hr", "col", "wbr"):
                s.stack.append(t)

        def handle_endtag(s, t):
            if t in s.stack:
                while s.stack and s.stack.pop() != t:
                    s.bad.append("unclosed before " + t)
            elif t not in ("p",):
                s.bad.append("stray " + t)
    parsed = {}
    for name in PAGES:
        p = P(); p.feed((WEB / name).read_text()); parsed[name] = p
    bad, n = [], 0
    for name, p in parsed.items():
        dup = {i for i in p.ids if p.ids.count(i) > 1}
        if p.bad or p.stack or dup:
            bad.append("%s: %s %s %s" % (name, p.bad[:4], p.stack[:4], dup or ""))
        for r in p.refs:
            if r.startswith("http"):
                continue
            n += 1
            f, _, a = r.partition("#")
            target = pathlib.Path(name).parent / f if f else pathlib.Path(name)
            target = pathlib.Path(__import__("os").path.normpath(target)).as_posix()
            if target in parsed:
                if a and a not in parsed[target].ids:
                    bad.append("%s: no anchor %s" % (name, r))
            elif not (WEB / target).exists():
                bad.append("%s: broken %s" % (name, r))
    print("%d pages, %d local links checked, %d problems" % (len(parsed), n, len(bad)))
    for b in bad[:30]:
        print(" ", b)
    return not bad


def build():
    missing = [a for a in re.findall(r"(\w+) = ", (REPO / "r" / "R" / "gleanly.R").read_text().split("gleanly <- function(source,")[1].split("{")[0])
               if a not in TARGETS + ["sitting"] and not any(re.search(r"\b%s\b" % a, r[1]) for _, rows in OPTIONS for r in rows)]
    if missing:
        print("arguments of gleanly() that the options page does not list:", missing)
    build_pages()
    for name, (title, body, toc) in PAGES.items():
        write_page(name, title, body, toc)
    if not check():
        sys.exit(1)
