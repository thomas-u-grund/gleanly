# What the website says about each source. build.py turns this into pages and runs the examples.
#
# An example: (id, title, R code, Stata code, mode). mode "live": run against the service, and its output is shown.
# mode "mock": the commands are checked against made-up answers, and no output is shown (key, login or own files).

def E(id, title, r, st, mode="live", mock=None):
    return dict(id=id, title=title, r=r, st=st, mode=mode, mock=mock)

# every example of a source is complete: it collects, shows three rows and saves a file
def show_r(name, cols):
    keep = ", ".join("%s = %s" % (c, "substr(d$text, 1, 40)" if c == "text" else "d$" + c) for c in cols)
    return 'head(data.frame(%s), 3)\nwrite.csv(d, "%s.csv", row.names = FALSE, fileEncoding = "UTF-8")' % (keep, name)

def show_st(name, cols):
    return 'list %s if _n <= 3, string(40)\nexport excel using "%s.xlsx", firstrow(variables) replace' % (" ".join(cols), name)

def ex(id, title, rargs, stargs, mode="live", cols=None, mock=None):
    cols = cols or ("date", "author", "text")
    e = E(id, title, 'library(gleanly)\nd <- gleanly(%s)\n%s' % (rargs, show_r(id, cols)),
          "gleanly %s clear\n%s" % (stargs, show_st(id, cols)), mode, mock)
    e.update(rargs=rargs, stargs=stargs)
    return e

GROUPS = ["Social networks and communities", "Reviews and prediction markets", "Parliaments",
          "Government and politics", "News", "Research, organisations and courts", "Books and web pages"]

SOURCES = []

def S(id, name, group, row, about, examples, what, key=None, terms="", limits="", notes="", url=""):
    SOURCES.append(dict(id=id, name=name, group=group, row=row, about=about, examples=examples, what=what, key=key,
                        terms=terms, limits=limits, notes=notes, url=url))

def K(entry, need, steps, note=""):
    return dict(entry=entry, need=need, steps=steps, note=note)

# ---------------------------------------------------------------- social networks and communities
G = GROUPS[0]
S("bluesky", "Bluesky", G, "a post or reply; for followers, likers and other lists, an account",
  "A public microblogging service on the open AT Protocol.",
  [ex("bluesky_account", "The posts of an account", '"bluesky", account = "bsky.app", limit = 40, pseudonymize = TRUE', "bluesky, account(bsky.app) limit(40) pseudonymize"),
   ex("bluesky_followers", "Followers of an account", '"bluesky", followers = "bsky.app", limit = 5, pseudonymize = TRUE', "bluesky, followers(bsky.app) limit(5) pseudonymize", cols=("platform", "author", "to")),
   ex("bluesky_search", "Search (needs your app password)", '"bluesky", search = "climate", limit = 50', "bluesky, search(climate) limit(50)", "mock", mock="mock_search")],
  [("account", "posts of an account, by handle"), ("thread", "one post with the replies below it (link)"), ("followers, following", "accounts, one row each"),
   ("reposters, likers, quotes", "who reacted to a post (link)"), ("findaccounts", "accounts matching words"), ("listmembers, listposts, packmembers, feed", "a list, starter pack or custom feed"),
   ("search, hashtag, home", "need a login")],
  key=K("bluesky_handle and bluesky_app_password", "Only for search, hashtag and home. Accounts, threads and lists need nothing.",
        ["In Bluesky open Settings, then Privacy and security, then App passwords, and add one.",
         "Put your handle (such as name.bsky.social) after bluesky_handle = and the app password after bluesky_app_password =.",
         "Use an app password, never your own password. You can delete it in the same place at any time."]),
  terms="Users keep the rights to their posts. Read the terms of service and developer guidelines of Bluesky before a study.",
  limits="The service reports how many requests are left; gleanly waits when few are left (turn off with ratelimit = FALSE or noratelimit, which is not advised).",
  notes="Reposts are dropped unless you ask for them (reposts = TRUE, or the option reposts). An account that mostly reposts can therefore give few rows for a small limit.",
  url="https://bsky.app")
