# Project Gutenberg books and web pages (stata/_gly_web.ado does the same).
# Books: the catalog and the texts come from a mirror of Project Gutenberg, the way its robot access policy asks
# programs to fetch them (not from www.gutenberg.org). Pages: only the addresses given, robots.txt obeyed, no links followed.

gutenberg_home <- "https://gutenberg.pglaf.org/cache/epub"

# one request without following redirects. With options(gleanly.mock = folder) the answer is read from
# <folder>/<platform>_<n>.json and .hdr. Returns list(status, type, location, body); status 0: no complete answer
web_get <- function(s, url, accept, max_bytes = 20e6, seconds = 120) {
  s$n <- s$n + 1L
  gly_env$urls[[as.character(s$n)]] <- url
  gly_alive(s$platform, "fetching ...")
  kept <- cache_file(url, accept)
  if (!is.null(kept) && file.exists(kept)) return(readRDS(kept))
  mock <- mock_dir()
  if (!is.null(mock)) {
    f <- file.path(mock, sprintf("%s_%s.json", s$platform, s$n))
    h <- file.path(mock, sprintf("%s_%s.hdr", s$platform, s$n))
    if (!file.exists(f)) return(list(status = 0L, type = "", location = "", body = raw()))
    head <- if (file.exists(h)) sub("\r$", "", readLines(h, warn = FALSE)) else
      c("HTTP/1.1 200 OK", paste0("Content-Type: ", if (grepl("text/html", accept)) "text/html" else "text/plain"))
    body <- readBin(f, "raw", file.size(f))
  } else {
    h <- curl::new_handle()
    # a generic name: no name, address or e-mail of whoever runs it
    curl::handle_setopt(h, useragent = "gleanly (R; research)", followlocation = FALSE, timeout = seconds,
                        maxfilesize = max_bytes, accept_encoding = "")
    curl::handle_setheaders(h, Accept = accept)
    res <- tryCatch(curl::curl_fetch_memory(url, handle = h), error = function(e) NULL)
    if (is.null(res) || length(res$content) > max_bytes) return(list(status = 0L, type = "", location = "", body = raw()))
    head <- curl::parse_headers(res$headers)
    body <- res$content
  }
  status <- 0L; type <- location <- ""
  for (line in trimws(head)) {
    low <- tolower(line)
    if (startsWith(low, "http/")) { status <- as.integer(strsplit(line, " +")[[1]][2]); type <- location <- "" }
    else if (startsWith(low, "content-type:")) type <- trimws(substring(line, 14))
    else if (startsWith(low, "location:")) location <- trimws(substring(line, 10))
  }
  out <- list(status = status, type = type, location = location, body = body)
  # only answers that will not change by asking again
  if (!is.null(kept) && (status >= 200 && status < 400 || status == 404)) saveRDS(out, kept)
  out
}

web_session <- function(platform, pause) {
  s <- new.env(parent = emptyenv())
  s$platform <- platform; s$pause <- pause; s$n <- 0L
  s$rules <- list(); s$met <- character(); s$shut <- character()
  s
}

# bytes as UTF-8 text, using the charset the server or the page names
web_text <- function(body, type = "") {
  if (!length(body)) return("")
  body <- body[body != as.raw(0)]
  x <- rawToChar(body)
  charset <- re_first("charset\\s*=\\s*[\"']?([A-Za-z0-9_:-]+)", type, ignore.case = TRUE)[2]
  if (is.null(charset) || is.na(charset))
    charset <- re_first("<meta[^>]{0,200}?charset\\s*=\\s*[\"']?([A-Za-z0-9_:-]+)", rawToChar(utils::head(body, 5000)),
                        ignore.case = TRUE, useBytes = TRUE)[2]
  charset <- if (is.null(charset) || is.na(charset)) "" else tolower(charset)
  if (charset %in% c("utf-8", "utf8") || (charset == "" && validUTF8(x))) {
    Encoding(x) <- "UTF-8"
    if (!validUTF8(x)) x <- iconv(x, "UTF-8", "UTF-8", sub = "?")
  } else {
    if (charset %in% c("", "iso-8859-1", "us-ascii")) charset <- "windows-1252"
    y <- tryCatch(iconv(x, charset, "UTF-8", sub = "?"), error = function(e) NA)
    x <- if (is.na(y)) iconv(x, "windows-1252", "UTF-8", sub = "?") else y
  }
  sub(paste0("^", intToUtf8(65279)), "", x)
}

