# where a key may be sent, and how. A key goes to the service it belongs to and nowhere else.
key_homes <- list(
  datagov = c("https://api.govinfo.gov/", "https://api.regulations.gov/"),
  manifesto = "https://manifesto-project.wzb.eu/",
  courtlistener = "https://www.courtlistener.com/",
  github = "https://api.github.com/",
  openalex = "https://api.openalex.org/",
  mediacloud = "https://search.mediacloud.org/",
  sec = c("https://data.sec.gov/", "https://www.sec.gov/"),
  youtube = "https://www.googleapis.com/",
  stackexchange = "https://api.stackexchange.com/")

user_agent <- function() {
  contact <- Sys.getenv("GLEANLY_CONTACT")
  paste0("gleanly (R; research", if (nzchar(contact)) paste0("; ", contact), ")")
}

host_of <- function(url) sub("^[a-z]+://([^/:?#]*).*$", "\\1", url)

# one request. Returns list(ok, status, body (raw), headers (character)). Errors never show an address: it can hold a key.
http_once <- function(url, headers = character(), post = NULL, secret = FALSE, agent = user_agent()) {
  h <- curl::new_handle()
  curl::handle_setopt(h, useragent = agent, timeout = 90, followlocation = !secret, accept_encoding = "")
  if (!is.null(post)) {
    curl::handle_setopt(h, post = TRUE, postfields = post)
    headers <- c(headers, "Content-Type" = "application/json")
  }
  if (length(headers)) curl::handle_setheaders(h, .list = as.list(headers))
  res <- tryCatch(curl::curl_fetch_memory(url, handle = h), error = function(e) NULL)
  if (is.null(res)) return(list(ok = FALSE, status = 0L, body = raw(), headers = character()))
  list(ok = res$status_code >= 200 && res$status_code < 300, status = res$status_code, body = res$content,
       headers = curl::parse_headers(res$headers))
}

# The request with a key added where its service wants it, or a refusal
with_key <- function(url, service, key) {
  headers <- character()
  agent <- user_agent()
  if (grepl("[\r\n\"]", key)) gly_stop("the key is not one line of text")
  home <- key_homes[[service]]
  local <- startsWith(url, "http://127.0.0.1:")
  if (!local && !is.null(home) && !any(startsWith(url, home)))
    gly_stop("the ", service, " key is only sent to ", home[1])
  add <- function(u, q) paste0(u, if (grepl("?", u, fixed = TRUE)) "&" else "?", q)
  if (service %in% c("datagov", "manifesto", "openalex")) url <- add(url, paste0("api_key=", url_enc(key)))
  if (service == "stackexchange") url <- add(url, paste0("key=", url_enc(key)))
  if (service %in% c("courtlistener", "mediacloud")) headers["Authorization"] <- paste("Token", key)
  if (service %in% c("github", "bearer")) headers["Authorization"] <- paste("Bearer", key)
  if (service == "youtube") headers["x-goog-api-key"] <- key
  if (service == "sec") agent <- paste("gleanly", key)
  list(url = url, headers = headers, agent = agent)
}

mock_dir <- function() getOption("gleanly.mock")

# A collection kept in a folder keeps every answer until it is complete (gly_env$cache), so that resume can carry
# on after a break without asking again. The file name comes from the address, which never holds a key.
cache_file <- function(url, post = NULL) {
  if (is.null(gly_env$cache)) return(NULL)
  f <- tempfile(); on.exit(unlink(f))
  writeBin(charToRaw(enc2utf8(paste0(url, "\n", paste(post, collapse = "")))), f)
  file.path(gly_env$cache, unname(tools::md5sum(f)))
}

# The answer number n of a collection, written to the file dest. With options(gleanly.mock = folder) it is read from
# <folder>/<platform>_<n>.json (and .hdr) and nothing is sent: that is how the tests run.
# Returns list(ok, status, headers)
fetch_to <- function(url, dest, n, platform, service = "", key = "", post = NULL, tries = 4) {
  gly_env$urls[[as.character(n)]] <- url
  mock <- mock_dir()
  if (!is.null(mock)) {
    f <- file.path(mock, sprintf("%s_%s.json", platform, n))
    hdr <- file.path(mock, sprintf("%s_%s.hdr", platform, n))
    if (!file.exists(f)) return(list(ok = FALSE, status = 404L, headers = character()))
    file.copy(f, dest, overwrite = TRUE)
    return(list(ok = TRUE, status = 200L, headers = if (file.exists(hdr)) readLines(hdr, warn = FALSE) else character()))
  }
  req <- list(url = url, headers = c(Accept = "application/json"), agent = user_agent())
  if (identical(platform, "github")) req$headers <- c(Accept = "application/vnd.github+json")
  secret <- FALSE
  if (nzchar(key)) {
    k <- with_key(url, service, key)
    req$url <- k$url
    req$headers <- c(req$headers, k$headers)
    req$agent <- k$agent
    secret <- TRUE
  }
  for (try in seq_len(tries)) {
    res <- http_once(req$url, req$headers, post = post, secret = secret, agent = req$agent)
    # worth another try: no connection, "too many requests", trouble at the server
    if (res$ok || !(res$status == 0 || res$status == 429 || res$status >= 500) || try == tries) break
    gly_alive(platform, paste0("no answer yet; waiting ", 5 * 4^(try - 1), " s, then attempt ", try + 1, " of ", tries))
    Sys.sleep(5 * 4^(try - 1))
  }
  if (res$ok) writeBin(res$body, dest)
  list(ok = res$ok, status = res$status, headers = res$headers)
}

