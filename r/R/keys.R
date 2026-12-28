key_names_plain <- c("bluesky_handle", "mastodon_server", "sec_contact")
key_names_secret <- c("bluesky_app_password", "mastodon_token", "youtube", "tmdb", "github", "stackexchange",
  "datagov", "guardian", "nyt", "manifesto", "courtlistener", "openalex")

home_dir <- function() {
  h <- Sys.getenv(if (.Platform$OS.type == "windows") "USERPROFILE" else "HOME")
  gsub("\\\\", "/", h)
}

key_path <- function(keyfile = NULL) {
  p <- keyfile %||% getOption("gleanly.config") %||% Sys.getenv("GLEANLY_CONFIG")
  if (!nzchar(p)) p <- file.path(home_dir(), ".gleanly", "keys.txt")
  p
}

# one value from a file of "name = value" lines; a file that others can read is refused (macOS, Linux)
read_key_file <- function(path, key) {
  if (!file.exists(path)) return("")
  value <- ""
  for (line in readLines(path, warn = FALSE, encoding = "UTF-8")) {
    at <- regexpr("=", line, fixed = TRUE)
    if (at < 1 || startsWith(trimws(line), "#")) next
    if (tolower(trimws(substr(line, 1, at - 1))) != key) next
    v <- trimws(substr(line, at + 1, nchar(line)))
    if (nchar(v) > 1 && substr(v, 1, 1) == substr(v, nchar(v), nchar(v)) && substr(v, 1, 1) %in% c("\"", "'"))
      v <- substr(v, 2, nchar(v) - 1)
    value <- v
  }
  if (nzchar(value) && .Platform$OS.type != "windows") {
    mode <- as.integer(file.info(path)$mode)
    if (bitwAnd(mode, strtoi("077", 8L)) != 0)
      gly_stop("the keys file ", path, " can be read by other users. Run Sys.chmod(\"", path, "\", \"600\") and try again.")
  }
  value
}

# a key or login: set for the session, else the environment (GLEANLY_NAME), else the keys file
get_key <- function(name, keyfile = NULL) {
  set <- gly_env[[paste0("key_", name)]]
  if (nz(set)) return(set)
  v <- Sys.getenv(paste0("GLEANLY_", toupper(name)))
  if (nzchar(v)) return(v)
  read_key_file(key_path(keyfile), name)
}

key_template <- c(
  "# Keys and logins of gleanly. Keep this file to yourself; see ?gly_keys.",
  "# Put the value after the = sign and save. Leave empty what you do not use.", "",
  "# Bluesky: Settings, Privacy and security, App passwords (never your own password)",
  "bluesky_handle =", "bluesky_app_password =", "",
  "# Mastodon: Preferences, Development, New application (scope read)", "mastodon_server =", "mastodon_token =", "",
  "# YouTube: console.cloud.google.com, YouTube Data API v3, Create credentials, API key", "youtube =", "",
  "# TMDB: themoviedb.org, account settings, API", "tmdb =", "",
  "# Optional, for higher limits. GitHub: a token without scopes; Stack Exchange: stackapps.com; OpenAlex",
  "github =", "stackexchange =", "openalex =", "",
  "# US Congressional Record and regulations.gov: api.data.gov/signup", "datagov =", "",
  "# The Guardian: open-platform.theguardian.com", "guardian =", "", "# New York Times: developer.nytimes.com", "nyt =", "",
  "# Manifesto Project: manifesto-project.wzb.eu, account, API key", "manifesto =", "",
  "# CourtListener: courtlistener.com, account, API token", "courtlistener =", "",
  "# SEC filings: no key, but the SEC wants to know who asks: your name and e-mail", "sec_contact =")

#' Keys and logins
#'
#' Makes the keys file if it is not there (readable by you only), opens it for
#' editing and says by name, never by value, what is filled in. The file is the
#' one the Stata package uses, by default `~/.gleanly/keys.txt`. Another file
#' is named with `keyfile`, `options(gleanly.config = )` or the environment
#' variable `GLEANLY_CONFIG`. A single value can also be given in the
#' environment variable `GLEANLY_` followed by its name in capitals.
#'
#' @param keyfile Path of the keys file, if not the default.
#' @param edit Open the file in an editor.
#' @return Invisibly, a list with `path` and `filled` (the names filled in).
#' @export
#' @examples
#' f <- file.path(tempdir(), "keys.txt")
#' gly_keys(f, edit = FALSE)
gly_keys <- function(keyfile = NULL, edit = interactive()) {
  path <- key_path(keyfile)
  if (!file.exists(path)) {
    dir <- dirname(path)
    if (!dir.exists(dir)) {
      dir.create(dir, recursive = TRUE)
      if (basename(dir) == ".gleanly") Sys.chmod(dir, "700")
    }
    file.create(path)
    Sys.chmod(path, "600")
    writeLines(key_template, path)
    Sys.chmod(path, "600")
  }
  if (edit) utils::file.edit(path)
  filled <- character()
  for (line in readLines(path, warn = FALSE)) {
    at <- regexpr("=", line, fixed = TRUE)
    if (at > 1 && !startsWith(trimws(line), "#") && nzchar(trimws(substr(line, at + 1, nchar(line)))))
      filled <- c(filled, trimws(substr(line, 1, at - 1)))
  }
  gly_say("keys file: ", path, "\nfilled in: ", if (length(filled)) paste(filled, collapse = " ") else "nothing yet")
  invisible(list(path = path, filled = filled))
}
