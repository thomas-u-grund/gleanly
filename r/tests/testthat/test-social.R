# as stata/tests/stata/test_gleanly / test_collect
me <- "\"author\":{\"handle\":\"ann.example\",\"displayName\":\"Ann\"}"
two_pages <- function(env = parent.frame()) made_mock(env = env,
  bluesky_1.json = paste0("{\"feed\":[{\"post\":{\"uri\":\"at://did:x/app.bsky.feed.post/a1\",", me, ",\"record\":{\"createdAt\":\"2026-03-05T10:00:00.000Z\",\"text\":\"Hello @bob.example, see https://x.example \\\"quoted\\\"\\nsecond line\",\"langs\":[\"en\"]},\"likeCount\":3,\"repostCount\":1,\"replyCount\":2}},{\"post\":{\"uri\":\"at://did:y/app.bsky.feed.post/b1\",\"author\":{\"handle\":\"bob.example\"},\"record\":{\"createdAt\":\"2026-03-04T10:00:00.000Z\",\"text\":\"someone else\"}},\"reason\":{\"$type\":\"app.bsky.feed.defs#reasonRepost\",\"by\":{\"handle\":\"ann.example\"},\"indexedAt\":\"2026-03-04T11:00:00Z\"}}],\"cursor\":\"2026-03-04T10:00:00Z\"}"),
  bluesky_2.json = paste0("{\"feed\":[{\"post\":{\"uri\":\"at://did:x/app.bsky.feed.post/a2\",", me, ",\"record\":{\"createdAt\":\"2026-03-01T09:00:00Z\",\"text\":\"Grüße\",\"reply\":{\"parent\":{\"uri\":\"at://did:x/app.bsky.feed.post/a1\"}}}}}]}"))

test_that("a Bluesky account is collected over two pages", {
  two_pages()
  d <- get_text("bluesky", account = "@ann.example")
  expect_equal(attr(d, "gleanly")$requests, 2); expect_equal(nrow(d), 2)
  d <- d[order(d$date, decreasing = TRUE), ]
  expect_equal(d$author[1], "ann.example"); expect_equal(d$name[1], "Ann"); expect_equal(d$likes[1], 3); expect_equal(d$language[1], "en")
  expect_match(d$text[1], "\"quoted\"\nsecond line", fixed = TRUE)
  expect_equal(d$text[2], "Grüße"); expect_equal(d$replyto[2], d$id[1])
  expect_equal(d$url[1], "https://bsky.app/profile/ann.example/post/a1")
  expect_match(asked(2), "&cursor=2026-03-04T10%3A00%3A00Z", fixed = TRUE)

  r <- get_text("bluesky", account = "ann.example", reposts = TRUE)
  expect_equal(nrow(r), 3); expect_true(r$repost[2])
  expect_equal(nrow(get_text("bluesky", account = "ann.example", since = "2026-03-02")), 1)
  l <- get_text("bluesky", account = "ann.example", limit = 1)
  expect_equal(nrow(l), 1); expect_equal(attr(l, "gleanly")$requests, 1)

  old <- d; old$likes <- 9
  a <- get_text("bluesky", account = "ann.example", append = old[1, ])
  expect_equal(attr(a, "gleanly")$added, 1); expect_equal(nrow(a), 2); expect_equal(a$likes[1], 9)
})

test_that("pseudonyms replace names, ids and links", {
  two_pages()
  d <- get_text("bluesky", account = "ann.example", reposts = TRUE, pseudonymize = TRUE)
  expect_match(d$author[1], "^p[0-9]{6}$"); expect_equal(d$name[1], ""); expect_equal(d$url[1], "")
  expect_equal(d$text[3], "Hello @someone, see (link) \"quoted\"\nsecond line")
  expect_equal(d$id[1], "post1"); expect_equal(d$replyto[1], d$id[3])
  expect_false(any(grepl("ann|bob", unlist(d[vapply(d, is.character, TRUE)]))))
})

