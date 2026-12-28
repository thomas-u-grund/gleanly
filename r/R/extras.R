#' The sources
#'
#' @return A data frame: the source, what can be collected from it, and the name
#'   of the key or login it needs or can use.
#' @export
#' @examples
#' head(gly_sources())
gly_sources <- function() {
  social <- list(bluesky = c("account thread followers following reposters likers quotes findaccounts listmembers listposts packmembers feed search hashtag home", "bluesky_app_password (search, hashtag, home)"),
    mastodon = c("account hashtag thread public followers following reposters likers findaccounts home", "mastodon_token (home)"),
    hackernews = c("account search thread frontpage", ""), lemmy = c("community thread account search public", ""),
    youtube = c("thread", "youtube"), github = c("repository thread", "github (optional)"),
    stackexchange = c("search thread", "stackexchange (optional)"), wikipedia = c("thread history account", ""))
  keys <- c(tmdb = "tmdb", congress = "datagov", regulations = "datagov", manifesto = "manifesto", guardian = "guardian",
            nyt = "nyt", openalex = "openalex (optional)", sec = "sec_contact", courtlistener = "courtlistener")
  others <- setdiff(all_sources, names(social))
  data.frame(source = c(names(social), others),
    what = c(vapply(social, function(x) x[1], ""), vapply(offered[others], paste, "", collapse = " ")),
    key = c(vapply(social, function(x) x[2], ""), ifelse(others %in% names(keys), keys[others], "")),
    row.names = NULL, stringsAsFactors = FALSE)
}

#' Look up an account
#'
#' @param platform \code{"bluesky"} or \code{"mastodon"}.
#' @param name A handle, \code{user@server} or a link.
#' @param server The Mastodon server, unless the name shows it.
#' @param token Use the token of your Mastodon account.
#' @inheritParams gleanly
#' @return A list with \code{id}, \code{acct}, \code{name}, \code{created},
#'   \code{followers}, \code{following} and \code{posts}.
#' @export
#' @examples
#' \dontrun{
#' gly_lookup("mastodon", "Gargron@mastodon.social")
#' }
gly_lookup <- function(platform, name, server = "", token = FALSE, keyfile = NULL) {
  platform <- tolower(platform)
  if (!platform %in% c("bluesky", "mastodon")) gly_stop("the platform is bluesky or mastodon.")
  tmp <- tempfile()
  on.exit(unlink(tmp))
  tok <- ""
  if (platform == "bluesky") {
    if (nzchar(server) || token) gly_stop("server and token belong to mastodon.")
    name <- sub("^https?://bsky\\.app/profile/", "", sub("^@", "", name))
  } else {
    if (token) {
      tok <- get_key("mastodon_token", keyfile)
      if (!nzchar(tok)) gly_stop("the token of your Mastodon account is not set: see ?gly_keys.")
    }
    r <- masto_ref(name, "account", server)
    server <- r$server; name <- r$value
    if (!nzchar(server)) gly_stop("give server, unless a link or a name like user@mastodon.social shows it.")
  }
  a <- lookup_account(name, platform, server, tmp, tok)
  if (is.null(a)) gly_stop("the account ", name, " was not found (or the server refuses the request).")
  a
}

#' A Mastodon server
#'
#' @param server The server, for example \code{"mastodon.social"}.
#' @param trends \code{TRUE}: its trending hashtags.
#' @param activity \code{TRUE}: its posts, logins and registrations per week.
#' @return A list with \code{title}, \code{version}, \code{domain}, \code{users}
#'   (active in the last month), and \code{trends} and \code{activity} if asked
#'   for.
#' @export
#' @examples
#' \dontrun{
#' gly_instance("mastodon.social", trends = TRUE)
#' }
gly_instance <- function(server, trends = FALSE, activity = FALSE) {
  server <- tolower(sub("/.*$", "", sub("^https?://", "", server)))
  get <- function(path, name) {
    f <- tempfile()
    on.exit(unlink(f))
    res <- fetch_to(paste0("https://", server, path), f, name, "mastodon")
    if (!res$ok) return(NULL)
    tryCatch(read_json_file(f), error = function(e) NULL)
  }
  x <- get("/api/v2/instance", "instance")
  if (is.null(x)) gly_stop("the server ", server, " did not answer (or it is not a Mastodon server).")
  out <- list(title = j_s(x, "title"), version = j_s(x, "version"), domain = j_s(x, "domain"),
              users = as.numeric(j_s(x, "usage", "users", "active_month")))
  if (trends) out$trends <- vapply(get("/api/v1/trends/tags?limit=20", "trends"), function(t) paste0("#", j_s(t, "name")), "")
  if (activity) {
    a <- get("/api/v1/instance/activity", "activity")
    num <- function(k) vapply(a, function(w) as.numeric(j_s(w, k)), 0)
    out$activity <- if (!is.null(a)) data.frame(posts = num("statuses"), logins = num("logins"), registrations = num("registrations"))
  }
  out
}

#' One row per account
#'
#' From a table of posts: what each account did and what it received.
#'
#' @param data A table of posts returned by [gleanly()].
#' @return A data frame with \code{author}, \code{nposts}, \code{replies_sent},
#'   \code{reposts_made}, \code{likes_received}, \code{reposts_received},
#'   \code{replies_received}, \code{first_post} and \code{last_post}.
#' @export
#' @examples
#' d <- data.frame(author = c("a", "a"), replyto = c("", "x"), likes = c(1, 2),
#'   date = as.POSIXct(c("2026-01-01", "2026-01-02"), tz = "UTC"))
#' gly_attributes(d)
gly_attributes <- function(data) {
  if (!"author" %in% names(data)) gly_stop("gly_attributes needs a table of posts with a column author.")
  d <- data[!is.na(data$author) & data$author != "", , drop = FALSE]
  g <- factor(d$author, levels = sort(unique(d$author), method = "radix"))
  total <- function(x) as.vector(tapply(x, g, sum, na.rm = TRUE))
  out <- data.frame(author = levels(g), nposts = as.vector(table(g)),
    replies_sent = total(if ("replyto" %in% names(d)) d$replyto != "" else rep(0, nrow(d))),
    reposts_made = total(if ("repost_of" %in% names(d)) d$repost_of != "" else rep(0, nrow(d))),
    stringsAsFactors = FALSE)
  for (v in c("likes", "reposts", "replies")) if (v %in% names(d)) out[[paste0(v, "_received")]] <- total(d[[v]])
  if ("date" %in% names(d) && inherits(d$date, "POSIXct")) {
    ends <- function(f) .POSIXct(as.vector(tapply(as.numeric(d$date), g, function(x) if (all(is.na(x))) NA else f(x, na.rm = TRUE))), tz = "UTC")
    out$first_post <- ends(min); out$last_post <- ends(max)
  }
  out
}