S("mastodon", "Mastodon", G, "a post or reply; for lists, an account", "Many independently run servers that exchange posts. You get what the server you ask knows of.",
  [ex("mastodon_hashtag", "Posts under a hashtag", '"mastodon", server = "mastodon.social", hashtag = "rstats", limit = 10, pseudonymize = TRUE', "mastodon, server(mastodon.social) hashtag(rstats) limit(10) pseudonymize"),
   ex("mastodon_home", "Your home timeline (needs your token)", '"mastodon", home = TRUE, server = "mastodon.social", limit = 20', "mastodon, home server(mastodon.social) limit(20)", "mock", mock="mock")],
  [("account", "posts of an account, as user@server or link"), ("hashtag", "posts with a hashtag (server needed)"), ("thread", "a post with its context (link)"),
   ("public", "the public timeline of a server (local: only its own accounts)"), ("followers, following, reposters, likers, findaccounts", "lists of accounts"), ("home", "your home timeline; needs a token")],
  key=K("mastodon_server and mastodon_token", "Only for your home timeline and for servers that ask.",
        ["On your own server open Preferences, then Development, then New application.", "Give it a name, tick read only, and submit.",
         "Open the application and copy Your access token.", "Put the server (such as mastodon.social) after mastodon_server = and the token after mastodon_token =."]),
  terms="Each server has its own terms; read those of the server you ask.", limits="The documented default is 300 requests in 5 minutes; a server may differ.",
  notes="To send your token to a server that wants it for public pages, add token = TRUE (R) or login (Stata).", url="https://docs.joinmastodon.org")
S("hackernews", "Hacker News", G, "a story or one comment", "The news discussion site of Y Combinator. Subjects are mostly technology.",
  [ex("hn_search", "Search stories and comments", '"hackernews", search = "spreadsheet", limit = 10, pseudonymize = TRUE', "hackernews, search(spreadsheet) limit(10) pseudonymize"),
   ex("hn_front", "The front page", '"hn", frontpage = TRUE, limit = 5, pseudonymize = TRUE', "hn, frontpage limit(5) pseudonymize")],
  [("search", "stories and comments that hold every word as typed, newest first"), ("account", "what a user wrote"), ("thread", "a story with its comments"), ("frontpage", "the front page")],
  terms="The official API is public. The legal page of the site forbids copying its web pages by program; gleanly uses the API.",
  limits="The official API states no rate limit. Keep the default pause.", url="https://news.ycombinator.com")
S("lemmy", "Lemmy", G, "a post or one comment", "Federated link-sharing communities on independently run servers.",
  [ex("lemmy_community", "Posts of a community", '"lemmy", community = "opensource@lemmy.ml", limit = 10, pseudonymize = TRUE', "lemmy, community(opensource@lemmy.ml) limit(10) pseudonymize")],
  [("community", "posts of a community, as name@server"), ("thread", "a post with its comments"), ("account", "what an account wrote"), ("search", "words"), ("public", "a server's front list (server needed)")],
  terms="Set by each server.", limits="The API mentions rate limits without giving numbers. Use limit and maxtime.", url="https://join-lemmy.org")
S("youtube", "YouTube", G, "a comment or reply under one video", "Comments of viewers who have an account and chose to comment.",
  [dict(ex("youtube_thread", "Comments of a video", '"youtube", thread = "https://www.youtube.com/watch?v=jNQXAC9IVRw", limit = 5, pseudonymize = TRUE', "youtube, thread(https://www.youtube.com/watch?v=jNQXAC9IVRw) limit(5) pseudonymize"),
        nwg=True, no_r="No R output is shown: the site was built with a key that only the Stata package read.")],
  [("thread", "a video, as link or id")],
  key=K("youtube", "Required (free).", ["Go to console.cloud.google.com and sign in with a Google account.", "Create a project (menu at the top, New project).",
        "Open APIs & Services, then Library, search for YouTube Data API v3 and press Enable.", "Open Credentials, then Create credentials, then API key.",
        "Choose Restrict key and allow only the YouTube Data API v3.", "Put the key after youtube = ."]),
  terms="Read YouTube's Developer Policies first. In short: data fetched with a key may be kept for 30 days at most, and deriving new measures from them, which is what text analysis does, is restricted. For a study, apply to the YouTube Researcher Program (research.youtube).",
  limits="10,000 units a day by default; one request brings up to 100 comments.", url="https://developers.google.com/youtube")
