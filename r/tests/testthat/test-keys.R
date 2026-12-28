test_that("the keys file is made closed to others and read by name only", {
  f <- file.path(tempfile("keys"), "keys.txt")
  r <- quiet(gly_keys(f, edit = FALSE))
  expect_equal(length(r$filled), 0)
  if (.Platform$OS.type != "windows") expect_equal(format(file.info(f)$mode), "600")
  cat("guardian = 'abc'\n", file = f, append = TRUE)
  expect_equal(quiet(gly_keys(f, edit = FALSE))$filled, "guardian")
  withr::local_envvar(c(GLEANLY_GUARDIAN = ""))
  expect_equal(gleanly:::get_key("guardian", f), "abc")
  if (.Platform$OS.type != "windows") {
    Sys.chmod(f, "644")
    expect_error(gleanly:::get_key("guardian", f), "read by other users")
  }
})

test_that("a key goes to its own service only", {
  expect_error(gleanly:::with_key("https://evil.example/x", "github", "k"), "only sent to")
  k <- gleanly:::with_key("https://content.guardianapis.com/search?q=1", "guardian", "k")
  expect_match(k$url, "&api-key=k$")
  k <- gleanly:::with_key("https://api.themoviedb.org/3/x", "tmdb", "eyJabc")
  expect_equal(unname(k$headers["Authorization"]), "Bearer eyJabc")
})
