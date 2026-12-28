# One saved answer of a social network as a table of posts (or accounts). This mirrors the reader of the Stata
# package (stata/native/json/gleanly_json.c) field by field; keep the two in step.
social_fields <- c("post_id", "account", "created", "reply_to_post", "reply_to_account", "repost_of_post",
  "repost_of_account", "quote_of_post", "quote_of_account", "mentions", "hashtags", "urls", "text", "lang",
  "account_id", "reply_to_account_id", "n_replies", "n_reposts", "n_likes", "n_quotes", "post_url", "display_name",
  "title")

# a member of an object, or NULL: interfaces leave out what they have nothing to say about
j_at <- function(x, ...) {
  for (k in c(...)) {
    if (!is.list(x) || is.null(names(x))) return(NULL)
    x <- x[[k, exact = TRUE]]
  }
  x
}
j_str <- function(x) {
  if (is.null(x) || is.list(x) || !length(x) || is.na(x[1])) return("")
  if (is.logical(x)) return(if (x[1]) "true" else "false")
  if (is.numeric(x)) return(format(x[1], scientific = FALSE, trim = TRUE, digits = 15))
  x[1]
}
j_s <- function(x, ...) j_str(j_at(x, ...))
j_list <- function(x, ...) { v <- j_at(x, ...); if (is.list(v)) v else list() }
j_has <- function(x, k) is.list(x) && k %in% names(x)

# a new empty row
new_row <- function() { r <- as.list(rep("", length(social_fields))); names(r) <- social_fields; r }
# add a value to a blank separated list, once
add_word <- function(list_string, value) {
  if (!nzchar(value)) return(list_string)
  if (value %in% strsplit(list_string, " ", fixed = TRUE)[[1]]) return(list_string)
  if (nzchar(list_string)) paste(list_string, value) else value
}
join_text <- function(head, body) {
  if (nzchar(head) && nzchar(body)) paste(head, body) else if (nzchar(body)) body else head
}
host_name <- function(url) {
  m <- re_first("://([^/:]*)", url)
  if (is.null(m)) "" else m[2]
}

# &amp; &lt; &gt; &quot; &#39; &apos; and numeric references, each decoded once
html_entities <- function(x) {
  m <- gregexpr("&(amp|lt|gt|quot|apos|#[0-9]{1,7}|#[xX][0-9a-fA-F]{1,7});", x, perl = TRUE)
  found <- regmatches(x, m)
  regmatches(x, m) <- lapply(found, function(e) vapply(e, function(one) {
    n <- substr(one, 2, nchar(one) - 1)
    switch(n, amp = "&", lt = "<", gt = ">", quot = "\"", apos = "'", {
      cp <- if (tolower(substr(n, 1, 2)) == "#x") strtoi(substring(n, 3), 16L) else strtoi(substring(n, 2), 10L)
      if (is.na(cp) || cp <= 0 || cp >= 0x110000 || (cp >= 0xD800 && cp < 0xE000)) one else intToUtf8(cp)
    })
  }, ""))
  x
}

# the text of an HTML string, and the links in it that are neither mentions nor hashtags
strip_html <- function(html) {
  urls <- character()
  if (!nzchar(html)) return(list(text = "", urls = urls))
  tags <- regmatches(html, gregexpr("<[^>]*>?", html, perl = TRUE))[[1]]
  for (tag in tags[startsWith(tags, "<a ")]) {
    if (grepl("mention", tag, fixed = TRUE) || grepl("hashtag", tag, fixed = TRUE)) next
    m <- re_first("href=\"([^\"]*)", tag)
    if (!is.null(m)) urls <- c(urls, m[2])
  }
  text <- gsub("<(br|/p)[^>]*>?", " ", html, perl = TRUE)
  text <- gsub("<[^>]*>?", "", text, perl = TRUE)
  text <- html_entities(text)
  text <- sub("[ \n]+$", "", sub("^ +", "", text))
  list(text = text, urls = urls)
}
with_urls <- function(r, urls) { for (u in urls) r$urls <- add_word(r$urls, u); r }

