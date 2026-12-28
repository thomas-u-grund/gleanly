# The social networks, page by page (stata/gleanly.ado: _gly_collect)

social_sources <- c("bluesky", "mastodon", "hackernews", "lemmy", "youtube", "github", "stackexchange", "wikipedia")
account_lists <- c("followers", "following", "reposters", "likers", "findaccounts", "listmembers", "packmembers")

social_modes <- c(bluesky = 1, hackernews = 4, lemmy = 5, wikipedia = 6, youtube = 7, github = 8, stackexchange = 9)

# what is collected: exactly one of the targets. Checks what goes together; returns what the collection needs
social_request <- function(platform, targets, flags, server, keyfile) {
  what <- names(targets)
  if (length(what) != 1) {
    if (platform == "bluesky") gly_stop("bluesky needs one of account, thread, hashtag, search, followers, following, reposters, likers, quotes, findaccounts, listmembers, listposts, packmembers, feed or home. See ?gleanly.")
    gly_stop(platform, " needs exactly one thing to collect. See ?gleanly and gly_sources().")
  }
  value <- as.character(targets[[1]])
  if (platform == "bluesky") {
    if (what == "frontpage") gly_stop("frontpage belongs to hackernews.")
    if (nzchar(server) || flags$public || flags$local || flags$token) gly_stop("server, public, local and token belong to mastodon.")
  } else if (platform == "mastodon") {
    if (what %in% c("community", "frontpage", "search", "quotes", "listmembers", "listposts", "packmembers", "feed"))
      gly_stop(what, " is not available on mastodon. There: account, thread, hashtag, public, followers, following, reposters, likers, findaccounts or home.")
    if (flags$local && what != "public") gly_stop("local belongs to public.")
    if (what == "home") flags$token <- TRUE
    r <- masto_ref(value, what, server); server <- r$server; value <- r$value
    if (!nzchar(server)) gly_stop("mastodon needs server, for example server = \"mastodon.social\", unless a link or a name like user@mastodon.social shows it.")
  } else {
    if (flags$token) gly_stop("token belongs to mastodon.")
    available <- switch(platform, hackernews = c("account", "thread", "search", "frontpage"),
      lemmy = c("account", "thread", "community", "public", "search"), wikipedia = c("account", "thread"),
      youtube = "thread", github = c("thread", "community"), stackexchange = c("thread", "search"))
    if (!what %in% available) gly_stop(what, " is not available on ", platform, ". There: ", paste(available, collapse = " "), ".")
    if (flags$local && !(what == "public" && platform == "lemmy")) gly_stop("local belongs to public (Mastodon and Lemmy).")
    if (platform %in% c("hackernews", "youtube", "github") && nzchar(server)) gly_stop("server does not apply to ", platform, ".")
    r <- other_ref(value, platform, what, server); server <- r$server; value <- r$value
    if (platform == "github" && what == "community" && !grepl("^[^/ #]+/[^/ #]+$", value))
      gly_stop("github needs a repository as owner/repo, for example repository = \"torvalds/linux\".")
    if (platform == "github" && what == "thread" && !grepl("^[^/ #]+/[^/ #]+#[0-9]+$", value))
      gly_stop("github thread needs an issue or pull request as owner/repo#number or its address.")
    if (platform == "stackexchange" && what == "thread" && !grepl("^[0-9]+$", value))
      gly_stop("stackexchange thread needs the number of a question (or its address); to look for questions use search.")
    if (platform == "lemmy" && !nzchar(server))
      gly_stop("lemmy needs server, for example server = \"lemmy.world\", unless a link or a name like user@lemmy.world shows it.")
  }
  # logins and keys
  key <- ""
  if (platform == "bluesky" && what %in% c("search", "hashtag", "home")) key <- bluesky_session(keyfile, required = TRUE)
  if (platform == "mastodon" && flags$token) {
    key <- get_key("mastodon_token", keyfile)
    if (!nzchar(key)) gly_stop("the token of your Mastodon account is not set: put it into the keys file (gly_keys()).")
  }
  if (platform %in% c("youtube", "github", "stackexchange")) key <- get_key(platform, keyfile)
  if (platform == "youtube" && !nzchar(key)) gly_stop("YouTube needs your own API key (YouTube Data API v3): put it into the keys file (gly_keys()).")
  list(what = what, value = value, server = server, token = flags$token, local = flags$local, key = key)
}