S("github", "GitHub", G, "an issue or pull request, or one comment on it", "What developers and users write about software projects.",
  [ex("github_repo", "Issues and pull requests of a repository", '"github", repository = "quanteda/quanteda", limit = 5, pseudonymize = TRUE', "github, repository(quanteda/quanteda) limit(5) pseudonymize")],
  [("repository (or community)", "issues and pull requests, as owner/name"), ("thread", "one of them with its comments (link)")],
  key=K("github", "Optional, for a higher limit.", ["On github.com open your Settings, then Developer settings, then Personal access tokens.", "Make a token without any scopes and put it after github = ."]),
  terms="The acceptable use policy allows research on public, non-personal information if the publications are open access. Read it.",
  limits="Without a token 60 requests an hour.", url="https://docs.github.com")
S("stackexchange", "Stack Exchange", G, "a question, an answer or a comment", "Question-and-answer sites such as Stack Overflow.",
  [ex("se_search", "Questions matching words", '"stackexchange", search = "text analysis", site = "stackoverflow", limit = 5, pseudonymize = TRUE', "stackexchange, search(text analysis) site(stackoverflow) limit(5) pseudonymize"),
   ex("se_apple", "Questions about Apple products (Ask Different)", '"stackexchange", search = "battery", site = "apple", limit = 5, pseudonymize = TRUE', "stackexchange, search(battery) site(apple) limit(5) pseudonymize")],
  [("search", "questions only"), ("thread", "a question with answers and the comments under both")],
  key=K("stackexchange", "Optional, raises the daily limit.", ["Register an application at stackapps.com.", "Put its key after stackexchange = ."]),
  terms="Contributions are licensed CC BY-SA: name source and author if you reproduce them.", limits="A daily quota per internet address without a key.",
  notes="site names the Stack Exchange site; the default is stackoverflow. There are many others, such as apple (Ask Different: Apple products), askubuntu, superuser, academia, politics and stats.", url="https://api.stackexchange.com")
S("wikipedia", "Wikipedia", G, "a signed comment on a talk page, or a revision", "Talk pages, page histories and the edits of users.",
  [ex("wiki_talk", "The talk page of an article", '"wikipedia", thread = "Sociology", limit = 10, pseudonymize = TRUE', "wikipedia, thread(Sociology) limit(10) pseudonymize", cols=("date", "author", "text")),
   ex("wiki_history", "The revisions of an article", '"wikipedia", history = "Sociology", limit = 5, pseudonymize = TRUE', "wikipedia, history(Sociology) limit(5) pseudonymize")],
  [("thread", "the talk page: comments told apart by signatures"), ("history", "the revisions (edit summaries)"), ("account", "the edits of a user")],
  terms="Text under CC BY-SA 4.0 (attribute it). No use that burdens the service.", limits="Wikimedia asks for contact details in the user agent: set the environment variable GLEANLY_CONTACT.",
  notes="A talk page has no record of its comments. Text nobody signed can be counted as part of the next comment; a signature without a time gives no date; archived discussions are not on the page. Compare with the page before you attribute a sentence to anyone. language picks the Wikipedia (default en).",
  url="https://www.wikipedia.org")
S("discourse", "Discourse forums", G, "one post in a topic", "The software behind many support and community forums.",
  [ex("discourse_latest", "The latest topics of a forum", '"discourse", latest = TRUE, server = "discourse.julialang.org", limit = 5, pseudonymize = TRUE', "discourse, latest server(discourse.julialang.org) limit(5) pseudonymize")],
  [("latest", "recent topics of the forum named in server"), ("thread", "one topic (link)")],
  terms="Set by each forum. Some forbid automated access (the terms of meta.discourse.org do, except for search engines). Ask the operator first.",
  limits="At most 50 pages of a topic.", notes="Forums whose terms put posts under an open licence (read on 1 January 2027): discourse.julialang.org (CC BY-SA 4.0; posts after 6 March 2020), users.rust-lang.org (MIT and Apache 2.0; posts from 17 July 2020) and discussion.fedoraproject.org (CC BY-SA 4.0 unless a post says otherwise). For non-commercial use only: discuss.python.org and forum.posit.co (CC BY-NC-SA 3.0), and the older posts of the Julia and Rust forums. Name the authors and link to the posts. Terms change, so read them again before a study. An open licence does not lift data protection duties. Quotations of others are part of the text.", url="https://www.discourse.org")
