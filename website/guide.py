"""The pages a beginner reads: start, "I want to ...", install, one page for each source, keys, troubleshooting.
pages.py holds the reference pages and the common pieces. Messages quoted here were produced by running the commands."""
import re

from content import SOURCES, GROUPS
from pickers import PICK, WHAT
from settings import FILTER_R, FILTER_ST, NOT, NOT_IN_STATA, SETTINGS, merged, r_args, st_command
from keyinfo import CHECKED, info
from pages import BY_ID, suggest_link, report_link, block, code, esc, example, key_template, output, page, status, table

OWNER = "thomas-u-grund/gleanly"
PUBLIC = True   # False: "Start here" shows how to install from a downloaded copy instead
ST_PUBLIC = 'net install gleanly, from("https://raw.githubusercontent.com/%s/main/stata") replace' % OWNER
R_PUBLIC = ('install.packages("gleanly", repos = c("https://thomas-u-grund.r-universe.dev",\n'
            '                                     "https://cloud.r-project.org"))')
BY_SOURCE = {s["id"]: s for s in SOURCES}
FROM_HERE = """net install gleanly, from("`c(pwd)'/stata") replace"""


def lang(st, r):
    return '<div class="lang-st">%s</div><div class="lang-r">%s</div>' % (st, r)


def see(text):
    return block(text, "You should see", "out")


def else_(*rows):
    """What to do when you see something else: (what you see, what to do). Folded, so that the path stays short."""
    return '<details class="else"><summary>Something else appeared?</summary><ul>%s</ul></details>' % "".join(
        "<li>%s &rarr; %s</li>" % (a, b) for a, b in rows)


def where(text):
    return '<p class="where"><b>Where:</b> %s</p>' % text


def step(n, title, body, sid=None):
    return '<section class="step"%s><h3><span class="num">%s</span> %s</h3>%s</section>' % (
        ' id="%s"' % sid if sid else "", n, title, body)


def fold(title, body, sid=None):
    return '<details%s><summary>%s</summary>%s</details>' % (' id="%s"' % sid if sid else "", title, body)


WHERE_ST = "Stata's <b>Command window</b> (the box at the bottom where you type). Press Enter after each line."
WHERE_R = "the <b>Console</b> of RStudio or R (where the <code>&gt;</code> sign waits). Press Enter after each line."
DOFILE = ("Stata's <b>Do-file Editor</b>, a window for several lines. Type <code>doedit</code> in the Command window and press Enter, "
          "paste the lines into the window that opens, then press <b>Ctrl+D</b> (Windows, Linux) or <b>Cmd+Shift+D</b> (Mac).")
CONSOLE = "the <b>Console</b>. Paste all lines at once and press Enter."


# ------------------------------------------------------------------ install

def local_copy(prefix):
    """The route that works while the repository is private: numbered clicks, nothing to type but one line."""
    get = ['Sign in to <code>github.com</code> with the account that was given access, and open <code>github.com/%s</code>. No access? Ask Thomas Grund for the ZIP file and go to the next point.' % OWNER,
           'Press the green <b>Code</b> button, then <b>Download ZIP</b>.',
           'Unpack the file. <b>Mac:</b> double-click it. <b>Windows:</b> right-click, <b>Extract All</b>. You get a folder named <code>gleanly-main</code> (on Windows sometimes one inside another: take the inner one).']
    items = lambda xs: "<ol>%s</ol>" % "".join("<li>%s</li>" % x for x in xs)
    st = (items(get + ['In Stata, open the menu <b>File</b>, choose <b>Change working directory</b>, and pick the folder <code>gleanly-main</code>.',
                       'Copy this line into the <b>Command window</b> and press Enter:'])
          + block(FROM_HERE, "Stata") + see("installation complete.")
          + else_(("<code>.../stata/stata.toc not found</code>", "Stata is in another folder. Type <code>pwd</code>: the answer must end in <code>gleanly-main</code>. Repeat point 4.")))
    r = (items(get + ['In RStudio, open the menu <b>Session</b>, <b>Set Working Directory</b>, <b>Choose Directory</b>, and pick the folder <code>gleanly-main</code>.',
                      'Copy these two lines into the <b>Console</b> and press Enter:'])
         + block('install.packages(c("curl", "jsonlite", "Rcpp"))\ninstall.packages("r", repos = NULL, type = "source")', "R") + see("* DONE (gleanly)")
         + else_(("<code>Warning: invalid package ‘r’</code>", "R is in another folder. Type <code>getwd()</code>: the answer must end in <code>gleanly-main</code>.")))
    return lang(st, r)


def older_r():
    """The route for Linux and for R 4.1 to 4.4 on Windows and Mac: R builds gleanly, so a compiler is needed."""
    return fold("R 4.4 or older, or Linux?",
                '<p>The easiest way on Windows and Mac is to install the current R from <code>cran.r-project.org</code> and use the line above. '
                'On Linux, or if you cannot update, R builds gleanly on your computer. This works with R 4.1 or newer.</p>'
                '<p><b>First</b>, install a compiler, a free helper program, once:</p>'
                '<ul><li><b>Mac:</b> open the app <b>Terminal</b> (in Applications, Utilities), type <code>xcode-select --install</code>, press Enter, and follow the window that appears.</li>'
                '<li><b>Windows:</b> install <b>Rtools</b> for your R version from <code>cran.r-project.org/bin/windows/Rtools</code>.</li>'
                '<li><b>Linux</b> (Ubuntu): <code>sudo apt install build-essential libcurl4-openssl-dev</code></li></ul>'
                '<p><b>Then</b> run:</p>'
                + block('install.packages("remotes")\nremotes::install_github("%s", subdir = "r")' % OWNER, "R")
                + see("* DONE (gleanly)"), "older")


def need(prefix):
    st = ('<ul><li><b>Stata 17 or newer.</b> Check: type this in the Command window.</li></ul>' + block("display c(stata_version)", "Stata")
          + see("19.5") + '<p>Any number from 17 upwards is fine.</p><ul><li><b>An internet connection.</b></li></ul>')
    r = ('<ul><li><b>R</b>, in a recent version. <code>R.version.string</code> in the Console shows yours: 4.5 or newer is ready to go '
         '(older, or Linux: see under step 1).</li><li><b>An internet connection.</b></li></ul>')
    return lang(st, r)


