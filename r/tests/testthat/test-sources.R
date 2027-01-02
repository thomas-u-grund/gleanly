# the same made-up answers and the same expectations as stata/tests/stata/test_sources_more.do
one <- function(source, ..., folder = source) {
  use_mock(further(folder), env = parent.frame())
  get_text(source, ...)
}
day <- function(d) format(d$date, "%Y-%m-%d", tz = "UTC")

test_that("parliaments are read", {
  d <- one("switzerland", latest = TRUE, limit = 1)
  expect_equal(d$author[1], "Anna Muster"); expect_equal(d$party[1], "S")
  expect_equal(d$text[1], "Erste Rede."); expect_equal(day(d)[1], "2026-03-01")
  d <- one("canada", latest = TRUE)
  expect_equal(nrow(d), 1); expect_equal(d$text, "Hello & welcome.")
  expect_equal(d$url, "https://openparliament.ca/debates/x/1/")
  d <- one("europarl", latest = TRUE, limit = 1, year = 2026)
  expect_equal(nrow(d), 1); expect_equal(d$author, "Ana Speaker"); expect_equal(d$party, "S&D")
  expect_equal(d$text, "The vote matters.")
  d <- one("congress", latest = TRUE, limit = 1)
  expect_equal(d$title, "House: PRAYER"); expect_match(d$text, "The Chaplain offered a prayer.", fixed = TRUE)
  expect_false(grepl("gpo.gov", d$text, fixed = TRUE))
  d <- one("austria", latest = TRUE, limit = 1)
  expect_equal(d$author, "Dr. Max Muster"); expect_equal(d$party, "FPÖ")
  expect_match(d$text, "Zweiter Absatz."); expect_false(grepl("Beifall", d$text))
  d <- one("norway", latest = TRUE)
  expect_equal(d$author, "Hans Askjer"); expect_equal(d$party, "KrF"); expect_match(d$text, "et forslag")
  expect_equal(day(d), "2026-12-17")
})

test_that("government, news and research are read", {
  d <- one("manifesto", party = "41113_202109")
  expect_equal(d$text, "First sentence.\nSecond sentence."); expect_equal(d$id, "41113_202109")
  d <- one("courtlistener", search = "x", limit = 1)
  expect_equal(d$title[1], "A v. B"); expect_equal(d$text[1], "The court holds.")
  expect_equal(d$url[1], "https://www.courtlistener.com/opinion/7/a-v-b/")
  d <- one("petitions", latest = TRUE)
  expect_equal(d$likes, 12); expect_match(d$text, "Because.")
  d <- one("gdelt", search = "x")
  expect_equal(d$title[1], "Title one"); expect_equal(day(d)[1], "2026-12-20"); expect_equal(d$category[1], "Norway")
  d <- one("openalex", search = "x")
  expect_equal(d$text[1], "Text analysis works"); expect_equal(d$author[1], "A One; B Two")
  expect_equal(d$likes[1], 3); expect_equal(d$category[1], "A Journal")
  d <- one("crossref", search = "x", limit = 1)
  expect_equal(d$author[1], "One; Two"); expect_equal(d$text[1], "An abstract."); expect_equal(day(d)[1], "2026-03-01")
  d <- one("arxiv", search = "x", limit = 1)
  expect_equal(d$text[1], "We study things here."); expect_equal(d$author[1], "X Y; Z W"); expect_equal(d$category[1], "cs.CL")
  d <- one("rss", feed = "https://r.example/feed")
  expect_equal(d$title[1], "News one"); expect_equal(d$text[1], "What happened."); expect_equal(d$url[1], "https://r.example/1")
  expect_equal(format(d$date[1], "%Y-%m-%d %H:%M:%S"), "2026-12-27 06:14:00")
  d <- one("pubmed", search = "x", limit = 1)
  expect_equal(d$title[1], "On words here."); expect_equal(d$text[1], "First part.\nSecond part.")
  expect_equal(d$author[1], "Lee"); expect_equal(day(d)[1], "2026-03-01")
  d <- one("regulations", search = "x", limit = 1)
  expect_equal(d$author[1], "Kim Park"); expect_equal(d$category[1], "EPA"); expect_match(d$text[1], "Strongly.")
  d <- one("federalregister", latest = TRUE)
  expect_equal(d$author, "EPA"); expect_match(d$text, "It rules.")
})