# ---- Bluesky
bsky_post <- function(post, repost = NULL, reply = NULL, parent_handle = "", parent_did = "") {
  rec <- j_at(post, "record")
  if (is.null(rec)) return(NULL)
  r <- new_row()
  if (!is.null(repost)) {
    by <- j_at(repost, "by")
    r$post_id <- if (nzchar(j_s(repost, "uri"))) j_s(repost, "uri") else paste0("repost:", j_s(by, "did"), ":", j_s(post, "uri"))
    r$account <- j_s(by, "handle"); r$account_id <- j_s(by, "did"); r$created <- j_s(repost, "indexedAt")
    r$repost_of_post <- j_s(post, "uri"); r$repost_of_account <- j_s(post, "author", "handle")
    return(list(r))
  }
  r$post_id <- j_s(post, "uri"); r$account <- j_s(post, "author", "handle"); r$account_id <- j_s(post, "author", "did")
  r$created <- j_s(rec, "createdAt"); r$text <- j_s(rec, "text")
  langs <- j_at(rec, "langs")
  r$lang <- if (length(langs)) j_str(langs[[1]]) else ""
  r$n_replies <- j_s(post, "replyCount"); r$n_reposts <- j_s(post, "repostCount")
  r$n_likes <- j_s(post, "likeCount"); r$n_quotes <- j_s(post, "quoteCount")
  r$display_name <- j_s(post, "author", "displayName")
  if (nzchar(r$account) && grepl("/", r$post_id))
    r$post_url <- paste0("https://bsky.app/profile/", r$account, "/post/", sub("^.*/", "", r$post_id))
  parent <- j_s(rec, "reply", "parent", "uri")
  if (nzchar(parent)) {
    r$reply_to_post <- parent
    if (nzchar(parent_handle)) { r$reply_to_account <- parent_handle; r$reply_to_account_id <- parent_did }
    else if (!is.null(reply)) {
      r$reply_to_account <- j_s(reply, "parent", "author", "handle")
      r$reply_to_account_id <- j_s(reply, "parent", "author", "did")
    }
  }
  for (facet in j_list(rec, "facets")) for (ft in j_list(facet, "features")) {
    type <- j_s(ft, "$type")
    if (endsWith(type, "#mention")) r$mentions <- add_word(r$mentions, j_s(ft, "did"))
    else if (endsWith(type, "#link")) r$urls <- add_word(r$urls, j_s(ft, "uri"))
    else if (endsWith(type, "#tag")) r$hashtags <- add_word(r$hashtags, paste0("#", j_s(ft, "tag")))
  }
  emb <- j_at(rec, "embed"); view <- j_at(post, "embed")
  if (!is.null(emb)) {
    type <- j_s(emb, "$type"); q <- ""; qv <- NULL
    if (type == "app.bsky.embed.record") { q <- j_s(emb, "record", "uri"); qv <- j_at(view, "record", "author") }
    else if (type == "app.bsky.embed.recordWithMedia") { q <- j_s(emb, "record", "record", "uri"); qv <- j_at(view, "record", "record", "author") }
    if (nzchar(q)) { r$quote_of_post <- q; r$quote_of_account <- j_s(qv, "handle") }
  }
  card <- j_s(view, "external", "uri")
  if (!nzchar(card)) card <- j_s(view, "media", "external", "uri")
  r$urls <- add_word(r$urls, card)
  list(r)
}
# mode 0: the post asked for (its parent and replies follow); 1: a reply; 2: an ancestor
bsky_thread <- function(node, parent_post = NULL, mode = 0) {
  post <- j_at(node, "post")
  if (is.null(post)) return(list())
  par <- j_at(node, "parent")
  up <- if (mode == 1) parent_post else j_at(par, "post")
  out <- bsky_post(post, parent_handle = j_s(up, "author", "handle"), parent_did = j_s(up, "author", "did"))
  if (mode != 2) for (child in j_list(node, "replies")) out <- c(out, bsky_thread(child, post, 1))
  if (mode != 1 && !is.null(par)) out <- c(out, bsky_thread(par, NULL, 2))
  out
}
bsky_profile <- function(p, tie_created = "") {
  if (!is.list(p) || is.null(names(p))) return(NULL)
  r <- new_row()
  r$account <- j_s(p, "handle"); r$account_id <- j_s(p, "did"); r$display_name <- j_s(p, "displayName")
  r$text <- j_s(p, "description")
  r$created <- if (nzchar(tie_created)) tie_created else j_s(p, "createdAt")
  if (!nzchar(r$created)) r$created <- j_s(p, "indexedAt")
  r$n_replies <- j_s(p, "followersCount"); r$n_reposts <- j_s(p, "followsCount"); r$n_likes <- j_s(p, "postsCount")
  if (nzchar(r$account)) r$post_url <- paste0("https://bsky.app/profile/", r$account)
  list(r)
}
parse_bsky <- function(root) {
  cursor <- j_s(root, "cursor")
  rows <- list()
  add <- function(x) rows <<- c(rows, x)
  if (j_has(root, "feed")) {
    for (it in root$feed) {
      rs <- j_at(it, "reason")
      add(bsky_post(j_at(it, "post"), repost = if (endsWith(j_s(rs, "$type"), "reasonRepost")) rs, reply = j_at(it, "reply")))
    }
  } else if (j_has(root, "posts")) {
    for (p in root$posts) add(bsky_post(p))
  } else if (any(c("followers", "follows", "repostedBy", "actors") %in% names(root))) {
    for (k in c("followers", "follows", "repostedBy", "actors")) for (p in root[[k]]) add(bsky_profile(p))
  } else if (j_has(root, "items")) {
    for (it in root$items) add(bsky_profile(j_at(it, "subject")))
  } else if (j_has(root, "likes")) {
    for (it in root$likes) add(bsky_profile(j_at(it, "actor"), j_s(it, "createdAt")))
  } else if (j_has(root, "thread")) {
    add(bsky_thread(root$thread))
  } else if (j_has(root, "did") && j_has(root, "handle")) {
    add(bsky_profile(root))
  } else return(NULL)
  list(rows = rows, cursor = cursor)
}

