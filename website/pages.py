"""The pages. build.py runs the examples; this turns content.py and the saved outputs into HTML."""
from urllib.parse import quote
import datetime, html, json, pathlib, re, subprocess, sys

from content import SOURCES, GROUPS, E

WEB = pathlib.Path(__file__).resolve().parent
REPO = WEB.parent
OUT = WEB / "outputs"
esc = lambda s: html.escape(s, quote=False)


# examples of the pages that are not about one source
EXTRA = [
    E("x_first", "Collect, look, save",
      'library(gleanly)\nd <- gleanly("hackernews", search = "spreadsheet", limit = 20, pseudonymize = TRUE)\nnrow(d)\nhead(data.frame(date = d$date, author = d$author, text = substr(d$text, 1, 40)), 3)\nwrite.csv(d, "my_first_texts.csv", row.names = FALSE, fileEncoding = "UTF-8")',
      'gleanly hackernews, search(spreadsheet) limit(20) pseudonymize clear\ncount\nlist date author text if _n <= 3, string(40)\nexport excel using "my_first_texts.xlsx", firstrow(variables) replace'),
    E("x_count", "Count before you read",
      'd <- gleanly("hackernews", search = "spreadsheet", limit = 20, pseudonymize = TRUE)\nsum(grepl("spreadsheet", d$text, ignore.case = TRUE))\nd$type <- ifelse(d$replyto == "", "story", "comment")\ntable(d$type)\nwrite.csv(d, "spreadsheet.csv", row.names = FALSE)',
      'gleanly hackernews, search(spreadsheet) limit(20) pseudonymize clear\ncount if strpos(lower(text), "spreadsheet")\ngenerate type = cond(replyto == "", "story", "comment")\ntabulate type\nexport delimited using spreadsheet.csv, replace'),
    E("x_keep", "Keep, look, update, reload",
      'd <- gleanly("hackernews", search = "spreadsheet", limit = 10, saving = "job")\ngly_status("job")$posts\nd <- gly_update("job", limit = 10)\nd <- gly_read("job", pseudonymize = TRUE)\nnrow(d)',
      'gleanly hackernews, search(spreadsheet) limit(10) saving(job) clear\ngleanly status job\ngleanly update job, limit(10)\ngleanly read job, clear pseudonymize\ncount'),
    E("x_resume", "Stop at a limit and resume",
      'd <- gleanly("bluesky", account = "bsky.app", saving = "bsky", limit = 20)\nd <- gleanly("bluesky", account = "bsky.app", saving = "bsky", limit = 40, resume = TRUE)\nattr(d, "gleanly")$collected',
      'gleanly bluesky, account(bsky.app) saving(bsky) limit(20) clear\ngleanly bluesky, account(bsky.app) saving(bsky) limit(40) resume clear\ndisplay r(n)'),
    E("big_start", "Start a collection that is kept",
      "library(gleanly)\nd <- gleanly(\"hackernews\", search = \"spreadsheet\", limit = 60, saving = \"sheets\", pseudonymize = TRUE)\nnrow(d)",
      "gleanly hackernews, search(spreadsheet) limit(60) saving(sheets) pseudonymize clear\ncount"),
    E("big_resume", "Carry on",
      "library(gleanly)\nd <- gleanly(\"hackernews\", search = \"spreadsheet\", limit = 60, saving = \"sheets\")\nd <- gleanly(\"hackernews\", search = \"spreadsheet\", limit = 150, saving = \"sheets\", resume = TRUE)\ngly_status(\"sheets\")",
      "gleanly hackernews, search(spreadsheet) limit(60) saving(sheets) clear\ngleanly hackernews, search(spreadsheet) limit(150) saving(sheets) resume clear\ngleanly status sheets"),
    E("big_later", "Another day",
      "library(gleanly)\nd <- gleanly(\"hackernews\", search = \"spreadsheet\", limit = 60, saving = \"sheets\")\nd <- gly_update(\"sheets\", limit = 100)\nd <- gly_read(\"sheets\", pseudonymize = TRUE)\nnrow(d)",
      "gleanly hackernews, search(spreadsheet) limit(60) saving(sheets) clear\ngleanly update sheets, limit(100)\ngleanly read sheets, clear pseudonymize\ncount"),
    E("big_slices", "Month by month",
      "library(gleanly)\nfor (m in 1:3) {\n  file <- sprintf(\"water_%02d.rds\", m)\n  if (file.exists(file)) next\n  from <- as.Date(sprintf(\"2026-%02d-01\", m))\n  to <- seq(from, by = \"month\", length.out = 2)[2] - 1\n  d <- gleanly(\"federalregister\", search = \"water\", since = from, until = to, limit = 20)\n  cat(\"month\", m, \":\", nrow(d), \"texts\\n\")\n  saveRDS(d, file)\n}\nd <- do.call(rbind, lapply(list.files(pattern = \"^water_.*rds$\"), readRDS))\nnrow(d)",
      "forvalues m = 1/3 {\n    local from = string(dofm(ym(2026, `m')), \"%tdCCYY-NN-DD\")\n    local to = string(dofm(ym(2026, `m') + 1) - 1, \"%tdCCYY-NN-DD\")\n    capture confirm file \"water_`m'.dta\"\n    if _rc {\n        gleanly federalregister, search(water) since(`from') until(`to') limit(20) clear\n        display \"month `m': \" _N \" texts\"\n        save \"water_`m'.dta\"\n    }\n}\nclear\nforvalues m = 1/3 {\n    append using \"water_`m'.dta\"\n}\ncount"),
    E("x_period", "A period",
      'd <- gleanly("federalregister", search = "water", since = "2026-03-01", until = "2026-03-31", limit = 5)\nrange(d$date)',
      'gleanly federalregister, search(water) since(2026-03-01) until(2026-03-31) limit(5) clear\nsummarize date, format'),
    E("x_accounts", "One row per account",
      'd <- gleanly("hackernews", search = "spreadsheet", limit = 20, pseudonymize = TRUE)\nhead(gly_attributes(d)[, c("author", "nposts", "replies_sent")], 3)',
      'gleanly hackernews, search(spreadsheet) limit(20) pseudonymize clear\ngleanly attributes\nlist author nposts replies_sent if _n <= 3'),
    E("x_server", "Look up an account and a server",
      'gly_lookup("mastodon", "Mastodon@mastodon.social")[c("acct", "followers", "posts")]\ngly_instance("mastodon.social")[c("title", "users")]',
      'gleanly lookup mastodon Mastodon@mastodon.social\ngleanly instance mastodon, server(mastodon.social)'),
]
BY_ID = {e["id"]: e for e in EXTRA}

