# Reviews, speeches, documents, news, research (stata/_gly_docs.ado). The answers are read by the same C++ code as in
# the Stata package (src/), which writes rows to a CSV file.

review_sources <- c("steam", "bundestag", "hansard", "riksdag", "manifold")
further_sources <- c("europarl", "congress", "canada", "austria", "switzerland", "norway", "finland", "parlamint",
  "regulations", "federalregister", "ungd", "manifesto", "centralbanks", "petitions", "gdelt", "rss",
  "openalex", "crossref", "arxiv", "pubmed", "discourse", "podcast", "sec", "courtlistener", "gutenberg", "web", "globalvoices", "govuk", "mediacloud")

offered <- list(steam = "product", bundestag = c("latest", "search", "sitting"), hansard = c("latest", "search"), riksdag = "latest",
  manifold = "thread", europarl = "latest", congress = "latest", canada = "latest",
  austria = "latest", switzerland = c("latest", "search"), norway = "latest", finland = "latest", parlamint = "folder",
  regulations = "search", federalregister = c("latest", "search"), ungd = "folder", manifesto = "party",
  centralbanks = "latest", petitions = c("latest", "search"),
  gdelt = "search", rss = "feed", openalex = "search", crossref = "search", arxiv = "search", pubmed = "search",
  wikipedia = "thread", discourse = c("latest", "thread"), podcast = "feed", sec = "company", courtlistener = "search",
  gutenberg = c("search", "book"), web = c("url", "file"), globalvoices = c("latest", "search"),
  govuk = c("latest", "search"), mediacloud = "search")

doc_columns <- c("platform", "id", "author", "name", "date", "text", "replyto", "url", "likes", "reposts", "replies",
  "language", "repost", "rating", "party", "title")

# the sources that group by something other than a party: that goes into category
category_sources <- c("govuk", "federalregister", "gdelt", "regulations", "pubmed", "openalex", "crossref",
                      "arxiv", "courtlistener")

read_doc_csv <- function(csv) {
  if (!file.exists(csv) || !file.size(csv)) return(NULL)
  d <- utils::read.csv(csv, colClasses = "character", check.names = FALSE, na.strings = character(),
                       encoding = "UTF-8", quote = "\"", comment.char = "")
  for (v in names(d)) d[[v]] <- gsub("\x1f", "\"", d[[v]], fixed = TRUE, useBytes = FALSE)
  d
}

shape_docs <- function(d, platform) {
  if (is.null(d)) {
    d <- as.data.frame(matrix(character(), 0, length(doc_columns), dimnames = list(NULL, doc_columns)))
  }
  num <- function(x) suppressWarnings(as.numeric(x))
  d$date <- utc_time(d$date)
  for (v in c("likes", "reposts", "replies", "rating")) d[[v]] <- num(d[[v]])
  d$repost <- d$repost %in% "1"
  d$category <- rep("", nrow(d))
  if (platform %in% category_sources) { d$category <- d$party; d$party <- rep("", nrow(d)) }
  d <- d[c(doc_columns, "category")]
  rownames(d) <- NULL
  d
}

# one collection: the place where its answers go, and the count of its requests
doc_session <- function(platform, pause, keyfile) {
  s <- new.env(parent = emptyenv())
  s$platform <- platform; s$pause <- pause; s$keyfile <- keyfile; s$n <- 0L
  s$page <- tempfile("gly_page"); s$csv <- tempfile("gly_rows", fileext = ".csv")
  s$who <- tempfile("gly_who", fileext = ".csv")
  s
}

doc_get <- function(s, url, service = "", post = NULL, dest = s$page) {
  s$n <- s$n + 1L
  gly_alive(s$platform, paste0("request ", s$n, " ..."))
  key <- ""
  if (nzchar(service) && service != "web" && is.null(mock_dir())) {
    name <- if (service == "sec") "sec_contact" else service
    key <- get_key(name, s$keyfile)
    # GitHub and OpenAlex work without a key
    if (!nzchar(key) && !service %in% c("github", "openalex"))
      gly_stop(name, " is not set: put it into the keys file (gly_keys()).")
  }
  if (file.exists(dest)) unlink(dest)
  kept <- cache_file(url, post)
  if (!is.null(kept) && file.exists(kept)) { file.copy(kept, dest); return(invisible(TRUE)) }
  res <- fetch_to(url, dest, s$n, s$platform, service = if (nzchar(key)) service else "", key = key, post = post, tries = 1)
  if (!res$ok) {
    if (s$platform == "wikipedia" && identical(as.integer(res$status), 404L))
      gly_stop("there is no talk page with this title. Check the spelling; an article may also have no talk page yet.")
    stop(structure(class = c("gly_fetch_error", "error", "condition"), list(call = NULL, message = paste0(
      "gleanly: ", host_of(url), " did not answer", if (res$status) paste0(" (status ", res$status, ")"),
      ": check the name or address asked for, the key if one is used, and the connection; a server also refuses when asked too often (try later, or a longer pause)."))))
  }
  if (!is.null(kept)) file.copy(dest, kept, overwrite = TRUE)
  invisible(TRUE)
}

# one request turned into rows of the CSV file
doc_page <- function(s, url, kind, server = "", append = FALSE, service = "", post = NULL, csv = s$csv) {
  kept <- cache_file(url, post)
  if (s$n > 0 && s$pause > 0 && (is.null(kept) || !file.exists(kept))) Sys.sleep(s$pause)
  doc_get(s, url, service, post)
  res <- tryCatch(gly_parse_cpp(kind, s$page, csv, enc2utf8(as.character(server)), append), error = function(e) {
    if (s$platform %in% c("rss", "podcast") && s$n == 1L)
      gly_stop("the address does not lead to a feed (RSS or Atom). Copy the address of the RSS or Feed link of the site.")
    stop(e)
  })
  lines <- strsplit(res$more, "\n", fixed = TRUE)[[1]]
  lines <- sub("\r$", "", lines)
  nxt <- strsplit(res[["next"]], "\n", fixed = TRUE)[[1]]
  list(N = res$rows, new = res$new, nxt = if (length(nxt)) nxt[1] else "", more = lines,
       words = as.character(unlist(strsplit(lines[nzchar(lines)], " +"))), csv = csv)
}

