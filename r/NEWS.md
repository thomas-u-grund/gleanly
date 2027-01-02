# gleanly 1.1.2

* `govuk` no longer stops with an error when a word finds nothing.
* Clear messages for several accounts at once, a mistyped `house` in `austria`, an address that is no feed, a missing
  Wikipedia page, an empty search and a `limit` that is not a whole number.
* `discourse` accepts a forum address copied from the browser.

# gleanly 1.1.1

* `wikipedia` reads German and French talk pages.
* `hansard` no longer fails above 100 speeches without `since`: it keeps the first 100 and says so.
* A note says when a source cannot do what was asked, for example reach an older period.

# gleanly 1.1.0

* New sources: `globalvoices` (stories, CC BY), `govuk` (UK government news) and `mediacloud` (news headlines, free
  key).
* The keys file is now in the folder R gives the package (`tools::R_user_dir("gleanly", "config")`). The file
  `~/.gleanly/keys.txt` of the Stata package is no longer read: run `gly_keys()` and enter your keys again, or name the
  old file with `options(gleanly.config = )`. A note says so, once a session, while R has no keys file of its own.
* The catalog of Project Gutenberg is kept in `tools::R_user_dir("gleanly", "cache")`. A copy left in `~/.gleanly`
  can be deleted.

# gleanly 1.0.1

* A line says when `limit` cut the result short. A collection kept with `saving` that was cut short is carried on by
  `resume = TRUE` with a higher `limit`.
* OpenAlex: `text` is empty where there is no abstract (it held the title before). New: `titleabstract = TRUE` searches
  titles and abstracts only.
* Hansard: `party` is filled for members whose label does not name it, from the Members service of Parliament.
* `since` and `until` are now sent to OpenAlex, Crossref, arXiv, PubMed, CourtListener, Regulations.gov and GDELT.
  Before, the newest results were fetched and then filtered, so an older period could come back cut off or empty.

# gleanly 1.0.0

First version of the R package, written beside the Stata package of the same version.

* While it works, a line says that it has started, then one for each request and each wait, with the seconds gone by.
* No Guardian, TMDB, App Store or Polymarket source: their terms do not allow this use.
* No `nyt` source: the New York Times closed its public APIs (no new registrations; keys stop on 4 January 2027).
* Sources `gutenberg` (books of Project Gutenberg, from its mirror) and `web` (the text of pages you list).
