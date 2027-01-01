key_names_plain <- c("bluesky_handle", "mastodon_server", "sec_contact")
key_names_secret <- c("bluesky_app_password", "mastodon_token", "youtube", "github", "stackexchange",
  "datagov", "manifesto", "courtlistener", "openalex", "mediacloud")

# the keys file: the one that was named, else keys.txt in the folder R gives the package
key_path <- function(keyfile = NULL) {
  p <- keyfile %||% getOption("gleanly.config") %||% Sys.getenv("GLEANLY_CONFIG")
  if (!nzchar(p)) p <- file.path(tools::R_user_dir("gleanly", "config"), "keys.txt")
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

# Up to 1.0.1, R read the keys file of the Stata package. Says so, once a session, to who has that file and none
# for R yet. The old file is only looked for, never opened.
note_old_keys <- function(path) {
  if (isTRUE(gly_env$old_keys_noted) || file.exists(path)) return(invisible())
  own <- file.path(tools::R_user_dir("gleanly", "config"), "keys.txt")
  home <- Sys.getenv(if (.Platform$OS.type == "windows") "USERPROFILE" else "HOME")
  if (path == own && file.exists(file.path(home, ".gleanly", "keys.txt"))) {
    gly_env$old_keys_noted <- TRUE
    gly_say("gleanly now keeps R's keys in its own file. Your old ~/.gleanly/keys.txt is not read: ",
            "run gly_keys() and enter your keys there.")
  }
  invisible()
}

# a key or login: set for the session, else the environment (GLEANLY_NAME), else the keys file
get_key <- function(name, keyfile = NULL) {
  set <- gly_env[[paste0("key_", name)]]
  if (nz(set)) return(set)
  v <- Sys.getenv(paste0("GLEANLY_", toupper(name)))
  if (nzchar(v)) return(v)
  path <- key_path(keyfile)
  note_old_keys(path)
  read_key_file(path, name)
}

key_template <- c(
  "# Keys and logins of gleanly. Keep this file to yourself; see ?gly_keys.",
  "# Put the value after the = sign and save. Leave empty what you do not use.", "",
  "# Bluesky: Settings, Privacy and security, App passwords (never your own password)",
  "bluesky_handle =", "bluesky_app_password =", "",
  "# Mastodon: Preferences, Development, New application (scope read)", "mastodon_server =", "mastodon_token =", "",
  "# YouTube: console.cloud.google.com, YouTube Data API v3, Create credentials, API key", "youtube =", "",
 
  "# Optional, for higher limits. GitHub: a token without scopes; Stack Exchange: stackapps.com; OpenAlex",
  "github =", "stackexchange =", "openalex =", "",
  "# US Congressional Record and regulations.gov: api.data.gov/signup", "datagov =", "",
 
  "# Manifesto Project: manifesto-project.wzb.eu, account, API key", "manifesto =", "",
  "# CourtListener: courtlistener.com, account, API token", "courtlistener =", "",
  "# Media Cloud: search.mediacloud.org, account, API key", "mediacloud =", "",
  "# SEC filings: no key, but the SEC wants to know who asks: your name and e-mail", "sec_contact =")

#' Keys and logins
#'
#' Makes the keys file if it is not there (readable by you only), opens it for
#' editing and says by name, never by value, what is filled in. By default the
#' file is `keys.txt` in `tools::R_user_dir("gleanly", "config")`; the Stata
#' package has its own. Another file is named with `keyfile`,
#' `options(gleanly.config = )` or the environment variable `GLEANLY_CONFIG`.
#' A single value can also be given in the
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
      if (basename(dir) == "gleanly") Sys.chmod(dir, "700")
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

# >>> keys help: generated by website/helpfiles.py, do not edit
#' @section Bluesky:
#' Only for search, hashtag and home. Accounts, threads and lists need nothing. A Bluesky account. gleanly needs your handle and an app password, never your main password.
#'
#' 1. Sign in at bsky.app. If you have no account, choose Create account on the same page and follow the screens.
#' 2. Open Settings, then Privacy and Security, then App passwords.
#' 3. Choose Add App Password. Give it a name such as gleanly. Leave access to direct messages switched off.
#' 4. Choose Next and copy the password (it looks like xxxx-xxxx-xxxx-xxxx). It is shown only once. Then choose Done.
#' 5. Note your handle too, such as yourname.bsky.social (without the @@).
#' 6. Run `gly_keys()`, paste each value after `bluesky_handle =` and `bluesky_app_password =`, save the file, and run `gly_keys()` again: it must name `bluesky_handle` and `bluesky_app_password`.
#'
#' * *Cost:* We saw no fee.
#' * *Limits:* 3,000 requests per 5 minutes; at most 30 sign-ins per 5 minutes and 300 per day.
#' * *If it leaks:* Delete the app password on the same settings page and make a new one.
#' * *Rules:* Bluesky's developer guidelines forbid spam and ask you to delete a person's content when they ask.
#'
#' If it does not work:
#'
#' * *The sign-in fails:* Check that the handle has no @@ and that you used the app password, not your own password.
#' * *Sign-in fails after many tries:* You reached the sign-in limit. Wait and try again.
#'
#' Checked 29 December 2026: <https://bsky.app/settings/app-passwords> <https://bsky.network/docs/developer-guidelines>
#'
#' @section Mastodon:
#' Only for your home timeline and for servers that ask. An account on any Mastodon server. gleanly needs the server's name and an access token that can only read.
#'
#' 1. Sign in on the website of your own server (for example mastodon.social).
#' 2. Open Preferences, then Development.
#' 3. Choose New application. As the name write gleanly.
#' 4. Under Scopes, leave only read ticked. Leave the redirect address as it is.
#' 5. Choose Submit, then open the application by its name.
#' 6. Copy the value next to Your access token. Also note the server's name, such as mastodon.social.
#' 7. Run `gly_keys()`, paste each value after `mastodon_server =` and `mastodon_token =`, save the file, and run `gly_keys()` again: it must name `mastodon_server` and `mastodon_token`.
#'
#' * *Cost:* We saw no fee; rules for joining differ between servers.
#' * *Limits:* By default 300 requests per 5 minutes.
#' * *If it leaks:* Use Regenerate access token on the application's page.
#' * *Rules:* Every server has its own rules. Read them before you collect.
#'
#' If it does not work:
#'
#' * *401 or not authorised:* The token is wrong, or it belongs to another server than the one in mastodon_server.
#' * *429 or too many requests:* Wait a few minutes.
#'
#' Checked 29 December 2026: <https://docs.joinmastodon.org/api/rate-limits/>
#'
#' @section YouTube:
#' Required (free). A Google account. The key is made in the Google Cloud console and is free within a daily allowance.
#'
#' 1. Go to console.cloud.google.com and sign in with your Google account.
#' 2. Create a project: open the project menu at the top of the page, choose New project, name it gleanly, and create it. Make sure it is selected afterwards.
#' 3. Open the API Library (search for it in the bar at the top), search for YouTube Data API v3, open it and choose Enable.
#' 4. Open the Credentials page (under APIs and services).
#' 5. Choose Create credentials, then API key.
#' 6. Restrict the key: under API restrictions choose Restrict key, tick YouTube Data API v3, then create or save. Do not add an application restriction unless your internet address never changes.
#' 7. Copy the key.
#' 8. Run `gly_keys()`, paste each value after `youtube =`, save the file, and run `gly_keys()` again: it must name `youtube`.
#'
#' * *Cost:* Free within the daily allowance.
#' * *Limits:* 10,000 units per day; reading one page of comments costs about 1 unit. The count starts again at midnight Pacific Time.
#' * *Keeping data:* YouTube's developer policies allow storing this data for at most 30 days. After that, delete it or collect it again.
#' * *Text analysis:* The policies also restrict deriving new measures from this data, which text analysis does. For a study, apply to the research programme first.
#' * *Researchers:* Staff of accredited non-profit institutions can apply to the YouTube Researcher Program.
#'
#' If it does not work:
#'
#' * *The key is refused:* Check that YouTube Data API v3 is enabled for the same project, and that the key's restriction includes it.
#' * *quotaExceeded:* The daily allowance is used up. Try again the next day.
#' * *commentsDisabled:* The video has comments switched off. Choose another video.
#'
#' Checked 29 December 2026: <https://developers.google.com/youtube/v3/getting-started> <https://developers.google.com/youtube/terms/developer-policies> <https://research.youtube/>
#'
#' @section GitHub:
#' Optional, for a higher limit. A GitHub account. The token is optional; it raises your limit. It needs no permissions at all.
#'
#' 1. Sign in at github.com and make sure your e-mail address is verified.
#' 2. Click your picture at the top right, choose Settings, then Developer settings (at the bottom of the menu on the left).
#' 3. Choose Personal access tokens, then Tokens (classic).
#' 4. Choose Generate new token, then Generate new token (classic).
#' 5. Write gleanly as the note, pick an expiry date, and tick no boxes (no scopes).
#' 6. Choose Generate token and copy it. It is shown only once.
#' 7. Run `gly_keys()`, paste each value after `github =`, save the file, and run `gly_keys()` again: it must name `github`.
#'
#' * *Cost:* We saw no fee.
#' * *Limits:* 5,000 requests per hour with a token, 60 without. Search is stricter.
#' * *Expiry:* The date you chose. Tokens not used for a year are removed.
#'
#' If it does not work:
#'
#' * *401:* The token is wrong or has expired. Make a new one.
#' * *403 or 429:* The hourly limit is used up. Wait.
#'
#' Checked 29 December 2026: <https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens> <https://docs.github.com/en/rest/using-the-rest-api/rate-limits-for-the-rest-api>
#'
#' @section Stack Exchange:
#' Optional, raises the daily limit. A Stack Exchange account. The key is optional; it raises the daily limit.
#'
#' 1. Go to stackapps.com and sign up or log in.
#' 2. Register an application (stackapps.com/apps/oauth/register). Describe it as collecting public posts for research.
#' 3. Open the application you registered, choose Generate API Key and set an expiry date.
#' 4. Copy the key at once; it is not shown again.
#' 5. Run `gly_keys()`, paste each value after `stackexchange =`, save the file, and run `gly_keys()` again: it must name `stackexchange`.
#'
#' * *Cost:* We saw no fee.
#' * *Limits:* 10,000 requests per day with a key.
#' * *Expiry:* The date you chose.
#' * *Attribution:* Credit Stack Exchange visibly. Posts carry a Creative Commons licence (CC BY-SA).
#'
#' If it does not work:
#'
#' * *bad_parameter:* The key or the name in site() is wrong.
#' * *throttle_violation:* Too many requests. Wait.
#'
#' Checked 29 December 2026: <https://stackapps.com/help/api-authentication> <https://api.stackexchange.com/docs/throttle> <https://stackoverflow.com/legal/api-terms-of-use>
#'
#' @section US Congressional Record and regulations.gov:
#' Required (free). An e-mail address. One key serves both the US Congressional Record and regulations.gov.
#'
#' 1. Go to api.data.gov/signup.
#' 2. Fill in the form with your name and e-mail address and send it.
#' 3. Copy the key of 40 characters that you receive. If the e-mail asks you to confirm your address, do it.
#' 4. Run `gly_keys()`, paste each value after `datagov =`, save the file, and run `gly_keys()` again: it must name `datagov`.
#'
#' * *Cost:* We saw no fee.
#' * *Limits:* 1,000 requests per hour by default.
#'
#' If it does not work:
#'
#' * *API_KEY_INVALID or MISSING:* Copy the key again.
#' * *API_KEY_UNVERIFIED:* Click the link in the e-mail.
#' * *OVER_RATE_LIMIT:* Wait an hour.
#'
#' Checked 29 December 2026: <https://api.data.gov/signup/> <https://api.data.gov/docs/developer-manual/>
#'
#' @section Manifesto Project:
#' Required (free account). A free account of the Manifesto Project.
#'
#' 1. Note: on the date above the website said it was unavailable for security reasons, so new accounts could not be made.
#' 2. When it is back: go to manifesto-project.wzb.eu and register an account, confirming your e-mail address.
#' 3. Sign in, open your profile (account page), and create or download your API key.
#' 4. Copy the key.
#' 5. Run `gly_keys()`, paste each value after `manifesto =`, save the file, and run `gly_keys()` again: it must name `manifesto`.
#'
#' * *Cost:* We saw no fee for academic use; check the terms.
#' * *Citation:* Cite the corpus and its version.
#'
#' If it does not work:
#'
#' * *No answer from the server:* The website may still be unavailable. Data requests: manifesto-communication at wzb.eu.
#'
#' Checked 29 December 2026: <https://manifesto-project.wzb.eu/>
#'
#' @section Media Cloud:
#' Required (free account). A free Media Cloud account.
#'
#' 1. Go to search.mediacloud.org/sign-up.
#' 2. Fill in your first and last name, your e-mail address, a password of your own (twice) and a few words on why you want to use Media Cloud.
#' 3. Read the terms of use, tick I accept the terms of use, and choose Sign up.
#' 4. Open the e-mail Media Cloud sends and confirm your account.
#' 5. Sign in (Login, top right), open your account page and copy your API key. We did not see the page behind the login, so its labels may differ.
#' 6. Run `gly_keys()`, paste each value after `mediacloud =`, save the file, and run `gly_keys()` again: it must name `mediacloud`.
#'
#' * *Cost:* Free; paid plans only for more than the weekly allowance.
#' * *Limits:* 4,000 requests a week; some are limited to 2 a minute.
#' * *If it leaks:* Write to support@@mediacloud.org.
#' * *Rules:* Do not share or sell the key. Research, non-profit and journalistic use.
#'
#' If it does not work:
#'
#' * *401 or 403:* The key is wrong, or the account is not confirmed yet.
#' * *429:* You reached a limit. Wait.
#'
#' Checked 29 December 2026: <https://search.mediacloud.org/sign-up> <https://www.mediacloud.org/legal/media-cloud-terms-of-use> <https://www.mediacloud.org/documentation/faqs>
#'
#' @section OpenAlex:
#' Optional. A free OpenAlex account. The key is optional but recommended: without one, little can be fetched per day.
#'
#' 1. Go to openalex.org and sign up with your e-mail address or ORCID.
#' 2. Open the e-mail OpenAlex sends and click the confirmation link. The key does not work before this.
#' 3. On openalex.org open Settings, then API key, and choose Copy.
#' 4. Run `gly_keys()`, paste each value after `openalex =`, save the file, and run `gly_keys()` again: it must name `openalex`.
#'
#' * *Cost:* Free, with a daily allowance.
#' * *Limits:* Without a key the daily allowance is about a tenth of that with a free key.
#' * *Rules:* The metadata are free to reuse (CC0). Do not open several accounts to get a larger allowance.
#' * *If it leaks:* Choose Rotate on the same page.
#'
#' If it does not work:
#'
#' * *401:* The key is wrong or missing.
#' * *403 key_not_activated:* Click the link in the confirmation e-mail.
#' * *429:* Allowance or speed exceeded. Wait.
#'
#' Checked 29 December 2026: <https://developers.openalex.org/api-reference/authentication> <https://developers.openalex.org/api-reference/errors>
#'
#' @section SEC filings:
#' Required: not a key, but your name and email address. No key and no account. The SEC requires that every program says who is asking.
#'
#' 1. Decide on the line to send: your name and your e-mail address, for example Jane Smith jane.smith@@example.org (use your own).
#' 2. Run `gly_keys()`, paste each value after `sec_contact =`, save the file, and run `gly_keys()` again: it must name `sec_contact`.
#'
#' * *Cost:* Free.
#' * *Limits:* At most 10 requests per second.
#' * *What is sent:* The line goes to sec.gov only, with each request.
#'
#' If it does not work:
#'
#' * *Undeclared Automated Tool:* The line is missing or has no e-mail address.
#' * *Access Denied:* Write to webmaster@@sec.gov with the message and your internet address.
#'
#' Checked 29 December 2026: <https://www.sec.gov/search-filings/edgar-search-assistance/accessing-edgar-data>
#'
#' @section CourtListener:
#' Required (free account). A free CourtListener account.
#'
#' 1. Go to courtlistener.com, choose Sign in / Register and make an account. Confirm your e-mail address.
#' 2. While signed in, open courtlistener.com/profile/api-token/.
#' 3. Copy the token.
#' 4. Run `gly_keys()`, paste each value after `courtlistener =`, save the file, and run `gly_keys()` again: it must name `courtlistener`.
#'
#' * *Cost:* Free within the limits.
#' * *Limits:* 5 requests per minute, 50 per hour and 125 per day.
#' * *If it leaks:* Reset it in your profile.
#' * *Rules:* One account per person, project or organisation.
#'
#' If it does not work:
#'
#' * *Throttled:* You reached a limit. Wait.
#' * *Not authorised:* Copy the token again.
#'
#' Checked 29 December 2026: <https://wiki.free.law/c/courtlistener/help/api/rest/v4/overview>
#'
#' @name gly_keys
#' @rdname gly_keys
NULL
# <<< keys help