# page after page from one address. paging: none; link (next is the address of the following page, after param);
# token (next goes into the parameter param); number (param counts up from start); offset (param is the number of
# posts so far)
doc_pages <- function(s, first, kind, spec, paging, param, start, limit, service) {
  url <- if (paging == "offset") paste0(first, "&", param, "=0") else if (paging == "number") paste0(first, "&", param, "=", start) else first
  total <- raw <- 0; append <- FALSE; at <- start %||% 0
  repeat {
    r <- doc_page(s, url, kind, server = spec, append = append, service = service)
    raw <- raw + r$N; total <- total + r$new; append <- TRUE
    if (!r$new || total >= limit || paging == "none" || s$n >= 500) break
    if (paging == "link") {
      if (!nzchar(r$nxt)) break
      url <- paste0(param %||% "", r$nxt)
    } else if (paging == "token") {
      if (!nzchar(r$nxt)) break
      url <- paste0(sub(paste0("&", param, "=%2A"), "", first, fixed = TRUE), "&", param, "=", url_enc(r$nxt))
    } else if (paging == "number") {
      if (r$nxt == "false") break
      at <- at + 1
      url <- paste0(first, "&", param, "=", at)
    } else url <- paste0(first, "&", param, "=", raw)
  }
}

# the newest n of the ids that start with prefix, within the dates asked for
pick_days <- function(ids, prefix, n, since, until) {
  ids <- ids[startsWith(ids, prefix)]
  day <- as.Date(substr(ids, nchar(prefix) + 1, nchar(prefix) + 10), format = "%Y-%m-%d")
  if (prefix != "refs-") {
    keep <- !is.na(day) & day <= Sys.Date()
    if (!is.null(since)) keep <- keep & day >= since
    if (!is.null(until)) keep <- keep & day <= until
    ids <- ids[keep]
  }
  utils::head(sort(ids, decreasing = TRUE, method = "radix"), n)
}

# whether every post of a page is dated before the day given
all_older <- function(path, day) {
  if (!file.exists(path)) return(FALSE)
  x <- paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "")
  found <- regmatches(x, gregexpr("\"(createdAt|created_at|published)\":\"[0-9]{4}-[0-9]{2}-[0-9]{2}", x, useBytes = TRUE))[[1]]
  length(found) > 0 && max(as.Date(substr(found, nchar(found) - 9, nchar(found)))) < day
}

roman <- function(n) as.character(utils::as.roman(n))

# what a source does not do, said before collecting (the same notes as in _gly_docs.ado)
doc_notes <- function(platform, what, period, language) {
  say <- function(...) gly_say("note: ", ...)
  if (period && platform %in% c("riksdag", "canada", "switzerland"))
    say("only the newest texts are fetched, as many as limit says, and then those in your period are kept. An older period may give nothing.")
  if (period && platform %in% c("bundestag", "europarl", "congress", "austria", "norway", "finland") && what != "sitting")
    say("your period is looked for only in the sitting days that are read, counted back from the newest. Raise sittings to reach further back.")
  if (!period && platform == "bundestag" && what == "search")
    say("the word is looked for only in the sitting days that are read. Raise sittings to search more of them.")
  if (period && platform == "steam")
    say("Steam sends the reviews it finds most helpful, not the newest, so a period can give few reviews or none.")
  if (period && platform == "rss") say("a feed holds only its newest items, so an older period gives nothing.")
  if (period && platform == "pubmed") say("PubMed chooses by its own publication date, which can differ from the date shown.")
  if (!period && platform == "discourse" && what == "latest")
    say("latest means conversations with recent activity, with all their posts, so older posts appear too. since limits the dates.")
  if (platform == "wikipedia" && !is.null(language) && !tolower(language) %in% c("en", "de", "fr"))
    say("comments on talk pages are recognised in English, German and French only.")
}