# ---- Mastodon
masto_acct <- function(acc) {
  a <- j_s(acc, "acct")
  if (!grepl("@", a, fixed = TRUE)) {
    h <- host_name(j_s(acc, "url"))
    if (nzchar(h)) a <- paste0(a, "@", h)
  }
  a
}
masto_status <- function(s) {
  rb <- j_at(s, "reblog")
  r <- new_row()
  r$post_id <- j_s(s, "id"); r$created <- j_s(s, "created_at")
  r$account <- masto_acct(j_at(s, "account")); r$account_id <- j_s(s, "account", "id")
  if (!is.null(rb)) {
    r$repost_of_post <- j_s(rb, "id"); r$repost_of_account <- masto_acct(j_at(rb, "account"))
    return(list(r))
  }
  r$lang <- j_s(s, "language")
  r$n_replies <- j_s(s, "replies_count"); r$n_reposts <- j_s(s, "reblogs_count")
  r$n_likes <- j_s(s, "favourites_count"); r$n_quotes <- j_s(s, "quotes_count")
  r$post_url <- j_s(s, "url"); r$display_name <- j_s(s, "account", "display_name")
  if (nzchar(j_s(s, "in_reply_to_id"))) {
    r$reply_to_post <- j_s(s, "in_reply_to_id"); r$reply_to_account_id <- j_s(s, "in_reply_to_account_id")
  }
  q <- j_at(s, "quote", "quoted_status")
  if (!is.null(q)) { r$quote_of_post <- j_s(q, "id"); r$quote_of_account <- masto_acct(j_at(q, "account")) }
  for (m in j_list(s, "mentions")) r$mentions <- add_word(r$mentions, masto_acct(m))
  for (t in j_list(s, "tags")) r$hashtags <- add_word(r$hashtags, paste0("#", j_s(t, "name")))
  body <- strip_html(j_s(s, "content"))
  r <- with_urls(r, body$urls)
  r$text <- body$text
  r$urls <- add_word(r$urls, j_s(s, "card", "url"))
  list(r)
}
masto_account <- function(a) {
  r <- new_row()
  r$account_id <- j_s(a, "id"); r$account <- masto_acct(a); r$created <- j_s(a, "created_at")
  r$display_name <- j_s(a, "display_name"); r$post_url <- j_s(a, "url")
  r$n_replies <- j_s(a, "followers_count"); r$n_reposts <- j_s(a, "following_count"); r$n_likes <- j_s(a, "statuses_count")
  body <- strip_html(j_s(a, "note"))
  r <- with_urls(r, body$urls)
  r$text <- body$text
  list(r)
}
is_array <- function(x) is.list(x) && is.null(names(x))
parse_masto <- function(root) {
  if (is_array(root)) {
    rows <- unlist(lapply(root, masto_status), recursive = FALSE)
    return(list(rows = rows, cursor = if (length(root)) j_s(root[[length(root)]], "id") else ""))
  }
  if (j_has(root, "ancestors") || j_has(root, "descendants"))
    return(list(rows = unlist(lapply(c(root$ancestors, root$descendants), masto_status), recursive = FALSE), cursor = ""))
  if (j_has(root, "id") && j_has(root, "account")) return(list(rows = masto_status(root), cursor = ""))
  NULL
}
parse_accounts <- function(root) {
  if (is_array(root)) return(list(rows = unlist(lapply(root, masto_account), recursive = FALSE), cursor = ""))
  if (j_has(root, "acct") && j_has(root, "id")) return(list(rows = masto_account(root), cursor = ""))
  NULL
}

