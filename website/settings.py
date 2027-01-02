"""The settings that change something, source by source, each as a complete command.

SETTINGS: source -> (base, rows, tried)
  base   the arguments of a plain collection
  rows   (what it does, explanation, changes to base; None takes an argument away)
  tried  False where we could not ask the service (key, login, files, or it did not answer)
"""

PERIOD = "since is the first day, until the last, written year-month-day. You can give only one of them."


def row(title, changes, note=""):
    return (title, note, changes)


def period(since="2026-12-01", until="2026-12-20", note="", **more):
    return row("Only a certain period", dict(since=since, until=until, **more), (PERIOD + " " + note).strip())


def words(w, note="", **more):
    return row("Search for a word", dict(search=w, latest=None, **more), note)


SETTINGS = {
    "hansard": (dict(latest=True, limit=50), [
        words("climate"),
        row("Only the House of Lords", dict(house="lords"), 'house is "commons" or "lords".'),
        period("2024-03-01", "2024-03-31", "Any period can be asked for. Speeches come newest first."),
        row("More than 100 speeches", dict(since="2026-12-01", limit=300),
            "Give since too: without a first day, Parliament refuses to send more than 100.")], True),
    "bundestag": (dict(latest=True, sittings=1, limit=5000), [
        words("Klima", "German words. The word is looked for in the sittings that are read, so set sittings high enough.", sittings=5),
        row("More sitting days", dict(sittings=5), "Counted back from the newest."),
        row("One particular sitting day", dict(sitting=1, latest=None, sittings=None), "sitting is the number of the sitting in the term."),
        row("An earlier parliament", dict(term=20), "term = 20 is 2021 to 2025."),
        period("2026-12-01", "2026-12-15", "Kept from the sittings that are read, so set sittings high enough.", sittings=5)], True),
    "riksdag": (dict(latest=True, limit=20), [
        row("More speeches", dict(limit=60), "At most 1,000. Each speech is one request, so this takes time.")], True),
    "europarl": (dict(latest=True, limit=100), [
        row("More sitting days", dict(sittings=3, limit=500)), row("Another year", dict(year=2025)),
        period("2026-11-01", "2026-11-30", "Give the year too.", year=2026)], False),
    "congress": (dict(latest=True, limit=20), [
        row("More sitting days", dict(sittings=3, limit=100)), period()], False),
    "canada": (dict(latest=True, limit=100), [
        row("More speeches", dict(limit=500)),
        period("2026-12-01", "2026-12-10", "Only among the newest speeches that were fetched (limit).", limit=1000)], True),
    "austria": (dict(latest=True, limit=30), [
        row("The second chamber (Bundesrat)", dict(house="br"), 'house is "nr" (the first chamber, used if you say nothing) or "br".'),
        row("More speeches", dict(limit=60), "Each speech is one request, so this takes time. For more sitting days set sittings too."),
        ], True),
    "switzerland": (dict(latest=True, limit=100), [
        words("Klima"), row("Speeches in French", dict(language="fr"), 'language is "de", "fr" or "it".'),
        period(note="Only among the newest speeches that were fetched (limit).")], False),
    "norway": (dict(latest=True, limit=2000), [
        row("More sitting days", dict(sittings=3)),
        period("2026-11-01", "2026-11-30", "Only in the current session, which begins in October. Set sittings high enough.", sittings=30, limit=100000)], True),
    "finland": (dict(latest=True, limit=2000), [
        row("More sitting days", dict(sittings=3)), row("Another year", dict(year=2025)),
        period("2026-11-01", "2026-11-30", "Set sittings high enough to reach back.", sittings=40, limit=100000)], True),
    "parlamint": (dict(folder="ParlaMint-GB.txt", limit=100), [
        row("More speeches", dict(limit=100000)), period("2021-03-01", "2021-03-31")], False),
    "bluesky": (dict(account="bsky.app", limit=20), [
        row("Another account", dict(account="nytimes.com")), row("With reposts", dict(reposts=True)),
        row("More posts", dict(limit=100)), period("2026-10-01", "2026-10-31", limit=500),
        words("climate", "Needs your own Bluesky app password. We could not try this one.", account=None)], True),
    "mastodon": (dict(server="mastodon.social", hashtag="rstats", limit=20), [
        row("Another hashtag", dict(hashtag="climate")), row("Another server", dict(server="fosstodon.org")),
        row("The public timeline of a server", dict(server="fosstodon.org", public=True, hashtag=None), "Not every server allows this without a login."),
        row("Only posts written on that server", dict(server="fosstodon.org", public=True, local=True, hashtag=None)),
        row("One account", dict(account="Gargron", hashtag=None)),
        period("2026-12-01", "2026-12-20", limit=100)], True),
    "hackernews": (dict(search="spreadsheet", limit=20), [
        row("Another word", dict(search="climate")), row("The front page", dict(frontpage=True, search=None)),
        row("Everything by one person", dict(account="pg", search=None)), period(limit=100)], True),
    "lemmy": (dict(community="opensource@lemmy.ml", limit=20), [
        row("Another community", dict(community="science@lemmy.world")),
        row("Search for a word", dict(search="climate", community=None, server="lemmy.world")),
        row("Everything new on a server", dict(public=True, community=None, server="lemmy.world")),
        period(limit=100)], True),
    "youtube": (dict(thread="https://www.youtube.com/watch?v=jNQXAC9IVRw", limit=20), [
        row("More comments", dict(limit=200))], False),
    "github": (dict(repository="quanteda/quanteda", limit=20), [
        row("Another project", dict(repository="tidyverse/ggplot2")),
        row("One issue with its comments", dict(thread="https://github.com/quanteda/quanteda/issues/1", repository=None)),
        period("2026-01-01", "2026-06-30", limit=100)], True),
    "stackexchange": (dict(search="regression", site="stackoverflow", limit=20), [
        row("Another site", dict(site="stats")), row("Another word", dict(search="clustering")),
        period("2025-01-01", "2025-03-31")], True),
    "wikipedia": (dict(thread="Climate change", limit=50), [
        row("Another article", dict(thread="Sociology")),
        row("The changes made to the article", dict(history="Climate change", thread=None)),
        period("2026-12-01", "2026-12-31", limit=500)], True),
    "discourse": (dict(server="discourse.julialang.org", latest=True, limit=20), [
        row("Another forum", dict(server="users.rust-lang.org")), row("More posts", dict(limit=100)),
        period("2026-12-01", "2026-12-31", limit=500)], True),
    "podcast": (dict(feed="https://feeds.jupiterbroadcasting.com/lup", limit=2), [
        row("More episodes", dict(limit=4))], True),
    "steam": (dict(product="620", limit=20), [
        row("Another game", dict(product="413150")), row("Reviews in German", dict(language="german"), "The name of the language in English: german, french, spanish.")], True),
    "manifold": (dict(thread="https://manifold.markets/Tyler31/will-us-inflation-be-3-or-more-in-2", limit=5), [
        row("More comments", dict(limit=100))], True),
    "regulations": (dict(search="water", limit=10), [row("Another word", dict(search="climate")), period()], False),
    "federalregister": (dict(latest=True, limit=20), [words("water"), period("2026-03-01", "2026-03-31")], True),
    "ungd": (dict(folder="UNGDC", limit=100), [period("2000-01-01", "2020-12-31")], False),
    "manifesto": (dict(party="41320_202109"), [row("Another programme", dict(party="41521_202109"))], False),
    "centralbanks": (dict(latest=True, limit=20), [row("Another year", dict(year=2025)), period("2026-03-01", "2026-03-31")], False),
    "petitions": (dict(latest=True, limit=20), [words("housing"), period("2025-01-01", "2025-06-30", limit=100)], True),
    "gdelt": (dict(search="climate", limit=20), [row("Another word", dict(search="housing")), period()], False),
    "rss": (dict(feed="https://hnrss.org/frontpage", limit=20), [
        row("Another feed", dict(feed="https://www.nasa.gov/news-release/feed/"))], True),
    "globalvoices": (dict(latest=True, limit=10), [
        words("election"), row("In Spanish", dict(language="es"), 'language is a short code such as "es" or "fr".'),
        period("2026-11-01", "2026-11-10")], True),
    "govuk": (dict(latest=True, limit=10), [words("energy"), period("2026-03-01", "2026-03-31")], True),
    "mediacloud": (dict(search="climate", limit=20), [row("Another word", dict(search="housing")), period()], False),
    "openalex": (dict(search="populism", limit=20), [
        row("Only title and abstract", dict(titleabstract=True), "Without it the whole text of a work is searched."),
        period("2020-01-01", "2020-12-31")], True),
    "crossref": (dict(search="populism", limit=20), [row("Another word", dict(search="loneliness")), period("2020-01-01", "2020-12-31")], True),
    "arxiv": (dict(search="text as data", limit=20), [row("Another word", dict(search="large language models")), period("2020-01-01", "2020-12-31")], True),
    "pubmed": (dict(search="loneliness", limit=20), [row("Another word", dict(search="sleep")), period("2020-01-01", "2020-12-31", "PubMed chooses by its own publication date, which can differ from the date in the table.")], True),
    "sec": (dict(company="AAPL", limit=1), [
        row("Another company", dict(company="MSFT")), row("Another kind of report", dict(form="10-Q"))], False),
    "courtlistener": (dict(search="privacy", limit=10), [row("Another word", dict(search="copyright")), period("2020-01-01", "2020-12-31")], False),
    "gutenberg": (dict(book=11), [row("Another book", dict(book=1342)), row("Search the list of books", dict(search="darwin", book=None))], True),
    "web": (dict(url="https://example.com/"), [row("Another page", dict(url="https://www.iana.org/help/example-domains"))], True),
}