# Stata option, R argument, default, meaning
OPTIONS = [
    ("How much", [
        ("limit(#)", "limit", "100; all of it for bundestag, parlamint, ungd, manifesto and web; social conversations are collected whole", "at most this many texts"),
        ("since(date), until(date)", "since, until", "none", "only texts of these days (UTC): 2026-03-01 or 1mar2026"),
        ("titleabstract", "titleabstract", "off", "OpenAlex: search titles and abstracts only, not full texts"),
        ("maxtime(#)", "maxtime", "0 (no limit)", "social networks: stop after this many minutes"),
        ("pause(#)", "pause", "1", "seconds between requests; do not lower it (books wait at least 2, web pages at least 1)"),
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
        ("resume", "resume", "off", "carry on a collection that broke off, or one that limit cut short, with a higher limit"),
        ("update", "update", "off", "fetch what is new into the folder"),
        ("noload", "load = FALSE", "load", "keep in the folder only"),
        ("keyfile(file)", "keyfile", "Stata: ~/.gleanly/keys.txt; R: its own, see gly_keys()", "another file of keys"),
        ("offline (of gleanly news)", "offline", "off", "show the installed list only; do not look online")]),
    ("Social networks", [
        ("server(host)", "server", "from the link or name", "Mastodon, Lemmy, Discourse: the server to ask"),
        ("site(name)", "site (or server)", "stackoverflow", "Stack Exchange: the site"),
        ("public", "public", "", "Mastodon, Lemmy: the public timeline"),
        ("local", "local", "off", "with public: only the server's own accounts"),
        ("home (or timeline)", "home", "", "your own timeline (needs a login)"),
        ("token (or login)", "token", "off", "Mastodon: send your token"),
        ("frontpage", "frontpage", "", "Hacker News: the front page")]),
    ("Particular sources", [
        ("language(name)", "language", "Steam english; Switzerland de; Wikipedia en", "language of reviews, debates or the Wikipedia; Project Gutenberg: en, de, ..."),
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
           "party", "company", "folder", "book", "url", "file"]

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

NAV = [("", [("index.html", "Start here"), ("choose.html", "Sources"), ("larger.html", "Larger collections"), ("keys.html", "Keys and logins"),
             ("troubleshooting.html", "Troubleshooting"), ("ethics.html", "Terms and data protection"), ("news.html", "What's new"), ("about.html", "About and contact")]),
       ("Tutorials", [("example.html", "How MPs talk about housing"), ("reviews.html", "What players praise and fault in a game"),
                     ("stackexchange.html", "Which questions get answered"),
                     ("youtube.html", "What viewers talk about under a news video"),
                     ("conversations.html", "How people reply to each other")]),
       ("Reference", [("reference.html", "Commands"), ("options.html", "Options"), ("data.html", "Columns"), ("limits.html", "Limits")])]
PAGES = {}


def release_notes(text):
    """The news file as release notes: a heading per version, the lines grouped by their first word."""
    out, entries = [], []
    for line in text.splitlines():
        head = re.match(r"(\d{4}-\d\d-\d\d)\s+version\s+(\S+)\s*(?:\((.*)\))?", line)
        if head:
            entries.append((head.groups(), {}))
        elif line.strip() and entries and not line.startswith("#"):
            kind, _, what = line.strip().partition(":")
            entries[-1][1].setdefault(kind, []).append(what.strip())
    for (day, version, remark), groups in entries:
        d = datetime.date.fromisoformat(day)
        out.append('<h2 id="v%s">Version %s</h2><p class="when">%d %s%s</p>'
                   % (version, version, d.day, d.strftime("%B %Y"), ", " + esc(remark) if remark else ""))
        for kind in ("New", "Changed", "Fixed", "Removed", "Note"):
            if kind in groups:
                items = "".join("<li>%s</li>" % esc(x) for x in groups.pop(kind))
                out.append("<h3>%s</h3><ul>%s</ul>" % (kind, items))
        assert not groups, "news file: unknown kind of line: %s" % list(groups)
    return "".join(out)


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
    if lang == "r" and ex.get("no_r"):
        return '<p class="note">%s</p>' % ex["no_r"]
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
            out.append('<div class="lang lang-%s"><p class="note">There is no %s version of this example.</p></div>' % (lang, label))
            continue
        shown = ex[lang].replace("{REPO}", "/path/to/gleanly")
        out.append('<div class="lang lang-%s">%s%s</div>' % (lang, block(shown, label), output(ex, "stata" if lang == "st" else "r")))
    return "\n".join(out)


FORM_KEY = "8da714a5-4201-456e-8cce-a4058c6266f2"   # the access key from web3forms.com (made to be public); empty switches the forms off
KEEP = "three years"   # how long Web3Forms keeps a submission; change it here if you change it in its settings


def report_link(source=None, up=""):
    """A button to the report form, with the source already filled in."""
    return '<p><a class="button" href="%sreport.html%s">%s</a></p><p class="small">No account is needed.</p>' % (
        up, "?source=" + quote(source) if source else "", "Report that this source is broken" if source else "Report a problem")


def suggest_link(up=""):
    """A button to the form for proposing another platform."""
    return '<p><a class="button" href="%ssuggest.html">Suggest a source</a></p><p class="small">No account is needed.</p>' % up


def form(subject, send, used_for, fields):
    """A form that Web3Forms emails to the author; fields is a list of (label, name, kind, required)."""
    off = "" if FORM_KEY else '<p class="warn"><b>The form is not switched on yet.</b> Until it is, please <a href="https://github.com/thomas-u-grund/gleanly/issues">open an issue on GitHub</a>.</p>'
    wide = 'style="width:100%;font:inherit;padding:8px;border:1px solid var(--line);border-radius:6px"'
    inputs = ""
    for label, name, kind, required in fields:
        need = " required" if required else ""
        inner = ('<textarea name="%s" rows="%s"%s %s></textarea>' % (name, kind, need, wide) if kind.isdigit()
                 else '<input type="%s" name="%s" id="%s"%s %s>' % (kind, name, name, need, wide))
        inputs += '<p><label><b>%s</b><br>%s</label></p>' % (label, inner)
    return (off + '<form action="https://api.web3forms.com/submit" method="POST">'
            '<input type="hidden" name="access_key" value="%s"><input type="hidden" name="subject" value="%s">'
            '<input type="checkbox" name="botcheck" style="display:none" tabindex="-1" autocomplete="off">' % (FORM_KEY, subject)
            + inputs
            + '<p><button type="submit" style="border:0;cursor:pointer;background:var(--button);color:#fff;padding:10px 18px;border-radius:8px;font:600 16px inherit"%s>%s</button></p></form>' % ("" if FORM_KEY else " disabled", send)
            + '<p class="small">What you write goes through <a href="https://web3forms.com">Web3Forms</a>, a form service, which emails it to the author of gleanly. '
              'Web3Forms keeps what was sent, with your internet address and browser type, for %s. It is used only to %s. Do not send keys, passwords or collected texts.</p>' % (KEEP, used_for))


def report_form():
    return ('<h1>Report a problem</h1><p>Something does not work, or a service changed its rules? Say what happened. No account is needed.</p>'
            + form("gleanly: report", "Send", "deal with your report", [
                ("Which source? (leave empty if it is not about one)", "source", "text", False),
                ("The command you typed (never a key or password)", "command", "3", False),
                ("The full message you got, or what is wrong", "message", "7", True),
                ('Stata or R, its version, and Windows, Mac or Linux (<code>gleanly report</code>, or <code>gleanly("report")</code> in R, prints this)', "software", "text", False),
                ("Your email, only if you want an answer", "email", "email", False)])
            + '<script>(function(){var s=new URLSearchParams(location.search).get("source");if(s)document.getElementById("source").value=s})()</script>')


def suggest_form():
    return ('<h1>Suggest a source</h1><p>Is there a platform, archive or database you would like gleanly to collect from? Say which. No account is needed.</p>'
            '<p>A source can be added only if it offers a public interface and its terms allow this use. Some are '
            '<a href="sources.html#not">left out for those reasons</a>. There is no promise that a suggestion will be added.</p>'
            + form("gleanly: suggestion", "Send", "consider your suggestion", [
                ("Name of the platform", "platform", "text", True),
                ("Its web address", "address", "text", False),
                ("What would you collect from it, and for what kind of question?", "message", "5", True),
                ("A link to its interface for programs (API) or its terms, if you know one", "documentation", "text", False),
                ("Your email, only if you want an answer", "email", "email", False)]))


def page(name, title, body, toc=True):
    PAGES[name] = (title, body, toc)


def by_language(name, body):
    """Wrap the sections headed Stata or R, so that the switch at the top hides the other one."""
    if name == "stata-r.html":   # this page compares the two: show both
        return body.replace('class="lang-st"', 'class="both"').replace('class="lang-r"', 'class="both"')
    for ids, lang in ((("stata",), "st"), (("r", "rfun"), "r")):
        for i in ids:
            body = re.sub(r'(<h2 id="%s">.*?)(?=<h2 |\Z)' % i, lambda m: '<div class="lang-%s">%s</div>' % (lang, m.group(1)), body, flags=re.S)
    return body


def write_page(name, title, body, toc):
    up = "../" * name.count("/")
    logo = '<img class="logo lang-st" src="%simg/logo.png" alt=""><img class="logo lang-r" src="%simg/hero.png" alt="">' % (up, up)
    nav = "".join(('<div class="group">%s</div>' % g if g else "") + "".join('<a href="%s%s"%s>%s</a>' % (up, href, ' class="here"' if href == name else "", t) for href, t in items)
                  for g, items in NAV)
    heads = re.findall(r'<h2 id="([^"]+)">(.*?)</h2>', body)
    contents = ('<nav class="toc">On this page: ' + " · ".join('<a href="#%s">%s</a>' % h for h in heads) + "</nav>") if toc and len(heads) > 2 else ""
    if contents:
        body = body.replace('<h2 id="', contents + '<h2 id="', 1)
    body = by_language(name, body)
    for i, lang in (("stata", "st"), ("r", "r"), ("rfun", "r")):
        contents_link = '<a href="#%s">' % i
        body = body.replace(contents_link, '<a class="lang-%s" href="#%s">' % (lang, i)) if contents else body
    doc = """<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>%s - gleanly</title><meta property="og:type" content="website"><meta property="og:site_name" content="gleanly"><meta property="og:title" content="%s"><meta property="og:description" content="Collect texts from the web as data: posts, comments, reviews, speeches, documents and abstracts, in R."><meta property="og:image" content="https://thomas-u-grund.github.io/gleanly/img/card-r.jpg"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="627"><meta name="twitter:card" content="summary_large_image"><link rel="stylesheet" href="%sstyle.css?v=10"><link rel="icon" type="image/png" sizes="32x32" href="%simg/favicon-32.png"><link rel="apple-touch-icon" href="%simg/favicon-180.png">
<script>(function(){var l=null;try{l=new URLSearchParams(location.search).get("lang")||localStorage.getItem("gly-lang2")}catch(e){}document.documentElement.dataset.lang=l==="st"?"st":"r"})()</script></head>
<body>
<header class="top"><a class="brand" href="%sindex.html">%s<span>gleanly</span></a><a class="gh" href="https://github.com/thomas-u-grund/gleanly" aria-label="Source code on GitHub" title="Source code on GitHub"><svg viewBox="0 0 16 16" width="22" height="22" aria-hidden="true"><path fill="currentColor" d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27s1.36.09 2 .27c1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.01 8.01 0 0 0 16 8c0-4.42-3.58-8-8-8z"/></svg></a><div class="switch"><button type="button" data-set="st" class="lang-r">Stata version</button><button type="button" data-set="r" class="lang-st">Back to R</button></div><button class="menu" aria-expanded="false">Menu</button></header>
<div class="frame"><nav class="side">%s</nav>
<main>
%s
<footer>Thomas U. Grund, RWTH Aachen University. Free software under <a href="%slicence.html">GPL-3</a>.</footer>
</main></div>
<script src="%scopy.js?v=4"></script>
</body></html>
""" % (esc(title), "gleanly: texts from the web as data, in R" if name == "index.html" else esc(title) + " - gleanly", up, up, up, up, logo, nav, body, up, up)
    (WEB / name).parent.mkdir(exist_ok=True)
    (WEB / name).write_text(doc)


def rd_reference():
    script = r'''
for (f in sort(list.files(commandArgs(TRUE)[1], pattern = "Rd$", full.names = TRUE))) {
  cat("<<<", basename(f), ">>>\n", sep = "")
  tools::Rd2HTML(f)
}'''
    p = subprocess.run(["Rscript", "-e", script, str(REPO / "r" / "man")], capture_output=True, text=True, check=True)
    out = {}
    for part in p.stdout.split("<<<")[1:]:
        name, body = part.split(">>>\n", 1)
        # a whole page: keep what is inside <main>, without its own title
        body = re.search(r"<main>(.*)</main>", body, re.S).group(1)
        body = re.sub(r"<h2[^>]*>.*?</h2>", "", body, count=1, flags=re.S)
        body = re.sub(r"<table[^>]*>(?:(?!</table>).)*R Documentation.*?</table>", "", body, flags=re.S)
        body = re.sub(r"<a href=\"[^\"]*\">(.*?)</a>", r"\1", body, flags=re.S)
        body = re.sub(r"<(/?)h2", r"<\1h4", body)
        body = re.sub(r"<(/?)h3", r"<\1h4", body)
        body = re.sub(r" (id|class|data-mini-rdoc)=\"[^\"]*\"", "", body)
        body = re.sub(r"<table", '<div class="scroll"><table', body).replace("</table>", "</table></div>")
        out[name[:-3]] = body
    return out


def key_template():
    src = (REPO / "r" / "R" / "keys.R").read_text()
    body = src[src.index("key_template <- c(") + 18:src.index("\n\n#' Keys and logins")].rstrip().rstrip(")")
    return "\n".join(re.findall(r'"((?:[^"\\]|\\.)*)"', body))


def build_pages():
    import guide
    import helpfiles
    helpfiles.write_all()
    guide.build()
    page("stata-r.html", "R and Stata", """
<h1>The R package and the Stata package</h1>
<p>They are two programs with the same job. They share the source names, the column names and the C++ code that reads the answers of most services. You do not need one to use the other.</p>
%s
<h2 id="names">From one to the other</h2>
<p>An option <code>name(value)</code> of Stata is the argument <code>name = "value"</code> in R; a bare option such as <code>latest</code> is <code>latest = TRUE</code>.</p>
<div class="lang-st">%s</div><div class="lang-r">%s</div>
""" % (table(["", "R", "Stata"], [[a, c, b] for a, b, c in [
        ["Needs", "Stata 17 or later and the curl program of your system", "R 4.5 or later on Windows and Mac (4.1 on Linux, or when you build it yourself, with a C++17 compiler); curl, jsonlite, Rcpp"],
        ["Call", code("gleanly source, what options"), code('gleanly("source", ...)')],
        ["Result", "the dataset in memory (say <code>clear</code> or <code>append</code>)", "a data frame"],
        ["Dates", "a Stata datetime, UTC", "POSIXct, UTC"],
        ["Keys file", "<code>~/.gleanly/keys.txt</code>", "its own, separate file (<code>gly_keys()</code> shows where)"],
        ["Saved folders", "cannot be read by R", "cannot be read by Stata"],
        ["Pseudonyms", "own numbering", "own numbering: the two do not match"],
        ["Tried on", "macOS, Windows and Linux; keyed sources not yet tried on Windows and Linux", "tests run on macOS, Linux and Windows against made-up answers"]]]),
        block("gleanly hansard, search(housing) house(commons) limit(50) clear", "Stata"), block('d <- gleanly("hansard", search = "housing", house = "commons", limit = 50)', "R")), False)

    step_ = lambda h, sid, text, ex: '<h2 id="%s">%s</h2><p>%s</p>%s' % (sid, h, text, example(BY_ID[ex]) if ex else "")
    page("larger.html", "Larger collections",
         '<h1>Larger collections</h1><p>For hundreds or thousands of texts. The one rule: <b>keep the collection in a folder</b>, so that a broken connection or a closed laptop does not cost you what you already have. Every source can then be resumed.</p>'
         + step_("Before you start", "before", 'Run it small first (<code>limit</code> of 20) and read the rows. Note how long it took, then decide how many texts your question needs. '
                 'Set the working directory to your project folder: the collection is written there. Read the <a href="limits.html">limits</a> of your source.', None)
         + step_("1. Start and keep", "start", "<code>saving</code> names a folder. <code>limit</code> is how many texts you want in it.", "big_start")
         + step_("2. It stopped: carry on", "resume", "Run <b>the same command again</b> and add <code>resume</code>. Nothing that had arrived is asked for again. This works for every source.", "big_resume")
         + '<p>The two kinds of source differ in one respect:</p>' + table(["", "Social networks", "All other sources"], [
               ["Which", "Bluesky, Mastodon, Hacker News, Lemmy, Wikipedia revisions, YouTube, GitHub, Stack Exchange", "parliaments, news, research, reviews, web pages, ..."],
               ["If it breaks", "the texts so far are in the folder and can be read", "the answers so far are in the folder; the texts appear once a resumed run finishes"],
               ["For more than you asked", "add <code>resume</code> and a higher <code>limit</code>; the limit counts everything in the folder", "add <code>resume</code> and a higher <code>limit</code>; it asks again from the start and keeps what the folder has"],
               ["Stop after some minutes", "<code>maxtime(30)</code> (R: <code>maxtime = 30</code>), then resume", "not available"]])
         + "<p>The example stops at a limit and asks for more, which is a social network's way. Each page is saved whole or taken again, so no text is lost or counted twice.</p>"
         + '<p>If a message appears instead:</p>' + table(["Message", "What to do"], [
               ["<code>already holds</code> ... or <code>was not finished</code>", "The folder is in use: add <code>resume</code> or <code>update</code>. To start afresh, give another folder name."],
               ["<code>nothing to resume</code>", "The collection is complete. For more, see the table above."],
               ["<code>no job in ... to resume</code>", "Wrong folder, or wrong working directory."]])
         + step_("3. Another day: add what is new", "update", "<code>update</code> asks again, newest first, and keeps what the folder does not hold yet: texts that appeared since, and possibly older ones that an earlier <code>limit</code> left out. Here <code>limit</code> counts the new ones. "
                 "Reading the folder asks nothing of the service.", "big_later")
         + step_("4. Very large: collect in slices", "slices", "For a long period, collect one month at a time and save each in its own file. You see the texts as you go, and the loop skips the months it already has, so after a failure you run it again, unchanged. "
                 "It works where the service searches the period itself, such as the Federal Register and Hansard; elsewhere a slice can be one search word, one sitting or one address each. "
                 "<b>A month that returns exactly the limit was cut off</b>: raise <code>limit</code> (20 here to keep the example small), delete that month's file and run again.", "big_slices")
         + '<h2 id="keepsafe">What the folder holds</h2><p>Real account names, even if you asked for pseudonyms: they are replaced when the texts are loaded. Keep the folder like other personal data. '
           'Folders made in Stata cannot be read by R, and the reverse. Write down the command and the date.</p>')

    page("start.html", "Next steps", """
<h1>Next steps</h1>
<p>You have <a href="index.html#path">your first table</a>. Here is what you can do next. Write down your question first: it decides the source, the words and the period.</p>
<h2 id="collect">1. Collect, look, save</h2>
<p><code>search</code> says which word, <code>limit</code> how many texts, <code>pseudonymize</code> replaces account names by made-up codes. A row is one story or one comment.</p>
%s
<h2 id="check">2. Check what you have, and export it</h2>
<p>Read some rows before you count anything. The search is made by the service: check that the texts contain your word.</p>
%s
<h2 id="keep">3. Keep the collection</h2>
<p>With <code>saving</code> the answers stay in a folder, so that you can reload them later without asking again, and fetch what is new. The folder holds real names, whatever you ask for when you load it.</p>
%s
<h2 id="resume">4. Stop and resume</h2>
<p>Add <code>resume</code> to carry on a collection that broke off. Social networks can also be continued with a higher limit; more in <a href="larger.html">larger collections</a>.</p>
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
        groups += '<h2 id="g%d">%s</h2><ul class="parts">%s</ul>' % (GROUPS.index(g), g, "".join(
            '<li><a href="sources/%s.html">%s</a><span><span class="badge %s">%s</span> One row is %s.</span></li>'
            % (s["id"], esc(s["name"]), *guide.badge(s["id"]), esc(s["row"])) for s in SOURCES if s["group"] == g))
    page("sources.html", "All sources", '<h1>All sources</h1><p>%d sources. Not sure which? <a href="choose.html">Choose by what you want to do</a></p>' % len(SOURCES) +
         '<p><label>Filter: <input type="search" id="filter" placeholder="name, parliament, review, ..."></label></p>' + groups +
         '<p>Short names that also work: <code>hn</code>, <code>ep</code> (or <code>eu</code>), <code>us</code>, <code>ch</code>, <code>at</code>, <code>no</code>, <code>fi</code>, <code>ca</code>, <code>uk</code>, <code>se</code>, <code>de</code>.</p>' +
         '<h2 id="not">Not offered</h2><p>The Guardian, TMDB, the Apple App Store and Polymarket (their terms do not allow this use), the New York Times (its public interfaces closed), Amazon product reviews and IMDb (collecting their pages is not allowed), Kalshi (no comments in its interface), X, Reddit, TikTok, Facebook and Instagram (access is paid, needs approval or goes through research programmes).</p>'
         + '<h2 id="suggest">Missing one?</h2><p>Say which platform you would like to see.</p>' + suggest_link())

    page("limits.html", "Limits and rate limits", """
<h1>Limits and rate limits</h1>
<h2 id="yours">Your limits</h2>
<p><code>limit</code> is the largest number of texts (default 100; everything for the Bundestag, ParlaMint, the UN General Debate and the Manifesto Project). <code>maxtime</code> stops a social network collection after some minutes. <code>pause</code> is the time between requests (default 1 second).</p>
<h2 id="theirs">Limits of the services</h2>
%s
<p>These figures were read in December 2026 and change. gleanly waits when a service says that few requests are left. Do not work around a limit: a refused request means stop, or try later.</p>
<h2 id="old">Going back in time</h2>
<p><code>latest</code> starts from the newest. Hansard, the Federal Register, OpenAlex, Crossref, arXiv, PubMed, CourtListener, Regulations.gov and GDELT are given <code>since</code> and <code>until</code>; for the European Parliament and Congress they choose the days read; for other sources older texts are dropped after they arrive.</p>
""" % table(["Source", "Limit"], [['<a href="sources/%s.html">%s</a>' % (s["id"], esc(s["name"])), esc(s["limits"])] for s in SOURCES if s["limits"]]))

    page("news.html", "What's new", "<h1>What's new</h1><p>Release notes, newest first. Services change their rules and interfaces, so "
         "sources are sometimes changed or removed. To see this list from your computer, and whether there is something newer:</p>"
         + '<div class="lang-st">%s</div><div class="lang-r">%s</div>' % (block("gleanly news", "Stata"), block('gleanly("news")', "R"))
         + release_notes((REPO / "stata" / "gleanly_news.txt").read_text()), False)

    for fname, key, title in (("example.html", "worked_example", "How MPs talk about housing"), ("reviews.html", "reviews", "What players praise and fault in a game"),
                              ("stackexchange.html", "stackexchange", "Which questions get answered"),
                              ("youtube.html", "youtube", "What viewers talk about under a news video"),
                              ("conversations.html", "conversations", "How people reply to each other")):
        page(fname, title, '<h1>%s</h1>'
             '<p class="note lang-st">This tutorial is in R. In Stata, start with <a href="index.html">Start here</a> and <a href="larger.html">Larger collections</a>.</p>'
             '<div class="vig">' % title + (OUT / (key + ".html")).read_text() + '</div>')

    page("report.html", "Report a problem", report_form(), False)
    page("suggest.html", "Suggest a source", suggest_form(), False)

    page("about.html", "About and contact", """
<h1>About and contact</h1>
<p>gleanly collects texts from public interfaces (posts, comments, reviews, speeches, documents and abstracts) into a table in R (there is also a Stata package), for research.
It is written by Thomas U. Grund, RWTH Aachen University.</p>
<h2 id="report">Report a problem or a broken source</h2>
<p>Services change their interfaces and rules. If a source stops working, or its terms have changed, please say so.</p>
""" + report_link() + """
<h2 id="suggest">Suggest another source</h2>
<p>Missing a platform, archive or database? Say which.</p>
""" + suggest_link() + """
<h2 id="cite">Cite</h2>
<p>Grund, Thomas U. gleanly, version 1.0.1. https://github.com/thomas-u-grund/gleanly</p>
<h2 id="independent">Independent</h2>
<p>gleanly is not affiliated with or endorsed by any of the services it reads. You are responsible for keeping to their terms, to copyright and to data protection law.</p>
<p>gleanly sends nothing to its author: requests go from your computer to the service you ask. The author gets only what you choose to send with the report form.</p>
<p>Free software under <a href="licence.html">GPL-3</a>.</p>
""", False)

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

    body = "<h1>Columns returned</h1><p>One row is one text. Every source gives these columns; what a source does not give stays empty (empty string, or missing number).</p><h2 id=\"all\">All sources</h2>"
    body += table(["Column", "Meaning"], [[code(a), esc(b)] for a, b in COLUMNS])
    body += '<h2 id="social">Social networks add</h2>' + table(["Column", "Meaning"], [[code(a), esc(b)] for a, b in SOCIAL])
    body += '<h2 id="lists">Lists of accounts</h2><p>followers, following, reposters, likers, findaccounts, listmembers, packmembers give one account per row.</p>' + table(["Column", "Meaning"], [[code(a), esc(b)] for a, b in ACCOUNTS])
    body += '<h2 id="books">Project Gutenberg adds</h2>' + table(["Column", "Meaning"], [[code(a), esc(b)] for a, b in [
        ("subjects", "subject headings"), ("locc", "Library of Congress class"), ("rights", "copyright status under US law, once the text is fetched")]])
    body += '<h2 id="web">Web pages add</h2>' + table(["Column", "Meaning"], [[code(a), esc(b)] for a, b in [
        ("status", "what the site answered: 200 means fine, 404 not found"), ("problem", "why there is no text")]])
    body += '<h2 id="meta">About the collection</h2><p>R: <code>attr(d, "gleanly")</code> holds <code>platform</code>, <code>requests</code>, <code>state</code> (done or partial), <code>collected</code>, <code>added</code> and <code>folder</code>. Stata: <code>return list</code> shows <code>r(N)</code>, <code>r(n)</code>, <code>r(added)</code>, <code>r(requests)</code>, <code>r(state)</code>, <code>r(platform)</code> and <code>r(folder)</code>.</p>'
    page("data.html", "Columns returned", body)

    body = "<h1>Options and arguments</h1><p>What to collect is on each <a href=\"sources.html\">source page</a>: %s. These say how.</p>" % ", ".join(code(t) for t in TARGETS)
    for i, (title, rows) in enumerate(OPTIONS):
        body += '<h2 id="o%d">%s</h2>' % (i, title) + table(["R argument", "Stata option", "Default", "Meaning"], [[code(b), code(a), esc(c), esc(d)] for a, b, c, d in rows])
    page("options.html", "Options and arguments", body)

    rd = rd_reference()
    stata_cmds = [("gleanly source, what [options]", "collect"), ("gleanly keys [, keyfile(file)]", "make and open the keys file; name what is filled in"),
        ("gleanly read folder, clear [reposts pseudonymize seed(#) notext]", "the posts of a saved folder as data"), ("gleanly update folder [, limit(#)]", "fetch what is new"),
        ("gleanly status folder", "what a folder holds"), ("gleanly lookup platform name [, server(host) token]", "the profile of one account (bluesky, mastodon)"),
        ("gleanly instance mastodon, server(host) [trends activity]", "facts about a Mastodon server"), ("gleanly login bluesky", "a Bluesky session for this Stata session"),
        ("gleanly logout", "end that session"), ("gleanly attributes", "one observation per account, from the posts in memory"), ("gleanly version", "the version"),
        ("gleanly news [, offline]", "what was added, changed or removed"), ("gleanly report [source]", "the details to put into the report form"), ("help gleanly", "the help file"), ("help gleanly_sources", "every source: its key and examples")]
    body = '<h1>Commands and functions</h1><p><a href="stata-r.html">R and Stata compared</a>.</p><h2 id="stata">Stata</h2>' + table(["Command", "What it does"], [[code(a), esc(b)] for a, b in stata_cmds])
    body += '<p>The options are listed under <a href="options.html">options and arguments</a>.</p>'
    body += '<h3 id="x_server_h">Examples of lookup and instance</h3>' + example(BY_ID["x_server"])
    body += '<h2 id="rfun">R</h2>' + table(["Function", "What it does"], [['<a href="#f_%s">%s</a>' % (n, code(n + "()")), esc(d)] for n, d in [
        ("gleanly", 'collect; also gleanly("news") and gleanly("report")'), ("gly_sources", "the sources and their keys"), ("gly_keys", "make and open the keys file"), ("gly_read", "read a saved folder; also gly_status and gly_update"),
        ("gly_lookup", "look up an account"), ("gly_instance", "facts about a Mastodon server"), ("gly_attributes", "one row per account"), ("gly_pseudonymize", "replace names"),
        ("gly_logout", "end the Bluesky session")]])
    for name in ["gleanly", "gly_sources", "gly_keys", "gly_read", "gly_lookup", "gly_instance", "gly_attributes", "gly_pseudonymize", "gly_logout"]:
        body += '<details id="f_%s"%s><summary><code>%s()</code></summary><div class="rd">%s</div></details>' % (name, " open" if name == "gleanly" else "", name, rd.get(name, ""))
    import guide
    body += guide.reference_sources()
    page("reference.html", "Commands and functions", body, False)

    page("licence.html", "Licence", """
<h1>Licence</h1>
<p>gleanly is free software under the GNU General Public License, version 3 or later. The Stata package carries an additional permission to combine it with Stata (<code>COPYING.exception</code>). Third-party code keeps its own licence: the JSON library by Niels Lohmann (MIT) and StataCorp's plugin interface files (<code>stata/gleanly_thirdparty.txt</code>).</p>
<p>The licence covers the software, not the texts you collect: those stay under the terms of their sources and the rights of their authors.</p>
<p>To cite: Grund, Thomas U. gleanly, version 1.0.1. https://github.com/thomas-u-grund/gleanly</p>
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
            f = f.split("?")[0]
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
