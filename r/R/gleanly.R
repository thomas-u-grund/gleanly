short_names <- c(hn = "hackernews", ep = "europarl", eu = "europarl", us = "congress", ch = "switzerland",
  at = "austria", no = "norway", fi = "finland", ca = "canada", uk = "hansard", se = "riksdag", de = "bundestag")

#' Collect texts from the web
#'
#' Collects posts, comments, reviews, speeches, documents, news or research
#' abstracts from one source and returns them as a data frame with the same
#' columns whatever the source. Say the source, and exactly one thing to
#' collect; [gly_sources()] lists what each source offers and which key or login
#' it needs.
#'
#' The columns are \code{platform}, \code{id}, \code{author}, \code{name},
#' \code{date} (UTC), \code{text}, \code{replyto}, \code{url}, \code{likes},
#' \code{reposts}, \code{replies}, \code{language}, \code{repost} (shared by the
#' account, written by someone else), \code{rating}, \code{party} (party or
#' group of a speaker), \code{title} (what it is about), \code{category} (what a
#' source groups by that is not a party). Social networks add
#' \code{replyto_author}, \code{repost_of}, \code{repost_of_author},
#' \code{quote_of}, \code{quote_of_author}, \code{mentions}, \code{hashtags},
#' \code{urls}, \code{quotes} and \code{author_id}. Lists of accounts
#' (\code{followers} and so on) have \code{platform}, \code{author}, \code{name},
#' \code{date}, \code{text} (the profile), \code{followers}, \code{following},
#' \code{statuses}, \code{url}, \code{urls}, \code{author_id}, and the tie in
#' \code{from}, \code{to} and \code{target}.
#'
#' Posts are personal data, also when they are public. What you may collect and
#' analyse depends on the source's terms, data protection law and the ethics
#' review of your institution.
#'
#' @param source The source, see [gly_sources()]. Short forms: \code{hn},
#'   \code{ep}, \code{us}, \code{ch}, \code{at}, \code{no}, \code{fi},
#'   \code{ca}, \code{uk}, \code{se}, \code{de}.
#' @param account,author Posts of an account (\code{author} is the same).
#' @param thread A conversation, as a link or id.
#' @param search Words to look for.
#' @param hashtag A hashtag.
#' @param public,frontpage,home,latest \code{TRUE}: the public timeline, the
#'   front page, your own timeline, the newest.
#' @param followers,following An account, for the list of its followers or of
#'   those it follows.
#' @param reposters,likers,quotes A post: who reposted, liked or quoted it.
#' @param findaccounts Words: accounts that match.
#' @param listmembers,listposts,packmembers,feed A Bluesky list, starter pack or
#'   feed; for \code{rss} and \code{podcast}, \code{feed} is the address.
#' @param community A Lemmy community (for \code{github}, \code{owner/repo}).
#' @param repository A GitHub repository.
#' @param history A Wikipedia page, for its revisions.
#' @param product A game or app, as a link or number.
#' @param party Manifesto Project keys such as \code{"41113_202109"}.
#' @param company A ticker or CIK number (SEC).
#' @param folder A folder of files (\code{parlamint}, \code{ungd}).
#' @param sitting,sittings Bundestag sitting number; number of newest sittings.
#' @param term Parliamentary term (Germany, Austria).
#' @param house \code{"commons"} or \code{"lords"}; for Austria \code{"nr"} or
#'   \code{"br"}.
#' @param server Server of Mastodon, Lemmy, Discourse or Wikipedia; Stack
#'   Exchange site.
#' @param site Stack Exchange site (same as \code{server}).
#' @param language,year,version,form Language of reviews and
#'   parliaments, year, Manifesto corpus version, SEC form.
#' @param token Use the token of your Mastodon account.
#' @param local Mastodon and Lemmy public timeline: only this server.
#' @param limit Stop at this many (default 100; conversations are collected
#'   whole). A message says when the limit cut the result short. With
#'   \code{saving}, raise it and add \code{resume = TRUE} to get more.
#' @param maxtime Stop after this many minutes (social networks).
#' @param pause Seconds between requests.
#' @param since,until Period, as \code{Date}, \code{"2026-03-01"} or
#'   \code{"1mar2026"}.
#' @param notext \code{TRUE}: drop texts, names and titles.
#' @param pseudonymize \code{TRUE}: replace names by pseudonyms, see
#'   [gly_pseudonymize()].
#' @param seed,mapping Passed to [gly_pseudonymize()].
#' @param reposts \code{TRUE}: keep reposts (dropped by default, except in
#'   conversations).
#' @param saving A folder in which the collection is kept, so that it can be
#'   resumed, updated and reloaded with [gly_read()].
#' @param resume \code{TRUE}: continue a collection in \code{saving} that broke
#'   off. Social networks go on from the last page; other sources reuse the
#'   answers already kept and fetch the rest. A finished collection that \code{limit} cut short is carried on
#'   when a higher \code{limit} is given.
#' @param update \code{TRUE}: fetch what is new into \code{saving}.
#' @param load \code{FALSE}: keep the collection in \code{saving} only.
#' @param append A data frame from an earlier collection to add the new rows to.
#' @param ratelimit \code{FALSE}: do not wait when a platform says no requests
#'   are left.
#' @param keyfile File of keys and logins, see [gly_keys()].
#' @param book For \code{gutenberg}: numbers of books (such as \code{1342}) or
#'   their addresses on gutenberg.org; the text of each is fetched. Without it,
#'   \code{search} looks for words in titles and authors and returns the books
#'   that match, without text. Public-domain status is that of US law.
#' @param url For \code{web}: the addresses of the pages to read (http or
#'   https). No links are followed; robots.txt is obeyed; a page that cannot be
#'   read gives a row with \code{status} and \code{problem}. You are responsible
#'   for keeping to the terms of each site and for any personal data.
#' @param file For \code{web}: a text file with one address on each line, in
#'   place of \code{url}.
#' @param titleabstract OpenAlex: \code{TRUE} searches titles and abstracts only; by default the search also
#'   looks through full texts, which matches far more.
#' @param offline For \code{gleanly("news")}: do not look online for newer entries.
#' @section News and reports:
#' \code{gleanly("news")} shows which sources were added, changed or removed, and
#' looks online for newer entries (nothing is looked up unless you call it).
#' \code{gleanly("report")} or \code{gleanly("report", "youtube")} prints the
#' versions to put into the report form on the website. Nothing is sent.
#' @return A data frame (\code{NULL}, invisibly, with \code{load = FALSE}).
#'   \code{attr(x, "gleanly")} is a list with \code{platform}, \code{requests},
#'   \code{state}, \code{collected}, \code{added} and \code{folder}.
#' @export
#' @examples
#' # a corpus on your own computer needs no network
#' dir <- tempfile(); dir.create(dir)
#' writeLines("We meet in peace.", file.path(dir, "NOR_78_2023.txt"))
#' gleanly("ungd", folder = dir)
#' if (interactive()) {
#' d <- gleanly("hackernews", search = "stata", limit = 50)
#' d <- gleanly("mastodon", server = "mastodon.social", hashtag = "rstats")
#' }
gleanly <- function(source, account = NULL, author = NULL, thread = NULL, search = NULL, hashtag = NULL, public = FALSE,
    frontpage = FALSE, home = FALSE, latest = FALSE, followers = NULL, following = NULL, reposters = NULL, likers = NULL,
    quotes = NULL, findaccounts = NULL, listmembers = NULL, listposts = NULL, packmembers = NULL, feed = NULL,
    community = NULL, repository = NULL, history = NULL, product = NULL, party = NULL,
    company = NULL, folder = NULL, sitting = NULL, sittings = 1, term = 21, house = NULL, server = NULL, site = NULL,
    language = NULL, year = NULL, version = NULL, form = NULL, token = FALSE, local = FALSE,
    limit = NULL, maxtime = 0, pause = 1, since = NULL, until = NULL, notext = FALSE, pseudonymize = FALSE,
    seed = 20261221, mapping = NULL, reposts = FALSE, saving = NULL, resume = FALSE, update = FALSE, load = TRUE,
    append = NULL, ratelimit = TRUE, keyfile = NULL, book = NULL, url = NULL, file = NULL, offline = FALSE, titleabstract = FALSE) {
  if (!is.character(source) || length(source) != 1) gly_stop("source is one name, see gly_sources().")
  platform <- tolower(source)
  # not sources: the two that Stata writes as "gleanly news" and "gleanly report"
  if (platform == "news") return(invisible(gly_news(online = !offline)))
  if (platform == "report") return(invisible(gly_report(account)))
  if (platform %in% names(short_names)) platform <- short_names[[platform]]
  if (platform %in% c("guardian", "tmdb", "appstore", "polymarket", "nyt")) gly_stop("gleanly no longer offers ", platform, ": see gleanly(\"news\").")
  if (!platform %in% all_sources) gly_stop(platform, " is not a source. The sources are: ", paste(all_sources, collapse = " "), ".")

  if (!is.null(account) && !is.null(author)) gly_stop("account and author are the same: use one.")
  if (!is.null(author)) account <- author
  if (is.null(saving) && (resume || update || !load)) gly_stop("resume, update and load = FALSE go with saving.")
  if (!is.null(append) && (!load || pseudonymize)) gly_stop("append cannot be combined with load = FALSE or pseudonymize.")
  if (!is.null(append) && !all(c("platform", "author", "text") %in% names(append)))
    gly_stop("append adds to data collected with gleanly, which this is not.")
  if (resume && update) gly_stop("update and resume are different: resume continues a stopped job, update fetches what is new.")
  number <- function(x) is.numeric(x) && length(x) == 1 && !is.na(x)
  if ((!is.null(limit) && !number(limit)) || !number(pause) || !number(maxtime))
    gly_stop("limit, pause and maxtime are numbers, for example limit = 10 (without quotation marks).")
  if ((!is.null(limit) && limit < 1) || pause < 0 || maxtime < 0) gly_stop("limit must be 1 or more; pause and maxtime cannot be negative.")
  if (!is.null(limit) && limit != round(limit)) gly_stop("limit is a whole number, for example limit = 10.")
  if (titleabstract && platform != "openalex") gly_stop("titleabstract goes with openalex.")
  asked_limit <- limit
  since <- parse_day(since, "since"); until <- parse_day(until, "until")
  if (!is.null(since) && !is.null(until) && since > until) gly_stop("since is later than until.")

  social <- platform %in% social_sources
  if (platform == "wikipedia" && !is.null(thread)) social <- FALSE
  if (platform == "wikipedia" && !is.null(history)) {
    if (!is.null(thread)) gly_stop("say thread (the talk page) or history (the revisions), not both")
    thread <- history; history <- NULL; social <- TRUE
  }

  gly_env$t0 <- now_seconds()
  gly_alive(platform, "started; a line follows for each step")

  flags <- c(public = public, frontpage = frontpage, home = home, latest = latest)
  targets <- list(account = account, thread = thread, search = search, hashtag = hashtag, followers = followers,
    following = following, reposters = reposters, likers = likers, quotes = quotes, findaccounts = findaccounts,
    listmembers = listmembers, listposts = listposts, packmembers = packmembers, feed = feed, community = community,
    repository = repository, history = history, product = product, party = party,
    company = company, folder = folder, sitting = sitting, book = book, url = url, file = file)
  targets <- targets[!vapply(targets, is.null, TRUE)]
  # books, pages, files and programmes may be several; everything else is one thing at a time
  for (f in setdiff(names(targets), c("book", "url", "file", "party"))) {
    if (length(targets[[f]]) != 1) gly_stop("give one ", f, " at a time. For several, collect each and join them with append.")
    if (is.character(targets[[f]]) && !nzchar(trimws(targets[[f]]))) gly_stop(f, " is empty: say what to collect.")
  }
  for (f in names(flags)[flags]) targets[[f]] <- TRUE

  # the arguments of this call, to repeat it (gly_update); keys are never among them
  given <- mget(setdiff(names(formals()), c("source", "saving", "resume", "update", "load", "append", "keyfile", "mapping",
                                             "pseudonymize", "seed", "author", "limit", "maxtime", "pause", "ratelimit")))
  given$since <- if (!is.null(since)) format(since); given$until <- if (!is.null(until)) format(until)
  given <- given[!vapply(given, function(x) is.null(x) || isFALSE(x), TRUE)]
  command <- as.character(jsonlite::toJSON(given, auto_unbox = TRUE))

  server <- or_empty(server)
  if (platform == "stackexchange" && !is.null(site)) server <- site
  temp_job <- is.null(saving)
  dir <- if (temp_job) tempfile("gly_job") else norm_dir(saving)
  state <- "done"; requests <- NA; collected <- 0

  if (social) {
    if (!is.null(repository)) {
      if (!is.null(community)) gly_stop("repository and community are the same: use one.")
      targets$community <- targets$repository; targets$repository <- NULL
    }
    if (platform == "mastodon" && !nzchar(server) && (token || home)) server <- get_key("mastodon_server", keyfile)
    for (o in c("product", "latest", "party", "company", "folder", "history", "sitting", "book", "url", "file"))
      if (!is.null(targets[[o]])) gly_stop(o, " does not apply to ", platform)
    for (o in c("house", "form", "version"))
      if (!is.null(get(o))) gly_stop(o, " does not apply to ", platform)
    limit <- limit %||% if (!is.null(thread)) 1e6 else 100
    if (temp_job) on.exit(unlink(dir, recursive = TRUE))
    req <- social_request(platform, targets, list(public = public, local = local, token = token), server, keyfile)
    res <- social_collect(platform, req, dir, limit, maxtime, pause, since, until, notext, ratelimit, resume, update,
                          command, keyfile)
    state <- res$state; requests <- res$pages; collected <- res$n
    if (temp_job && startsWith(res$why %||% "", "limit")) state <- "limit"
    if (temp_job) {
      if (isTRUE(res$failed)) {
        if (!length(page_files(dir))) gly_stop("the collection failed, see the message above")
        gly_say("(the collection stopped early; what had arrived is kept)")
      }
    } else {
      gly_say("(gleanly ", platform, ": ", res$n, " ", res$kind %||% "posts", " in ", dir, "; ", res$why %||% "complete", ")")
    }
    d <- NULL
    if (load) {
      if (length(page_files(dir))) {
        d <- read_social_job(dir)
        if (!reposts && is.null(thread) && "repost" %in% names(d)) {
          if (any(d$repost)) gly_say("(", sum(d$repost), " reposts left out: add reposts = TRUE to keep them)")
          d <- d[!d$repost, , drop = FALSE]
        }
      } else d <- shape_social(rows_frame(list()), platform)
      rownames(d) <- NULL
    }
    added <- res$n
  } else {
    for (o in c("followers", "following", "reposters", "likers", "quotes", "findaccounts", "listmembers", "listposts", "packmembers"))
      if (!is.null(targets[[o]])) gly_stop(o, " does not apply to ", platform)
    if (token) gly_stop("token does not apply to ", platform)
    if (maxtime) gly_stop("maxtime does not apply to ", platform)
    what <- names(targets)
    can <- offered[[platform]]
    if (length(what) != 1) gly_stop("say what to collect with one of: ", paste(can, collapse = " "))
    if (!what %in% can) gly_stop(platform, " does not offer ", what, " here; it offers: ", paste(can, collapse = " "))
    if (local && what != "public") gly_stop("local goes with public")
    house <- or_empty(house)
    if (nzchar(house)) {
      house <- paste0(toupper(substr(house, 1, 1)), tolower(substring(house, 2)))
      if (platform == "hansard" && !house %in% c("Commons", "Lords")) gly_stop("house is commons or lords")
      if (platform == "austria" && !house %in% c("Nr", "Br")) gly_stop("house is nr or br")
    }
    if (sittings < 1 || (!is.null(sitting) && sitting < 1)) gly_stop("sitting and sittings are positive numbers")
    cache <- file.path(dir, "answers")
    unfinished <- !temp_job && length(list.files(cache)) > 0
    complete <- !temp_job && !unfinished && file.exists(file.path(dir, "job.txt"))
    # a finished collection that limit had cut short is carried on by asking again with a higher limit
    if (complete && resume && !is.null(asked_limit)) {
      before <- job_read(dir)$limit
      old <- file.path(dir, "posts.rds")
      had <- if (!is.null(before)) as.numeric(before) else if (file.exists(old)) nrow(readRDS(old)) else Inf
      if (asked_limit > had) {
        gly_say("(asking again with the higher limit; what is kept stays)")
        update <- TRUE; resume <- FALSE
      }
    }
    if (complete && resume) {
      gly_say("(the collection in ", dir, " is complete; nothing to resume)")
      return(gly_read(dir, notext = notext, pseudonymize = pseudonymize, seed = seed, mapping = mapping))
    }
    if (unfinished && !resume && !update)
      gly_stop(dir, " holds a collection that was not finished: add resume = TRUE, or choose another folder")
    if (complete && !update)
      gly_stop(dir, " already holds a collection: add update to add what is new, or choose another folder")
    if (!temp_job) {
      if (update) unlink(cache, recursive = TRUE)   # an update asks again
      dir.create(cache, recursive = TRUE, showWarnings = FALSE)
      gly_env$cache <- cache
      finished <- FALSE
      on.exit({
        gly_env$cache <- NULL
        if (!finished && length(list.files(cache)))
          gly_say("(what had arrived is kept in ", dir, ": run the same command with resume = TRUE)")
      }, add = TRUE)
    }
    limit <- limit %||% if (platform %in% c("bundestag", "parlamint", "ungd", "manifesto", "web")) 1e6 else 100
    value <- if (what == "latest") "" else as.character(targets[[1]])[1]
    res <- if (platform == "gutenberg") gutenberg_collect(what, targets[[1]], limit, pause, language)
      else if (platform == "web") web_collect(what, targets[[1]], limit, pause)
      else docs_collect(platform, what, value, limit, pause, sitting, sittings, term, house, since, until, language,
                        server, form, site, year, version, keyfile, titleabstract)
    d <- res$data; requests <- res$requests
    if (!reposts && what != "thread") d <- d[!d$repost, , drop = FALSE]
    day <- as.Date(d$date, tz = "UTC")
    keep <- rep(TRUE, nrow(d))
    # PubMed has chosen by its own publication date, which counts online publication; the date shown is the
    # journal issue, often later, so filtering here again would throw away what was asked for
    if (platform == "pubmed") since <- until <- NULL
    if (!is.null(since)) keep <- keep & !is.na(day) & day >= since
    if (!is.null(until)) keep <- keep & !is.na(day) & day <= until
    d <- d[keep, , drop = FALSE]
    d <- d[!duplicated(d$id), , drop = FALSE]
    if (platform == "bundestag" && what == "search") {
      d <- d[grepl(tolower(value), tolower(d$text), fixed = TRUE), , drop = FALSE]
    }
    if (what != "thread" && (isTRUE(res$cut) || nrow(d) >= limit)) state <- "limit"
    d <- utils::head(d, limit)
    rownames(d) <- NULL
    collected <- added <- nrow(d)
    if (!nrow(d)) gly_say("gleanly: no posts found")
    if (notext) { d$text <- rep("", nrow(d)); d$title <- rep("", nrow(d)) }
    if (!is.null(saving)) {
      dir.create(dir, recursive = TRUE, showWarnings = FALSE)
      kept <- d
      old <- file.path(dir, "posts.rds")
      if (update && file.exists(old)) {
        before <- readRDS(old)
        # a page that could not be read before is tried again
        if (platform == "web") before <- before[!(before$problem != "" & before$id %in% d$id), , drop = FALSE]
        kept <- unique_posts(bind_rows(list(before, d)) %||% d)
      }
      saveRDS(kept, old)
      job_write(dir, list(platform = platform, command = command, kind = "documents", state = "done", limit = format(limit, scientific = FALSE)))
      unlink(cache, recursive = TRUE)
      finished <- TRUE
    }
    if (!load) d <- NULL
  }

  if (is.null(d)) return(invisible(NULL))
  if (!is.null(append)) {
    before <- nrow(append)
    d <- unique_posts(bind_rows(list(append, d)) %||% append)
    added <- nrow(d) - before
  }
  if (pseudonymize) d <- gly_pseudonymize(d, seed = seed, mapping = mapping)
  if (notext && social) d <- drop_text(d)
  gly_say("gleanly: ", if (!is.null(append)) paste0(collected, " from ", platform, "; ", added, " new; ", nrow(d), " rows in all")
                       else paste0(nrow(d), " from ", platform))
  if (state == "limit" && limit < 1e6)
    gly_say("(stopped at limit = ", format(limit, scientific = FALSE), ": there may be more; raise limit to get them)")
  attr(d, "gleanly") <- list(platform = platform, requests = requests, state = state, collected = collected,
                             added = added, folder = if (!temp_job) dir)
  d
}