def install_step(prefix):
    """One route only: the copy while the repository is private, one line once it is public (set PUBLIC)."""
    if not PUBLIC:
        return local_copy(prefix)
    st = (where(WHERE_ST) + block(ST_PUBLIC, "Stata") + see("installation complete.")
          + else_(("<code>all files already exist and are up to date</code>", "gleanly is already installed. Go on.")))
    r = (where(WHERE_R) + block(R_PUBLIC, "R") + see("The downloaded binary packages are in ...")
         + else_(("<code>Package which is only available in source form ... These will not be installed</code>", 'Your R is older than 4.5: open the box below.'),
                 ("<code>ERROR: compilation failed for package ‘gleanly’</code>", "The compiler is missing: open the box below."),
                 ("<code>package ‘gleanly’ was built under R version ...</code>", "Only a note. Go on."),
                 ("A question whether to update other packages", "Press Enter to skip."))
         + older_r())
    return lang(st, r)


def installed_step():
    st = (where(WHERE_ST) + block("gleanly version", "Stata") + see("gleanly version 1.1.0 (01jan2027)")
          + else_(("<code>command gleanly is unrecognized</code>", "The installation did not happen. Repeat the step before and read its last lines.")))
    r = (where(WHERE_R) + block("library(gleanly)", "R")
         + '<div class="label">You should see</div><p>Nothing: R just shows <code>&gt;</code> again. That is good. '
           '(<code>library</code> switches a package on; do this once each time you start R.)</p>'
         + else_(("<code>there is no package called ‘gleanly’</code>", "The installation did not happen. Repeat the step before and read its last lines.")))
    return lang(st, r)


def first_steps():
    ex = BY_ID["x_first"]
    st = (where(DOFILE) + block(ex["st"], "Stata") + output(ex, "stata")
          + '<p>The first lines say what happened: 20 texts arrived, and account names were replaced by made-up codes '
            '(<code>p000001</code>, ...). <b>Your texts will differ</b>: the service gives the newest ones.</p>'
          + else_(("<code>no; data in memory would be lost</code>", "Stata holds data you have not saved. The <code>clear</code> in the first line prevents this: copy the line completely."),
                  ("<code>The request failed (Stata error r(677))</code>", "No connection, or the service is busy. Wait a minute and run it again."),
                  ('Another message', 'Look it up in <a href="troubleshooting.html">troubleshooting</a>.')))
    r = (where(CONSOLE) + block(ex["r"], "R") + output(ex, "r")
         + '<p><code>d</code> is your <b>data frame</b> (R\'s word for a table). Account names were replaced by made-up codes '
           '(<code>p000001</code>, ...). <b>Your texts will differ</b>: the service gives the newest ones.</p>'
         + else_(('<code>could not find function "gleanly"</code>', "Run <code>library(gleanly)</code> first."),
                 ("<code>the request of page 1 to hn.algolia.com failed</code>", "No connection, or the service is busy. Wait a minute and run it again."),
                 ('Another message', 'Look it up in <a href="troubleshooting.html">troubleshooting</a>.')))
    return lang(st, r)


def look_save():
    st = ('<p><b>Look</b> at the whole table, like a spreadsheet:</p>' + where(WHERE_ST) + block("browse", "Stata")
          + '<p>A window with one row for each text opens. Close it when you are done.</p>'
          '<p><b>Find your file.</b> The last line of step 2 already saved an Excel file, <code>my_first_texts.xlsx</code>, '
          'into the folder Stata is working in. This shows which folder that is:</p>' + block("pwd", "Stata")
          + '<details><summary>Save in another format</summary>' + block('export delimited using "my_first_texts.csv", replace\nsave "my_first_texts.dta", replace', "Stata")
          + see("file my_first_texts.csv saved\nfile my_first_texts.dta saved")
          + '<p><code>.csv</code> is a plain table any program reads; <code>.dta</code> is Stata\'s own format and loses nothing. '
            'An Excel cell holds at most 32,766 characters: longer texts are cut there without a warning.</p></details>'
          )
    r = ('<p><b>Look</b> at the whole table, like a spreadsheet (in RStudio):</p>' + where(WHERE_R) + block("View(d)", "R")
         + '<p>A tab with one row for each text opens.</p>'
           '<p><b>Find your file.</b> The last line of step 2 already saved <code>my_first_texts.csv</code>, a plain table, into '
           'the folder R is working in. This shows which folder that is:</p>' + block("getwd()", "R")
         + '<p><b>Excel:</b> in Excel choose <b>Data</b>, then <b>From Text/CSV</b>, pick the file, and choose UTF-8, so that accented letters are right.</p>'
           '<p>To keep the table for R itself:</p>' + block('saveRDS(d, "my_first_texts.rds")', "R")
         + else_(("<code>cannot open the connection</code>", "R may not write into this folder, or the file is open in Excel. Close it, or change the folder.")))
    return lang(st, r)


# ------------------------------------------------------------------ choosing a source

def steps_of_key(s):
    return len(get_steps(s["key"])) + 3     # open the keys file, paste, check


def get_steps(k):
    return info(k)["steps"]


def badge(sid):
    s = BY_SOURCE[sid]
    k = s["key"]
    if sid in ("parlamint", "ungd"):
        return ("files", "you download files first")
    if sid == "centralbanks":
        return ("files", "no key; it downloads a file of a few MB")
    if sid in ("switzerland", "europarl"):
        return ("untried", "no key; closed over the new year, not yet tried since")
    if sid == "sec":
        return ("key", "needs your name and email, %d steps" % steps_of_key(s))
    if k and k["need"].startswith("Required"):
        return ("key", "needs a free key, about %d steps" % steps_of_key(s))
    runs = [v for e in s["examples"] if e["mode"] == "live" for l in ("r", "stata")
            for v in [status().get("%s.%s" % (e["id"], l))] if v and not (l == "r" and e.get("no_r"))]
    if runs and any(v["ok"] for v in runs):
        return ("now", "works right away")
    return ("untried", "no key, but it did not answer when we tried")