S("podcast", "Podcast transcripts", G, "one turn or segment of a transcript", "Transcripts that a podcast feed offers in its podcast:transcript entries.",
  [ex("podcast_feed", "Transcripts from a feed", '"podcast", feed = "https://feeds.jupiterbroadcasting.com/lup", limit = 3, pseudonymize = TRUE', "podcast, feed(https://feeds.jupiterbroadcasting.com/lup) limit(3) pseudonymize")],
  [("feed", "address of the podcast's RSS feed")], terms="The transcripts belong to their publishers.", limits="limit is the number of rows (turns or segments) kept; no more episodes than that are read.",
  notes="Most feeds offer no transcripts; then you get an error that says so. The example reads LINUX Unplugged by Jupiter Broadcasting, which publishes its shows under a Creative Commons licence.")

# ---------------------------------------------------------------- reviews and markets
G = GROUPS[1]
S("steam", "Steam reviews", G, "a review of a game", "Reviews that players chose to write, newest first.",
  [ex("steam_app", "Reviews of a game", '"steam", product = "949230", limit = 5, pseudonymize = TRUE', "steam, product(949230) limit(5) pseudonymize", cols=("date", "rating", "text"))],
  [("product", "the number in the store address, or the address")],
  terms="The Subscriber Agreement forbids scripts and bots on Steam in general terms; the Web API terms concern keyed use. Neither mentions research. Ask your institution.",
  limits="100 reviews per request.", notes="rating is 1 (recommended) or 0. language sets the language of the reviews (default english; all for every language).", url="https://store.steampowered.com")
S("manifold", "Manifold", G, "a comment under a market", "Comments on a prediction market with play money.",
  [ex("manifold_thread", "Comments under a market", '"manifold", thread = "https://manifold.markets/Tyler31/will-us-inflation-be-3-or-more-in-2", limit = 5, pseudonymize = TRUE', "manifold, thread(https://manifold.markets/Tyler31/will-us-inflation-be-3-or-more-in-2) limit(5) pseudonymize")],
  [("thread", "link of the market")],
  terms="The API documentation forbids scraping other than through the API, and names academic research as permitted under its heading on AI training data.",
  limits="At most 500 requests a minute.", notes="Some accounts are bots; the data do not carry that mark.", url="https://docs.manifold.markets")

# ---------------------------------------------------------------- parliaments
G = GROUPS[2]
P = ("date", "author", "party", "text")
SIT = [("latest", "the newest sittings")]
def parl(id, name, row, about, examples, what, **kw):
    S(id, name, G, row, about, examples, what, **kw)
parl("bundestag", "German Bundestag", "a speech turn or a question from the floor", "Plenary protocols with speaker and party. What the chair says and recorded interjections are left out.",
  [ex("bundestag_latest", "The newest sitting", '"bundestag", latest = TRUE, limit = 5', "bundestag, latest limit(5)", cols=P),
   ex("bundestag_search", "Speeches with a word", '"bundestag", search = "Klima", sittings = 2, limit = 5', "bundestag, search(Klima) sittings(2) limit(5)", cols=P)],
  [("latest", "the newest sittings (sittings says how many)"), ("search", "speeches of those sittings that hold the words"), ("sitting", "one sitting by number")],
  notes="term picks an earlier electoral term (default 21). Without limit, all speeches of the sittings are kept.", terms="Public records of the Bundestag.", url="https://dserver.bundestag.de")
parl("hansard", "UK Parliament (Hansard)", "a spoken contribution", "Contributions in the Commons and the Lords.",
  [ex("hansard_search", "Contributions on a subject", '"hansard", search = "housing", house = "commons", limit = 5', "hansard, search(housing) house(commons) limit(5)", cols=P)],
  [("latest", "the newest contributions"), ("search", "words")], notes="house is commons or lords; since and until go to the service. party comes from the speaker's label, else from the Members service (the party on that day; one request for each member without a label). It stays empty for the chair and for speeches without a named speaker.",
  terms="Parliamentary material; see the Open Parliament Licence.", url="https://hansard.parliament.uk")
parl("riksdag", "Swedish Riksdag", "a speech", "The newest speeches with party, at most 1,000.",
  [ex("riksdag_latest", "The newest speeches", '"riksdag", latest = TRUE, limit = 3', "riksdag, latest limit(3)", cols=P)], SIT, limits="One request per speech; at most 1,000.", url="https://data.riksdagen.se")
