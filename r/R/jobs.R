# Job folders: job.txt says what was asked for and how far it got; social networks keep one file per page in pages/,
# the other sources keep posts.rds. (The Stata package keeps .dta files: a folder belongs to the package that made it.)

norm_dir <- function(dir) sub("/+$", "", gsub("\\\\", "/", path.expand(dir)))

job_write <- function(dir, fields) {
  fields$updated <- format(Sys.time(), "%d %b %Y %H:%M:%S")
  fields$gleanly <- as.character(utils::packageVersion("gleanly"))
  fields <- fields[!vapply(fields, is.null, TRUE)]
  writeLines(enc2utf8(paste0(names(fields), "=", vapply(fields, function(x) paste(x, collapse = " "), ""))),
             file.path(dir, "job.txt"), useBytes = TRUE)
}

job_read <- function(dir) {
  f <- file.path(dir, "job.txt")
  if (!file.exists(f)) return(NULL)
  lines <- readLines(f, encoding = "UTF-8", warn = FALSE)
  at <- regexpr("=", lines, fixed = TRUE)
  out <- as.list(substring(lines, at + 1)[at > 0])
  names(out) <- substr(lines, 1, at - 1)[at > 0]
  for (k in intersect(c("pages", "posts"), names(out))) out[[k]] <- as.integer(out[[k]])
  out
}

page_files <- function(dir) sort(list.files(file.path(dir, "pages"), pattern = "\\.rds$", full.names = TRUE))
read_pages <- function(dir) bind_rows(lapply(page_files(dir), readRDS))

# the pages of a social network as the table
read_social_job <- function(dir, job = job_read(dir)) {
  raw <- read_pages(dir)
  if (is.null(raw)) gly_stop("no posts in ", dir, " (no page files). Collect first with gleanly(saving = ).")
  shape_social(raw, job$platform, kind = job$kind %||% "posts", what = job$what %||% "",
               target = job$target %||% "", query = job$query %||% "")
}

#' Load, check and update a saved collection
#'
#' A collection made with \code{gleanly(saving = )} is kept in a folder.
#' \code{gly_read()} loads it, \code{gly_status()} says what it holds and how far
#' it got, and \code{gly_update()} asks the source again for what is new since.
#' A collection that broke off is continued with \code{gleanly(..., resume = TRUE)},
#' for every source.
#' The folder holds the real names, whatever you asked for in R: store it like
#' other personal data. Folders made by the Stata package cannot be read here.
#'
#' @param folder The folder of the collection.
#' @inheritParams gleanly
#' @return \code{gly_read()} and \code{gly_update()}: a data frame (see
#'   [gleanly()]); \code{gly_update()} holds everything in the folder.
#'   \code{gly_status()}: a list, invisibly.
#' @export
#' @examples
#' if (interactive()) {
#' d <- gleanly("hackernews", search = "stata", saving = "hn", limit = 200)
#' gly_status("hn")
#' d <- gly_update("hn")
#' d <- gly_read("hn", pseudonymize = TRUE)
#' }
gly_read <- function(folder, reposts = FALSE, notext = FALSE, pseudonymize = FALSE, seed = 20261221, mapping = NULL) {
  dir <- norm_dir(folder)
  job <- job_read(dir)
  if (is.null(job)) gly_stop("no collection in ", dir)
  if (identical(job$kind, "documents")) {
    d <- readRDS(file.path(dir, "posts.rds"))
  } else {
    d <- read_social_job(dir, job)
    if (!reposts && "repost" %in% names(d) && !grepl("thread:", job$query, fixed = TRUE)) d <- d[!d$repost, , drop = FALSE]
  }
  rownames(d) <- NULL
  if (notext) d <- drop_text(d)
  if (pseudonymize) d <- gly_pseudonymize(d, seed = seed, mapping = mapping)
  d
}

#' @rdname gly_read
#' @export
gly_status <- function(folder) {
  dir <- norm_dir(folder)
  job <- job_read(dir)
  if (is.null(job)) gly_stop("no job in ", dir)
  gly_say("job in ", dir, "\n  platform ", job$platform,
          if (!identical(job$kind, "documents")) paste0(", query ", job$query, "\n  posts ", job$posts, " in ", job$pages, " pages"),
          "\n  state ", job$state, ", updated ", job$updated)
  invisible(job)
}

#' @rdname gly_read
#' @export
gly_update <- function(folder, limit = 1000, maxtime = 0, pause = 1, ratelimit = TRUE, keyfile = NULL) {
  dir <- norm_dir(folder)
  job <- job_read(dir)
  if (is.null(job)) gly_stop("no job in ", dir, " to update.")
  args <- jsonlite::fromJSON(job$command, simplifyVector = TRUE)
  args <- c(args, list(saving = dir, update = TRUE, limit = limit, maxtime = maxtime, pause = pause,
                       ratelimit = ratelimit, keyfile = keyfile))
  args <- args[!duplicated(names(args), fromLast = TRUE)]
  if (identical(job$kind, "documents")) args[c("maxtime", "ratelimit")] <- NULL
  do.call(gleanly, c(list(job$platform), args))
  gly_read(dir)
}
