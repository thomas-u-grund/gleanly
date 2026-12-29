
gly_stop <- function(...) stop("gleanly: ", ..., call. = FALSE)
gly_say <- function(...) message(...)

# one line that says gleanly is still at work, and for how long
gly_alive <- function(platform, what) {
  t0 <- gly_env$t0
  gly_say("  gleanly ", platform, ": ", what, if (!is.null(t0)) paste0(" (", round(now_seconds() - t0), " s so far)"))
}
nz <- function(x) !is.null(x) && length(x) == 1 && !is.na(x) && nzchar(x)
or_empty <- function(x) if (is.null(x) || !length(x) || is.na(x[1])) "" else as.character(x[1])
`%||%` <- function(a, b) if (is.null(a)) b else a

# percent-encoding of everything but unreserved characters
url_enc <- function(x) {
  if (!nzchar(x)) return("")
  b <- as.integer(charToRaw(enc2utf8(x)))
  keep <- (b >= 48 & b <= 57) | (b >= 65 & b <= 90) | (b >= 97 & b <= 122) | b %in% c(45L, 46L, 95L, 126L)
  out <- sprintf("%%%02X", b)
  out[keep] <- vapply(b[keep], function(i) rawToChar(as.raw(i)), "")
  paste(out, collapse = "")
}

re_first <- function(pattern, x, ...) {
  m <- regmatches(x, regexec(pattern, x, perl = TRUE, ...))[[1]]
  if (length(m)) m else NULL
}

# a day: a Date, "2026-01-31" or "31jan2026"
parse_day <- function(x, what) {
  if (is.null(x)) return(NULL)
  if (inherits(x, "Date")) return(x)
  x <- trimws(as.character(x))
  d <- as.Date(NA)
  if (grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", x)) d <- as.Date(x, "%Y-%m-%d")
  else if (length(m <- re_first("^([0-9]{1,2})([A-Za-z]{3})([0-9]{4})$", x))) {
    mon <- match(tolower(m[3]), tolower(month.abb))
    if (!is.na(mon)) d <- as.Date(sprintf("%s-%02d-%02d", m[4], mon, as.integer(m[2])), "%Y-%m-%d")
  }
  if (is.na(d)) gly_stop(what, " (", x, ") is not a date. Write it as 2026-01-31 or 31jan2026.")
  d
}

# "2026-03-05T10:00:00.000Z" or "2026-03-05" as a time in UTC
utc_time <- function(x) {
  x <- as.character(x)
  y <- ifelse(nchar(x) == 10, paste0(x, "T00:00:00"), x)
  y <- paste(substr(y, 1, 10), substr(y, 12, 19))
  as.POSIXct(y, format = "%Y-%m-%d %H:%M:%S", tz = "UTC")
}

now_seconds <- function() as.numeric(Sys.time())

bind_rows <- function(list_of_frames) {
  list_of_frames <- Filter(function(d) !is.null(d) && nrow(d) > 0, list_of_frames)
  if (!length(list_of_frames)) return(NULL)
  cols <- unique(unlist(lapply(list_of_frames, names)))
  filled <- lapply(list_of_frames, function(d) {
    for (v in setdiff(cols, names(d))) d[[v]] <- NA
    d[cols]
  })
  out <- do.call(rbind, filled)
  rownames(out) <- NULL
  out
}