# ---- Hacker News (Algolia)
hn_row <- function(it, parent = "") {
  a <- j_s(it, "author")
  if (!nzchar(a)) return(NULL)   # a deleted item
  r <- new_row()
  id <- j_str(if (j_has(it, "objectID")) it$objectID else j_at(it, "id"))
  r$post_id <- id; r$account <- a; r$created <- j_s(it, "created_at")
  r$reply_to_post <- j_s(it, "parent_id"); r$reply_to_account <- parent
  tx <- j_s(it, "comment_text")
  if (!nzchar(tx)) tx <- j_s(it, "text")
  if (!nzchar(tx) && !nzchar(j_s(it, "parent_id"))) tx <- j_s(it, "story_text")
  head <- j_s(it, "title")
  r$title <- if (nzchar(head)) head else j_s(it, "story_title")
  body <- strip_html(tx)
  r <- with_urls(r, body$urls)
  r$text <- join_text(head, body$text)
  r$urls <- add_word(r$urls, j_s(it, "url"))
  r$n_replies <- j_s(it, "num_comments"); r$n_likes <- j_s(it, "points")
  r$post_url <- paste0("https://news.ycombinator.com/item?id=", id)
  list(r)
}
hn_tree <- function(node, parent = "") {
  out <- hn_row(node, parent)
  a <- j_s(node, "author")
  for (child in j_list(node, "children")) out <- c(out, hn_tree(child, a))
  out
}
parse_hn <- function(root) {
  if (j_has(root, "hits")) {
    page <- suppressWarnings(as.integer(j_s(root, "page"))); pages <- suppressWarnings(as.integer(j_s(root, "nbPages")))
    cursor <- if (!is.na(page) && !is.na(pages) && page + 1 < pages) as.character(page + 1) else ""
    return(list(rows = unlist(lapply(root$hits, hn_row), recursive = FALSE), cursor = cursor))
  }
  if (j_has(root, "children") && (j_has(root, "id") || j_has(root, "objectID")))
    return(list(rows = hn_tree(root), cursor = ""))
  NULL
}