# ---- Project Gutenberg

# the catalog of all books (the texts only), kept in the package's cache folder and fetched again after 7 days
gutenberg_catalog <- function(s) {
  if (!is.null(mock_dir())) path <- file.path(mock_dir(), "gutenberg_catalog.csv")
  else {
    folder <- tools::R_user_dir("gleanly", "cache")
    dir.create(folder, showWarnings = FALSE, recursive = TRUE)
    path <- file.path(folder, "pg_catalog.csv.gz")
    age <- if (file.exists(path)) as.numeric(difftime(Sys.time(), file.mtime(path), units = "days")) else Inf
    if (age >= 7) {
      gly_say("fetching the catalog of Project Gutenberg (about 6 MB, once a week) ...")
      # compressed, a quarter of the size; read.csv reads it as it is
      r <- web_get(s, paste0(gutenberg_home, "/feeds/pg_catalog.csv.gz"), "application/gzip", max_bytes = 2e8, seconds = 1800)
      if (r$status == 200) {
        writeBin(r$body, path)
        Sys.sleep(2)
      } else if (!is.finite(age))
        gly_stop("the catalog of Project Gutenberg could not be fetched from gutenberg.pglaf.org; try again later")
      else gly_say("(the catalog could not be fetched again; using the copy of ", floor(age), " days ago)")
    }
    # the mock answers are numbered from the first book
    s$fetched <- s$n; s$n <- 0L
  }
  d <- utils::read.csv(path, colClasses = "character", check.names = FALSE, na.strings = character(), encoding = "UTF-8")
  d <- d[d$Type == "Text", ]
  data.frame(id = d[["Text#"]], date = d$Issued, title = gsub("[\r\n]+", " ", d$Title), language = d$Language,
    author = d$Authors, subjects = d$Subjects, locc = d$LoCC, category = d$Bookshelves, stringsAsFactors = FALSE)
}

book_rows <- function(cat) {
  n <- nrow(cat)
  data.frame(platform = rep("gutenberg", n), id = cat$id, author = cat$author, name = rep("", n), date = cat$date,
    text = rep("", n), replyto = rep("", n), url = paste0(rep("https://www.gutenberg.org/ebooks/", n), cat$id),
    language = cat$language, party = rep("", n), title = cat$title, category = cat$category, subjects = cat$subjects,
    locc = cat$locc, rights = rep("", n), stringsAsFactors = FALSE)
}

# numbers from numbers or addresses of gutenberg.org
book_ids <- function(value) {
  words <- unlist(strsplit(trimws(format(value, scientific = FALSE, trim = TRUE)), "[ ,]+"))
  words <- words[nzchar(words)]
  pattern <- "^(?:(?i)https?://(?:www\\.)?gutenberg\\.org/(?:ebooks|cache/epub|files)/)?([0-9]{1,7})(?:[/.?#].*)?$"
  if (!length(words) || !all(grepl(pattern, words, perl = TRUE)) || any(grepl("^[0-9]+[/.?#]", words)))
    gly_stop("book takes numbers of Project Gutenberg books (such as 1342) or their addresses on gutenberg.org")
  unique(sub(pattern, "\\1", words, perl = TRUE))
}