test_that("communities, podcasts and filings are read", {
  d <- one("wikipedia", thread = "Sociology")
  expect_equal(nrow(d), 2); expect_equal(d$author[2], "Bob"); expect_equal(d$replyto[2], d$id[1])
  expect_match(d$text[2], "I think so."); expect_equal(d$title[1], "A question")
  d <- one("podcast", feed = "https://p.example/feed")
  expect_equal(d$author, c("Alban", "Jordan")); expect_equal(d$text[1], "All right. Let us start.")
  d <- one("sec", company = "ACME", limit = 1)
  expect_equal(d$author, "Acme Inc."); expect_equal(d$title, "10-K"); expect_equal(d$text, "Risk factors.")
  d <- one("stackexchange", search = "x", limit = 1)
  expect_equal(d$text[1], "How & why Help."); expect_equal(d$likes[1], 2)
  d <- one("github", repository = "o/r", limit = 1)
  expect_equal(d$author[1], "dev"); expect_match(d$text[1], "a < b fails", fixed = TRUE)
  d <- one("discourse", latest = TRUE, server = "f.example")
  expect_equal(d$author, "u"); expect_equal(d$text, "Hello."); expect_equal(d$url, "https://f.example/t/hi/9/1")
})

test_that("collections in folders are read", {
  d <- get_text("ungd", folder = further("ungd_files"))
  expect_equal(d$author, "NOR"); expect_match(d$text, "\"quotes\""); expect_equal(format(d$date, "%Y"), "2023")
  d <- get_text("parlamint", folder = further("parlamint_files"))
  expect_equal(d$author, "Doe, Jane"); expect_equal(d$party, "LAB"); expect_match(d$text, "\"quoted\"")
})

test_that("every source has the same columns", {
  want <- c("platform", "id", "author", "name", "date", "text", "replyto", "url", "likes", "reposts", "replies",
            "language", "repost", "rating", "party", "title", "category")
  d <- one("canada", latest = TRUE)
  expect_identical(names(d), want)
  expect_s3_class(d$date, "POSIXct")
  use_mock(social("mock_hn"))
  h <- get_text("hn", frontpage = TRUE)
  expect_identical(names(h)[seq_along(want)], want)
})

test_that("Global Voices, GOV.UK and Media Cloud are read", {
  d <- one("globalvoices", latest = TRUE)
  expect_equal(d$author, c("Ana Writer", "Ben Writer")); expect_equal(d$text[1], "Full text 1.")
  d <- one("globalvoices", latest = TRUE, since = "2026-03-02")
  expect_equal(d$title, "One")
  d <- one("govuk", search = "x")
  expect_equal(d$text, c("Body of A.", "Summary B.")); expect_equal(d$author[1], "Home Office")
  expect_equal(d$category[1], "press_release"); expect_equal(d$url[1], "https://www.gov.uk/government/news/a")
  d <- one("mediacloud", search = "x", since = "2026-03-01", until = "2026-03-31")
  expect_equal(d$author, "example.org"); expect_equal(d$text, "A headline")
  expect_match(asked(1), "start=2026-03-01&end=2026-03-31", fixed = TRUE)
})

test_that("German and French talk pages are read, with their time zones", {
  page <- tempfile(); csv <- tempfile()
  writeLines(enc2utf8(c("== Frage ==",
    "Stimmt das? [[Benutzer:Anna|Anna]] ([[Benutzer Diskussion:Anna|Diskussion]]) 10:15, 3. M\u00e4rz 2026 (CET)",
    ":Ja. --[[Benutzerin:Berta|Berta]] 12:30, 4. Okt. 2025 (CEST)",
    "== Question ==",
    "Vraiment ? [[Utilisateur:Chlo\u00e9|Chlo\u00e9]] ([[Discussion utilisateur:Chlo\u00e9|d]]) 11 d\u00e9cembre 2023 \u00e0 11:46 (CET)")), page, useBytes = TRUE)
  gleanly:::gly_parse_cpp("wikipedia.talk", page, csv, "P|https://x.example", FALSE)
  d <- utils::read.csv(csv, encoding = "UTF-8")
  expect_equal(d$author, c("Anna", "Berta", "Chlo\u00e9"))
  expect_equal(substr(d$date, 1, 16), c("2026-03-03T09:15", "2025-10-04T10:30", "2023-12-11T10:46"))
  expect_equal(d$text, c("Stimmt das?", "Ja.", "Vraiment ?"))
})

test_that("mistakes in what is asked for are named", {
  expect_error(gleanly("hackernews", account = c("a", "b")), "one account at a time")
  expect_error(gleanly("hackernews", search = " "), "search is empty")
  expect_error(gleanly("hackernews", search = "a", limit = 2.5), "whole number")
  expect_error(gleanly("austria", latest = TRUE, house = "upper"), "house is nr or br")
})

test_that("a search on GOV.UK that finds nothing gives an empty table", {
  made_mock(govuk_1.json = '{"results": []}')
  expect_equal(nrow(get_text("govuk", search = "x")), 0)
})
