# No test sends anything: the answers are read from saved files (options(gleanly.mock = )).
use_mock <- function(dir, env = parent.frame()) {
  # keys of whoever runs the tests are never read
  withr::local_envvar(c(GLEANLY_CONFIG = ""), .local_envir = env)
  withr::local_options(list(gleanly.mock = dir, gleanly.config = file.path(tempdir(), "no_keys.txt")), .local_envir = env)
}
further <- function(name) test_path("data", "further", name)
social <- function(name) test_path("data", "social", name)
quiet <- function(x) suppressMessages(x)
get_text <- function(...) quiet(gleanly(..., pause = 0))
asked <- function(n) gleanly:::gly_env$urls[[as.character(n)]]

# a mock folder written by the test: files are given as name = content
made_mock <- function(..., env = parent.frame()) {
  dir <- tempfile("mock")
  dir.create(dir)
  files <- list(...)
  for (f in names(files)) writeBin(charToRaw(enc2utf8(files[[f]])), file.path(dir, f))
  use_mock(dir, env = env)
  dir
}