# the text without the header and the licence of Project Gutenberg; NULL if their marks are not found
strip_book <- function(x) {
  x <- gsub("\r", "", x)
  start <- regexpr("(?m)^\\*\\*\\* ?START OF (?:THE|THIS) PROJECT GUTENBERG E(?:BOOK|TEXT)[^\n]*$", x, perl = TRUE)
  if (start < 0) return(NULL)
  line <- regmatches(x, start)
  head <- substr(x, 1, start - 1)
  body <- substring(x, start + nchar(line))
  # a long title can carry the end of that line onto the next ones
  if (!grepl("\\*\\*\\*\\s*$", line)) {
    for (i in 1:3) {
      nl <- regexpr("\n", substring(body, 2), fixed = TRUE)
      if (nl < 0) break
      line <- substr(body, 2, nl)
      body <- substring(body, nl + 1)
      if (grepl("***", line, fixed = TRUE)) break
    }
  }
  end <- regexpr("(?m)^\\*\\*\\* ?END OF (?:THE|THIS) PROJECT GUTENBERG E(?:BOOK|TEXT)", body, perl = TRUE)
  if (end < 0) return(NULL)
  body <- substr(body, 1, end - 1)
  # older files close with one more line of their own
  body <- sub("(?i)\n[ \t]*End of (?:the |this )?Project Gutenberg[^\n]*\\s*$", "", body, perl = TRUE)
  body <- gsub("^\n+|\\s+$", "", body)
  if (!nzchar(body)) return(NULL)
  list(text = body, copyrighted = grepl("copyrighted project gutenberg", head, ignore.case = TRUE))
}

gutenberg_collect <- function(what, value, limit, pause, language) {
  s <- web_session("gutenberg", pause)
  if (what == "book") {
    ids <- book_ids(value)
    if (length(ids) > 100) gly_stop("book: at most 100 books at a time; for more, Project Gutenberg asks that you mirror the collection")
  }
  cat <- gutenberg_catalog(s)
  if (what == "search") {
    hay <- tolower(paste(cat$title, cat$author))
    wanted <- rep(TRUE, nrow(cat))
    for (w in strsplit(tolower(paste(value, collapse = " ")), " +")[[1]]) wanted <- wanted & grepl(w, hay, fixed = TRUE)
    if (!is.null(language)) wanted <- wanted & grepl(paste0("; ", tolower(language), ";"), paste0("; ", cat$language, ";"), fixed = TRUE)
    cat <- cat[wanted, ]
    cat <- cat[order(as.numeric(cat$id)), ]
    gly_say("Project Gutenberg: ", nrow(cat), " books match; texts are fetched with book = number")
    d <- book_rows(utils::head(cat, limit))
  } else {
    rows <- list(); first <- TRUE
    for (id in ids) {
      one <- cat[cat$id == id, ]
      if (!nrow(one)) { gly_say("book ", id, ": not a text in the catalog of Project Gutenberg"); next }
      # Project Gutenberg asks programs to wait two seconds between files
      if (!first && is.null(mock_dir())) Sys.sleep(max(pause, 2))
      first <- FALSE
      r <- web_get(s, sprintf("%s/%s/pg%s.txt", gutenberg_home, id, id), "text/plain")
      if (r$status != 200) {
        gly_say("book ", id, ": no plain text could be fetched (status ", r$status, ")")
        if (r$status %in% c(403, 429, 503)) { gly_say("the server asks to stop; try again much later"); break }
        next
      }
      book <- strip_book(web_text(r$body, "charset=utf-8"))
      if (is.null(book)) { gly_say("book ", id, ": the start and end of the book were not found, so it is left out"); next }
      row <- book_rows(one[1, ])
      row$text <- book$text
      row$rights <- if (book$copyrighted) "copyrighted: see the licence on the page of the book" else "public domain in the USA"
      if (book$copyrighted) gly_say("book ", id, ": this book is under copyright (see the column rights)")
      rows[[length(rows) + 1]] <- row
    }
    if (!length(rows)) gly_stop("no book could be fetched")
    d <- bind_rows(rows)
  }
  gly_say("Project Gutenberg books are free of copyright in the USA; elsewhere, check the law of your country.")
  list(data = shape_web(d), requests = s$n + (s$fetched %||% 0L))
}

# the column types of the other sources
shape_web <- function(d) {
  n <- nrow(d)
  d$date <- utc_time(d$date)
  d$likes <- d$reposts <- d$replies <- d$rating <- rep(NA_real_, n)
  d$repost <- rep(FALSE, n)
  extra <- intersect(c("subjects", "locc", "rights", "status", "problem"), names(d))
  d <- d[c(doc_columns, "category", extra)]
  rownames(d) <- NULL
  d
}