WANT = [
    ("speeches", "Speeches in a parliament", [
        ("bundestag", "Germany"), ("hansard", "United Kingdom"), ("canada", "Canada"), ("austria", "Austria"), ("norway", "Norway"),
        ("finland", "Finland"), ("riksdag", "Sweden"), ("europarl", "European Parliament"), ("switzerland", "Switzerland"),
        ("congress", "United States Congress"), ("parlamint", "Many countries, many years"), ("ungd", "United Nations General Debate")]),
    ("say", "What people say about a topic", [
        ("hackernews", "Technology discussions"), ("lemmy", "Discussion communities"), ("stackexchange", "Questions and answers, also on Apple products"),
        ("mastodon", "Posts under a hashtag"), ("wikipedia", "Arguments behind a Wikipedia article"), ("discourse", "A forum, such as one with openly licensed posts"),
        ("bluesky", "Bluesky posts (a search needs a free login)"), ("youtube", "Comments under a video")]),
    ("account", "What one person, organisation or project writes", [
        ("bluesky", "A Bluesky account"), ("mastodon", "A Mastodon account"), ("github", "Problems and requests of a software project"),
        ("rss", "New items of a website (its feed)"), ("podcast", "What is said in a podcast")]),
    ("news", "News", [("globalvoices", "Stories from around the world"), ("govuk", "UK government news"), ("mediacloud", "Headlines, for research"), ("gdelt", "Headlines from news sites worldwide"), ("rss", "Any news site that offers a feed")]),
    ("research", "Research abstracts", [("openalex", "Research of all fields"), ("crossref", "Publisher records"), ("arxiv", "Preprints"), ("pubmed", "Medicine and life sciences")]),
    ("reviews", "Reviews and ratings", [("steam", "Computer games")]),
    ("official", "Official documents, petitions, courts, companies", [
        ("federalregister", "US rules and notices"), ("petitions", "UK petitions"), ("regulations", "Public comments on US rules"),
        ("courtlistener", "US court decisions"), ("sec", "Reports of US companies"), ("centralbanks", "Central bank speeches"),
        ("manifesto", "Party election programmes")]),
    ("markets", "Comments on predictions", [("manifold", "Play-money market")]),
    ("books", "Books", [("gutenberg", "Older books, free of copyright in the USA")]),
    ("pages", "The text of web pages", [("web", "Pages whose addresses you have")]),
]
ORDER = {"now": 0, "key": 1, "files": 2, "untried": 3, "no": 4}


def chooser():
    body = ('<h1>Sources</h1><p>Pick what you want to do, or see <a href="sources.html">all sources in one list</a>. Choices marked <span class="badge now">works right away</span> come first: '
            'they need no <b>key</b>. (A key is a free password that a service gives you so that a program may ask it.)</p>')
    for gid, title, items in WANT:
        rows = sorted(items, key=lambda i: ORDER[badge(i[0])[0]])
        body += '<h2 id="%s">%s</h2><div class="cards">%s</div>' % (gid, title, "".join(
            '<a class="card" href="sources/%s.html"><b>%s</b><span>%s</span><span class="badge %s">%s</span></a>'
            % (sid, esc(label), esc(BY_SOURCE[sid]["name"]), *badge(sid)) for sid, label in rows))
    body += '<p>Not offered: X, Reddit, TikTok, Facebook, Instagram (paid or closed), Amazon and IMDb reviews (collecting is not allowed).</p>'
    body += '<h2 id="suggest">Missing one?</h2><p>Say which platform you would like gleanly to collect from.</p>' + suggest_link()
    page("choose.html", "Sources", body, False)


# ------------------------------------------------------------------ one page for each source

# what to change for your own question, by the thing that is collected
CHANGE = {
    "search": "your own word or words", "account": "the name of the account you want", "thread": "the link of the page you want (copy it from your browser's address bar)",
    "hashtag": "your hashtag, without the # sign", "repository": "the project, written as owner/name, as in its GitHub address",
    "community": "the community, written as name@server", "product": "the number or the link of the product, from its web address",
    "history": "the title of the article", "followers": "the account whose followers you want",
    "feed": "the address of your feed", "server": "the address of the forum or server", "company": "the ticker (stock symbol) or CIK number of the company",
    "folder": "the folder that holds your downloaded files", "party": "the party and year and month, as the project writes them",
    "site": "another site of Stack Exchange", "house": "commons or lords", "sittings": "how many of the newest sittings", "since": "the first day, written 2026-01-31",
    "book": "the number of your book, as at the end of its address on gutenberg.org", "url": "the address of your page (copy it from your browser's address bar)",
}
CHANGE_BY = {("wikipedia", "thread"): "the title of another article", ("manifold", "thread"): "the link of another market",
             ("youtube", "thread"): "the link of your video", ("discourse", "server"): "the address of another forum (see Make it yours below)"}
MEANING = {
    "search": "words to look for", "account": "whose posts", "thread": "which page or conversation", "hashtag": "which hashtag (a topic word marked with #)",
    "latest": "ask for the newest ones", "frontpage": "the stories on the front page now", "home": "your own timeline",
    "repository": "which software project", "community": "which community", "product": "which product", "history": "the changes made to an article",
    "followers": "who follows the account", "feed": "a feed: the list of new items a website offers to programs",
    "server": "which server or forum to ask", "company": "which company", "folder": "where your files are", "party": "which programme",
    "site": "which question-and-answer site", "house": "which chamber", "book": "which book", "url": "which page", "sittings": "how many sittings (meeting days) to read", "since": "no texts older than this",
    "limit": "at most this many texts", "pseudonymize": "replace account names by made-up codes (p000001, ...), which protects people",
}


def split_args(text):
    return [a.strip() for a in re.findall(r'(?:[^,"]|"[^"]*")+', text)]