parl("europarl", "European Parliament", "a speech in plenary", "Speeches from the Parliament's open data, in the language they were given.",
  [ex("europarl_latest", "The newest sitting", '"europarl", latest = TRUE, limit = 5', "europarl, latest limit(5)", cols=P)], SIT,
  notes="Closed for the end-of-year holidays when checked on 29 December 2026; its page says it is available again from 4 January 2027. year, sittings, since and until reach earlier sittings. The chair's words are dropped only when the record names them President.", url="https://data.europarl.europa.eu")
parl("congress", "US Congressional Record", "a section of the daily record", "The daily record from govinfo.",
  [ex("congress_latest", "The newest day", '"congress", latest = TRUE, limit = 20', "congress, latest limit(20)", "mock", cols=("date", "title", "text"), mock="data:congress")], SIT,
  key=K("datagov", "Required (free).", ["Ask for a key at api.data.gov/signup; it arrives by email.", "Put it after datagov = ."]),
  notes="Without since, the last 60 days are considered. limit takes only part of a sitting.", url="https://api.govinfo.gov")
parl("canada", "Canada", "a speech in the House of Commons", "Through openparliament.ca, which is run by volunteers, not by Parliament.",
  [ex("canada_latest", "The newest speeches", '"canada", latest = TRUE, limit = 5', "canada, latest limit(5)", cols=P)], SIT, notes="Newest first, so only the recent past is practical.", url="https://openparliament.ca")
parl("austria", "Austria", "a speech, or a protocol in one piece", "Nationalrat or Bundesrat, with party.",
  [ex("austria_latest", "The newest sitting", '"austria", latest = TRUE, limit = 5', "austria, latest limit(5)", cols=P)], SIT,
  notes="house is nr (default) or br; term picks an earlier legislative period.", url="https://www.parlament.gv.at")
parl("switzerland", "Switzerland", "a transcript entry", "Both councils, in German, French or Italian.",
  [ex("swiss_latest", "The newest entries", '"switzerland", latest = TRUE, limit = 20', "switzerland, latest limit(20)", "mock", cols=P, mock="data:switzerland")],
  [("latest", "the newest entries"), ("search", "words")],
  notes="language is de (default), fr or it. Closed for the new year when checked on 29 December 2026 (its page says it is available again in 2027), so no output is shown and this source is untried against it.", url="https://ws.parlament.ch")
parl("norway", "Norway", "a speech in the Storting", "Meeting records of the current session.",
  [ex("norway_latest", "The newest sitting", '"norway", latest = TRUE, limit = 5', "norway, latest limit(5)", cols=P)], SIT, notes="The current session only.", url="https://data.stortinget.no")
parl("finland", "Finland", "a speech in the Eduskunta", "Plenary protocols.",
  [ex("finland_latest", "The newest sitting", '"finland", latest = TRUE, limit = 5', "finland, latest limit(5)", cols=P)], SIT, notes="year and sittings reach earlier sittings.", url="https://avoindata.eduskunta.fi")
parl("parlamint", "ParlaMint files", "a speech", "The ParlaMint corpora of many parliaments, which you download yourself. The best choice for long series.",
  [ex("parlamint_folder", "A folder you downloaded", '"parlamint", folder = "ParlaMint-GB.txt", limit = 100', "parlamint, folder(ParlaMint-GB.txt) limit(100)", "mock", cols=P, mock="files:parlamint_files")],
  [("folder", "folder with the plain-text files and their -meta.tsv files")],
  notes="Get a country's plain-text corpus through clarin.eu/parlamint, unzip it and name the folder. No network is used.", terms="See the licence that comes with the corpus.", url="https://www.clarin.eu/parlamint")

# ---------------------------------------------------------------- government and politics
G = GROUPS[3]
S("regulations", "regulations.gov", G, "a public comment on a US rule", "Comments the public sent on proposed rules.",
  [ex("regulations_search", "Comments that mention a word", '"regulations", search = "water", limit = 10, pseudonymize = TRUE', "regulations, search(water) limit(10) pseudonymize", "mock", mock="data:regulations")],
  [("search", "words")], key=K("datagov", "Required (free).", ["Ask for a key at api.data.gov/signup; it arrives by email.", "Put it after datagov = ."]),
  limits="One request per comment; at most 20 pages of results.", notes="The agency is in category. Commenters are private people.", url="https://open.gsa.gov/api/regulationsgov/")