# as in the first example of their pages: account names are replaced by made-up codes
for _s in ("bluesky mastodon hackernews lemmy youtube github stackexchange wikipedia discourse podcast steam manifold regulations rss").split():
    SETTINGS[_s][0]["pseudonymize"] = True


def merged(base, changes):
    d = dict(base, **changes)
    return {k: v for k, v in d.items() if v is not None}


def r_args(source, d):
    def val(v):
        return "TRUE" if v is True else '"%s"' % v if isinstance(v, str) else str(v)
    return '"%s", %s' % (source, ", ".join("%s = %s" % (k, val(v)) for k, v in d.items()))


def st_command(source, d):
    return "%s, %s" % (source, " ".join(k if v is True else "%s(%s)" % (k, v) for k, v in d.items()))


# settings that only one of the two languages accepts: (source, title) -> what the Stata block says instead
NOT_IN_STATA = {("austria", "The second chamber (Bundesrat)"): "Not possible in Stata at present: it refuses house(br). R can."}

FILTER_R = 'd[grepl("WORD", d$text, ignore.case = TRUE), ]'
FILTER_ST = 'keep if strpos(lower(text), "word")'

# for a source that cannot be asked for a word: how to keep the rows with one; and what else is of no use
NOT = {
    "austria": "since and until work only for sitting days that are read, counted back from the newest (sittings), within limit.",
    "riksdag": "A period is no help here: only the newest speeches can be fetched, at most 1,000.",
    "steam": "since and until give little here: Steam sends the reviews it finds most helpful, not the newest.",
    "wikipedia": "Talk pages are read in English only: in other languages gleanly does not yet recognise the dates of the comments.",
}