docs_collect <- function(platform, what, value, limit, pause, sitting, sittings, term, house, since, until, language,
                         server, form, site, year, version, keyfile, titleabstract = FALSE) {
  value <- trimws(value)
  doc_notes(platform, what, !is.null(since) || !is.null(until), language)
  s <- doc_session(platform, pause, keyfile)
  on.exit(unlink(c(s$page, s$csv, paste0(s$csv, ".ids"))))
  today <- Sys.Date()
  if (platform %in% c("parlamint", "ungd", "centralbanks")) {
    d <- docs_files(platform, value, year %||% as.integer(format(today, "%Y")), limit, since, until, s)
    return(list(data = shape_docs(d, platform), requests = s$n))
  }
  enc <- if (what == "latest") "" else url_enc(value)
  year <- year %||% as.integer(format(today, "%Y"))
  from <- format(since %||% (today - 60))
  to <- if (is.null(until)) "" else format(until)
  csv <- s$csv
  take <- function(total) { full <- total >= limit; if (full) s$cut <- TRUE; full }
  day1 <- if (is.null(since)) "" else format(since); day2 <- if (is.null(until)) "" else format(until)

  if (platform == "europarl") {
    api <- "https://data.europarl.europa.eu/api/v2"
    ld <- "format=application%2Fld%2Bjson"
    r <- doc_page(s, paste0(api, "/meetings?year=", year, "&limit=500&", ld), "map.europarl", server = "items=none;more=data.activity_id")
    days <- pick_days(r$words, "MTG-PL-", sittings, since, until)
    x <- "recorded_in_a_realization_of.api:xmlFragment.*.oralStatements.speech"
    spec <- paste0("items=data;id=activity_id;date=activity_start_date|activity_date;language==en;author=", x,
      ".from.person;party=", x, ".from.organization;text=", x, ".blockContainer.p;drop=", x, ".from.person=President")
    append <- FALSE; total <- 0
    for (id in days) {
      offset <- 0
      repeat {
        url <- paste0(api, "/speeches?sitting-date=", substr(id, 8, 17), "&limit=100&offset=", offset,
                      "&include-output=xml_fragment&language=en&", ld)
        # past the last page the service answers with nothing at all
        r <- tryCatch(doc_page(s, url, "map.europarl", server = spec, append = append),
                      error = function(e) if (offset > 0) NULL else stop(e))
        if (is.null(r)) break
        append <- TRUE; total <- total + r$new; offset <- offset + 100
        # the chair's words are left out, so a page holds fewer than it was asked for
        if (r$N < 20 || !r$new || take(total) || offset >= 3000) break
      }
      if (take(total)) break
    }
  } else if (platform == "congress") {
    api <- "https://api.govinfo.gov"
    r <- doc_page(s, paste0(api, "/collections/CREC/", from, "T00%3A00%3A00Z?offsetMark=%2A&pageSize=100"), "map.congress",
                  server = "items=none;more=packages.packageId", service = "datagov")
    days <- pick_days(r$words, "CREC-", sittings, since, until)
    append <- FALSE; total <- 0
    for (day in days) {
      r <- doc_page(s, paste0(api, "/packages/", day, "/granules?offsetMark=%2A&pageSize=1000"), "map.congress",
                    server = "items=none;more=granules.granuleId", append = append, service = "datagov")
      append <- TRUE
      for (g in r$words) {
        if (grepl("FrontMatter", g, fixed = TRUE)) next
        if (take(total)) break
        where <- if (grepl("-PgH", g, fixed = TRUE)) "House" else if (grepl("-PgS", g, fixed = TRUE)) "Senate" else "Congress"
        extra <- paste0(g, "||", substr(day, 6, 15), "|", where, "|https://www.govinfo.gov/app/details/", day, "/", g)
        p <- doc_page(s, paste0(api, "/packages/", day, "/granules/", g, "/htm"), "congress.page", server = extra,
                      append = TRUE, service = "datagov")
        total <- total + p$N
      }
      if (take(total)) break
    }
  } else if (platform == "austria") {
    gp <- if (term == 21) "XXVIII" else roman(term)
    nr <- if (house == "") "NR" else toupper(house)
    body <- sprintf("{\"MODE\":[\"PLENAR\"],\"NRBR\":[\"%s\"],\"GP_CODE\":[\"%s\"]}", nr, gp)
    r <- doc_page(s, "https://www.parlament.gv.at/Filter/api/filter/data/211?js=eval&showAll=false", "austria.list",
                  server = nr, service = "web", post = body)
    lines <- utils::head(r$more[nzchar(r$more)], sittings + 10)
    append <- FALSE; total <- 0; done <- 0
    for (line in lines) {
      if (done >= sittings || take(total)) break
      part <- c(strsplit(line, "|", fixed = TRUE)[[1]], "", "")
      day <- part[1]; overview <- part[2]; protocol <- part[3]
      # a recent sitting: one document for each speech; an older one: the protocol in one piece
      p <- doc_page(s, overview, "austria.speeches", server = "-", append = TRUE)
      speeches <- p$words
      if (!length(speeches)) { if (!nzchar(protocol)) next; speeches <- protocol }
      got <- 0
      for (u in speeches) {
        if (take(total)) break
        q <- doc_page(s, u, "austria.protocol", server = paste0(day, "|", u), append = append)
        append <- TRUE; total <- total + q$N; got <- got + q$N
      }
      if (got) done <- done + 1
    }
  } else if (platform == "norway") {
    start <- as.integer(format(today, "%Y")) - (as.integer(format(today, "%m")) < 10)
    r <- doc_page(s, paste0("https://data.stortinget.no/eksport/publikasjoner?publikasjontype=referat&sesjonid=", start, "-", start + 1, "&format=json"),
                  "map.norway", server = "items=none;more=publikasjoner_liste.id")
    days <- pick_days(r$words, "refs-", sittings, NULL, NULL)
    append <- FALSE; total <- 0
    for (id in days) {
      m <- substr(id, 13, 14)
      y <- as.integer(substr(id, 6, 9)) + (as.integer(m) < 10)
      url <- paste0("https://data.stortinget.no/eksport/publikasjon?publikasjonid=", id)
      p <- doc_page(s, url, "norway.protocol", server = paste0(id, "|", y, "-", m, "-", substr(id, 16, 17), "|", url), append = append)
      append <- TRUE; total <- total + p$N
      if (take(total)) break
    }
  } else if (platform == "finland") {
    api <- "https://avoindata.eduskunta.fi/api/v1/tables/VaskiData/rows?perPage=10&page=0&columnName=Eduskuntatunnus&columnValue=PTK%20"
    # the sittings of a year are numbered: the newest is the highest number there is
    lo <- 0
    for (y in c(year, year - 1)) {
      lo <- 0; hi <- 250
      while (hi - lo > 1) {
        mid <- (lo + hi) %/% 2
        doc_get(s, paste0(api, mid, "%2F", y, "%20vp"))
        if (grepl("\"rowData\":[]", readChar(s$page, min(file.size(s$page), 1e5), useBytes = TRUE), fixed = TRUE, useBytes = TRUE)) hi <- mid else lo <- mid
        Sys.sleep(pause)
      }
      if (lo) { year <- y; break }
    }
    if (!lo) gly_stop("no protocol of the Finnish parliament found")
    append <- FALSE; total <- 0; done <- 0
    for (i in seq(lo, max(1, lo - sittings - 30))) {
      p <- doc_page(s, paste0(api, i, "%2F", year, "%20vp"), "finland.protocol", server = paste0("PTK ", i, "/", year), append = append)
      append <- TRUE; total <- total + p$N
      if (p$N) done <- done + 1
      if (done >= sittings || take(total)) break
    }
  } else if (platform == "pubmed") {
    api <- "https://eutils.ncbi.nlm.nih.gov/entrez/eutils"
    r <- doc_page(s, paste0(api, "/esearch.fcgi?db=pubmed&retmode=json&retmax=", min(limit, 9999), "&sort=pub+date&term=", enc,
                  if (nzchar(paste0(day1, day2))) paste0("&datetype=pdat&mindate=", gsub("-", "/", if (nzchar(day1)) day1 else "1800-01-01"),
                                                         "&maxdate=", gsub("-", "/", if (nzchar(day2)) day2 else "3000-01-01"))),
                  "map.pubmed", server = "items=none;more=esearchresult.idlist")
    ids <- r$words
    a <- "MedlineCitation.Article"; dp <- paste0(a, ".Journal.JournalIssue.PubDate")
    spec <- paste0("items=PubmedArticleSet.PubmedArticle;id=MedlineCitation.PMID;author=", a, ".AuthorList.Author.LastName",
      ";date={", dp, ".Year}-{", dp, ".Month}-{", dp, ".Day}|", dp, ".MedlineDate;title=", a, ".ArticleTitle;text=", a,
      ".Abstract.AbstractText;url=https://pubmed.ncbi.nlm.nih.gov/{MedlineCitation.PMID}/;party=", a, ".Journal.Title")
    append <- FALSE
    if (length(ids)) for (batch in split(ids, (seq_along(ids) - 1) %/% 150)) {
      doc_page(s, paste0(api, "/efetch.fcgi?db=pubmed&retmode=xml&id=", paste0(batch, ",", collapse = "")), "map.pubmed",
               server = spec, append = append)
      append <- TRUE
    }
  } else if (platform == "regulations") {
    api <- "https://api.regulations.gov/v4/comments"
    spec <- paste0("items=data;id=id;author=attributes.firstName+attributes.lastName;name=attributes.organization",
      ";date=attributes.postedDate;title=attributes.title;text=attributes.comment;language==en",
      ";replyto=attributes.commentOnDocumentId;party=attributes.agencyId;url=https://www.regulations.gov/comment/{id}")
    append <- FALSE; total <- 0; pg <- 1
    repeat {
      r <- doc_page(s, paste0(api, "?filter%5BsearchTerm%5D=", enc,
        if (nzchar(day1)) paste0("&filter%5BpostedDate%5D%5Bge%5D=", day1), if (nzchar(day2)) paste0("&filter%5BpostedDate%5D%5Ble%5D=", day2),
        "&sort=-postedDate&page%5Bsize%5D=25&page%5Bnumber%5D=", pg),
                    "map.regulations", server = "items=none;more=data.id", append = append, service = "datagov")
      append <- TRUE
      if (!length(r$words)) break
      before <- total
      for (id in r$words) {
        if (take(total)) break
        p <- doc_page(s, paste0(api, "/", id), "map.regulations", server = spec, append = TRUE, service = "datagov")
        total <- total + p$new
      }
      if (take(total) || pg >= 20 || total == before) break
      pg <- pg + 1
    }
  } else if (platform == "podcast") {
    spec <- "items=rss.channel.item;id=guid|link;title=title;date=pubDate;url=link;text=podcast:transcript[@type=text/vtt].@url|podcast:transcript.@url"
    list_csv <- tempfile("gly_list", fileext = ".csv")
    on.exit(unlink(c(list_csv, paste0(list_csv, ".ids"))), add = TRUE)
    doc_page(s, value, "map.podcast", server = spec, csv = list_csv)
    items <- read_doc_csv(list_csv)
    items <- items[startsWith(items$text, "http"), , drop = FALSE]
    items <- utils::head(items, limit)
    if (!nrow(items)) gly_stop("this feed offers no transcripts (no podcast:transcript in its items)")
    append <- FALSE
    for (i in seq_len(nrow(items))) {
      link <- sub(";", "", strsplit(items$text[i], " +")[[1]][1], fixed = TRUE)
      about <- paste(gsub("|", " ", items$id[i], fixed = TRUE), items$date[i], gsub("|", " ", items$title[i], fixed = TRUE), items$url[i], sep = "|")
      doc_page(s, link, "podcast.transcript", server = about, append = append)
      append <- TRUE
    }
  } else if (platform == "sec") {
    cik <- value
    if (!grepl("^[0-9]+$", cik)) {
      doc_get(s, "https://www.sec.gov/files/company_tickers.json", service = "sec")
      companies <- read_json_file(s$page)
      hit <- Filter(function(x) identical(j_s(x, "ticker"), toupper(value)), companies)
      if (!length(hit)) gly_stop("the SEC lists no company with this ticker")
      cik <- j_s(hit[[1]], "cik_str")
    }
    ten <- formatC(as.numeric(cik), width = 10, flag = "0", format = "d")
    form <- if (is.null(form)) "10-K" else form
    r <- doc_page(s, paste0("https://data.sec.gov/submissions/CIK", ten, ".json"), "sec.list", server = form, service = "sec")
    lines <- utils::head(r$more[nzchar(r$more)], min(limit, 20))
    if (!length(lines)) gly_stop("no filing of form ", form, " among the recent ones")
    append <- FALSE
    for (line in lines) {
      url <- sub("^.*\\|(https://)", "\\1", line)
      doc_page(s, url, "sec.page", server = line, append = append, service = "sec")
      append <- TRUE
    }
  } else if (platform == "wikipedia") {
    lang <- if (is.null(language)) "en" else tolower(language)
    value <- gsub(" ", "_", sub("^Talk:", "", sub("^.*/wiki/", "", value)), fixed = TRUE)
    enc <- url_enc(value)
    doc_page(s, paste0("https://", lang, ".wikipedia.org/w/index.php?title=Talk:", enc, "&action=raw"), "wikipedia.talk",
             server = paste0(value, "|https://", lang, ".wikipedia.org/wiki/Talk:", enc))
  } else if (platform == "discourse") {
    server <- sub("/$", "", sub("^https?://", "", tolower(server)))
    # an address copied from the browser
    server <- sub("/(latest|top|categories|c/.*|t/.*)(\\.json)?$", "", server)
    if (what == "thread") {
      if (length(m <- re_first("^https?://([^/]+)/t/(.*/)?([0-9]+)", value))) { server <- m[2]; value <- m[4] }
      else value <- sub("^.*/", "", value)
    }
    if (!nzchar(server)) gly_stop("say which forum to ask: server = \"meta.discourse.org\", for example")
    topics <- value; append <- FALSE
    if (what == "latest") {
      r <- doc_page(s, paste0("https://", server, "/latest.json"), "map.discourse", server = "items=none;more=topic_list.topics.id")
      topics <- r$words; append <- TRUE
    }
    spec <- paste0("items=post_stream.posts;id=id;author=username;name=name;date=created_at;title=topic_slug;text=cooked",
      ";url=https://", server, "{post_url};replyto=reply_to_post_number")
    total <- 0
    for (t in topics) {
      pg <- 1
      repeat {
        r <- doc_page(s, paste0("https://", server, "/t/", t, ".json?page=", pg), "map.discourse", server = spec, append = append)
        append <- TRUE; total <- total + r$new
        if (r$N < 20 || !r$new || take(total) || pg >= 50) break
        pg <- pg + 1
      }
      if (take(total)) break
    }
  } else if (platform == "globalvoices") {
    # the feed, not the other interface of the site: only the feed names the authors, which the licence asks for
    lang <- if (is.null(language)) "en" else tolower(language)
    if (!grepl("^[a-z]{2,3}$", lang)) gly_stop("language is a code such as \"es\" or \"fr\"")
    first <- paste0("https://", if (lang != "en") paste0(lang, "."), "globalvoices.org/?feed=rss2", if (what == "search") paste0("&s=", enc))
    spec <- paste0("items=rss.channel.item;id=guid|link;author=dc:creator;date=pubDate;title=title;text=content:encoded|description;url=link;language==", lang)
    # the site asks for ten seconds between requests
    if (pause > 0) s$pause <- max(pause, 10)
    append <- FALSE
    for (pg in 1:200) {
      r <- doc_page(s, paste0(first, "&paged=", pg), "map.globalvoices", server = spec, append = append)
      append <- TRUE
      day <- as.Date(substr(read_doc_csv(csv)$date, 1, 10))
      # the feed cannot be asked for a period: count what falls inside, stop when the pages are older
      inside <- (is.null(since) | day >= since %||% today) & (is.null(until) | day <= until %||% today)
      if (r$N < 15 || take(sum(inside, na.rm = TRUE)) || (!is.null(since) && all(utils::tail(day, r$N) < since))) break
    }
  } else if (platform == "govuk") {
    api <- paste0("https://www.gov.uk/api/search.json?", paste0("filter_content_store_document_type=",
      c("press_release", "news_story", "speech", "written_statement"), collapse = "&"), "&order=-public_timestamp&fields=link&count=50")
    if (what == "search") api <- paste0(api, "&q=", enc)
    if (nzchar(paste0(day1, day2))) api <- paste0(api, "&filter_public_timestamp=",
      paste(c(if (nzchar(day1)) paste0("from:", day1), if (nzchar(day2)) paste0("to:", day2)), collapse = ","))
    spec <- paste0("items=.;id=content_id;author=links.organisations.title;date=public_updated_at|first_published_at;title=title",
      ";text=details.body|description;url=https://www.gov.uk{base_path};language=locale;party=document_type")
    append <- FALSE; total <- 0; start <- 0
    repeat {
      r <- doc_page(s, paste0(api, "&start=", start), "map.govuk", server = "items=none;more=results.link", append = append)
      append <- TRUE
      links <- r$words[startsWith(r$words, "/")]
      for (link in links) {
        if (take(total)) break
        p <- doc_page(s, paste0("https://www.gov.uk/api/content", link), "map.govuk", server = spec, append = TRUE)
        total <- total + p$new
      }
      start <- start + 50
      if (length(r$words) < 50 || take(total) || start >= 10000) break
    }
  } else if (platform %in% further_sources) {
    service <- ""; start <- NULL; param <- NULL; paging <- "none"
    if (platform == "canada") {
      first <- "https://api.openparliament.ca/speeches/?format=json&limit=100"
      spec <- "items=objects;id=url;author=attribution.en;date=time;text=content.en|content.fr;language==en;url=https://openparliament.ca{url};next=pagination.next_url"
      paging <- "link"; param <- "https://api.openparliament.ca"
    } else if (platform == "switzerland") {
      lang <- if (is.null(language)) "DE" else toupper(language)
      filter <- paste0("Language%20eq%20'", lang, "'%20and%20Type%20eq%201")
      if (what == "search") filter <- paste0(filter, "%20and%20substringof('", enc, "',Text)")
      first <- paste0("https://ws.parlament.ch/odata.svc/Transcript?%24filter=", filter, "&%24orderby=MeetingDate%20desc&%24top=100&%24format=json")
      spec <- paste0("items=d.results|d;id=ID;author=SpeakerFullName;name=SpeakerFunction;date=MeetingDate;text=Text;party=ParlGroupAbbreviation;title=CouncilName;language==", tolower(lang))
      paging <- "offset"; param <- "%24skip"
    } else if (platform == "federalregister") {
      first <- "https://www.federalregister.gov/api/v1/documents.json?per_page=100&order=newest"
      if (what == "search") first <- paste0(first, "&conditions%5Bterm%5D=", enc)
      if (!is.null(since)) first <- paste0(first, "&conditions%5Bpublication_date%5D%5Bgte%5D=", from)
      if (!is.null(until)) first <- paste0(first, "&conditions%5Bpublication_date%5D%5Blte%5D=", to)
      spec <- "items=results;id=document_number;author=agencies.name;date=publication_date;title=title;text=title+abstract;url=html_url;party=type;next=next_page_url;language==en"
      paging <- "link"
    } else if (platform == "manifesto") {
      first <- paste0("https://manifesto-project.wzb.eu/api/v1/texts_and_annotations?version=", if (is.null(version)) "2025-1" else version)
      for (k in strsplit(value, " +")[[1]]) first <- paste0(first, "&keys%5B%5D=", k)
      spec <- "items=items;id=key;author=key;title=key;text=items.text"; service <- "manifesto"
    } else if (platform == "petitions") {
      first <- "https://petition.parliament.uk/petitions.json?state=all"
      if (what == "search") first <- paste0(first, "&q=", enc)
      spec <- "items=data;id=id;date=attributes.created_at;title=attributes.action;likes=attributes.signature_count;text=attributes.action+attributes.background+attributes.additional_details;language==en;url=https://petition.parliament.uk/petitions/{id};next=links.next"
      paging <- "link"
    } else if (platform == "gdelt") {
      first <- paste0("https://api.gdeltproject.org/api/v2/doc/doc?query=", enc, "&mode=artlist&format=json&maxrecords=", min(limit, 250), "&sort=datedesc",
                      if (nzchar(day1)) paste0("&startdatetime=", gsub("-", "", day1), "000000"), if (nzchar(day2)) paste0("&enddatetime=", gsub("-", "", day2), "235959"))
      spec <- "items=articles;id=url;author=domain;date=seendate;title=title;text=title;url=url;language=language;party=sourcecountry"
    } else if (platform == "mediacloud") {
      first <- paste0("https://search.mediacloud.org/api/search/story-list?q=", enc, "&start=", if (nzchar(day1)) day1 else format(today - 30),
                      "&end=", if (nzchar(day2)) day2 else format(today), "&platform=onlinenews-mediacloud&page_size=100")
      spec <- "items=stories;id=id|url;author=media_name;date=publish_date;title=title;text=title;url=url;language=language;next=pagination_token"
      paging <- "token"; param <- "pagination_token"; service <- "mediacloud"
      # the service allows two requests a minute
      if (pause > 0) s$pause <- max(pause, 30)
    } else if (platform == "rss") {
      first <- value
      spec <- "items=rss.channel.item|rdf:RDF.item|feed.entry;id=guid|id|link;author=dc:creator|author.name|author;date=pubDate|dc:date|published|updated;title=title;text=content:encoded|description|content|summary|title;url=link[@rel=alternate].@href|link.@href|link"
    } else if (platform == "openalex") {
      # the dates go with the request: filtering afterwards would cut a list that limit had already cut
      period <- c(if (nzchar(day1)) paste0("from_publication_date:", day1), if (nzchar(day2)) paste0("to_publication_date:", day2))
      query <- if (titleabstract) "" else paste0("search=", enc, "&")
      if (titleabstract) period <- c(paste0("title_and_abstract.search:", url_enc(gsub(",", " ", value, fixed = TRUE))), period)
      if (length(period)) query <- paste0(query, "filter=", paste(period, collapse = ","), "&")
      first <- paste0("https://api.openalex.org/works?", query, "per-page=100&select=id,title,publication_date,authorships,abstract_inverted_index,cited_by_count,language,doi,primary_location")
      spec <- "items=results;id=id;author=authorships.author.display_name;date=publication_date;title=title;text=inverted:abstract_inverted_index;url=doi|id;likes=cited_by_count;language=language;party=primary_location.source.display_name;next=meta.next_cursor"
      # without a key OpenAlex refuses its cursor after the first page: count pages instead
      if (!nzchar(get_key("openalex", keyfile))) { paging <- "number"; start <- 1; param <- "page" }
      else { first <- paste0(first, "&cursor=%2A"); paging <- "token"; param <- "cursor"; service <- "openalex" }
    } else if (platform == "crossref") {
      first <- paste0("https://api.crossref.org/works?query=", enc, "&rows=100&filter=has-abstract:true", if (nzchar(day1)) paste0(",from-pub-date:", day1),
                      if (nzchar(day2)) paste0(",until-pub-date:", day2), "&select=DOI,title,author,issued,abstract,container-title,is-referenced-by-count,URL")
      spec <- "items=message.items;id=DOI;author=author.family;date=issued.date-parts;title=title;text=abstract;url=URL;likes=is-referenced-by-count;party=container-title;next=message.next-cursor"
      first <- paste0(first, "&cursor=%2A"); paging <- "token"; param <- "cursor"
    } else if (platform == "arxiv") {
      first <- paste0("https://export.arxiv.org/api/query?search_query=all:%22", enc, "%22",
                      if (nzchar(paste0(day1, day2))) paste0("+AND+submittedDate:%5B", gsub("-", "", if (nzchar(day1)) day1 else "1900-01-01"), "0000+TO+",
                                                             gsub("-", "", if (nzchar(day2)) day2 else "2999-12-31"), "2359%5D"), "&sortBy=submittedDate&sortOrder=descending&max_results=100")
      spec <- "items=feed.entry;id=id;author=author.name;date=published;title=title;text=summary;url=id;party=arxiv:primary_category.@term|category.@term;language==en"
      paging <- "offset"; param <- "start"
      if (pause > 0) s$pause <- max(pause, 3)
    } else if (platform == "courtlistener") {
      first <- paste0("https://www.courtlistener.com/api/rest/v4/search/?type=o&order_by=dateFiled%20desc&q=", enc,
                      if (nzchar(day1)) paste0("&filed_after=", day1), if (nzchar(day2)) paste0("&filed_before=", day2))
      spec <- "items=results;id=cluster_id;author=judge;date=dateFiled;title=caseName;text=opinions.snippet;url=https://www.courtlistener.com{absolute_url};party=court;next=next;language==en"
      paging <- "link"; service <- "courtlistener"
    }
    doc_pages(s, first, paste0("map.", platform), spec, paging, param, start, limit, service)
  } else {
    docs_reviews(s, platform, what, value, enc, limit, sitting, sittings, term, house, since, until, language)
  }
  d <- shape_docs(read_doc_csv(csv), platform)
  if (platform == "hansard") d <- hansard_parties(s, d)
  list(data = d, requests = s$n, cut = isTRUE(s$cut))
}