def parts(s, ex, which):
    """One line for each part of the command: what it does, what to change."""
    rows = []
    if which == "st":
        head, _, opts = ex["stargs"].partition(",")
        rows.append(("gleanly %s" % head, "collect from this source: %s" % s["name"], ""))
        items = [(m.group(1), m.group(2), m.group(0)) for m in re.finditer(r"(\w+)(?:\(([^()]*)\))?", opts)]
    else:
        args = split_args(ex["rargs"])
        rows.append(("library(gleanly)", "switch gleanly on", ""))
        rows.append(('d <- gleanly(%s, ...)' % args[0], "collect from this source (%s) and keep the table under the name d" % s["name"], ""))
        items = [(a.split("=")[0].strip(), a.split("=", 1)[1].strip().strip('"'), a) for a in args[1:]]
    for name, value, text in items:
        change = CHANGE_BY.get((s["id"], name), CHANGE.get(name, "")) if value not in (None, "", "TRUE") else ""
        if name == "limit":
            change = "a larger number for more"
        rows.append((text, MEANING.get(name, name), change))
    if which == "st":
        rows.append(("clear", "throw away the data now in Stata (save yours first)", ""))
        rows.append(("list ...", "show the first three rows, texts cut to 40 characters", ""))
        rows.append(("export excel ...", "save everything as an Excel file in the folder Stata is working in", "a name of your own"))
    else:
        rows.append(("head(...)", "show the first three rows, texts cut to 40 characters", ""))
        rows.append(("write.csv(...)", "save everything as a CSV file (a plain table that Excel opens) in the folder R is working in", "a name of your own"))
    return '<ul class="parts">%s</ul>' % "".join(
        "<li><code>%s</code><span>%s.%s</span></li>" % (esc(a), esc(b), " <em>Change it to %s.</em>" % esc(c) if c else "") for a, b, c in rows)


def yours(s, main):
    """What can be changed for this source: each setting as a complete command, and where to find the values."""
    p = PICK.get(s["id"], {})
    base, rows, tried = SETTINGS[s["id"]]
    b = '<h2 id="yours">Make it yours</h2>'
    if p.get("change"):
        b += "<p><b>%s</b></p>" % esc(p["change"])

    def both(args, title=""):
        no = NOT_IN_STATA.get((s["id"], title))
        return lang('<p class="note">%s</p>' % esc(no) if no else block("gleanly %s clear" % st_command(s["id"], args), "Stata"),
                    block("library(gleanly)\nd <- gleanly(%s)\nView(d)" % r_args(s["id"], args), "R"))

    b += "<p>Below is everything you can change for this source. Each block is complete: copy all its lines and paste them.</p>"
    if base.get("pseudonymize"):
        b += "<p><code>pseudonymize</code> replaces account names by made-up codes, which protects people. Leave it in unless you have a reason to keep names.</p>"
    if not tried:
        b += '<p class="note">We could not try these commands against the service: it needs a key, a login or files, or it did not answer.</p>'
    b += "<h3>The plain command</h3>" + both(base)
    for title, note, changes in rows:
        b += "<h3>%s</h3>%s%s" % (esc(title), "<p>%s</p>" % esc(note) if note else "", both(merged(base, changes), title))
    if p.get("choices"):
        st = "".join("<p><b>%s</b></p>%s" % (esc(label), block("gleanly %s clear" % cmd, "Stata")) for label, _, cmd in p["choices"])
        r = "".join("<p><b>%s</b></p>%s" % (esc(label), block('library(gleanly)\nd <- gleanly(%s)\nView(d)' % args, "R")) for label, args, _ in p["choices"])
        b += "<h3>Ready-made choices</h3>" + lang(st, r)
    if not any("search" in changes for _, _, changes in rows) and "search" not in base and s["id"] not in ("web", "manifesto", "sec", "gutenberg"):
        b += ("<h3>Keep only texts with a word</h3><p>This source cannot be asked for a word. Collect first, then keep the rows you want:</p>"
              + lang(block(FILTER_ST, "Stata"), block(FILTER_R, "R")))
    if s["id"] in NOT:
        b += "<p>%s</p>" % esc(NOT[s["id"]])
    if p.get("where"):
        b += "<h3>Where to find your own value</h3><ol>%s</ol>" % "".join("<li>%s</li>" % esc(x) for x in p["where"])
    if p.get("links"):
        b += "<ul>%s</ul>" % "".join('<li><a href="%s">%s</a></li>' % (u, esc(t)) for t, u in p["links"])
    if p.get("more"):
        b += "<h3>Good to know</h3><ul>%s</ul>" % "".join("<li>%s</li>" % esc(x) for x in p["more"])
    return b


DOWNLOAD = {
    "parlamint": ["Open clarin.si/repository/xmlui/handle/11356/2004 in your browser (ParlaMint 5.0, licence CC BY 4.0).",
                  "Download the file of your country, for the United Kingdom ParlaMint-GB.tgz (about 545 MB).",
                  "Unpack it. Inside is the folder ParlaMint-GB.txt.",
                  "Make that folder's parent the folder Stata or R is working in (File, Change working directory; or Session, Set Working Directory)."],
    "ungd": ["Open doi.org/10.7910/DVN/0TJX8Y in your browser (Harvard Dataverse, licence CC0).",
             "Download the archive with the text files of the speeches.",
             "Unpack it into a folder named UNGDC. The files are named COUNTRY_session_year.txt.",
             "Make the folder that holds UNGDC the folder Stata or R is working in."],
}


def key_steps(s):
    k = s["key"]
    i = info(k)
    b = '<p><b>What you need:</b> %s</p>' % esc(i["who"])
    if i["warning"]:
        b += '<p class="warn"><b>Read this first.</b> %s</p>' % esc(i["warning"])
    b += ('<p>A <b>key</b> is a password-like text the service gives you so that a program may ask it. '
          'You do this once; after that the examples simply work.</p>')
    b += keys_how(k)
    b += '<h3>Cost, limits and rules</h3><ul>%s</ul>' % "".join("<li><b>%s:</b> %s</li>" % (esc(a), esc(t)) for a, t in i["facts"])
    b += '<h3>If it does not work</h3><ul>%s</ul>' % "".join("<li><b>%s:</b> %s</li>" % (esc(a), esc(t)) for a, t in i["errors"])
    b += ('<p class="small">Checked on %s against: %s. We have not clicked through every sign-up screen ourselves; '
          'names of buttons change.</p>') % (CHECKED, ", ".join('<a href="%s">%s</a>' % (u, u.split("//")[1].rstrip("/")) for u in i["urls"]))
    return b


