#' gleanly: collect texts from the web as data
#'
#' [gleanly()] collects from one source and returns a data frame; [gly_sources()]
#' lists the sources; [gly_keys()] opens the file of keys and logins.
#'
#' @keywords internal
#' @useDynLib gleanly, .registration = TRUE
#' @importFrom Rcpp evalCpp
"_PACKAGE"

# what lives for the R session: a Bluesky session, keys set by hand, the addresses the tests look at
gly_env <- new.env(parent = emptyenv())