S("federalregister", "Federal Register", G, "a document: rule, proposed rule, notice", "Titles and summaries of US federal documents.",
  [ex("fr_search", "Documents on a subject", '"federalregister", search = "water", since = "2026-01-01", limit = 5', "federalregister, search(water) since(2026-01-01) limit(5)", cols=("date", "category", "title"))],
  [("latest", "the newest documents"), ("search", "words")], notes="The agencies are in author, the document type in category. since and until go to the service.", terms="US government work.", url="https://www.federalregister.gov")
S("ungd", "UN General Debate", G, "one country's speech", "The UN General Debate Corpus, which you download yourself.",
  [ex("ungd_folder", "A folder you downloaded", '"ungd", folder = "UNGDC", since = "2000-01-01", limit = 100', "ungd, folder(UNGDC) since(2000-01-01) limit(100)", "mock", mock="files:ungd_files")],
  [("folder", "folder with the files COUNTRY_session_year.txt")],
  notes="Download from the Harvard Dataverse (doi.org/10.7910/DVN/0TJX8Y). The files give only the year, so date is set to 1 September; do not analyse day or month. No network is used.", url="https://doi.org/10.7910/DVN/0TJX8Y")
S("manifesto", "Manifesto Project", G, "a party's election programme", "Texts of the Manifesto Project corpus.",
  [ex("manifesto_party", "One programme", '"manifesto", party = "41320_202109"', "manifesto, party(41320_202109)", "mock", cols=("id", "text"), mock="data:manifesto")],
  [("party", "keys such as 41320_202109 (party, year and month), separated by spaces")],
  key=K("manifesto", "Required (free account).", ["Make an account at manifesto-project.wzb.eu.", "The API key is on your account page; put it after manifesto = ."]),
  terms="Read the terms of use of the Manifesto Project and cite the corpus version.", notes="version picks the corpus version (default 2025-1).", url="https://manifesto-project.wzb.eu")
S("centralbanks", "Central bank speeches", G, "a speech", "The speeches collected by the Bank for International Settlements.",
  [ex("bis_latest", "This year's speeches", '"centralbanks", latest = TRUE, limit = 20', "centralbanks, latest limit(20)", "mock", cols=("date", "author", "title"), mock="inline:bis")],
  [("latest", "the newest speeches of a year")], terms="Read the terms of the BIS; speeches belong to their authors and banks.",
  notes="The file of a whole year is downloaded from bis.org; year picks another year. Page headings are sometimes left in the text. Not run for this page because it downloads that file.", url="https://www.bis.org/cbspeeches/")
S("petitions", "UK petitions", G, "a petition", "Petitions to the UK Parliament with their number of signatures.",
  [ex("petitions_search", "Petitions on a subject", '"petitions", search = "housing", limit = 5', "petitions, search(housing) limit(5)", cols=("date", "likes", "title"))],
  [("latest", "petitions of all states"), ("search", "words")], notes="likes is the number of signatures.", terms="See the Open Government Licence.", url="https://petition.parliament.uk")

# ---------------------------------------------------------------- news
G = GROUPS[4]
def news_key(entry, steps):
    return K(entry, "Required (free).", steps)
S("gdelt", "GDELT", G, "the headline of a news article", "Headlines from news sites worldwide.",
  [ex("gdelt_search", "Headlines with a word", '"gdelt", search = "climate", limit = 5', "gdelt, search(climate) limit(5)", cols=("date", "category", "title"))],
  [("search", "words")], limits="At most 250 per collection. The service turns away frequent requests; wait and try again.", notes="The source country is in category; text is the headline.", url="https://www.gdeltproject.org")
S("rss", "RSS and Atom feeds", G, "an item of the feed", "Whatever a publisher puts in a feed, often a summary.",
  [ex("rss_feed", "Items of a feed", '"rss", feed = "https://hnrss.org/frontpage", limit = 5, pseudonymize = TRUE', "rss, feed(https://hnrss.org/frontpage) limit(5) pseudonymize", cols=("date", "title"))],
  [("feed", "address of the feed")], terms="The publisher's terms apply.", notes="A feed holds only its latest items: collect repeatedly with saving and update to build a series.")