# ---- addresses

# characters that do not belong in an address are percent-encoded
web_clean <- function(url) {
  url <- trimws(url)
  bad <- c("\t", "\n", "\r", " ", "\"", "\\", intToUtf8(96), "$", "<", ">", "{", "}", "|", "^")
  for (b in bad) url <- gsub(b, sprintf("%%%02X", utf8ToInt(b)), url, fixed = TRUE)
  url
}

# scheme, host and path; problem says why an address is refused. The fragment is dropped.
web_split <- function(url) {
  m <- re_first("^([a-zA-Z][a-zA-Z0-9+.-]*)://([^/?#]*)([^#]*)", url)
  if (is.null(m)) return(list(problem = "not an http or https address"))
  scheme <- tolower(m[2]); host <- tolower(m[3]); path <- m[4]
  if (!scheme %in% c("http", "https")) return(list(problem = "only http and https addresses are read"))
  if (grepl("@", host, fixed = TRUE)) return(list(problem = "an address with a user name or password is not read"))
  if (!nzchar(host)) return(list(problem = "the address names no site"))
  if (!startsWith(path, "/")) path <- paste0("/", path)
  list(problem = "", host = host, site = paste0(scheme, "://", host), path = path, url = paste0(scheme, "://", host, path))
}

# the address a redirect leads to; "" if it is not http or https
web_join <- function(base, to) {
  m <- re_first("^(https?://[^/?#]*)([^?#]*)", base)
  if (is.null(m) || !nzchar(to)) return("")
  to <- web_clean(to); site <- m[2]; path <- m[3]
  if (grepl("^[a-zA-Z][a-zA-Z0-9+.-]*:", to)) return(if (grepl("^https?://", to, ignore.case = TRUE)) to else "")
  if (startsWith(to, "//")) return(paste0(sub("//.*$", "", site), to))
  if (startsWith(to, "/")) return(paste0(site, to))
  if (startsWith(to, "?")) return(paste0(site, if (nzchar(path)) path else "/", to))
  paste0(site, if (grepl("/", path, fixed = TRUE)) sub("[^/]*$", "", path) else "/", to)
}

# ---- robots.txt (RFC 9309)

# the lines of the group for gleanly, else of the group for *: data frame of key and value
robots_rules <- function(text) {
  mine <- star <- list(); ours <- any <- open <- found <- FALSE
  for (line in strsplit(text, "[\r\n]+")[[1]]) {
    line <- sub("#.*$", "", line)
    at <- regexpr(":", line, fixed = TRUE)
    if (at < 1) next
    key <- tolower(trimws(substr(line, 1, at - 1))); value <- trimws(substring(line, at + 1))
    if (key == "user-agent") {
      # several names in a row share one group
      if (!open) ours <- any <- FALSE
      open <- TRUE
      if (tolower(value) == "gleanly") ours <- found <- TRUE
      if (value == "*") any <- TRUE
      next
    }
    if (!key %in% c("allow", "disallow", "crawl-delay")) next
    open <- FALSE
    if (!nzchar(value)) next
    rule <- list(c(key, value))
    if (ours) mine <- c(mine, rule)
    if (any) star <- c(star, rule)
  }
  if (found) mine else star
}

robots_matches <- function(pattern, path) {
  end <- endsWith(pattern, "$")
  if (end) pattern <- substr(pattern, 1, nchar(pattern) - 1)
  re <- gsub("([.+?()\\[\\]{}|^$\\\\])", "\\\\\\1", pattern, perl = TRUE)
  grepl(paste0("^", gsub("*", ".*", re, fixed = TRUE), if (end) "$"), path, perl = TRUE, useBytes = TRUE)
}

# the longest rule that matches decides; on a tie, allow
robots_allowed <- function(rules, path) {
  allow <- disallow <- -1
  for (r in rules) {
    if (r[1] == "crawl-delay" || !robots_matches(r[2], path)) next
    if (r[1] == "allow") allow <- max(allow, nchar(r[2])) else disallow <- max(disallow, nchar(r[2]))
  }
  disallow < 0 || allow >= disallow
}

