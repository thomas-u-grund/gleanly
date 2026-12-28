# The same columns under the same names, whatever the source (stata/gleanly.ado: _gly_shape and what goes with it)

first_of <- function(d, key) d[!duplicated(key), , drop = FALSE]

# the raw rows of a social network (the fields of social-parse.R) as the table the user gets
shape_social <- function(raw, platform, kind = "posts", what = "", target = "", query = "") {
  num <- function(x) suppressWarnings(as.numeric(x))
  if (kind == "accounts") {
    raw <- first_of(raw, raw$account_id)
    d <- data.frame(platform = rep(platform, nrow(raw)), author = raw$account, name = raw$display_name,
      date = utc_time(raw$created), text = raw$text, followers = num(raw$n_replies), following = num(raw$n_reposts),
      statuses = num(raw$n_likes), url = raw$post_url, urls = raw$urls, author_id = raw$account_id,
      stringsAsFactors = FALSE)
    none <- what %in% c("findaccounts", "listmembers", "packmembers")
    to_target <- rep(target, nrow(d))
    d$from <- if (none) rep("", nrow(d)) else if (what == "following") to_target else d$author
    d$to <- if (none) rep("", nrow(d)) else if (what == "following") d$author else to_target
    d$target <- to_target
    if (what %in% c("reposters", "likers")) d$target_post <- rep(sub("^[^:]*: ", "", query), nrow(d))
    d <- d[order(d$date, d$author_id, na.last = TRUE), , drop = FALSE]
    rownames(d) <- NULL
    return(d)
  }
  raw <- first_of(raw, raw$post_id)
  if (nrow(raw)) {
    # who is behind an id: the account of a reply, the accounts that are mentioned
    known <- raw$account_id != "" & raw$account != ""
    by_id <- stats::setNames(raw$account[known], raw$account_id[known])
    by_id <- by_id[!duplicated(names(by_id))]
    fill <- function(cur, keys, map) {
      hit <- cur == "" & keys %in% names(map)
      cur[hit] <- unname(map[keys[hit]])
      cur
    }
    raw$reply_to_account <- fill(raw$reply_to_account, raw$reply_to_account_id, by_id)
    has_did <- grep("did:", raw$mentions, fixed = TRUE)
    for (i in has_did) {
      w <- strsplit(raw$mentions[i], " ", fixed = TRUE)[[1]]
      hit <- startsWith(w, "did:") & w %in% names(by_id)
      w[hit] <- unname(by_id[w[hit]])
      raw$mentions[i] <- paste(w, collapse = " ")
    }
    # the account of the post that is answered, where that post is in the collection
    known <- raw$post_id != "" & raw$account != ""
    by_post <- stats::setNames(raw$account[known], raw$post_id[known])
    raw$reply_to_account <- fill(raw$reply_to_account, raw$reply_to_post, by_post)
  }
  n <- nrow(raw)
  d <- data.frame(platform = rep(platform, n), id = raw$post_id, author = raw$account, name = raw$display_name,
    date = utc_time(raw$created), text = raw$text, replyto = raw$reply_to_post, url = raw$post_url,
    likes = num(raw$n_likes), reposts = num(raw$n_reposts), replies = num(raw$n_replies), language = raw$lang,
    repost = raw$repost_of_post != "", rating = rep(NA_real_, n), party = rep("", n), title = raw$title,
    category = rep("", n), replyto_author = raw$reply_to_account, repost_of = raw$repost_of_post,
    repost_of_author = raw$repost_of_account, quote_of = raw$quote_of_post, quote_of_author = raw$quote_of_account,
    mentions = raw$mentions, hashtags = raw$hashtags, urls = raw$urls, quotes = num(raw$n_quotes),
    author_id = raw$account_id, stringsAsFactors = FALSE)
  d <- d[order(d$date, d$id, na.last = TRUE), , drop = FALSE]
  rownames(d) <- NULL
  pass_titles(d)
}

# comments carry no headline of their own: take that of the post they answer
pass_titles <- function(d) {
  head <- d$title != "" & d$id != ""
  if (!any(head)) return(d)
  titles <- stats::setNames(d$title[head], d$id[head])
  titles <- titles[!duplicated(names(titles))]
  need <- d$title == "" & d$replyto %in% names(titles)
  d$title[need] <- unname(titles[d$replyto[need]])
  d
}