# reviews, the parliaments of Germany, the United Kingdom and Sweden, prediction markets
docs_reviews <- function(s, platform, what, value, enc, limit, sitting, sittings, term, house, since, until, language) {
  take <- function(total) { full <- total >= limit; if (full) s$cut <- TRUE; full }
  append <- FALSE; total <- 0
  page <- function(url, kind, server = "") {
    r <- doc_page(s, url, kind, server = server, append = append)
    append <<- TRUE
    r
  }
  if (platform == "steam") {
    app <- sub("^.*/app/([0-9]+).*$", "\\1", value)
    if (!grepl("^[0-9]+$", app)) gly_stop("product is the link of a game in the Steam store, or its number")
    lang <- tolower(if (is.null(language)) "english" else language)
    cursor <- "*"
    repeat {
      input <- sprintf("{\"appid\":%s,\"filter\":1,\"purchase_type\":1,\"num_per_page\":100,\"languages\":[\"%s\"],\"cursor\":\"%s\"}", app, lang, cursor)
      r <- page(paste0("https://api.steampowered.com/IUserReviewsService/GetAppReviews/v1/?input_json=", url_enc(input)), "steam.reviews", app)
      total <- total + r$new
      if (!r$new || take(total) || !nzchar(r$nxt) || r$nxt == cursor || s$n >= 1000) break
      cursor <- r$nxt
    }
  } else if (platform == "manifold") {
    slug <- url_enc(sub("^.*/", "", sub("[?#].*$", "", value)))
    e <- doc_page(s, paste0("https://api.manifold.markets/v0/slug/", slug), "manifold.market")
    pg <- 0
    repeat {
      r <- page(paste0("https://api.manifold.markets/v0/comments?contractId=", e$nxt, "&limit=1000&page=", pg), "manifold.comments", e$more[1])
      total <- total + r$new
      if (r$N < 1000 || !r$new || take(total) || pg >= 100) break
      pg <- pg + 1
    }
  } else if (platform == "riksdag") {
    r <- doc_page(s, paste0("https://data.riksdagen.se/anforandelista/?sz=", min(limit, 1000), "&utformat=json"), "riksdag.list")
    speeches <- r$words
    gly_say("reading ", length(speeches), " speeches, one request each")
    for (sp in speeches) page(paste0("https://data.riksdagen.se/anforande/", sp, "/json"), "riksdag.speech")
  } else if (platform == "bundestag") {
    protocol <- function(n) sprintf("https://dserver.bundestag.de/btp/%d/%d%03d.xml", term, term, n)
    if (what == "sitting") from <- to <- sitting
    else {
      # the protocols are numbered through a term: the newest is the highest number there is
      lo <- 0; hi <- 400
      while (hi - lo > 1) {
        mid <- (lo + hi) %/% 2
        ok <- tryCatch({ doc_get(s, protocol(mid)); TRUE }, gly_fetch_error = function(e) FALSE)
        if (ok) lo <- mid else hi <- mid
      }
      if (!lo) gly_stop("no protocol of term ", term, " could be read from dserver.bundestag.de")
      to <- lo; from <- max(1, to - sittings + 1)
    }
    for (i in seq(to, from)) {
      r <- page(protocol(i), "bundestag.protocol", protocol(i))
      total <- total + r$N
      if (take(total)) break
    }
    gly_say("Bundestag, term ", term, if (from == to) paste0(", sitting ", to) else paste0(", sittings ", from, " to ", to))
  } else {
    server <- ""
      first <- "https://hansard-api.parliament.uk/search/contributions/Spoken.json?queryParameters.take=100&queryParameters.orderBy=SittingDateDesc"
      if (what == "search") first <- paste0(first, "&queryParameters.searchTerm=", enc)
      if (house != "") first <- paste0(first, "&queryParameters.house=", house)
      if (!is.null(since)) first <- paste0(first, "&queryParameters.startDate=", format(since))
      if (!is.null(until)) first <- paste0(first, "&queryParameters.endDate=", format(until))
      kind <- "hansard.spoken"
    url <- first; skip <- 0; requests <- 0
    repeat {
      r <- tryCatch(page(url, kind, server), gly_fetch_error = function(e) {
        if (requests == 0 || !is.null(since) || !is.null(until)) stop(e)
        NULL
      })
      if (is.null(r)) {
        gly_say("note: Parliament sends only the first 100 speeches unless you give a first day. For more, add since = \"2026-01-01\", for example.")
        break
      }
      # who spoke, by number: kept aside for the parties
      gly_parse_cpp("map.hansard", s$page, s$who, "items=Results;id=ContributionExtId;author=MemberId", requests > 0)
      requests <- requests + 1
      total <- total + r$new
      if (!r$new || take(total) || s$n >= 1000) break
      # newest first: stop once a whole page is older than since
      if (!is.null(since) && all_older(s$page, since)) break
      skip <- skip + 100
      hits <- suppressWarnings(as.numeric(r$nxt))
      if (!is.na(hits) && skip >= hits) break
      url <- paste0(first, "&queryParameters.skip=", skip)
    }
  }
  invisible(NULL)
}