test_that("a collection can be kept, stopped, resumed, updated and reloaded", {
  use_mock(social("mock"))
  job <- tempfile("job")
  d <- get_text("bluesky", author = "ada.example", saving = job)
  expect_equal(attr(d, "gleanly")$state, "done"); expect_equal(attr(d, "gleanly")$collected, 7)
  expect_true(all(file.exists(file.path(job, c("job.txt", "pages/00001.rds", "pages/00001.json")))))
  expect_error(get_text("bluesky", author = "ada.example", saving = job), "already holds a job")
  again <- get_text("bluesky", author = "ada.example", saving = job, resume = TRUE)
  expect_equal(attr(again, "gleanly")$collected, 7)
  expect_error(get_text("bluesky", author = "someone.else", saving = job, resume = TRUE), "different collection")
  all <- quiet(gly_read(job, reposts = TRUE))
  expect_equal(nrow(all), 7)
  expect_equal(sum(all$mentions == "ben.example"), 2)
  expect_true(any(all$replyto_author == "ada.example"))
  expect_equal(quiet(gly_status(job))$posts, 7L)

  part <- tempfile("job")
  d <- get_text("bluesky", author = "ada.example", saving = part, limit = 3)
  expect_equal(attr(d, "gleanly")$state, "partial"); expect_equal(attr(d, "gleanly")$collected, 3)
  expect_equal(nrow(d), 2)    # the third is a repost
  d <- get_text("bluesky", author = "ada.example", saving = part, limit = 100, resume = TRUE)
  expect_equal(attr(d, "gleanly")$collected, 7); expect_equal(attr(d, "gleanly")$state, "done")
  u <- quiet(gly_update(part, pause = 0))
  expect_equal(nrow(u), nrow(quiet(gly_read(part))))
  expect_error(quiet(gly_read(tempfile())), "no collection")
})

test_that("Mastodon, Hacker News, Lemmy and the lists of accounts are read", {
  use_mock(social("mock"))
  d <- get_text("mastodon", server = "https://Masto.Example/", hashtag = "seeds")
  expect_true(nrow(d) > 0); expect_true(all(d$platform == "mastodon"))
  use_mock(social("mock_hn"))
  d <- get_text("hackernews", search = "x")
  expect_true(nrow(d) > 0)
  use_mock(social("mock_lemmy"))
  d <- get_text("lemmy", community = "x", server = "lemmy.example")
  expect_true(nrow(d) > 0)
  use_mock(social("mock_ties"))
  a <- quiet(gly_lookup("mastodon", "ada", server = "Masto.Example"))
  expect_equal(a$id, "301"); expect_equal(a$acct, "ada@masto.example"); expect_equal(a$followers, 120)
  f <- get_text("mastodon", server = "masto.example", followers = "@ada")
  expect_equal(nrow(f), 3); expect_equal(attr(f, "gleanly")$requests, 2)
  expect_true(all(f$to == "ada@masto.example"))
})

test_that("Bluesky search needs a login, which keeps a session only", {
  use_mock(social("mock"))
  gly_logout()
  expect_error(get_text("bluesky", search = "garden"), "needs your Bluesky login")
  use_mock(social("mock_search"))
  d <- get_text("bluesky", search = "garden", reposts = TRUE)
  expect_equal(nrow(d), 4)
  gly_logout()
})

test_that("the other social networks parse their saved answers", {
  read <- function(file, mode) gleanly:::parse_social(social(file), mode)$data
  expect_equal(nrow(read("bsky_feed.json", 1)) > 0, TRUE)
  for (x in list(list("bsky_thread.json", 1), list("masto_page.json", 2), list("masto_status.json", 2),
                 list("masto_context.json", 2), list("masto_accounts.json", 3), list("masto_lookup.json", 3),
                 list("hn_search.json", 4), list("hn_item.json", 4), list("lemmy_posts.json", 5),
                 list("lemmy_comments.json", 5), list("wiki_rev.json", 6), list("wiki_contribs.json", 6),
                 list("yt_threads.json", 7), list("github_issues.json", 8), list("github_comments.json", 8),
                 list("se_questions.json", 9), list("se_answers.json", 9))) {
    d <- read(x[[1]], x[[2]])
    expect_true(nrow(d) > 0, info = x[[1]])
    expect_true(all(nzchar(d$account) | nzchar(d$post_id)), info = x[[1]])
  }
})