# "put it after name = ." in the steps of content.py: said once, below
PUT = r"(?:,? and)?\s*(?:Then )?\b[Pp]ut (?:it|the key|the server|your handle|the API).*?(?:after .*)$"


def keys_how(k):
    entries = k["entry"].split(" and ")
    get = "".join("<li>%s</li>" % esc(x) for x in get_steps(k))
    lines = "\n".join("%s = paste-it-here" % e for e in entries)
    return ('<ol>%s<li><b>Open the keys file.</b> It is one text file on your computer where gleanly looks for keys. Type:%s</li>'
            '<li><b>Paste</b> the value after the <code>=</code> sign on the line that starts with %s, so that it reads like this (with your own value):%s'
            'No quotes. Save the file and close it.</li>'
            '<li><b>Check it worked.</b> Run the same command again. The last line must name it:%s%s</li></ol>') % (
        get, lang(block("gleanly keys", "Stata"), block("gly_keys()", "R")),
        " and ".join("<code>%s =</code>" % e for e in entries), block(lines, "In the keys file"),
        block("keys file: .../keys.txt\nfilled in: %s" % " ".join(entries), "You should see", "out"),
        "If it says <code>filled in: nothing yet</code>, the file was not saved, or nothing stands after the <code>=</code>. "
        "It shows names only, never your key.")


def source_page(s):
    main = s["examples"][0]
    cls, text = badge(s["id"])
    b = ['<p class="crumb"><a href="../choose.html">Sources</a> / %s</p>' % esc(s["name"]),
         "<h1>%s</h1><p><span class=\"badge %s\">%s</span></p>" % (esc(s["name"]), cls, text),
         "<h2>What is it?</h2><p>%s</p><p>You get a table; one row is %s.</p>" % (esc(WHAT[s["id"]]), esc(s["row"]))]
    if cls == "no":
        b.append('<p class="warn"><b>Stop and read this first.</b> %s</p>' % esc(s["terms"]))
    b.append('<p class="small">gleanly not installed yet? <a href="../index.html#path">Start here</a>.</p>')
    n = 0
    if s["key"] and s["key"]["need"].startswith("Required"):
        b.append('<h2 id="key">First: your key</h2>' + key_steps(s))
    if s["id"] in DOWNLOAD:
        b.append('<h2 id="files">First: get the files</h2><ol>%s</ol><p class="small">We did not download these files ourselves.</p>'
                 % "".join("<li>%s</li>" % esc(x) for x in DOWNLOAD[s["id"]]))
    b.append('<h2 id="copy">Copy this</h2>')
    b.append(lang(where(DOFILE) + block(main["st"].replace("{REPO}", "/path/to/gleanly"), "Stata"), where(CONSOLE) + block(main["r"], "R")))
    b.append('<h3>What each part does</h3>' + lang(parts(s, main, "st"), parts(s, main, "r")))
    b.append(yours(s, main))
    b.append('<h2 id="result">What you should see</h2>')
    if main["mode"] == "mock":
        why = {"switzerland": "the service was closed over the new year (its page says it is back in 2027)",
               "centralbanks": "we have not downloaded the file it needs"}.get(s["id"])
        if not why:
            why = "we could not run this without " + ("the downloaded files" if s["id"] in DOWNLOAD else "permission" if cls == "no" else
                                                      "a login" if s["key"] and s["key"]["need"].startswith("Only") else "a key")
        b.append('<p class="note">We show no result: %s. The command was checked against made-up answers only.</p>' % why)
    else:
        out_st = output(main, "stata") or '<p class="note">No result to show.</p>'
        out_r = output(main, "r") or '<p class="note">No result to show.</p>'
        b.append(lang(out_st, out_r) + '<p>Your result will differ: services give what is new on the day you ask.</p>')
    b.append('<h2 id="look">Look at it, save it</h2>')
    name = main["id"]
    b.append(lang(
        "<p>Type <code>browse</code> to see the whole table. The Excel file <code>%s.xlsx</code> is in the folder that <code>pwd</code> shows. "
        "For CSV or Stata's own format:</p>%s" % (name, block('export delimited using "%s.csv", replace\nsave "%s.dta", replace' % (name, name), "Stata")),
        "<p>Type <code>View(d)</code> to see the whole table (RStudio). The file <code>%s.csv</code> is in the folder that <code>getwd()</code> shows. "
        "Excel opens it (Data, From Text/CSV, UTF-8). To keep it for R:</p>%s" % (name, block('saveRDS(d, "%s.rds")' % name, "R"))))
    if s["id"] in ("sec", "parlamint", "ungd", "manifesto"):
        b.append('<p class="small">An Excel cell holds at most 32,766 characters: longer texts are cut there without a warning. Keep the .dta or .rds file too.</p>')
    b.append('<h2 id="terms">Before you use the data</h2><p>%s</p>' % esc(s["terms"] or "Read the terms of the service before you collect."))
    b.append('<p>Texts written by people are personal data. Ask your ethics board or data protection officer first: '
             '<a href="../ethics.html">terms and data protection</a>. These notes were read in December 2026 and are not legal advice%s.</p>'
             % (' (the service: <a href="%s">%s</a>)' % (s["url"], s["url"].split("//")[1].rstrip("/")) if s["url"] else ""))
    more = '<p>Instead of the thing in the example, you can give one of these (only one at a time):</p><ul class="parts">%s</ul>' % "".join(
        "<li><code>%s</code><span>%s</span></li>" % (esc(w), esc(m)) for w, m in s["what"])
    more += lang('<p class="small">In Stata write it as <code>thread(link)</code>; a word without brackets, such as <code>latest</code>, stands alone.</p>',
                 '<p class="small">In R write it as <code>thread = "link"</code>; a word such as <code>latest</code> becomes <code>latest = TRUE</code>.</p>')
    optional = s["key"] and not s["key"]["need"].startswith("Required")
    more += "".join(example(e) for e in s["examples"][1:] if not (optional and e["mode"] == "mock"))
    b.append('<h2 id="more">More</h2>' + fold("Other things you can collect here", more, "what"))
    if s["key"] and not s["key"]["need"].startswith("Required"):
        b.append('<h2 id="key">A key or login: %s</h2>' % esc(s["key"]["need"].rstrip(".")) + key_steps(s)
                 + "".join(example(e) for e in s["examples"] if e["mode"] == "mock"))
    limits = ["Without a limit you set: %s." % ("everything is kept" if s["id"] in ("bundestag", "parlamint", "ungd", "manifesto") else "at most 100 texts")]
    limits += [x for x in (s["limits"], s["notes"]) if x]
    b.append(fold("Limits and things to know", "<ul>%s</ul><p><a href=\"../options.html\">All options</a>.</p>" % "".join("<li>%s</li>" % esc(x) for x in limits), "limits"))
    cols = "<p>Every source gives a table with the <a href=\"../data.html\">same columns</a>; what a source does not give stays empty.</p>"
    b.append(fold("Columns", cols, "columns"))
    b.append('<p>Got a message you did not expect? <a href="../troubleshooting.html">Troubleshooting</a>.</p>')
    b.append(report_link(s["name"], "../"))
    page("sources/%s.html" % s["id"], s["name"], "\n".join(b), False)