# Hansard names the party only the first time a member speaks in a debate. Carry it to the member's other
# contributions, and ask the Members service about those never labelled: the party they belonged to on that day.
hansard_parties <- function(s, d) {
  who <- read_doc_csv(s$who)
  unlink(c(s$who, paste0(s$who, ".ids")))
  if (is.null(who) || !nrow(d)) return(d)
  member <- who$author[match(d$id, who$id)]
  member[is.na(member) | member == "0"] <- ""
  known <- d$party != "" & member != ""
  from_label <- d$party[known][match(member, member[known])]
  fill <- d$party == "" & !is.na(from_label) & member != ""
  d$party[fill] <- from_label[fill]
  ask <- unique(member[d$party == "" & member != ""])
  if (!length(ask)) return(d)
  gly_say("looking up the party of ", length(ask), " members, one request each")
  lost <- 0
  for (m in ask) {
    csv <- tempfile("gly_party", fileext = ".csv")
    ok <- tryCatch({
      doc_page(s, paste0("https://members-api.parliament.uk/api/Members/History?ids=", m), "map.hansard",
               server = "items=value.partyHistory;id=startDate;date=startDate;party=party.abbreviation", csv = csv)
      TRUE
    }, gly_fetch_error = function(e) FALSE)
    h <- if (ok) read_doc_csv(csv)
    unlink(c(csv, paste0(csv, ".ids")))
    if (is.null(h) || !nrow(h)) { lost <- lost + 1; next }
    h <- h[order(h$date), ]
    for (i in which(d$party == "" & member == m)) {
      before <- which(substr(h$date, 1, 10) <= format(d$date[i], "%Y-%m-%d"))
      d$party[i] <- h$party[if (length(before)) max(before) else 1]
    }
  }
  if (lost) gly_say("(the party of ", lost, " members could not be looked up)")
  d
}

