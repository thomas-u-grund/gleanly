test_that("the keys file is made closed to others and read by name only", {
  f <- file.path(tempfile("keys"), "keys.txt")
  r <- quiet(gly_keys(f, edit = FALSE))
  expect_equal(length(r$filled), 0)
  if (.Platform$OS.type != "windows") expect_equal(format(file.info(f)$mode), "600")
  cat("datagov = 'abc'\n", file = f, append = TRUE)
  expect_equal(quiet(gly_keys(f, edit = FALSE))$filled, "datagov")
  withr::local_envvar(c(GLEANLY_DATAGOV = ""))
  expect_equal(gleanly:::get_key("datagov", f), "abc")
  if (.Platform$OS.type != "windows") {
    Sys.chmod(f, "644")
    expect_error(gleanly:::get_key("datagov", f), "read by other users")
  }
})

test_that("a key goes to its own service only", {
  expect_error(gleanly:::with_key("https://evil.example/x", "github", "k"), "only sent to")
  k <- gleanly:::with_key("https://api.govinfo.gov/search?q=1", "datagov", "k")
  expect_match(k$url, "&api_key=k$")
  k <- gleanly:::with_key("https://api.github.com/x", "github", "eyJabc")
  expect_equal(unname(k$headers["Authorization"]), "Bearer eyJabc")
})

test_that("the keys file is in R's folder, and the one of the Stata package is left alone", {
  home <- tempfile("home"); conf <- tempfile("conf")
  withr::local_envvar(HOME = home, USERPROFILE = home, R_USER_CONFIG_DIR = conf, GLEANLY_CONFIG = NA)
  withr::local_options(gleanly.config = NULL)
  dir.create(file.path(home, ".gleanly"), recursive = TRUE); file.create(file.path(home, ".gleanly", "keys.txt"))
  expect_equal(gleanly:::key_path(), file.path(tools::R_user_dir("gleanly", "config"), "keys.txt"))
})

test_that("who has only the keys file of the Stata package is told once that R does not read it", {
  home <- tempfile("home"); conf <- tempfile("conf")
  withr::local_envvar(HOME = home, USERPROFILE = home, R_USER_CONFIG_DIR = conf, GLEANLY_CONFIG = NA, GLEANLY_YOUTUBE = NA)
  withr::local_options(gleanly.config = NULL)
  dir.create(home)
  env <- gleanly:::gly_env
  withr::defer(env$old_keys_noted <- NULL)
  env$old_keys_noted <- NULL
  expect_silent(gleanly:::get_key("youtube"))
  old <- file.path(home, ".gleanly", "keys.txt")
  dir.create(dirname(old)); writeLines("youtube = made-up", old)
  expect_message(v <- gleanly:::get_key("youtube"), "gly_keys")
  expect_equal(v, "")
  expect_silent(gleanly:::get_key("youtube"))
})