# at least one second between requests to one host
web_wait <- function(s, host, pause) {
  if (host %in% s$met && is.null(mock_dir())) Sys.sleep(max(pause, 1))
  s$met <- union(s$met, host)
}

# "" if the page may be asked for, else the reason; sets s$delay
web_may <- function(s, a) {
  if (is.null(s$rules[[a$site]])) {
    url <- paste0(a$site, "/robots.txt")
    for (hop in 0:5) {
      web_wait(s, a$host, s$pause)
      r <- web_get(s, url, "text/plain")
      if (r$status < 300 || r$status > 399) break
      url <- web_join(url, r$location)
      if (!nzchar(url)) break
    }
    # 2xx: the rules of the file; 4xx: everything allowed; anything else: nothing
    s$rules[[a$site]] <- if (r$status >= 200 && r$status < 300) list(rules = robots_rules(web_text(r$body, r$type)))
      else if (r$status >= 400 && r$status < 500 && r$status != 429) list(rules = list()) else list(unreachable = TRUE)
  }
  known <- s$rules[[a$site]]
  if (isTRUE(known$unreachable)) return("robots.txt of the site could not be read, so the page is not asked for")
  delay <- 0
  for (r in known$rules) if (r[1] == "crawl-delay") delay <- suppressWarnings(as.numeric(r[2]))
  if (is.na(delay)) delay <- 0
  if (delay > 60) return("robots.txt asks for more than 60 seconds between requests; fetch this page yourself")
  s$delay <- delay
  if (!robots_allowed(known$rules, a$path)) return("robots.txt of the site does not allow it")
  if (a$host %in% s$shut) return("not asked: the site asked to wait")
  ""
}

# ---- the readable text of a page

# the characters written as &name; or &#number; (the common ones)
web_entities <- function(s) {
  if (!grepl("&", s, fixed = TRUE)) return(s)
  found <- unique(regmatches(s, gregexpr("&#([xX][0-9a-fA-F]{1,6}|[0-9]{1,7});", s))[[1]])
  for (f in found) {
    v <- substr(f, 3, nchar(f) - 1)
    code <- if (tolower(substr(v, 1, 1)) == "x") strtoi(substring(v, 2), 16L) else as.numeric(v)
    char <- if (is.na(code) || code <= 8 || code >= 1114112 || (code >= 55296 && code <= 57343)) " "
      else if (code >= 128 && code <= 159) iconv(rawToChar(as.raw(code)), "windows-1252", "UTF-8", sub = " ")
      else intToUtf8(code)
    s <- gsub(f, char, s, fixed = TRUE)
  }
  names <- c("lt", "gt", "quot", "apos", "nbsp", "mdash", "ndash", "hellip", "lsquo", "rsquo", "ldquo", "rdquo", "sbquo", "bdquo",
    "laquo", "raquo", "bull", "middot", "copy", "reg", "trade", "deg", "euro", "pound", "yen", "cent", "sect", "para", "times",
    "divide", "plusmn", "frac12", "auml", "ouml", "uuml", "Auml", "Ouml", "Uuml", "szlig", "aacute", "eacute", "iacute",
    "oacute", "uacute", "agrave", "egrave", "ograve", "ugrave", "acirc", "ecirc", "icirc", "ocirc", "ucirc", "ntilde",
    "ccedil", "aring", "oslash", "aelig", "Eacute", "Aring", "Oslash", "AElig", "Ccedil", "shy", "larr", "rarr", "prime", "iuml", "euml", "yuml")
  codes <- c(60, 62, 34, 39, 32, 8212, 8211, 8230, 8216, 8217, 8220, 8221, 8218, 8222, 171, 187, 8226, 183, 169, 174, 8482, 176,
    8364, 163, 165, 162, 167, 182, 215, 247, 177, 189, 228, 246, 252, 196, 214, 220, 223, 225, 233, 237, 243, 250, 224, 232,
    242, 249, 226, 234, 238, 244, 251, 241, 231, 229, 248, 230, 201, 197, 216, 198, 199, 173, 8592, 8594, 8242, 239, 235, 255)
  for (i in seq_along(names))
    s <- gsub(paste0("&", names[i], ";"), if (names[i] == "shy") "" else intToUtf8(codes[i]), s, fixed = TRUE)
  gsub("&amp;", "&", s, fixed = TRUE)
}