S("globalvoices", "Global Voices", G, "a story", "Citizen media stories from around the world, written and translated by volunteers. Full text, no key.",
  [ex("globalvoices_search", "Stories on a subject", '"globalvoices", search = "election", limit = 5', "globalvoices, search(election) limit(5)", cols=("date", "author", "title"))],
  [("latest", "the newest stories"), ("search", "words")], terms="Creative Commons Attribution (CC BY 3.0) unless a story says otherwise: name Global Voices and the author, and link to the story. Photos may have other terms.",
  limits="The site asks for 10 seconds between requests, and gleanly waits that long. One request brings 15 stories.",
  notes="language picks a language edition (es, fr, ...). The edition can also hold stories in other languages. A period far in the past takes many requests, because the feed cannot be asked for one.",
  url="https://globalvoices.org")
S("govuk", "GOV.UK news", G, "a press release, news story, speech or written statement", "News of the United Kingdom government, in full text, no key.",
  [ex("govuk_search", "Government news on a subject", '"govuk", search = "energy", limit = 5', "govuk, search(energy) limit(5)", cols=("date", "category", "title"))],
  [("latest", "the newest"), ("search", "words")], terms="Open Government Licence v3.0, except where a page says otherwise: say where the text comes from.",
  limits="One request for each document.", notes="The organisation is in author, the kind of document in category. since and until go to the service and follow the date of the last public update. The search interface is public but not officially supported, so it can change.",
  url="https://www.gov.uk/search/news-and-communications")
S("mediacloud", "Media Cloud", G, "the headline of a news story", "Headlines and links from a large archive of online news, for research.",
  [ex("mediacloud_search", "Headlines with a word", '"mediacloud", search = "climate", limit = 20', "mediacloud, search(climate) limit(20)", "mock", cols=("date", "author", "title"), mock="data:mediacloud")],
  [("search", "words")], key=K("mediacloud", "Required (free account).", ["Make an account at search.mediacloud.org and copy your API key.", "Put it after mediacloud = ."]),
  terms="Research, non-profit and journalistic use; commercial market research is excluded. The stories stay their publishers'. Read the Media Cloud terms of use.",
  limits="4,000 requests a week, some limited to 2 a minute; gleanly waits 30 seconds between requests. One request brings up to 100 headlines.",
  notes="No article text is given: text is the headline. Without since and until the last 30 days are searched.", url="https://www.mediacloud.org")

# ---------------------------------------------------------------- research, organisations, courts
G = GROUPS[5]
R = ("date", "category", "title")
def res(id, name, about, url, terms, limits="", notes="", key=None, q="populism"):
    S(id, name, G, "a work with its abstract", about,
      [ex(id + "_search", "Abstracts on a subject", '"%s", search = "%s", limit = 5' % (id, q), "%s, search(%s) limit(5)" % (id, q), cols=R)],
      [("search", "words")], terms=terms, limits=limits, notes=notes, key=key, url=url)
res("openalex", "OpenAlex", "An open catalogue of scholarly works.", "https://openalex.org", "The metadata are open (CC0); abstracts may be under copyright.",
    "Turns away frequent requests without a key.", "The journal is in category; likes is the number of citations. text is empty where OpenAlex has no abstract. The search also looks through full texts; titleabstract (R: titleabstract = TRUE) keeps to titles and abstracts.",
    K("openalex", "Optional.", ["Make an account at openalex.org and copy your API key.", "Put it after openalex = ."]))
res("crossref", "Crossref", "Metadata that publishers register; only works with an abstract are asked for.", "https://www.crossref.org", "Metadata are free to use; abstracts may be under copyright.", notes="The journal is in category.")
res("arxiv", "arXiv", "Preprints.", "https://arxiv.org", "Read the arXiv API terms of use; each paper has its own licence.", "gleanly waits at least 3 seconds between requests.", "The subject class is in category.", q="text as data")
res("pubmed", "PubMed", "Biomedical literature.", "https://pubmed.ncbi.nlm.nih.gov", "Read the NCBI disclaimer and copyright notice; abstracts may be under copyright.", "At most 9,999 per search.", "The journal is in category; author holds the family names.", q="loneliness")
S("sec", "SEC filings", G, "a filing of a company", "Reports filed with the US Securities and Exchange Commission, such as the 10-K.",
  [ex("sec_company", "The latest annual report", '"sec", company = "AAPL", limit = 1', "sec, company(AAPL) limit(1)", "mock", cols=("date", "author", "title"), mock="data:sec")],
  [("company", "ticker or CIK number")],
  key=K("sec_contact", "Required: not a key, but your name and email address.", ["Write your name and email address after sec_contact = . The SEC requires that whoever asks says who they are; it is sent to sec.gov only."]),
  limits="limit counts filings, at most 20 at a time. Filings are long.", notes="form picks the kind of filing (default 10-K).", url="https://www.sec.gov/search-filings")