# ------------------------------------------------------------------ troubleshooting

# (message as printed, what it means, what to do, the command that produced it)
ST_ERRORS = [
    ("command gleanly is unrecognized", "gleanly is not installed.", 'Do the <a href="index.html#path">installation</a>.', "gleanly hackernews, search(spreadsheet) clear"),
    ("file https://raw.githubusercontent.com/thomas-u-grund/gleanly/main/stata/stata.toc not found", "Stata could not reach the download address.", "You are offline, or a firewall blocks GitHub. Try again later.", ST_PUBLIC),
    (".../stata/stata.toc not found", "Stata is not in the folder gleanly-main.", "Menu File, Change working directory, choose gleanly-main. Type <code>pwd</code> to check.", FROM_HERE),
    ("no; data in memory would be lost (use the option clear, or append)", "Stata holds data you have not saved.", "Save your data first, then add <code>clear</code> to the command.", "gleanly hackernews, search(spreadsheet)"),
    ("varlist not allowed", "The comma after the source is missing.", "Write <code>gleanly hackernews, search(...)</code>.", "gleanly hackernews search(spreadsheet) clear"),
    ("gleanly: hackernew is neither a subcommand nor a source.", "The source name is misspelt. The message lists all names.", "Copy the name from the source page.", "gleanly hackernew, search(spreadsheet) clear"),
    ("option serach() not allowed", "An option is misspelt.", "Check the spelling.", "gleanly hackernews, serach(spreadsheet) clear"),
    ("gleanly hackernews needs exactly one of account(name), thread(link), search(words) or frontpage.", "You did not say what to collect, or said two things. Each source lists its own choices.", "Give exactly one thing, such as <code>search(word)</code>.", "gleanly hackernews, limit(5) clear"),
    ("steam does not offer thread() here; it offers: product", "This source cannot collect that.", "Use one of the things the message lists.", "gleanly steam, thread(x) clear"),
    ("option limit() incorrectly specified", "limit needs a number.", "Write <code>limit(100)</code>.", "gleanly hackernews, search(x) limit(ten) clear"),
    ("The request failed (Stata error r(677))", "No connection, the service refuses, or the address holds curly quotes “ ” copied from a word processor.", "Check the connection and type straight quotes, or none. Wait and try again.", "gleanly hackernews, search(“spreadsheet”) clear"),
    ("... did not answer: check the name or address asked for, the key if one is used, and the connection", "No connection, a wrong name or address, a wrong key, or too many requests.", "Check each. Wait some minutes. If the service refuses, do not try to get around it.", "gleanly steam, product(949230) clear"),
    ("no posts found", "The service returned nothing.", "Try another word or period, or a larger limit. Do not use the data still in memory: nothing new was loaded.", "gleanly hackernews, search(qzxqzxqzxvvkk) clear"),
    ("youtube is not set: type gleanly keys and fill it in", "This source needs a key and none is in your keys file.", '<a href="keys.html">Get and paste the key</a>.', "gleanly youtube, thread(jNQXAC9IVRw) clear"),
    ("The keys file ... can be read by other users (permissions 644).", "Other people on this computer could read your keys (Mac, Linux).", "Run the line the message shows: <code>shell chmod 600</code> and the file name.", "gleanly youtube, thread(jNQXAC9IVRw) clear"),
    ("gleanly mastodon needs server(host)", "Mastodon is many servers; say which one.", "Add <code>server(mastodon.social)</code>.", "gleanly mastodon, hashtag(rstats) clear"),
    ("search on Bluesky needs your login.", "Bluesky lets only signed-in users search.", '<a href="sources/bluesky.html#key">Make an app password</a>.', "gleanly bluesky, search(climate) clear"),
    ("job holds a collection that was not finished: add resume, or choose another folder", "An earlier run into this folder broke off.", "Run the same command with <code>resume</code>.", "a run broken off, then repeated without resume"),
    ("job1 already holds a job.", "The folder you named after saving() is already in use.", "Add <code>resume</code> or <code>update</code>, or choose another folder name.", "gleanly hackernews, search(x) saving(job1) clear (run twice)"),
    ("file my_texts.xlsx already exists", "Stata does not overwrite a file unless you say so.", "Add <code>replace</code> after the comma, or use another name.", 'export excel using "my_texts.xlsx", firstrow(variables)'),
    ("variable autor not found", "A column name is misspelt.", "Type <code>describe</code> to see the names.", "list autor"),
]
R_ERRORS = [
    ('could not find function "gleanly"', "gleanly is not switched on.", "Run <code>library(gleanly)</code> first.", 'd <- gleanly("hackernews", search = "spreadsheet")'),
    ("there is no package called ‘gleanly’", "gleanly is not installed.", 'Do the <a href="index.html#path">installation</a>.', "library(gleanly)"),
    ("package ‘gleanly’ is not available for this version of R", "R did not find gleanly where it looked.", "Copy the whole installation line, with <code>repos = ...</code>, and check your connection.", 'install.packages("gleanly")'),
    ("Warning: invalid package ‘r’", "R is not in the folder gleanly-main.", "Set the working directory to gleanly-main; <code>getwd()</code> shows it.", 'install.packages("r", repos = NULL, type = "source")'),
    ("ERROR: compilation failed for package ‘gleanly’", "The compiler is missing or broken.", 'Install it: see <a href="index.html#older">R 4.4 or older, or Linux</a>.', "install.packages(...)"),
    ("unexpected symbol", "A comma or bracket is missing.", "Compare your line with the example.", 'd <- gleanly("hackernews" search = "spreadsheet")'),
    ("unexpected input", "Curly quotes “ ” copied from a word processor or web page.", "Replace them with straight quotes.", "d <- gleanly(“hackernews”, search = “spreadsheet”)"),
    ("object 'spreadsheet' not found", "Quotes are missing around a word.", 'Write <code>search = "spreadsheet"</code>.', 'd <- gleanly("hackernews", search = spreadsheet)'),
    ("A + sign instead of >, and nothing happens", "A bracket or quote was left open. (Standard R behaviour.)", "Press the Esc key and type the line again.", ""),
    ("unused argument (serach = \"spreadsheet\")", "An argument is misspelt.", "Check the spelling.", 'd <- gleanly("hackernews", serach = "spreadsheet")'),
    ("gleanly: hackernew is not a source.", "The source name is misspelt. The message lists all names.", "Copy the name from the source page.", 'd <- gleanly("hackernew", search = "spreadsheet")'),
    ("hackernews needs exactly one thing to collect.", "You did not say what to collect, or said two things.", 'Give exactly one, such as <code>search = "word"</code>.', 'd <- gleanly("hackernews", limit = 5)'),
    ("steam does not offer thread here; it offers: product", "This source cannot collect that.", "Use one of the things the message lists.", 'd <- gleanly("steam", thread = "x")'),
    ("non-numeric argument to binary operator", "limit was written as text.", "Write <code>limit = 100</code>, without quotes.", 'd <- gleanly("hackernews", search = "x", limit = "ten")'),
    ("since (1.3.2026) is not a date.", "The date is written in a form gleanly does not read.", "Write <code>\"2026-03-01\"</code>.", 'd <- gleanly("federalregister", search = "water", since = "1.3.2026")'),
    ("gleanly: 0 from hackernews", "The service returned nothing. This is not an error.", "Try another word or period.", 'd <- gleanly("hackernews", search = "qzxqzxqzxvvkk")'),
    ("the request of page 1 to hn.algolia.com failed.", "No connection, or the service refuses.", "Check the connection, wait, try again.", 'd <- gleanly("hackernews", search = "spreadsheet")'),
    ("... did not answer: check the name or address asked for", "No connection, a wrong name or address, or too many requests. <code>(status 401)</code> means a wrong key.", "Check each. Wait some minutes. If the service refuses, do not try to get around it.", 'd <- gleanly("youtube", thread = "jNQXAC9IVRw")'),
    ("youtube is not set: put it into the keys file (gly_keys()).", "This source needs a key and none is in your keys file.", '<a href="keys.html">Get and paste the key</a>.', 'd <- gleanly("youtube", thread = "jNQXAC9IVRw")'),
    ("the keys file ... can be read by other users.", "Other people on this computer could read your keys (Mac, Linux).", "Run the <code>Sys.chmod</code> line the message shows.", 'd <- gleanly("youtube", thread = "jNQXAC9IVRw")'),
    ('mastodon needs server, for example server = "mastodon.social"', "Mastodon is many servers; say which one.", 'Add <code>server = "mastodon.social"</code>.', 'd <- gleanly("mastodon", hashtag = "rstats")'),
    ("this needs your Bluesky login", "Bluesky lets only signed-in users search.", '<a href="sources/bluesky.html#key">Make an app password</a>.', 'd <- gleanly("bluesky", search = "climate")'),
    ("job holds a collection that was not finished: add resume = TRUE, or choose another folder", "An earlier run into this folder broke off.", "Run the same command with <code>resume = TRUE</code>.", "a run broken off, then repeated without resume"),
    ("job1 already holds a job.", "The folder named after saving is already in use.", "Add <code>resume = TRUE</code> or <code>update = TRUE</code>, or another folder name.", 'gleanly("hackernews", search = "x", saving = "job1") (run twice)'),
    ("object 'd' not found", "The command that makes d failed or was not run.", "Read the message above it and run the command again.", "head(d)"),
    ("cannot open the connection", "The file cannot be written: the folder does not exist or may not be written to.", "Choose another folder; close the file in other programs.", "write.csv(d, \"/no/such/folder/x.csv\")"),
]