# collections that are files: ParlaMint and the UN General Debate corpus in a folder, the BIS speeches as a download
docs_files <- function(platform, folder, year, limit, since, until, s) {
  if (platform == "centralbanks") {
    dir <- file.path(tempdir(), paste0("gly_bis_", year))
    dir.create(dir, showWarnings = FALSE)
    zip <- tempfile(fileext = ".zip")
    on.exit(unlink(c(zip, dir), recursive = TRUE))
    s$n <- 1L
    if (!is.null(mock_dir())) ok <- file.copy(file.path(mock_dir(), "speeches.zip"), zip)
    else {
      res <- http_once(paste0("https://www.bis.org/pages/download-central-bankers-speeches/speeches-", year, ".zip"))
      ok <- res$ok
      if (ok) writeBin(res$body, zip)
    }
    if (!ok) gly_stop("the speeches of ", year, " could not be downloaded from bis.org")
    # only the plain .csv files, under their base names: an archive cannot write elsewhere
    inside <- utils::unzip(zip, list = TRUE)$Name
    inside <- inside[grepl("\\.csv$", inside) & !grepl("(^/|\\.\\.)", inside)]
    if (!length(inside)) gly_stop("the download holds no speeches")
    utils::unzip(zip, files = inside[1], exdir = dir, junkpaths = TRUE)
    d <- utils::read.csv(file.path(dir, basename(inside[1])), colClasses = "character", check.names = FALSE,
                         na.strings = character(), encoding = "UTF-8")
    pick <- function(v) if (v %in% names(d)) d[[v]] else rep("", nrow(d))
    d <- data.frame(platform = "centralbanks", id = pick("url"), author = pick("author"), name = "", date = substr(pick("date"), 1, 10),
      text = pick("text"), party = "", title = pick("title"), language = "en", url = pick("url"), stringsAsFactors = FALSE)
  } else {
    if (!nzchar(folder)) gly_stop("folder is the folder that holds the collection")
    d <- if (platform == "ungd") read_ungd(folder) else read_parlamint(folder)
    if (is.null(d) || !nrow(d)) gly_stop("no files of this collection in ", folder, " (see ?gleanly)")
  }
  day <- as.Date(substr(d$date, 1, 10), format = "%Y-%m-%d")
  if (!is.null(since)) { keep <- !is.na(day) & day >= since; d <- d[keep, ]; day <- day[keep] }
  if (!is.null(until)) { keep <- !is.na(day) & day <= until; d <- d[keep, ]; day <- day[keep] }
  d <- d[order(d$date, d$id, decreasing = c(TRUE, FALSE), method = "radix"), ]
  d <- utils::head(d, limit)
  for (v in c("replyto", "likes", "reposts", "replies", "rating")) d[[v]] <- rep("", nrow(d))
  d$repost <- rep("0", nrow(d))
  d
}