web_squeeze <- function(s) {
  s <- gsub(intToUtf8(160), " ", s, fixed = TRUE)
  s <- gsub("[ \t\f\013\r]+", " ", s)
  s <- gsub(" ?\n[ \n]*", "\n", s)
  gsub("^[ \n]+|[ \n]+$", "", s)
}

web_attr <- function(tag, name) {
  m <- re_first(paste0("[\\s/]", name, "\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s\"'>]+))"), tag, ignore.case = TRUE)
  if (is.null(m)) "" else paste(m[-1], collapse = "")
}

# a date as written in a page, as UTC "YYYY-MM-DDTHH:MM:SS"; "" if it is not of that form
web_date <- function(x) {
  m <- re_first("^([0-9]{4}-[0-9]{2}-[0-9]{2})(?:[T ]([0-9]{2}:[0-9]{2})(:[0-9]{2})?(?:\\.[0-9]+)?\\s*(Z|[+-][0-9]{2}:?[0-9]{2})?)?",
                trimws(x))
  if (is.null(m)) return("")
  t <- as.POSIXct(paste0(m[2], " ", if (nzchar(m[3])) m[3] else "00:00", if (nzchar(m[4])) m[4] else ":00"),
                  format = "%Y-%m-%d %H:%M:%S", tz = "UTC")
  if (is.na(t)) return("")
  zone <- gsub(":", "", m[5])
  if (nchar(zone) == 5) {
    shift <- 3600 * as.numeric(substr(zone, 2, 3)) + 60 * as.numeric(substr(zone, 4, 5))
    t <- if (startsWith(zone, "+")) t - shift else t + shift
  }
  format(t, "%Y-%m-%dT%H:%M:%S", tz = "UTC")
}

block_tags <- "^(p|div|br|li|h[1-6]|tr|table|section|article|main|ul|ol|blockquote|pre|header|dt|dd|figcaption|hr)$"