def troubleshooting():
    def lst(rows, lab):
        return "".join('<details class="err"><summary><code>%s</code></summary><p><b>What it means:</b> %s</p><p><b>What to do:</b> %s</p>%s</details>' % (
            esc(m), mean, do, block(cmd, "Produced by (%s)" % lab, "out") if cmd else "") for m, mean, do, cmd in rows)
    page("troubleshooting.html", "Troubleshooting",
         '<h1>Troubleshooting</h1><p>Find the words of your message. Type a few of them here:</p>'
         '<p><input type="search" id="errfilter" placeholder="part of the message"></p>'
         + lang(lst(ST_ERRORS, "Stata"), lst(R_ERRORS, "R")) +
         '<p>Stata also prints a number such as <code>r(198);</code> after a message; the words above the number matter. '
         'Not listed? Note the exact command and message and report it.</p>' + report_link(), False)


# ------------------------------------------------------------------ keys, start page, install

def reference_sources():
    """Every source in full on the reference page: what to ask for, its key, examples, limits and terms."""
    out = ['<h2 id="sources">Sources, keys and examples</h2><p>Open a source to see everything about it. The page of each source explains the steps in more detail.</p>']
    for g in GROUPS:
        out.append("<h3>%s</h3>" % esc(g))
        for s in [x for x in SOURCES if x["group"] == g]:
            b = '<p>%s One row is %s. <a href="sources/%s.html">Page of this source</a>.</p>' % (esc(s["about"]), esc(s["row"]), s["id"])
            b += '<p><b>What you can ask for</b> (one of):</p><ul>%s</ul>' % "".join(
                "<li><code>%s</code>: %s</li>" % (esc(w), esc(m)) for w, m in s["what"])
            if s["key"]:
                b += '<h3>Key or login: %s</h3>' % esc(s["key"]["need"].rstrip(".")) + key_steps(s)
            b += '<h3>Examples</h3>' + "".join(
                '<p>%s</p>' % esc(e["title"]) + lang(block(e["st"].replace("{REPO}", "/path/to/gleanly"), "Stata"), block(e["r"], "R")) for e in s["examples"])
            notes = [x for x in (s["limits"], s["notes"]) if x]
            if notes:
                b += '<p><b>Limits and things to know:</b> %s</p>' % esc(" ".join(notes))
            b += '<p><b>Terms:</b> %s</p>' % esc(s["terms"] or "Read the terms of the service before you collect.")
            out.append(fold(esc(s["name"]), b, "src_" + s["id"]))
    return "".join(out)