# the text files of a folder and of the folders in it
corpus_files <- function(folder) sort(unique(list.files(folder, pattern = "\\.txt$", recursive = TRUE, full.names = TRUE)))

whole_file <- function(path) {
  x <- readChar(path, file.size(path), useBytes = TRUE)
  Encoding(x) <- "UTF-8"
  if (startsWith(x, intToUtf8(65279))) substring(x, 2) else x
}

doc_row <- function(platform, id, author, name, date, text, party, title, language) {
  data.frame(platform = platform, id = id, author = author, name = name, date = date, text = text, party = party,
             title = title, language = language, url = "", stringsAsFactors = FALSE)
}

# UN General Debate: files named COUNTRY_session_year.txt, one speech each
read_ungd <- function(folder) {
  bind_rows(lapply(corpus_files(folder), function(path) {
    base <- sub("\\.txt$", "", basename(path))
    m <- re_first("^([A-Z][A-Z][A-Z]?)_([0-9]+)_([0-9]{4})$", base)
    if (is.null(m)) return(NULL)
    doc_row("ungd", base, m[2], "", paste0(m[4], "-09-01"), whole_file(path), "", paste("session", m[3]), "en")
  }))
}

# ParlaMint: files ParlaMint-XX_date-...txt (id, tab, speech) with their ...-meta.tsv
read_parlamint <- function(folder) {
  bind_rows(lapply(corpus_files(folder), function(path) {
    base <- sub("\\.txt$", "", basename(path))
    meta_file <- sub("\\.txt$", "-meta.tsv", path)
    if (!startsWith(base, "ParlaMint") || !file.exists(meta_file)) return(NULL)
    meta <- readLines(meta_file, encoding = "UTF-8", warn = FALSE)
    if (length(meta) < 2) return(NULL)
    cells <- function(line) strsplit(paste0(line, "\t "), "\t", fixed = TRUE)[[1]]
    head <- cells(meta[1])
    rows <- lapply(meta[-1], cells)
    at <- match("ID", head)
    names(rows) <- vapply(rows, function(r) if (!is.na(at) && at <= length(r)) r[at] else "", "")
    cell <- function(r, name) {
      i <- match(name, head)
      if (is.na(i) || i > length(r) || r[i] == "-") "" else r[i]
    }
    lines <- readLines(path, encoding = "UTF-8", warn = FALSE)
    lines <- lines[grepl("\t", lines, fixed = TRUE)]
    bind_rows(lapply(lines, function(line) {
      tab <- regexpr("\t", line, fixed = TRUE)
      key <- substr(line, 1, tab - 1)
      r <- rows[[key]] %||% character()
      doc_row("parlamint", key, cell(r, "Speaker_name"), cell(r, "Speaker_role"), cell(r, "Date"),
              substring(line, tab + 1), cell(r, "Speaker_party"), cell(r, "Title"), cell(r, "Lang"))
    }))
  }))
}