S("courtlistener", "CourtListener", G, "an excerpt of a court decision", "US court decisions found by a search; excerpts, not whole opinions.",
  [ex("court_search", "Decisions with a word", '"courtlistener", search = "privacy", limit = 10', "courtlistener, search(privacy) limit(10)", "mock", cols=("date", "title", "text"), mock="data:courtlistener")],
  [("search", "words")], key=K("courtlistener", "Required (free account).", ["Make an account at courtlistener.com.", "Copy your API token and put it after courtlistener = ."]),
  terms="Read the terms of the Free Law Project.", url="https://www.courtlistener.com")

# ---------------------------------------------------------------- books and web pages
G = GROUPS[6]
S("gutenberg", "Project Gutenberg", G, "a book", "Books that are free of copyright in the USA, found by title and author, with their whole text.",
  [ex("gutenberg_book", "One book", '"gutenberg", book = 11', "gutenberg, book(11)", cols=("author", "title", "text")),
   ex("gutenberg_search", "Find the number of a book", '"gutenberg", search = "wonderland carroll", language = "en", limit = 5', "gutenberg, search(wonderland carroll) language(en) limit(5)", cols=("id", "author", "title"))],
  [("search", "words of the title and author: a list of books, without text"), ("book", "numbers of books: their texts, at most 100 at a time")],
  terms="Public-domain status is that of United States law; check the law of your country. A few books are under copyright: the column rights says so. Read the Project Gutenberg licence before you pass books on under its name.",
  limits="At least 2 seconds between books, at most 100 books at a time. For more than about 100 a day Project Gutenberg asks you to mirror the collection.",
  notes="Project Gutenberg does not let programs use its website, so gleanly reads the catalog and the texts from its mirror gutenberg.pglaf.org. The catalog (about 6 MB; 21 MB with Stata on Windows) is kept on your computer and fetched again after a week; the first call may take some minutes. The licence text at the start and end of each book is removed. date is the day of release on Project Gutenberg, not the year of first publication.",
  url="https://www.gutenberg.org")
S("web", "Web pages", G, "a web page", "The text of pages whose addresses you give. Links are not followed.",
  [ex("web_page", "One page", '"web", url = "https://example.com/"', "web, url(https://example.com/)", cols=("status", "title", "text")),
   ex("web_pages", "Several pages", '"web", url = c("https://example.com/", "https://www.iana.org/help/example-domains")', "web, url(https://example.com/ https://www.iana.org/help/example-domains)", cols=("status", "title", "text"))],
  [("url", "one or more addresses"), ("file", "a text file with one address on each line")],
  terms="You are responsible for keeping to the terms of each site, to copyright, and to data protection law for any personal data in the pages.",
  limits="At least 1 second between requests to one site; robots.txt is obeyed. Pages over 20 MB are not read.",
  notes="One row per address, also for pages that could not be read: status is what the site answered and problem says why there is no text. Menus, scripts and footers are removed by simple rules, so compare some texts with their pages. Pages that build their text with JavaScript give little; PDF files are not read.")

# where to find more forums and sites, for the sources that read many: (what to do, address or "")
FIND = {
    "discourse": ("Where to find forums", [
        ("Discourse's own directory of communities (not every forum is in it).", "https://discover.discourse.org"),
        ("To test a forum you know, add /latest.json to its address. If you get a page of data, it is very likely Discourse.", ""),
        ("Then read its terms, usually at /tos on its address. A forum being listed or readable does not mean collecting is allowed.", "")]),
    "stackexchange": ("Where to find sites", [
        ("The list of all Stack Exchange sites.", "https://stackexchange.com/sites"),
        ("The name of a site is usually the first part of its address: apple for apple.stackexchange.com, askubuntu for askubuntu.com.", "")]),
}