# scripts, menus, footers and forms' controls left out; main or article if the page has one
web_extract <- function(html) {
  part <- strsplit(html, "<", fixed = TRUE)[[1]]
  n <- length(part)
  keep <- character(n); in_main <- in_article <- in_h1 <- logical(n)
  stack <- character(); skip <- inmain <- inarticle <- inh1 <- 0; comment <- FALSE
  raw_tag <- ""; held <- character(); title <- h1 <- date <- lang <- ld <- timed <- meta_title <- ""
  close_to <- function(depth) {
    stack <<- stack[seq_len(depth)]
    if (skip > depth) skip <<- 0
    if (inmain > depth) inmain <<- 0
    if (inarticle > depth) inarticle <<- 0
    if (inh1 > depth) inh1 <<- 0
  }
  for (i in seq_len(n)) {
    chunk <- part[i]
    after <- ""
    if (comment) {
      at <- regexpr("-->", chunk, fixed = TRUE)
      if (at < 0) next
      comment <- FALSE
      after <- substring(chunk, at + 3)
    } else if (nzchar(raw_tag)) {
      # inside script, style, title and the like only their end counts
      if (tolower(substr(chunk, 1, nchar(raw_tag) + 1)) != paste0("/", raw_tag)) { held <- c(held, chunk); next }
      content <- paste(held, collapse = "<")
      if (raw_tag == "title" && !nzchar(title)) title <- content
      if (raw_tag == "script" && !nzchar(date)) {
        m <- re_first("\"datePublished\"\\s*:\\s*\"([^\"]+)\"", content)
        if (!is.null(m)) ld <- m[2]
      }
      raw_tag <- ""; held <- character()
      at <- regexpr(">", chunk, fixed = TRUE)
      after <- if (at > 0) substring(chunk, at + 1) else ""
    } else if (i == 1) after <- chunk
    else if (startsWith(chunk, "!--")) {
      at <- regexpr("-->", chunk, fixed = TRUE)
      if (at < 0) { comment <- TRUE; next }
      after <- substring(chunk, at + 3)
    } else if (!grepl("^[A-Za-z/!?]", chunk)) after <- paste0("<", chunk)
    else if ((len <- attr(regexpr("^([^>\"']*+(?:(?:\"[^\"]*+\"|'[^']*+')[^>\"']*+)*+)>", chunk, perl = TRUE), "match.length")) > 0) {
      tag <- substr(chunk, 1, len - 1)
      after <- substring(chunk, len + 1)
      closing <- startsWith(tag, "/")
      m <- re_first("^/?([A-Za-z][A-Za-z0-9:-]*)", tag)
      name <- if (is.null(m)) "" else tolower(m[2])
      if (nzchar(name) && closing) {
        j <- which(stack == name)
        if (length(j)) close_to(max(j) - 1)
        if (name != "br" && name != "hr" && grepl(block_tags, name)) after <- paste0("\n", after)
      } else if (nzchar(name)) {
        if (name == "html" && !nzchar(lang)) lang <- web_attr(tag, "lang")
        if (name == "meta") {
          key <- ""
          for (a in c("property", "name", "itemprop")) if (!nzchar(key)) key <- tolower(web_attr(tag, a))
          content <- web_attr(tag, "content")
          if (key == "og:title") meta_title <- content
          if (!nzchar(date) && grepl("^(article:published_time|datepublished|date|dc\\.date|dc\\.date\\.issued|dcterms\\.date|dcterms\\.created|pubdate|publishdate|citation_publication_date|parsely-pub-date)$", key))
            date <- web_date(content)
        }
        if (name == "time" && !nzchar(timed)) timed <- web_date(web_attr(tag, "datetime"))
        if (grepl(block_tags, name)) {
          after <- paste0("\n", after)
          # a paragraph or list item left open ends where the next block begins
          top <- if (length(stack)) stack[length(stack)] else ""
          if (top == "p" || (top == "li" && name == "li")) close_to(length(stack) - 1)
        } else if (name %in% c("td", "th")) after <- paste0(" ", after)
        if (!grepl("^(area|base|br|col|embed|hr|img|input|link|meta|param|source|track|wbr)$", name) && !endsWith(tag, "/")) {
          stack <- c(stack, name)
          depth <- length(stack)
          if (!skip && !name %in% c("html", "body", "main", "article")) {
            drop <- grepl("^(noscript|template|svg|canvas|iframe|object|nav|aside|footer|button|select|dialog)$", name) ||
              (name == "header" && !inarticle && !inmain) ||
              grepl("^(navigation|banner|contentinfo|complementary|search|dialog|menu)$", tolower(web_attr(tag, "role"))) ||
              tolower(web_attr(tag, "aria-hidden")) == "true" ||
              (grepl("\\shidden(\\s|=|/)", paste0(" ", tag, " "), ignore.case = TRUE, perl = TRUE) &&
                 !grepl("=\\s*[\"'][^\"']*\\shidden", tag, perl = TRUE)) ||
              grepl(" (nav|navbar|navigation|menu|sidebar|footer|breadcrumb|breadcrumbs|cookie|cookie-banner|cookies|share|sharing|social|advert|advertisement|ads|skip-link) ",
                    paste0(" ", tolower(paste(web_attr(tag, "class"), web_attr(tag, "id"))), " "))
            if (drop) skip <- depth
          }
          if (name == "main" && !inmain) inmain <- depth
          if (name == "article" && !inarticle) inarticle <- depth
          if (name == "h1" && !inh1 && !nzchar(h1)) inh1 <- depth
          if (name %in% c("script", "style", "title", "textarea")) { raw_tag <- name; held <- after; next }
        }
      }
    } else after <- paste0("<", chunk)
    if (skip || !nzchar(after)) next
    x <- gsub("\r", " ", after, fixed = TRUE)
    # the line breaks of the source are spaces; those put in above stay
    x <- if (startsWith(x, "\n")) paste0("\n", gsub("\n", " ", substring(x, 2), fixed = TRUE)) else gsub("\n", " ", x, fixed = TRUE)
    keep[i] <- x
    in_main[i] <- inmain > 0; in_article[i] <- inarticle > 0; in_h1[i] <- inh1 > 0
  }
  tidy <- function(pick) web_squeeze(web_entities(paste(keep[pick], collapse = "")))
  text <- tidy(in_main)
  if (!nzchar(text)) text <- tidy(in_article)
  if (!nzchar(text)) text <- tidy(rep(TRUE, n))
  if (nzchar(meta_title)) title <- meta_title
  if (!nzchar(title)) title <- paste(keep[in_h1], collapse = "")
  title <- gsub("\n", " ", web_squeeze(web_entities(title)), fixed = TRUE)
  if (!nzchar(date)) date <- web_date(ld)
  if (!nzchar(date)) date <- timed
  list(title = title, date = date, language = tolower(lang), text = text)
}

