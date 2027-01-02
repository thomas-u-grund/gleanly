"""For the simplest reader of a source page: what the service is, what to change in the command, and where to find it.

WHAT: source -> a few plain sentences. PICK: source -> dict for the sources where something has to be chosen:
  change    one sentence saying what to change
  where     steps to find your own value (plain text; {link} pairs are given in links)
  links     (label, address)
  choices   (label, R arguments, Stata command without "gleanly" and "clear"), each ready to copy
  more      further tips
The ready choices were run on 2 January 2027; choices that gave nothing are left out.
"""

WHAT = {
    "bluesky": "Bluesky is a social network much like the early Twitter: people write short public posts, reply to each other and repost.",
    "mastodon": "Mastodon is a social network of short posts. It is not one website but many independent ones, called servers, that are connected. Each server has its own address, such as mastodon.social.",
    "hackernews": "Hacker News is a website where people share links, mostly about technology, and discuss them.",
    "lemmy": "Lemmy is like Reddit: people post links and questions into communities (one per subject) and comment on them. It is run on many independent servers.",
    "youtube": "YouTube is a video website. gleanly collects the comments that viewers wrote under a video, not the video itself.",
    "github": "GitHub is where many software projects are developed. People report problems there (called issues), propose changes (pull requests) and discuss them.",
    "stackexchange": "Stack Exchange is a family of question-and-answer websites. Each has its own subject: Stack Overflow for programming, Ask Different for Apple products, and many more on cooking, travel, money or science.",
    "wikipedia": "Wikipedia is the free encyclopedia. Behind every article there is a talk page, where the authors discuss what the article should say.",
    "discourse": "Discourse is not one website. It is free forum software that many software projects, companies, clubs and communities use to run their own discussion forum. So there are many Discourse forums, each at its own address, each about its own subject. A forum is divided into topics (one conversation each), and a topic is made of posts.",
    "podcast": "A podcast is an audio programme you subscribe to. Some podcasts also publish a transcript, the spoken words as text. gleanly collects those transcripts.",
    "steam": "Steam is a shop for computer games. Buyers write reviews there and say whether they recommend the game.",
    "manifold": "Manifold is a website where people bet play money on questions about the future and discuss them in comments.",
    "bundestag": "The Bundestag is the parliament of Germany. It publishes a word-for-word record of its sittings.",
    "hansard": "Hansard is the official record of what is said in the Parliament of the United Kingdom.",
    "riksdag": "The Riksdag is the parliament of Sweden. Its speeches are published one by one.",
    "europarl": "The European Parliament is the elected parliament of the European Union. It publishes what is said in its plenary sittings.",
    "congress": "The Congressional Record is the official record of what is said and done in the Congress of the United States.",
    "canada": "The speeches of the Parliament of Canada, as offered by openparliament.ca.",
    "austria": "The Austrian Parliament publishes the record of its sittings.",
    "switzerland": "The Swiss Parliament publishes what is said in its councils.",
    "norway": "The Storting is the parliament of Norway. It publishes the record of its sittings.",
    "finland": "The Eduskunta is the parliament of Finland. It publishes the record of its plenary sittings.",
    "parlamint": "ParlaMint is a research collection of the speeches of many European parliaments. You download the files of a country first.",
    "regulations": "On regulations.gov people and organisations write public comments on rules that United States authorities propose.",
    "federalregister": "The Federal Register is the daily journal of the United States government: new rules, proposed rules and notices.",
    "ungd": "Once a year the countries of the world give speeches in the General Debate of the United Nations. Researchers offer them as a collection of files, which you download first.",
    "manifesto": "The Manifesto Project is a research collection of the election programmes of political parties.",
    "centralbanks": "Central banks, such as the European Central Bank, give many speeches. The Bank for International Settlements collects them.",
    "petitions": "People in the United Kingdom can start a petition to Parliament and others can sign it.",
    "gdelt": "GDELT is a research project that watches news websites all over the world. You get headlines and links.",
    "rss": "Many websites, above all news sites and blogs, offer a feed: a list of their newest items that programs can read. RSS and Atom are the two common formats.",
    "globalvoices": "Global Voices is a newsroom of volunteers who write and translate stories from around the world. Its stories may be reused if you name the author and Global Voices.",
    "govuk": "GOV.UK is the website of the government of the United Kingdom, with its press releases, news and speeches.",
    "mediacloud": "Media Cloud is a research archive of online news. You get headlines and links, not the article text.",
    "openalex": "OpenAlex is an open catalogue of research publications.",
    "crossref": "Crossref holds the information that publishers register about research publications.",
    "arxiv": "arXiv is a website where researchers put papers, often before a journal publishes them.",
    "pubmed": "PubMed is a catalogue of research in medicine and the life sciences.",
    "sec": "Companies on the stock market in the United States must file reports with the Securities and Exchange Commission (SEC).",
    "courtlistener": "CourtListener is a free collection of decisions of courts in the United States.",
    "gutenberg": "Project Gutenberg offers books that are no longer under copyright in the United States.",
    "web": "Any web page whose address you have. gleanly reads the text of the page.",
}


