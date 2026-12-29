test_that("a report names the source and the versions, and no key", {
  withr::local_envvar(c(GLEANLY_YOUTUBE = "not-to-be-shown"))
  out <- paste(capture.output(gleanly("report", "youtube")), collapse = "\n")
  expect_match(out, "Which source: youtube", fixed = TRUE)
  expect_match(out, "gleanly 1.0.0", fixed = TRUE)
  expect_false(grepl("not-to-be-shown", out))
})

test_that("a number in quotation marks is refused in words", {
  expect_error(gleanly("hackernews", search = "x", limit = "ten"), "are numbers")
})