# ---- web pages

# one address: redirects are followed one by one, each checked like the first
web_page <- function(s, given) {
  row <- list(platform = "web", id = given, author = "", name = "", date = "", text = "", replyto = "", url = web_clean(given),
              language = "", party = "", title = "", category = "", status = NA_integer_, problem = "")
  url <- row$url
  hop <- 0
  repeat {
    a <- web_split(url)
    if (nzchar(a$problem)) { row$problem <- a$problem; return(row) }
    row$url <- url <- a$url
    why <- web_may(s, a)
    if (nzchar(why)) { row$problem <- why; return(row) }
    web_wait(s, a$host, max(s$pause, s$delay))
    r <- web_get(s, url, "text/html,application/xhtml+xml,text/plain")
    row$status <- if (r$status == 0) NA_integer_ else r$status
    if (r$status >= 300 && r$status <= 399) {
      to <- web_join(url, r$location)
      if (!nzchar(to)) row$problem <- "redirected to an address that is not http or https"
      else if (hop >= 5) row$problem <- "too many redirects"
      else { url <- to; hop <- hop + 1; next }
      return(row)
    }
    break
  }
  if (r$status == 0) row$problem <- "no complete answer (unknown host, no connection, too slow or over 20 MB)"
  else if (r$status %in% c(429, 503)) {
    row$problem <- "the site asks to wait; no more requests to it in this collection"
    s$shut <- union(s$shut, a$host)
  } else if (r$status < 200 || r$status > 299) row$problem <- paste("the site answered with status", r$status)
  else {
    type <- tolower(r$type)
    if (nzchar(type) && !grepl("text/html|xhtml|text/plain", type))
      row$problem <- paste0("not a web page or a plain text (", sub(";.*$", "", type), ")")
    else {
      body <- web_text(r$body, type)
      if (grepl("text/plain", type, fixed = TRUE)) row$text <- web_squeeze(gsub("\r", "", body, fixed = TRUE))
      else {
        got <- web_extract(body)
        row[names(got)] <- got
      }
      if (!nzchar(row$text)) row$problem <- "no text found (the page may be built by JavaScript)"
    }
  }
  row
}

web_collect <- function(what, value, limit, pause) {
  if (what == "file") {
    if (!file.exists(value[1])) gly_stop("file: ", value[1], " not found")
    value <- readLines(value[1], warn = FALSE, encoding = "UTF-8")
  }
  value <- trimws(sub(paste0("^", intToUtf8(65279)), "", value))
  value <- utils::head(unique(value[nzchar(value) & !startsWith(value, "#")]), limit)
  if (!length(value)) gly_stop("no addresses given")
  s <- web_session("web", pause)
  rows <- lapply(value, function(given) {
    row <- web_page(s, given)
    if (nzchar(row$problem)) gly_say(web_clean(given), ": ", row$problem)
    as.data.frame(row, stringsAsFactors = FALSE)
  })
  list(data = shape_web(do.call(rbind, rows)), requests = s$n)
}