def _c(label, r, st):
    return (label, r, st)


def _forum(label, server):
    return _c(label, '"discourse", server = "%s", latest = TRUE, limit = 100' % server, "discourse, latest server(%s) limit(100)" % server)


def _site(label, site):
    return _c(label, '"stackexchange", site = "%s", search = "help", limit = 20' % site, "stackexchange, search(help) site(%s) limit(20)" % site)


def _masto(server):
    return _c("Posts tagged #climate on %s" % server, '"mastodon", server = "%s", hashtag = "climate", limit = 20' % server,
              "mastodon, server(%s) hashtag(climate) limit(20)" % server)


def _lemmy(label, c):
    return _c(label, '"lemmy", community = "%s", limit = 20' % c, "lemmy, community(%s) limit(20)" % c)


def _gh(repo):
    return _c("The project %s" % repo, '"github", repository = "%s", limit = 20' % repo, "github, repository(%s) limit(20)" % repo)


def _feed(label, url):
    return _c(label, '"rss", feed = "%s", limit = 20' % url, "rss, feed(%s) limit(20)" % url)


def _steam(label, n):
    return _c(label, '"steam", product = "%s", limit = 50' % n, "steam, product(%s) limit(50)" % n)


PICK = {
    "discourse": dict(
        change="Change the forum: it is the address in quotation marks after server = (Stata: in the brackets after server). Write only the first part of the address, without https:// and without anything after the next slash.",
        choices=[_forum("Julia (programming language), CC BY-SA 4.0", "discourse.julialang.org"),
                 _forum("Rust (programming language), MIT and Apache 2.0", "users.rust-lang.org"),
                 _forum("Fedora (a Linux system), CC BY-SA 4.0", "discussion.fedoraproject.org"),
                 _forum("Python, non-commercial use only", "discuss.python.org"),
                 _forum("Posit (R and RStudio), non-commercial use only", "forum.posit.co")],
        where=["Open the forum in your browser and click any conversation.",
               "Look at the address bar, for example https://discourse.julialang.org/t/some-title/12345. The server is the part between https:// and the next slash: discourse.julialang.org.",
               "To test whether it is a Discourse forum, type its address followed by /latest.json. A page full of data means that it very likely is.",
               "Read the terms of the forum, usually at its address followed by /tos, before you collect."],
        links=[("Discourse's own directory of forums (not every forum is in it)", "https://discover.discourse.org")],
        more=["One conversation only: open it in your browser, copy the whole address and use thread instead of latest. In R: gleanly(\"discourse\", thread = \"paste the address here\"). In Stata: gleanly discourse, thread(paste the address here) clear. No server is needed then.",
              "latest means the conversations with recent activity, with all their posts from the beginning, and including the notes a forum keeps pinned on top. So old posts appear too. Use a larger limit to get more.",
              "There is no search by word. Collect the latest and keep the rows you want. In R: d[grepl(\"plot\", d$text, ignore.case = TRUE), ]. In Stata: keep if strpos(lower(text), \"plot\").",
              "The licences above are for posts from about 2020 on (Julia: after 6 March 2020; Rust: from 17 July 2020); older ones there are for non-commercial use. Name the authors, and keep the url column if you need to link to posts (pseudonymize = TRUE removes it)."]),
    "stackexchange": dict(
        change="Change two things: site (which website) and search (the words you look for).",
        choices=[_site("Apple products (Ask Different)", "apple"), _site("Ubuntu", "askubuntu"), _site("Computers (Super User)", "superuser"),
                 _site("Universities and research", "academia"), _site("Politics", "politics"), _site("Statistics", "stats"),
                 _site("Travel", "travel"), _site("Cooking", "cooking"), _site("Personal finance", "money")],
        where=["Open the list of all sites and click the one you want.",
               "Look at the address bar. The value for site is usually the first part of the address: cooking.stackexchange.com gives cooking, askubuntu.com gives askubuntu."],
        links=[("All Stack Exchange sites", "https://stackexchange.com/sites")],
        more=["One question with its answers and comments: use thread with the address of the question instead of search.",
              "Without site, Stack Overflow (programming) is searched."]),
    "mastodon": dict(
        change="Change the server and the hashtag. A hashtag is written without the # sign.",
        choices=[_masto("mastodon.social"), _masto("fosstodon.org")],
        where=["The server is the address of the Mastodon website you look at, such as mastodon.social.",
               "An account is written as name@server, and you find it under the person's display name."],
        links=[("A list of servers", "https://joinmastodon.org/servers")],
        more=["Some servers show posts only to their members: gleanly then says so. Try another server, or use your token."]),
    "lemmy": dict(
        change="Change the community, written as name@server.",
        choices=[_lemmy("Open source software", "opensource@lemmy.ml"), _lemmy("Technology", "technology@lemmy.world"),
                 _lemmy("Science", "science@lemmy.world"), _lemmy("Climate", "climate@slrpnk.net")],
        where=["Open the community in your browser. An address such as https://lemmy.world/c/technology means technology@lemmy.world."],
        links=[("Find communities", "https://lemmyverse.net/communities")], more=[]),
    "github": dict(
        change="Change the project, written as owner/name.",
        choices=[_gh("quanteda/quanteda"), _gh("tidyverse/ggplot2")],
        where=["Open the project on GitHub. An address such as https://github.com/tidyverse/ggplot2 means tidyverse/ggplot2."],
        links=[("Search for projects", "https://github.com/search?type=repositories")], more=[]),
    "wikipedia": dict(
        change="Change the title of the article, written as it appears in the address.",
        choices=[_c("The talk page of Climate change", '"wikipedia", thread = "Climate change", limit = 50', "wikipedia, thread(Climate change) limit(50)")],
        where=["Open the article on Wikipedia and use its title. The discussion is what you see under the tab Talk."], links=[],
        more=["history instead of thread gives the changes made to the article."]),
    "rss": dict(
        change="Change the address of the feed.",
        choices=[_feed("Hacker News front page", "https://hnrss.org/frontpage"), _feed("NASA news releases", "https://www.nasa.gov/news-release/feed/"),
                 _feed("Global Voices", "https://globalvoices.org/feed/")],
        where=["On the website, look for a link called RSS, Feed or Subscribe, or an orange symbol. Copy the address of that link.",
               "If you find none, try the address of the site followed by /feed or /rss."], links=[],
        more=["A feed holds only the newest items. Collect again and again with saving and update to build a longer series."]),
    "steam": dict(
        change="Change the number of the game after product.",
        choices=[_steam("Portal 2", "620"), _steam("Stardew Valley", "413150")],
        where=["Open the game in the Steam shop. In an address such as https://store.steampowered.com/app/620/Portal_2/ the number is 620."],
        links=[("Steam shop", "https://store.steampowered.com")], more=[]),
    "bluesky": dict(
        change="Change the account: the name shown with @, without the @, such as bsky.app.", choices=[],
        where=["Open the profile in your browser. An address such as https://bsky.app/profile/bsky.app means the account bsky.app."], links=[],
        more=["Reposts are left out, so an account that mostly reposts gives few rows: use a larger limit."]),
    "youtube": dict(
        change="Change the address of the video after thread.", choices=[],
        where=["Open the video on YouTube and copy the address from the address bar, or use Share and Copy link."], links=[], more=[]),
    "podcast": dict(
        change="Change the address of the podcast's feed.", choices=[],
        where=["On the website of the podcast, look for a link called RSS or Feed and copy its address.",
               "Only podcasts that publish transcripts work. gleanly says so when there are none."], links=[], more=[]),
    "manifold": dict(
        change="Change the address of the question after thread.", choices=[],
        where=["Open a question on Manifold and copy the address from the address bar."],
        links=[("Manifold", "https://manifold.markets")], more=[]),
}