# The platforms say in the headers how many requests are left and when the count starts again: wait before they refuse
pace <- function(headers, platform) {
  if (!length(headers)) return(invisible(0))
  remaining <- reset <- retryafter <- nowclock <- NULL
  is429 <- FALSE
  for (line in tolower(trimws(gsub("\r", "", headers)))) {
    if (startsWith(line, "http/")) { remaining <- reset <- retryafter <- NULL; is429 <- grepl(" 429", line) }
    if (length(m <- re_first("^(x-)?ratelimit-remaining: *([0-9]+)", line))) remaining <- as.numeric(m[3])
    if (length(m <- re_first("^(x-)?ratelimit-reset: *([^ ]+)", line))) reset <- m[3]
    if (length(m <- re_first("^retry-after: *([0-9]+)", line))) retryafter <- as.numeric(m[2])
    if (length(m <- re_first("^date: *[a-z]+, *([0-9]+) ([a-z]+) ([0-9]+) ([0-9:]+)", line)))
      nowclock <- as.numeric(as.POSIXct(sprintf("%s-%02d-%02d %s", m[4], match(substr(m[3], 1, 3), tolower(month.abb)),
                                                as.integer(m[2]), m[5]), tz = "UTC"))
  }
  low <- !is.null(remaining) && remaining <= 1
  if (!low && !is429) return(invisible(0))
  wait <- retryafter %||% 5
  if (!is.null(reset)) {
    rs <- NA_real_
    if (grepl("t", reset) && grepl("-", reset)) rs <- as.numeric(utc_time(toupper(reset)))
    else {
      rv <- suppressWarnings(as.numeric(reset))
      if (!is.na(rv)) rs <- if (rv > 1e9) rv else -rv
    }
    if (!is.na(rs) && rs < 0) wait <- -rs
    else if (!is.na(rs) && !is.null(nowclock)) wait <- rs - nowclock
    if (!is.null(retryafter)) wait <- max(wait, retryafter)
  }
  if (wait <= 0) return(invisible(0))
  wait <- min(max(ceiling(wait) + 1, 1), 900)
  gly_say("(rate limit on ", platform, ": ", if (is.null(remaining)) "the platform asks to wait" else paste(remaining, "requests left"),
          "; waiting ", wait, " seconds)")
  Sys.sleep(wait)
  invisible(wait)
}

# Bluesky: a session made from the handle and an app password, kept in memory only, renewed after 90 minutes
bluesky_session <- function(keyfile = NULL, required = FALSE) {
  if (nz(gly_env$bsky_jwt) && now_seconds() - gly_env$bsky_time < 90 * 60) return(gly_env$bsky_jwt)
  gly_env$bsky_jwt <- NULL
  if (!is.null(mock_dir())) {
    f <- file.path(mock_dir(), "bluesky_login.json")
    if (file.exists(f)) {
      gly_env$bsky_jwt <- jsonlite::fromJSON(f)$accessJwt
      gly_env$bsky_time <- now_seconds()
    }
  } else {
    handle <- get_key("bluesky_handle", keyfile)
    password <- get_key("bluesky_app_password", keyfile)
    if (nzchar(handle) && nzchar(password)) {
      body <- jsonlite::toJSON(list(identifier = handle, password = password), auto_unbox = TRUE)
      res <- http_once("https://bsky.social/xrpc/com.atproto.server.createSession", post = as.character(body), secret = TRUE)
      if (!res$ok) gly_stop("the Bluesky login failed. Check the handle and the app password.")
      gly_env$bsky_jwt <- jsonlite::fromJSON(rawToChar(res$body))$accessJwt
      gly_env$bsky_time <- now_seconds()
    }
  }
  if (required && !nz(gly_env$bsky_jwt))
    gly_stop("this needs your Bluesky login: put your handle and an app password into the keys file (gly_keys()).")
  gly_env$bsky_jwt
}

#' Forget the Bluesky session
#'
#' gleanly logs in at Bluesky by itself when a collection needs it, with the
#' handle and app password of the keys file (see [gly_keys()]). This removes the
#' session from memory.
#'
#' @return `NULL`, invisibly.
#' @export
#' @examples
#' gly_logout()
gly_logout <- function() {
  gly_env$bsky_jwt <- NULL
  gly_env$bsky_time <- NULL
  invisible(NULL)
}