def keys_page():
    keyed = [s for s in SOURCES if s["key"]]
    body = ('<h1>Keys and logins</h1><p><b>Most sources need nothing.</b> Some want a <b>key</b> or a login. '
            'The full instructions for getting it are on the page of each source, together with the commands that collect from it.</p>'
            '<h2 id="each">Pick your service</h2><ul>%s</ul>') % "".join(
        '<li id="%s"><a href="sources/%s.html#key">%s</a> (%s)</li>' % (s["id"], s["id"], esc(s["name"]), esc(s["key"]["need"].rstrip(".")))
        for s in keyed)
    body += ('<h2 id="file">The keys file</h2><p>All keys go into one text file on your computer. '
             'You do not have to find it. This command makes it (the first time) and opens it:</p>'
             + lang(where(WHERE_ST) + block("gleanly keys", "Stata"), where(WHERE_R) + block("gly_keys()", "R"))
             + '<p>In Stata it is <code>.gleanly/keys.txt</code> in your user folder (Mac: <code>/Users/yourname</code>; Windows: <code>C:\\Users\\yourname</code>; '
               'Linux: <code>/home/yourname</code>). R keeps its own, separate file in the folder R gives each package. '
               'The command shows where the file is. Do not share it or copy it into a project folder.</p>'
             + fold("What the file looks like when new", block(key_template(), "keys.txt", "out"))
             + '<p class="small">Experts can instead set an environment variable, <code>GLEANLY_</code> and the name in capitals.</p>')
    page("keys.html", "Keys and logins", body, False)


def start_here():
    intro = ('<div class="hero"><div><h1>Get texts from the web into a table</h1>'
             '<p>gleanly fetches texts, such as speeches, comments, reviews or news, into <span class="lang-st">Stata</span><span class="lang-r">R</span>: '
             'one row for each text, with its date, author and words. You copy a few lines and change a word.</p>'
             '<p class="small choose">This page is for <span class="lang-r">R</span><span class="lang-st">Stata</span>. <span class="switch"><button type="button" data-set="st" class="lang-r">I use Stata</button><button type="button" data-set="r" class="lang-st">Back to R</button></span></p>'
             '<p><a class="button" href="#path">Start: 4 steps</a></p></div>'
             '<img class="hero-art lang-st" src="img/logo.png" alt=""><img class="hero-art lang-r" src="img/hero.png" alt=""></div>')
    change = lambda rows: '<div class="scroll"><table><tr><th>In the line</th><th>What it means</th><th>Change it to</th></tr>%s</table></div>' % "".join(
        "<tr><td><code>%s</code></td><td>%s</td><td>%s</td></tr>" % r for r in rows)
    yours = lang(
        block("gleanly hackernews, search(rent) limit(50) pseudonymize clear", "Stata")
        + change([("hackernews", "where to look", 'another <a href="choose.html">source</a>'), ("search(rent)", "the word the texts must hold", "your word"),
                  ("limit(50)", "at most this many texts", "any number"), ("pseudonymize", "replaces account names by codes", "leave it"),
                  ("clear", "throws away the table Stata holds now", "leave it, after saving")]),
        block('d <- gleanly("hackernews", search = "rent", limit = 50, pseudonymize = TRUE)', "R")
        + change([('"hackernews"', "where to look", 'another <a href="choose.html">source</a>'), ('search = "rent"', "the word the texts must hold", "your word"),
                  ("limit = 50", "at most this many texts", "any number"), ("pseudonymize = TRUE", "replaces account names by codes", "leave it"),
                  ("d <-", "the name of your table", "any name")]))
    path = ('<h2 id="need">Before you start</h2>' + need("")
            + '<h2 id="path">Four steps to your first table</h2>'
            + step(1, "Install gleanly (once)", install_step(""), "step1")
            + step(2, "Get 20 texts", '<p>From Hacker News, a discussion site: no key, no account. 20 posts that hold the word <code>spreadsheet</code>.</p>' + first_steps(), "step2")
            + step(3, "Look at them and find your file", look_save(), "step3")
            + step(4, "Ask your own question", '<p>Take this line and change the parts you want:</p>' + yours
                   + '<p class="note">Public does not mean free to use. Before you study what people wrote, read <a href="ethics.html">terms and data protection</a>.</p>', "step4")
            + '<h2 id="next">Next</h2><ul><li><a href="choose.html"><b>Choose a source</b></a>: parliaments, reviews, news, research, social networks.</li>'
              '<li><a href="larger.html"><b>Collect hundreds or thousands</b></a>, and carry on after a break.</li>'
              '<li><a href="start.html">Check, keep and count</a> what you collected.</li></ul>')
    foot = '<p class="small">gleanly is not affiliated with or endorsed by any of the services it reads.</p>'
    page("index.html", "Get texts from the web into a table", intro + path + foot, False)


def build():
    start_here()
    chooser()
    for s in SOURCES:
        source_page(s)
    keys_page()
    troubleshooting()