# one row for each post (or account), the first one seen
unique_posts <- function(d) {
  key <- if ("id" %in% names(d)) ifelse(is.na(d$id), "", d$id) else rep("", nrow(d))
  if ("author_id" %in% names(d)) key <- ifelse(key == "", paste0(d$author, "/", d$author_id), key)
  if ("target" %in% names(d)) key <- ifelse(!is.na(d$target) & d$target != "", paste0(key, "/", d$target), key)
  d <- first_of(d, paste(d$platform, key, sep = "\r"))
  rownames(d) <- NULL
  d
}

drop_text <- function(d) {
  for (v in c("text", "name", "title")) if (v %in% names(d)) d[[v]] <- rep("", nrow(d))
  d
}

#' Pseudonyms for the accounts
#'
#' Replaces the names of accounts by \code{p000001}, \code{p000002}, and so on,
#' numbered in a random order that depends only on \code{seed} and the set of
#' names; numbers post ids \code{post1}, \code{post2}, and so on; drops links,
#' display names and account ids; and replaces names, addresses and links it
#' finds in the text. The text of posts, if kept, can still name people: this
#' does not make data anonymous. The numbering differs from that of the Stata
#' package, whose random numbers are its own.
#'
#' @param data A data frame returned by [gleanly()].
#' @param seed Seed of the random order.
#' @param mapping File (CSV) to which the names and their pseudonyms are written;
#'   keep it apart from the data or destroy it. \code{NULL}: not kept.
#' @return The data frame with pseudonyms.
#' @export
#' @examples
#' d <- data.frame(platform = "x", id = "1", author = "ada", text = "I am ada",
#'                 stringsAsFactors = FALSE)
#' gly_pseudonymize(d)
gly_pseudonymize <- function(data, seed = 20261221, mapping = NULL) {
  d <- data
  clean <- function(x) tolower(trimws(sub("^@", "", x)))
  cols <- intersect(c("author", "replyto_author", "repost_of_author", "quote_of_author", "from", "to", "target"), names(d))
  has_m <- "mentions" %in% names(d) && any(d$mentions != "")
  split_words <- function(x) strsplit(x, " ", fixed = TRUE)
  all_names <- unlist(lapply(cols, function(v) d[[v]]))
  if (has_m) all_names <- c(all_names, unlist(split_words(d$mentions)))
  all_names <- unique(clean(all_names[!is.na(all_names)]))
  all_names <- sort(all_names[all_names != ""], method = "radix")

  # the random numbers of the session are left as they were
  old <- if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) get(".Random.seed", envir = globalenv())
  on.exit(if (is.null(old)) suppressWarnings(rm(".Random.seed", envir = globalenv()))
          else assign(".Random.seed", old, envir = globalenv()))
  set.seed(seed)
  shuffled <- all_names[order(stats::runif(length(all_names)))]
  map <- stats::setNames(sprintf("p%06d", seq_along(shuffled)), shuffled)
  if (!is.null(mapping)) {
    utils::write.csv(data.frame(name = names(map), pseudonym = unname(map)), mapping, row.names = FALSE)
    gly_say("(the mapping from names to pseudonyms is saved in ", mapping, "; keep it apart from the data or destroy it)")
  }
  pseud <- function(x) {
    hit <- !is.na(x) & x != "" & clean(x) %in% names(map)
    x[hit] <- unname(map[clean(x[hit])])
    x
  }

  # names as they are written, with their pseudonyms, for the text
  exact <- new.env(parent = emptyenv()); anycase <- new.env(parent = emptyenv())
  skip <- c("the", "and", "you", "user", "admin", "anonymous", "deleted", "someone", "post", "link", "not", "all")
  add_name <- function(name, p) {
    n <- sub("^@", "", trimws(name))
    if (nchar(n) < 3 || grepl("^[0-9]{1,4}$", n) || tolower(n) %in% skip) return(invisible())
    assign(n, p, envir = exact)
    if (grepl("[0-9_.\\-]", n) || grepl("^.+\\p{Lu}", n, perl = TRUE)) assign(tolower(n), p, envir = anycase)
  }
  note <- function(old_values, new_values, short) {
    ok <- !is.na(old_values) & old_values != "" & new_values != ""
    for (i in which(ok & !duplicated(old_values))) {
      add_name(old_values[i], new_values[i])
      if (short) {
        if (length(m <- re_first("^@?([^@ ]+)@[^@ ]+$", old_values[i]))) add_name(m[2], new_values[i])
        if (length(m <- re_first("^@?([^.@ ]+)\\.bsky\\.social$", old_values[i]))) add_name(m[2], new_values[i])
      }
    }
  }
  if ("name" %in% names(d) && "author" %in% names(d)) note(d$name, pseud(d$author), FALSE)
  for (v in cols) { new <- pseud(d[[v]]); note(d[[v]], new, TRUE); d[[v]] <- new }
  if (has_m) {
    words <- split_words(d$mentions)
    new <- lapply(words, pseud)
    note(unlist(words), unlist(new), TRUE)
    d$mentions <- vapply(new, paste, "", collapse = " ")
  }

  # post ids name the account on some platforms
  if ("id" %in% names(d)) {
    ids <- d$id
    has <- !is.na(ids) & ids != ""
    number <- stats::setNames(paste0("post", which(has)), ids[has])
    for (v in intersect(c("replyto", "repost_of", "quote_of"), names(d))) {
      x <- d[[v]]
      hit <- !is.na(x) & x != ""
      x[hit] <- ifelse(x[hit] %in% names(number), unname(number[x[hit]]), "elsewhere")
      d[[v]] <- x
    }
    d$id[has] <- unname(number[ids[has]])
  }

  sub_all <- function(x, pattern, with) gsub(pattern, with, x, perl = TRUE)
  if ("text" %in% names(d)) {
    d$text <- sub_all(d$text, "(*UCP)(?<![@\\w.\\-])[\\w.+\\-]+@[\\w\\-]+\\.[\\w.\\-]+", "@someone")
    d$text <- sub_all(d$text, "(*UCP)@[\\w.\\-]+(@[\\w.\\-]+)?", "@someone")
    d$text <- sub_all(d$text, "https?://\\S+", "(link)")
  }
  if ("title" %in% names(d))
    d$title <- sub_all(sub_all(d$title, "(*UCP)@[\\w.\\-]+(@[\\w.\\-]+)?", "@someone"), "https?://\\S+", "(link)")

  esc <- function(x) gsub("([][{}()+*^$.|\\\\?-])", "\\\\\\1", x)
  replace_name <- function(s, name, p)
    gsub(paste0("(*UCP)(?<![\\p{L}\\p{N}_])", esc(name), "(?![\\p{L}\\p{N}_])"), p, s, perl = TRUE)
  keys <- ls(exact, all.names = TRUE)
  phrases <- keys[!grepl("(*UCP)^[\\p{L}\\p{N}_.\\-]+$", keys, perl = TRUE)]
  discourse <- nrow(d) > 0 && "platform" %in% names(d) && identical(d$platform[1], "discourse")
  scrub <- function(t) {
    if (is.na(t) || !nzchar(t)) return(t)
    for (ph in phrases) if (grepl(ph, t, fixed = TRUE)) t <- replace_name(t, ph, get(ph, envir = exact))
    words <- strsplit(gsub("(*UCP)[^\\p{L}\\p{N}_.\\-]+", " ", t, perl = TRUE), " ", fixed = TRUE)[[1]]
    for (w in words) {
      w <- gsub("^[.\\-]+|[.\\-]+$", "", w)
      if (!nzchar(w)) next
      p <- if (exists(w, envir = exact, inherits = FALSE)) get(w, envir = exact)
           else if (exists(tolower(w), envir = anycase, inherits = FALSE)) get(tolower(w), envir = anycase)
      if (!is.null(p)) t <- replace_name(t, w, p)
    }
    # people who are not in these data: u/name, User:name, a signature at the end of a line, "name wrote:"
    t <- sub_all(t, "(*UCP)(?<![\\p{L}\\p{N}_/])/?u/[\\w\\-]{3,}", "u/someone")
    t <- sub_all(t, "(*UCP)(?i)\\b(User(?: talk)?):[\\w.\\-]*\\w", "\\1:someone")
    t <- sub_all(t, paste0("(*UCP)(?m)([.!?)\\]]\\s*)(--|", intToUtf8(8212), "|~)[ ]?[\\p{Lu}][\\w.\\-]{2,30}[ ]*$"), "\\1\\2someone")
    t <- sub_all(t, "(*UCP)(?m)^([> ]*)(?!p[0-9]{6} )[\\w.\\-]{3,40} (said|wrote|writes):", "\\1someone \\2:")
    if (discourse)
      t <- sub_all(t, "(*UCP)(?m)^(?!(?:p[0-9]{6}|someone|edit|note|example|update|ps|tl|source):)[\\p{L}\\p{N}_.\\-]{3,30}:[ ]*$", "someone:")
    t
  }
  for (v in intersect(c("text", "title"), names(d))) d[[v]] <- vapply(enc2utf8(d[[v]]), scrub, "", USE.NAMES = FALSE)

  # kept, but empty, so that the table has the same columns as always
  for (v in intersect(c("name", "url"), names(d))) d[[v]] <- rep("", nrow(d))
  d[intersect(c("urls", "author_id", "target_post"), names(d))] <- NULL
  d
}