# ---- Lemmy (API v3)
lemmy_name <- function(creator) {
  n <- j_s(creator, "name"); h <- host_name(j_s(creator, "actor_id"))
  if (nzchar(h)) paste0(n, "@", h) else n
}
lemmy_tags <- function(r, community) {
  n <- j_s(community, "name")
  if (nzchar(n)) r$hashtags <- add_word(r$hashtags, paste0("#", n))
  r
}
lemmy_post <- function(pv) {
  po <- j_at(pv, "post"); cr <- j_at(pv, "creator")
  if (is.null(po)) return(NULL)
  r <- new_row()
  r$post_id <- paste0("p", j_s(po, "id")); r$account <- lemmy_name(cr); r$created <- j_s(po, "published")
  r$account_id <- j_s(po, "creator_id"); r$display_name <- j_s(cr, "display_name")
  r$title <- j_s(po, "name")
  r$text <- join_text(r$title, j_s(po, "body"))
  r$urls <- add_word(r$urls, j_s(po, "url"))
  r <- lemmy_tags(r, j_at(pv, "community"))
  r$n_replies <- j_s(pv, "counts", "comments"); r$n_likes <- j_s(pv, "counts", "score")
  r$post_url <- j_s(po, "ap_id")
  list(r)
}
lemmy_comment <- function(cv) {
  co <- j_at(cv, "comment"); cr <- j_at(cv, "creator")
  if (is.null(co)) return(NULL)
  r <- new_row()
  r$post_id <- paste0("c", j_s(co, "id")); r$account <- lemmy_name(cr); r$created <- j_s(co, "published")
  r$account_id <- j_s(co, "creator_id"); r$display_name <- j_s(cr, "display_name"); r$text <- j_s(co, "content")
  # path 0.a.b.id: the parent is the element before the last; 0 means the post itself
  path <- strsplit(j_s(co, "path"), ".", fixed = TRUE)[[1]]
  par <- if (length(path) > 1) path[length(path) - 1] else ""
  r$reply_to_post <- if (nzchar(par) && par != "0") paste0("c", par) else paste0("p", j_s(co, "post_id"))
  r <- lemmy_tags(r, j_at(cv, "community"))
  r$n_replies <- j_s(cv, "counts", "child_count"); r$n_likes <- j_s(cv, "counts", "score")
  r$post_url <- j_s(co, "ap_id")
  list(r)
}
parse_lemmy <- function(root) {
  if (!any(c("posts", "comments", "post_view") %in% names(root))) return(NULL)
  rows <- c(unlist(lapply(root$posts, lemmy_post), recursive = FALSE),
            unlist(lapply(root$comments, lemmy_comment), recursive = FALSE))
  if (j_has(root, "post_view")) rows <- c(rows, lemmy_post(root$post_view))
  list(rows = rows, cursor = j_s(root, "next_page"))
}

# ---- Wikipedia (revisions, user contributions)
wiki_rev <- function(v, title) {
  r <- new_row()
  r$post_id <- j_s(v, "revid"); r$account <- j_s(v, "user"); r$created <- j_s(v, "timestamp")
  r$text <- j_s(v, "comment"); r$account_id <- j_s(v, "userid")
  parent <- j_s(v, "parentid")
  if (nzchar(parent) && parent != "0") r$reply_to_post <- parent
  r$title <- title
  r$hashtags <- paste0("#", gsub(" ", "_", title, fixed = TRUE))
  list(r)
}
parse_wiki <- function(root) {
  q <- j_at(root, "query")
  if (is.null(q) || !any(c("pages", "usercontribs") %in% names(q))) return(NULL)
  rows <- list()
  for (pg in q$pages) for (v in pg$revisions) rows <- c(rows, wiki_rev(v, j_s(pg, "title")))
  for (it in q$usercontribs) rows <- c(rows, wiki_rev(it, j_s(it, "title")))
  cursor <- j_s(root, "continue", "rvcontinue")
  if (!nzchar(cursor)) cursor <- j_s(root, "continue", "uccontinue")
  list(rows = rows, cursor = cursor)
}