social_collect <- function(platform, req, dir, limit, maxtime, pause, since, until, notext, ratelimit, resume, update,
                           command, keyfile) {
  what <- req$what; value <- req$value; server <- req$server
  isosince <- if (is.null(since)) "" else format(since)
  isountil <- if (is.null(until)) "" else format(until)
  mode <- if (platform == "mastodon") { if (what %in% c("followers", "following", "reposters", "likers", "findaccounts")) 3 else 2 }
          else social_modes[[platform]]
  kind <- if (what %in% account_lists) "accounts" else "posts"
  if (kind == "accounts" && nzchar(paste0(isosince, isountil)))
    gly_stop("since and until select posts by their time; accounts (followers, following, lists) have no post time.")
  idvar <- if (kind == "accounts") "account_id" else "post_id"
  query <- if (what == "public") paste0("public timeline", if (req$local) " (local)") else
           if (what == "home") "home timeline" else if (what == "frontpage") "front page" else paste0(what, ": ", value)

  dir.create(file.path(dir, "pages"), recursive = TRUE, showWarnings = FALSE)
  cursor <- ""; pages <- 0; nposts <- 0
  firstrun <- format(Sys.time(), "%d %b %Y %H:%M:%S")
  job <- job_read(dir)
  if (!is.null(job)) {
    if (!resume && !update) gly_stop(dir, " already holds a job. Use resume = TRUE to continue it, update = TRUE to fetch what is new, or another folder.")
    if (job$platform != platform || !identical(job$query, query) || !identical(job$server %||% "", server))
      gly_stop("the job in ", dir, " is a different collection (", job$platform, " ", job$query, "). Use another folder.")
    cursor <- job$cursor %||% ""; pages <- job$pages; nposts <- job$posts
    # the last page was cut at limit: resume takes it again, whole
    if (resume && !is.null(job$part)) { pages <- pages - 1; nposts <- nposts - as.integer(job$part) }
    if (!is.null(job$firstrun)) firstrun <- job$firstrun
    if (update) cursor <- ""
    if (job$state == "done" && !update) {
      gly_say("(the job in ", dir, " is complete: ", nposts, " ", kind, "; nothing to resume)")
      return(list(n = nposts, pages = pages, state = "done", added = 0))
    }
  } else if (resume || update) gly_stop("no job in ", dir, " to resume or update.")

  nold <- 0; upd0 <- 0; known <- character()
  if (update) {
    upd0 <- pages
    old <- read_pages(dir)
    if (!is.null(old)) known <- unique(old[[idvar]][old[[idvar]] != ""])
    nold <- length(known)
  }
  early <- (kind == "posts" && what != "thread") || (kind == "posts" && platform %in% c("youtube", "wikipedia"))
  started <- now_seconds()
  state <- "running"; newposts <- 0; fail <- FALSE
  # Stack Exchange asks clients to slow down when it says so; that field is not read, so never go faster
  if (platform == "stackexchange" && pause < 2 && is.null(mock_dir())) pause <- 2
  pagemax <- ceiling(limit / (if (mode == 1) 100 else if (mode == 3) 80 else 40)) + 3

  # what is looked up before the first page: an account, the author and address of a post, a list, a pack
  aid <- ""; target <- ""; pref <- ""; actor <- ""
  lookup_file <- file.path(dir, "lookup.json")
  if (platform == "bluesky") {
    if (what %in% c("followers", "following", "reposters", "likers", "quotes")) {
      actor <- sub("/+$", "", sub("^https?://bsky\\.app/profile/", "", sub("^@", "", value)))
      rkey <- ""
      if (what %in% c("reposters", "likers", "quotes")) {
        if (length(m <- re_first("^https?://bsky\\.app/profile/([^/]+)/post/([^/?#]+)", value))) { actor <- m[2]; rkey <- m[3] }
        else if (length(m <- re_first("^at://([^/]+)/[^/]+/([^/]+)$", value))) { actor <- m[2]; rkey <- m[3] }
        else gly_stop("a post is given as a bsky.app link or an at:// address.")
      }
      a <- lookup_account(actor, "bluesky", "", lookup_file)
      if (is.null(a)) gly_stop("the account ", actor, " was not found on Bluesky.")
      target <- a$acct
      if (nzchar(rkey)) pref <- paste0("at://", a$id, "/app.bsky.feed.post/", rkey)
      actor <- a$id
    }
    if (what %in% c("listmembers", "listposts", "packmembers", "feed")) {
      pref <- bsky_uri(value, if (what == "feed") "feed" else if (what == "packmembers") "starterpack" else "list", lookup_file)
      if (what == "packmembers") {
        # a starter pack is a list of accounts, named in the record of the pack
        f <- file.path(dir, "starterpack.json")
        res <- fetch_to(paste0("https://public.api.bsky.app/xrpc/app.bsky.graph.getStarterPack?starterPack=", url_enc(pref)),
                        f, "starterpack", "bluesky")
        if (!res$ok) gly_stop("the starter pack was not found.")
        m <- re_first("\"list\" *: *\"(at://[^\"]+app\\.bsky\\.graph\\.list/[^\"]+)\"", paste(readLines(f, warn = FALSE), collapse = " "))
        if (is.null(m)) gly_stop("the starter pack has no list of accounts.")
        pref <- m[2]
      }
      target <- value
    }
    if (what == "account") actor <- sub("/+$", "", sub("^https?://bsky\\.app/profile/", "", sub("^@", "", value)))
  } else if (platform == "mastodon") {
    mtoken <- if (req$token) req$key else ""
    if (what %in% c("account", "followers", "following")) {
      a <- lookup_account(value, "mastodon", server, lookup_file, mtoken)
      if (is.null(a)) gly_stop("the account ", value, " was not found on ", server, " (or the server refuses the request).")
      aid <- a$id; target <- a$acct
    }
    if (what %in% c("reposters", "likers")) {
      res <- fetch_to(paste0("https://", server, "/api/v1/statuses/", value), lookup_file, "lookup", "mastodon",
                      service = if (nzchar(mtoken)) "bearer" else "", key = mtoken)
      if (!res$ok) gly_stop("the status ", value, " was not found on ", server, " (or the server refuses the request).")
      s <- parse_social(lookup_file, 2)$data
      if (nrow(s) != 1) gly_stop("the status ", value, " could not be read.")
      target <- s$account[1]
    }
  }

  n <- pages
  first <- TRUE
  seen <- character(); seids <- character(); qurl <- ""; part <- NULL
  sethread <- platform == "stackexchange" && what == "thread"
  service <- if (platform == "youtube") "youtube" else if (platform == "github") "github"
             else if (platform == "stackexchange") "stackexchange" else "bearer"
  add_cursor <- function(url, name, cur, encode = TRUE) if (nzchar(cur)) paste0(url, "&", name, "=", if (encode) url_enc(cur) else cur) else url

  while (state == "running") {
    n <- n + 1
    asked <- cursor
    page_no <- n - upd0; rel <- n - pages
    url <- ""
    if (platform == "bluesky") {
      bsk <- "https://public.api.bsky.app/xrpc/app.bsky"
      url <- if (what %in% c("followers", "following"))
        paste0(bsk, ".graph.", if (what == "followers") "getFollowers" else "getFollows", "?actor=", actor, "&limit=100")
      else if (what %in% c("reposters", "likers", "quotes"))
        paste0(bsk, ".feed.", switch(what, reposters = "getRepostedBy", likers = "getLikes", "getQuotes"), "?uri=", url_enc(pref), "&limit=100")
      else if (what %in% c("listmembers", "listposts", "packmembers", "feed"))
        paste0(bsk, ".", if (what %in% c("listmembers", "packmembers")) "graph.getList" else if (what == "listposts") "feed.getListFeed" else "feed.getFeed",
               "?", if (what == "feed") "feed" else "list", "=", url_enc(pref), "&limit=100")
      else if (what == "home") "https://bsky.social/xrpc/app.bsky.feed.getTimeline?limit=100"
      else if (what == "findaccounts") paste0(bsk, ".actor.searchActors?q=", url_enc(value), "&limit=100")
      else if (what %in% c("search", "hashtag"))
        paste0("https://bsky.social/xrpc/app.bsky.feed.searchPosts?q=",
               url_enc(if (what == "hashtag") paste0("#", gsub("#", "", value, fixed = TRUE)) else value), "&limit=100&sort=latest")
      else if (what == "account") paste0(bsk, ".feed.getAuthorFeed?actor=", actor, "&limit=100&filter=posts_with_replies")
      else ""
      if (nzchar(url)) url <- add_cursor(url, "cursor", cursor)
      else {
        uri <- value
        if (length(m <- re_first("^https?://bsky\\.app/profile/([^/]+)/post/([^/?#]+)", value)))
          uri <- paste0("at://", m[2], "/app.bsky.feed.post/", m[3])
        url <- paste0(bsk, ".feed.getPostThread?uri=", url_enc(uri), "&depth=100&parentHeight=100")
      }
    } else if (platform == "hackernews") {
      hn <- "https://hn.algolia.com/api/v1/"
      pg <- if (nzchar(cursor)) as.integer(cursor) else 0L
      url <- if (what == "thread") paste0(hn, "items/", value)
        else if (what == "frontpage") paste0(hn, "search?tags=front_page&hitsPerPage=100&page=", pg)
        else if (what == "account") paste0(hn, "search_by_date?tags=author_", value, "&hitsPerPage=100&page=", pg)
        else paste0(hn, "search_by_date?query=", url_enc(value), "&tags=%28story%2Ccomment%29&typoTolerance=false&queryType=prefixNone&advancedSyntax=true&restrictSearchableAttributes=title%2Ccomment_text%2Cstory_text&hitsPerPage=100&page=", pg)
    } else if (platform == "lemmy") {
      api <- paste0("https://", server, "/api/v3")
      url <- if (what == "public") paste0(api, "/post/list?type_=", if (req$local) "Local" else "All", "&sort=New&limit=50&page=", page_no)
        else if (what == "community") paste0(api, "/post/list?community_name=", url_enc(value), "&sort=New&limit=50&page=", page_no)
        else if (what == "search") paste0(api, "/search?q=", url_enc(value), "&type_=Posts&sort=New&limit=50&page=", page_no)
        else if (what == "account") paste0(api, "/user?username=", url_enc(value), "&sort=New&limit=50&page=", page_no)
        else if (rel == 1) paste0(api, "/post?id=", value)
        else paste0(api, "/comment/list?post_id=", value, "&type_=All&sort=Old&limit=50&page=", rel - 1)
    } else if (platform == "wikipedia") {
      wk <- paste0("https://", server, "/w/api.php?action=query&format=json&formatversion=2")
      url <- if (what == "thread") paste0(wk, "&prop=revisions&titles=", url_enc(value), "&rvprop=ids%7Cuser%7Cuserid%7Ctimestamp%7Ccomment&rvlimit=500")
             else paste0(wk, "&list=usercontribs&ucuser=", url_enc(value), "&uclimit=500&ucprop=ids%7Ctitle%7Ctimestamp%7Ccomment")
      url <- add_cursor(url, if (what == "thread") "rvcontinue" else "uccontinue", cursor)
    } else if (platform == "github") {
      if (what == "community") url <- paste0("https://api.github.com/repos/", value, "/issues?state=all&per_page=100&sort=created&direction=desc&page=", page_no)
      else {
        m <- re_first("^([^#]+)#([0-9]+)$", value)
        base <- paste0("https://api.github.com/repos/", m[2], "/issues/", m[3])
        url <- if (rel == 1) base else paste0(base, "/comments?per_page=100&page=", rel - 1)
      }
    } else if (platform == "stackexchange") {
      se <- "https://api.stackexchange.com/2.3"
      sf <- paste0("site=", server, "&filter=withbody")
      if (what == "search") url <- paste0(se, "/search/advanced?q=", url_enc(value), "&", sf, "&pagesize=100&order=desc&sort=creation&page=", page_no)
      else if (startsWith(asked, "c_")) {
        # the comments of the question and of its answers, at most 100 posts a request
        at <- as.integer(strsplit(asked, "_")[[1]][2:3])
        if (!length(seids)) {
          old <- read_pages(dir)$post_id
          seids <- unique(substring(old[substr(old, 1, 1) %in% c("q", "a")], 2))
        }
        ids <- seids[seq((at[1] - 1) * 100 + 1, at[1] * 100)]
        url <- paste0(se, "/posts/", paste(ids[!is.na(ids)], collapse = ";"), "/comments?", sf, "&pagesize=100&order=asc&sort=creation&page=", at[2])
      } else if (rel == 1) url <- paste0(se, "/questions/", value, "?", sf)
      else url <- paste0(se, "/questions/", value, "/answers?", sf, "&pagesize=100&order=asc&sort=creation&page=", rel - 1)
    } else if (platform == "youtube") {
      url <- paste0("https://www.googleapis.com/youtube/v3/commentThreads?part=snippet%2Creplies&videoId=", value,
                    "&maxResults=100&order=time&textFormat=plainText")
      url <- add_cursor(url, "pageToken", cursor, encode = FALSE)
    } else {
      mid <- if (nzchar(cursor)) paste0("&max_id=", cursor) else ""
      api <- paste0("https://", server, "/api/v1/")
      url <- if (what %in% c("account", "followers", "following"))
          paste0(api, "accounts/", aid, "/", if (what == "account") "statuses" else what, "?limit=", if (what == "account") 40 else 80, mid)
        else if (what %in% c("reposters", "likers")) paste0(api, "statuses/", value, "/", if (what == "reposters") "reblogged_by" else "favourited_by", "?limit=80", mid)
        else if (what == "home") paste0(api, "timelines/home?limit=40", mid)
        else if (what == "findaccounts") paste0(api, "accounts/search?q=", url_enc(value), "&limit=40")
        else if (what == "hashtag") paste0(api, "timelines/tag/", gsub("#", "", value, fixed = TRUE), "?limit=40", mid)
        else if (what == "public") paste0(api, "timelines/public?limit=40", if (req$local) "&local=true", mid)
        # the status itself, then its context (ancestors and descendants)
        else paste0(api, "statuses/", value, if (rel == 2) "/context")
    }

    pagefile <- file.path(dir, "pages", sprintf("%05d.json", n))
    if (!first && pause > 0) Sys.sleep(pause)
    first <- FALSE
    res <- fetch_to(url, pagefile, n, platform, service = if (nzchar(req$key)) service else "", key = req$key)
    nextcur <- ""
    if (length(res$headers)) {
      if (ratelimit) pace(res$headers, platform)
      if (mode == 3 && res$ok) {
        link <- grep("^link:", res$headers, ignore.case = TRUE, value = TRUE)
        m <- if (length(link)) re_first("<([^>]*)>; *rel=\"next\"", link[length(link)])
        if (length(m) && length(id <- re_first("max_id=([0-9A-Za-z_-]+)", m[2]))) nextcur <- id[2]
      }
    }
    if (!res$ok) {
      gly_say("gleanly: the request of page ", n, " to ", host_of(url), " failed", if (res$status) paste0(" (status ", res$status, ")"),
              ". The platform may be down, may refuse requests of this kind, or the name may not exist. Wait and run the same command with resume = TRUE.")
      state <- "stopped"; fail <- TRUE
      break
    }
    parsed <- tryCatch(parse_social(pagefile, mode), error = function(e) { gly_say(conditionMessage(e)); NULL })
    if (is.null(parsed)) { state <- "stopped"; fail <- TRUE; break }
    d <- parsed$data
    cursor <- parsed$cursor
    got <- rawgot <- nrow(d)
    repeated <- FALSE

    if (sethread && got > 0) {
      type <- substr(d$post_id, 1, 1)
      seids <- unique(c(seids, substring(d$post_id[type %in% c("q", "a")], 2)))
      if (!nzchar(qurl) && any(type == "q")) qurl <- d$post_url[type == "q"][1]
      # a comment says which post it is under, not whether that is the question or an answer
      com <- type == "c"
      under <- substring(d$reply_to_post, 2)
      d$reply_to_post[com] <- paste0(ifelse(under[com] == value, "q", "a"), under[com])
      if (nzchar(qurl)) {
        fill <- com & d$post_url == ""
        d$post_url[fill] <- paste0(qurl, "#comment", substring(d$post_id[fill], 2), "_", substring(d$reply_to_post[fill], 2))
      }
    }
    if (got > 0) {
      d <- d[!duplicated(d[[idvar]]) & !(d[[idvar]] %in% seen), , drop = FALSE]
      got <- nrow(d)
      if (got == 0) repeated <- TRUE else seen <- c(seen, d[[idvar]])
    }
    if (repeated) gly_say("  (the service sent nothing that was not already there)")
    if (mode == 3) cursor <- nextcur
    if (platform == "mastodon" && what == "findaccounts") cursor <- ""
    # Lemmy is paged by number: go on while a page brings something
    if (platform == "lemmy") cursor <- if (rawgot > 0) "1" else ""
    # GitHub is paged by number: a full page of 100 means there may be more. One issue is followed by its comments
    if (platform == "github") cursor <- if (rawgot >= 100 || (what == "thread" && rel == 1)) "1" else ""
    if (sethread) {
      more <- cursor == "next" && !repeated
      if (startsWith(asked, "c_")) {
        at <- as.integer(strsplit(asked, "_")[[1]][2:3])
        cursor <- if (more) sprintf("c_%d_%d", at[1], at[2] + 1L) else if (length(seids) > at[1] * 100) sprintf("c_%d_1", at[1] + 1L) else ""
      } else cursor <- if (rel == 1 || more) "next" else "c_1_1"
    }
    reached <- FALSE; part <- NULL
    if (got > 0 && notext) { d$text <- ""; d$display_name <- ""; d$title <- "" }
    # the period: posts outside since and until are dropped; a page reaching back before since ends a newest-first collection
    if (got > 0 && nzchar(paste0(isosince, isountil))) {
      day <- substr(d$created, 1, 10)
      keep <- rep(TRUE, nrow(d))
      if (nzchar(isosince)) { if (any(day < isosince)) reached <- TRUE; keep <- keep & day >= isosince }
      if (nzchar(isountil)) keep <- keep & day <= isountil
      d <- d[keep, , drop = FALSE]
      got <- nrow(d)
    }
    # update: only what the folder does not hold yet
    if (got > 0 && update) {
      old <- d[[idvar]] %in% known
      d <- d[!old, , drop = FALSE]
      got <- nrow(d)
      if (any(old) && early) reached <- TRUE
    }
    # limit: of the last page only what still fits, except in conversations that are collected whole
    room <- max(0, limit - (nposts - nold * update))
    if (got > room && !(what == "thread" && platform %in% c("bluesky", "mastodon", "hackernews", "lemmy", "stackexchange"))) {
      d <- d[seq_len(room), , drop = FALSE]
      got <- nrow(d)
      part <- got
    }
    if (got > 0) {
      saveRDS(d, file.path(dir, "pages", sprintf("%05d.rds", n)))
      newposts <- newposts + got
      nposts <- nposts + got
    }
    gly_say("  page ", n, ": ", got, " ", kind, ", ", nposts, " in all")

    # the end: no more posts, no cursor, the limit, the time; a thread is complete after its requests
    if (what == "thread" && platform %in% c("bluesky", "hackernews")) state <- "done"
    else if (what == "thread" && platform == "mastodon" && n - pages >= 2) state <- "done"
    else if (!(what == "thread" && platform == "mastodon") && ((rawgot == 0 && !sethread) || !nzchar(cursor))) state <- "done"
    if (state == "running" && repeated && !sethread) state <- "done"
    if (state == "running" && reached && early) state <- "done"
    if (state == "running" && nposts - nold * update >= limit) state <- "limit"
    if (state == "running" && maxtime > 0 && (now_seconds() - started) / 60 >= maxtime) state <- "time"
    if (state == "running" && n - pages > pagemax + 1000) state <- "limit"
    # a page that was cut is asked for again by resume: keep the cursor that led to it
    if (!is.null(part)) { state <- "limit"; cursor <- asked }
    job_write(dir, list(platform = platform, query = query, server = server, cursor = cursor, pages = n, posts = nposts,
                        state = "running", kind = kind, what = what, target = target, command = command,
                        firstrun = firstrun, part = part))
  }
  jobstate <- if (state == "done") "done" else "partial"
  job_write(dir, list(platform = platform, query = query, server = server, cursor = cursor, pages = n, posts = nposts,
                      state = jobstate, kind = kind, what = what, target = target, command = command,
                      firstrun = firstrun, part = part))
  why <- switch(state, done = "everything the platform offers for this request", limit = paste0("limit ", limit, " reached"),
                time = paste0("maxtime of ", maxtime, " minutes reached"), "stopped after an error")
  if (update && state == "done") why <- "caught up with what the platform offers (or reached what the folder already held)"
  list(n = nposts, pages = n, state = jobstate, added = newposts, failed = fail, why = why, kind = kind)
}