# ---------------------------------------------------------------- parliaments: a period with since and until
# Not every parliament can be asked for a period. Each entry says how far back its command reaches.

DATES = "since is the first day and until the last day you want, written year-month-day, such as 2026-12-01. You can give only one of them."


def _period(source, label, r="", st="", since="2026-12-01", until="2026-12-31"):
    return _c(label, '"%s", %s, since = "%s", until = "%s"' % (source, r or "latest = TRUE", since, until),
              "%s, %s since(%s) until(%s)" % (source, st or "latest", since, until))


def _parl(choice, reach, *more, tried=True):
    note = [] if tried else ["We could not try this command against the service for this page."]
    return dict(change="Choose a period with since and until. " + DATES, choices=[choice], where=[], links=[],
                more=[reach] + list(more) + note)


_NEWEST = "An older period: this source starts from the newest sitting day and goes back sittings days (1 if you say nothing), then keeps what falls in your period. To reach further back, use a larger number for sittings."

PICK.update({
    "hansard": _parl(_period("hansard", "What was said about housing in March 2024", 'search = "housing", limit = 100', "search(housing) limit(100)",
                             "2024-03-01", "2024-03-31"),
                     "Any period can be asked for: the dates are sent to Parliament.",
                     "Speeches come newest first, so with a small limit you get the end of your period. Use a larger limit to get all of it."),
    "bundestag": _parl(_period("bundestag", "The sittings of December 2026", "latest = TRUE, sittings = 5, limit = 5000", "latest sittings(5) limit(5000)"),
                       _NEWEST, "term picks an earlier parliament (term = 20 is 2021 to 2025)."),
    "riksdag": _parl(_period("riksdag", "Speeches of December 2026", "latest = TRUE, limit = 100", "latest limit(100)"),
                     "Only recent periods: the newest speeches are fetched, as many as limit says (100 here, at most 1,000), and then those in your period are kept. An older period gives nothing.",
                     "Every speech is a request of its own: 100 take a few minutes, and a larger limit takes much longer."),
    "europarl": _parl(_period("europarl", "Sittings of December 2026", "latest = TRUE, year = 2026, sittings = 3", "latest year(2026) sittings(3)"),
                      "Give the year of your period with year: without it the current year is searched. Of that year, the newest sittings days within your period are read.", tried=False),
    "congress": _parl(_period("congress", "The first half of December 2026", "latest = TRUE, sittings = 3", "latest sittings(3)", until="2026-12-20"),
                      "The sitting days within your period are read, newest first, as many as sittings says. Without since, the last 60 days are searched.", tried=False),
    "canada": _parl(_period("canada", "Speeches of December 2026", "latest = TRUE, limit = 1000", "latest limit(1000)"),
                    "Only recent periods: the newest speeches are fetched, as many as limit says, and then those in your period are kept. For an earlier period, raise limit until it reaches that far back."),
    "austria": _parl(_period("austria", "Sittings of December 2026", "latest = TRUE, sittings = 5, limit = 100", "latest sittings(5) limit(100)"),
                     _NEWEST, "Every speech is a request of its own: 100 take a few minutes. For all speeches of the period, raise limit and expect it to take much longer."),
    "switzerland": _parl(_period("switzerland", "Speeches of December 2026", "latest = TRUE, limit = 1000", "latest limit(1000)"),
                         "The newest speeches are fetched, as many as limit says, and then those in your period are kept. For an earlier period, raise limit until it reaches that far back.", tried=False),
    "norway": _parl(_period("norway", "Sittings of December 2026", "latest = TRUE, sittings = 10, limit = 2000", "latest sittings(10) limit(2000)"),
                    _NEWEST, "Only the current parliamentary session, which begins in October, is read."),
    "finland": _parl(_period("finland", "Sittings of December 2026", "latest = TRUE, year = 2026, sittings = 5, limit = 2000", "latest year(2026) sittings(5) limit(2000)"),
                     _NEWEST, "year picks the year: without it the current year is searched."),
    "parlamint": _parl(_period("parlamint", "One month from the files", 'folder = "ParlaMint-GB.txt", limit = 100000', "folder(ParlaMint-GB.txt) limit(100000)",
                               "2021-03-01", "2021-03-31"),
                       "Any period that is in the files you downloaded.", tried=False),
})