# ---- YouTube (commentThreads)
yt_comment <- function(cm, replies = "") {
  sn <- j_at(cm, "snippet")
  if (is.null(sn)) return(NULL)
  r <- new_row()
  r$post_id <- j_s(cm, "id"); r$account <- j_s(sn, "authorDisplayName"); r$created <- j_s(sn, "publishedAt")
  r$account_id <- j_s(sn, "authorChannelId", "value")
  tx <- j_s(sn, "textOriginal")
  if (!nzchar(tx)) tx <- j_s(sn, "textDisplay")
  body <- strip_html(tx)
  r <- with_urls(r, body$urls)
  r$text <- body$text
  r$reply_to_post <- j_s(sn, "parentId")
  r$n_likes <- j_s(sn, "likeCount"); r$n_replies <- replies
  for (m in regmatches(r$text, gregexpr("@[^ ,:\n]+", r$text))[[1]]) r$mentions <- add_word(r$mentions, m)
  list(r)
}
parse_yt <- function(root) {
  if (!j_has(root, "items")) return(NULL)
  rows <- list()
  for (it in root$items) {
    top <- j_at(it, "snippet", "topLevelComment")
    if (!is.null(top)) rows <- c(rows, yt_comment(top, j_s(it, "snippet", "totalReplyCount")))
    for (rp in j_list(it, "replies", "comments")) rows <- c(rows, yt_comment(rp))
  }
  list(rows = rows, cursor = j_s(root, "nextPageToken"))
}

# ---- GitHub (REST v3: issues, pull requests, issue comments)
gh_repo <- function(url) {
  m <- re_first("/repos/([^/]+/[^/]+)", url)
  if (is.null(m)) m <- re_first("://[^/]*/([^/]+/[^/]+)", url)
  if (is.null(m)) "" else m[2]
}
gh_known <- function(it) is.list(it) && (j_has(it, "issue_url") || (j_has(it, "number") && j_has(it, "user")))
gh_mentions_links <- function(r) {
  txt <- r$text
  for (m in regmatches(txt, gregexpr("(?<![A-Za-z0-9_.])@[A-Za-z0-9-]{1,59}", txt, perl = TRUE))[[1]]) {
    m <- sub("-+$", "", m)
    if (nchar(m) > 1) r$mentions <- add_word(r$mentions, m)
  }
  for (u in regmatches(txt, gregexpr("https?://[^\\s<>\"'\x60\\]]+", txt, perl = TRUE))[[1]]) {
    # a closing bracket that was not opened in the address ends it
    ch <- strsplit(u, "")[[1]]
    bad <- which(cumsum(ch == "(") - cumsum(ch == ")") < 0)
    if (length(bad)) u <- substr(u, 1, bad[1] - 1)
    u <- sub("[.,;:!?*_]+$", "", u)
    if (nchar(u) > 8) r$urls <- add_word(r$urls, u)
  }
  r
}
gh_item <- function(it) {
  r <- new_row()
  login <- j_s(it, "user", "login")
  r$account <- if (nzchar(login)) login else "ghost"
  r$created <- j_s(it, "created_at"); r$account_id <- j_s(it, "user", "id")
  r$n_likes <- j_s(it, "reactions", "total_count"); r$post_url <- j_s(it, "html_url")
  issue <- j_s(it, "issue_url")
  if (nzchar(issue)) {                                   # a comment
    repo <- gh_repo(issue); num <- sub("^.*/", "", issue)
    r$post_id <- paste0(repo, "#", num, "-c", j_s(it, "id"))
    r$reply_to_post <- paste0(repo, "#", num)
    r$text <- j_s(it, "body")
  } else {                                               # an issue or a pull request
    u <- j_s(it, "repository_url")
    if (!nzchar(u)) u <- j_s(it, "html_url")
    r$post_id <- paste0(gh_repo(u), "#", j_s(it, "number"))
    r$n_replies <- j_s(it, "comments")
    r$title <- j_s(it, "title")
    r$text <- join_text(r$title, j_s(it, "body"))
    for (lb in j_list(it, "labels")) {
      nm <- if (is.list(lb)) j_s(lb, "name") else j_str(lb)
      if (nzchar(nm)) r$hashtags <- add_word(r$hashtags, paste0("#", gsub(" ", "_", nm, fixed = TRUE)))
    }
  }
  list(gh_mentions_links(r))
}
parse_github <- function(root) {
  if (!is_array(root)) return(if (gh_known(root)) list(rows = gh_item(root), cursor = ""))
  known <- Filter(gh_known, root)
  if (length(root) && !length(known)) return(NULL)
  list(rows = unlist(lapply(known, gh_item), recursive = FALSE), cursor = "")   # the next page is in the Link header
}

