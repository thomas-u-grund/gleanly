# the same made-up answers and the same expectations as stata/tests/stata/test_web.do
test_that("Project Gutenberg is searched and books are stripped of header and licence", {
  use_mock(further("gutenberg"))
  d <- get_text("gutenberg", search = "alice wonderland")
  expect_equal(d$id, "11"); expect_equal(d$text, ""); expect_equal(d$language, "en")
  expect_equal(d$title, "Alice's Adventures in Wonderland"); expect_equal(d$author, "Carroll, Lewis, 1832-1898")
  expect_equal(d$category, "Children's Literature"); expect_equal(d$subjects, "Fantasy fiction")
  expect_equal(format(d$date, "%Y-%m-%d", tz = "UTC"), "2008-06-27")
  expect_equal(get_text("gutenberg", search = "muster", language = "de")$id, "22")
  expect_equal(nrow(get_text("gutenberg", search = "alice", language = "de")), 0)

  d <- get_text("gutenberg", book = "https://www.gutenberg.org/ebooks/22")
  expect_equal(d$title, "A \"Made-Up\" Book"); expect_equal(d$rights, "public domain in the USA")
  expect_equal(d$text, "CHAPTER I\n\nShe said \"yes\" and left.")
  # the second file has no start and end: left out; the number 99 is not in the catalog
  expect_message(d <- gleanly("gutenberg", book = c(22, 11, 99)), "not in the catalog|left out")
  expect_equal(nrow(d), 1)
  expect_error(get_text("gutenberg", book = "alice"), "numbers")
})

test_that("web pages are read, robots.txt obeyed and failures reported", {
  use_mock(further("web"))
  d <- get_text("web", url = c("https://a.example/page", "https://a.example/missing", "https://a.example/private/x",
                               "ftp://a.example/f", "http://u:p@a.example/", "https://a.example/move"))
  expect_equal(nrow(d), 6)
  expect_equal(d$status[1], 200); expect_equal(d$problem[1], ""); expect_equal(d$title[1], "A made-up page & more")
  expect_equal(d$language[1], "en")
  expect_equal(format(d$date[1], "%Y-%m-%d %H:%M:%S"), "2026-03-05 09:00:00")
  expect_match(d$text[1], "Headline", fixed = TRUE)
  expect_match(d$text[1], "Second paragraph, naïve café.", fixed = TRUE)
  expect_match(d$text[1], "a\nbreak.", fixed = TRUE)
  for (w in c("Menu item", "Share this", "Related", "Footer", "Site name", "not text", "hidden", "color: red"))
    expect_false(grepl(w, d$text[1], fixed = TRUE), label = w)
  expect_equal(d$status[2], 404); expect_equal(d$text[2], ""); expect_match(d$problem[2], "404")
  expect_match(d$problem[3], "robots.txt"); expect_true(is.na(d$status[3]))
  expect_match(d$problem[4], "http and https"); expect_match(d$problem[5], "password")
  expect_equal(d$url[6], "https://b.example/new"); expect_equal(d$id[6], "https://a.example/move")
  expect_equal(d$text[6], "Plain words.\nSecond line.")
  expect_equal(asked(1), "https://a.example/robots.txt"); expect_equal(asked(5), "https://b.example/robots.txt")
})

test_that("a list of addresses in a file, saved and read back", {
  use_mock(further("web"))
  list <- tempfile(); writeLines(c("# pages", "https://a.example/page", "", "https://a.example/page"), list)
  job <- tempfile("webjob")
  expect_equal(nrow(get_text("web", file = list, saving = job)), 1)
  expect_equal(gly_read(job)$title, "A made-up page & more")
})

test_that("without robots.txt a page may be read; title and date of the head and the time element", {
  use_mock(further("web_plain"))
  d <- get_text("web", url = "https://c.example")
  expect_equal(d$title, "Only a title"); expect_equal(d$text, "Body words.\n1 February"); expect_equal(d$problem, "")
  expect_equal(format(d$date, "%Y-%m-%d", tz = "UTC"), "2026-02-01"); expect_equal(d$url, "https://c.example/")
})
