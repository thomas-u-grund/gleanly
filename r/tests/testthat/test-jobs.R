test_that("a documents collection is kept and updated", {
  use_mock(further("canada"))
  job <- tempfile("docs")
  d <- get_text("canada", latest = TRUE, saving = job)
  expect_true(file.exists(file.path(job, "posts.rds")))
  expect_error(get_text("canada", latest = TRUE, saving = job), "already holds")
  u <- quiet(gly_update(job, pause = 0))
  expect_equal(nrow(u), 1)
  expect_equal(quiet(gly_read(job))$text, d$text)
  expect_null(get_text("canada", latest = TRUE, saving = tempfile(), load = FALSE))
  expect_equal(nrow(quiet(gleanly("canada", latest = TRUE, saving = job, resume = TRUE))), 1)   # complete: loaded
})

test_that("accounts are summed up", {
  d <- data.frame(author = c("a", "a", "b"), replyto = c("", "x", ""), likes = c(1, 2, NA))
  a <- gly_attributes(d)
  expect_equal(a$nposts, c(2, 1)); expect_equal(a$replies_sent, c(1, 0)); expect_equal(a$likes_received, c(3, 0))
  s <- gly_sources()
  expect_false(anyDuplicated(s$source) > 0)
  expect_true(all(c("bluesky", "sec", "courtlistener") %in% s$source))
})
