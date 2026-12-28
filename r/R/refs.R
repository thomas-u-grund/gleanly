# Links and names as users type them, and what has to be looked up before the first page

# a Mastodon reference: a link or a name shows the server; a status link gives its number
masto_ref <- function(value, what, server) {
  server <- tolower(sub("/.*$", "", sub("^https?://", "", server)))
  if (what %in% c("thread", "reposters", "likers")) {
    if (length(m <- re_first("^https?://([^/]+)/.*/([0-9]+)/?([?#].*)?$", value))) {
      if (!nzchar(server)) server <- tolower(m[2])
      value <- m[3]
    }
  } else if (what %in% c("account", "followers", "following")) {
    m <- re_first("^https?://([^/]+)/@([^/?#]+)", value)
    if (is.null(m)) m <- re_first("^https?://([^/]+)/users/([^/?#]+)", value)
    if (length(m)) {
      h <- tolower(m[2])
      if (!nzchar(server)) server <- h
      value <- if (h == server) m[3] else paste0(m[3], "@", h)
    } else {
      value <- sub("^@", "", value)
      if (length(m <- re_first("^([^@/]+)@([^@/]+)$", value))) {
        h <- tolower(m[3])
        if (!nzchar(server)) server <- h
        if (h == server) value <- m[2]
      }
    }
  }
  list(server = server, value = value)
}

# a reference on Hacker News, Lemmy, Wikipedia, GitHub, Stack Exchange or YouTube
other_ref <- function(value, platform, what, server) {
  server <- tolower(sub("/.*$", "", sub("^https?://", "", server)))
  if (platform == "hackernews") {
    if (length(m <- re_first("^https?://news\\.ycombinator\\.com/item\\?id=([0-9]+)", value))) value <- m[2]
    else if (length(m <- re_first("^https?://news\\.ycombinator\\.com/user\\?id=([^&]+)", value))) value <- m[2]
    else value <- sub("^@", "", value)
  } else if (platform == "lemmy") {
    if (length(m <- re_first("^https?://([^/]+)/post/([0-9]+)", value))) {
      if (!nzchar(server)) server <- tolower(m[2])
      value <- m[3]
    } else if (length(m <- re_first("^https?://([^/]+)/(c|u)/([^/?#]+)", value))) {
      h <- tolower(m[2])
      if (!nzchar(server)) server <- h
      value <- if (grepl("@", m[4], fixed = TRUE) || h == server) m[4] else paste0(m[4], "@", h)
    } else if (what != "thread") {
      value <- sub("^[@!]", "", sub("^[@!]", "", value))
      if (length(m <- re_first("^([^@/]+)@([^@/]+)$", value))) {
        h <- tolower(m[3])
        if (!nzchar(server)) server <- h
        if (h == server) value <- m[2]
      }
    }
  } else if (platform == "wikipedia") {
    if (!nzchar(server)) server <- "en"
    if (!grepl(".", server, fixed = TRUE)) server <- paste0(server, ".wikipedia.org")
    if (length(m <- re_first("^https?://([^/]+)/wiki/([^?#]+)", value))) {
      server <- tolower(m[2])
      value <- gsub("_", " ", m[3], fixed = TRUE)
    } else if (what == "account") value <- sub("^[Uu]ser:", "", value)
    else value <- gsub("_", " ", value, fixed = TRUE)
  } else if (platform == "github") {
    if (length(m <- re_first("^https?://(www\\.)?github\\.com/([^/]+)/([^/#?]+)/(issues|pull)/([0-9]+)", value)))
      value <- paste0(m[3], "/", m[4], "#", m[6])
    else if (length(m <- re_first("^https?://(www\\.)?github\\.com/([^/]+)/([^/#?]+)", value)))
      value <- paste0(m[3], "/", sub("\\.git$", "", m[4]))
    if (what == "community") value <- sub("#.*$", "", value)
  } else if (platform == "stackexchange") {
    if (length(m <- re_first("^https?://([^/]+)/(questions|q|a)/([0-9]+)", value))) {
      h <- tolower(m[2])
      value <- m[4]
      if (!nzchar(server)) {
        if (length(s <- re_first("^([a-z0-9]+)\\.stackexchange\\.com$", h))) server <- s[2]
        else server <- sub("\\.com$", "", h)
      }
    }
    if (!nzchar(server)) server <- "stackoverflow"
    server <- sub("\\.(stackexchange)?\\.?com$", "", server)
  } else if (platform == "youtube") {
    if (length(m <- re_first("[?&]v=([A-Za-z0-9_-]+)", value))) value <- m[2]
    else if (length(m <- re_first("youtu\\.be/([A-Za-z0-9_-]+)", value))) value <- m[2]
  }
  list(server = server, value = value)
}

# one account of Mastodon or Bluesky, by name. NULL if it is not found
lookup_account <- function(who, platform, server, dest, token = "") {
  url <- if (platform == "bluesky") paste0("https://public.api.bsky.app/xrpc/app.bsky.actor.getProfile?actor=", url_enc(who))
         else paste0("https://", server, "/api/v1/accounts/lookup?acct=", url_enc(who))
  res <- fetch_to(url, dest, "lookup", platform, service = if (nzchar(token)) "bearer" else "", key = token)
  if (!res$ok) return(NULL)
  d <- tryCatch(parse_social(dest, if (platform == "bluesky") 1 else 3)$data, error = function(e) NULL)
  if (is.null(d) || nrow(d) != 1) return(NULL)
  list(id = d$account_id, acct = d$account, name = d$display_name, created = substr(d$created, 1, 10),
       followers = as.numeric(d$n_replies), following = as.numeric(d$n_reposts), posts = as.numeric(d$n_likes))
}

# the at:// address of a list, a starter pack or a feed given as a bsky.app link or as an address
bsky_uri <- function(ref, kind, dest) {
  collection <- switch(kind, list = "app.bsky.graph.list", starterpack = "app.bsky.graph.starterpack", "app.bsky.feed.generator")
  if (length(m <- re_first("^https?://bsky\\.app/profile/([^/]+)/(lists|feed)/([^/?#]+)", ref))) { actor <- m[2]; rkey <- m[4] }
  else if (length(m <- re_first("^https?://bsky\\.app/starter-pack(-short)?/([^/]+)/([^/?#]+)", ref))) { actor <- m[3]; rkey <- m[4] }
  else if (length(m <- re_first("^at://([^/]+)/[^/]+/([^/]+)$", ref))) { actor <- m[2]; rkey <- m[3] }
  else gly_stop("a list, starter pack or feed is given as a bsky.app link or an at:// address.")
  if (!startsWith(actor, "did:")) {
    a <- lookup_account(actor, "bluesky", "", dest)
    if (is.null(a)) gly_stop("the account ", actor, " was not found on Bluesky.")
    actor <- a$id
  }
  paste0("at://", actor, "/", collection, "/", rkey)
}