# ---- Stack Exchange (API 2.3)
se_known <- function(it) is.list(it) && any(c("answer_id", "question_id", "comment_id") %in% names(it))
se_item <- function(it) {
  r <- new_row()
  iscom <- j_has(it, "comment_id"); isans <- !iscom && j_has(it, "answer_id")
  id <- j_s(it, if (iscom) "comment_id" else if (isans) "answer_id" else "question_id")
  r$post_id <- paste0(if (iscom) "c" else if (isans) "a" else "q", id)
  # the post a comment is under: the collection turns p into q or a
  if (iscom) r$reply_to_post <- paste0("p", j_s(it, "post_id"))
  if (isans) r$reply_to_post <- paste0("q", j_s(it, "question_id"))
  uid <- j_s(it, "owner", "user_id")
  name <- strip_html(j_s(it, "owner", "display_name"))$text
  r$account <- if (nzchar(name)) name else if (nzchar(uid)) paste0("user", uid) else ""
  r$display_name <- name; r$account_id <- uid
  sec <- j_s(it, "creation_date")
  if (nzchar(sec)) r$created <- format(as.POSIXct(as.numeric(sec), origin = "1970-01-01", tz = "UTC"), "%Y-%m-%dT%H:%M:%SZ")
  r$n_likes <- j_s(it, "score"); r$post_url <- j_s(it, "link")
  head <- ""
  if (!iscom && !isans) {
    r$n_replies <- j_s(it, "answer_count")
    for (t in j_list(it, "tags")) if (nzchar(j_str(t))) r$hashtags <- add_word(r$hashtags, paste0("#", j_str(t)))
    th <- strip_html(j_s(it, "title"))
    r <- with_urls(r, th$urls)
    head <- th$text
  }
  r$title <- head
  body <- strip_html(j_s(it, "body"))
  r <- with_urls(r, body$urls)
  r$text <- join_text(head, gsub(" +", " ", gsub("[\n\r]", " ", body$text)))
  list(r)
}
parse_se <- function(root) {
  if (!j_has(root, "items") || !is.list(root$items)) return(NULL)
  known <- Filter(se_known, root$items)
  if (length(root$items) && !length(known)) return(NULL)
  if (!length(root$items) && !j_has(root, "has_more")) return(NULL)
  list(rows = unlist(lapply(known, se_item), recursive = FALSE),
       cursor = if (j_s(root, "has_more") == "true") "next" else "")
}

# modes: 1 Bluesky, 2 Mastodon statuses, 3 Mastodon accounts, 4 Hacker News, 5 Lemmy, 6 Wikipedia, 7 YouTube,
# 8 GitHub, 9 Stack Exchange
social_parsers <- list(parse_bsky, parse_masto, parse_accounts, parse_hn, parse_lemmy, parse_wiki, parse_yt,
                       parse_github, parse_se)

read_json_file <- function(file) {
  text <- readChar(file, file.size(file), useBytes = TRUE)
  Encoding(text) <- "UTF-8"
  if (startsWith(text, intToUtf8(65279))) text <- substring(text, 2)
  jsonlite::parse_json(text, simplifyVector = FALSE, bigint_as_char = TRUE)
}

rows_frame <- function(rows) {
  cols <- lapply(social_fields, function(f) vapply(rows, function(r) r[[f]], ""))
  names(cols) <- social_fields
  as.data.frame(cols, stringsAsFactors = FALSE)
}

parse_social <- function(file, mode) {
  root <- tryCatch(read_json_file(file), error = function(e) gly_stop("the answer is not valid JSON: ", file))
  res <- if (is.list(root)) social_parsers[[mode]](root)
  if (is.null(res)) gly_stop("the answer has an unknown form (an error message of the platform?): ", file)
  list(data = rows_frame(res$rows), cursor = res$cursor)
}
