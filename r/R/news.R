# gleanly("news")
gly_news <- function(online = TRUE) {
  entries <- function(lines, after = "") {
    lines <- lines[!startsWith(lines, "#") & nzchar(trimws(lines))]
    head <- grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}", lines)
    date <- substr(lines[head], 1, 10)[cumsum(head)]
    lines[date > after]
  }
  newest <- function(lines) max(c("", substr(grep("^[0-9]{4}-[0-9]{2}-[0-9]{2}", lines, value = TRUE), 1, 10)))
  mine <- readLines(system.file("news.txt", package = "gleanly"), warn = FALSE)
  shown <- entries(mine)
  if (online) {
    url <- getOption("gleanly.news_url", "https://raw.githubusercontent.com/thomas-u-grund/gleanly/main/stata/gleanly_news.txt")
    there <- tryCatch(suppressWarnings(readLines(url, warn = FALSE, encoding = "UTF-8")), error = function(e) NULL)
    if (is.null(there)) {
      shown <- c(shown, "Could not look online for newer entries (no connection, or the repository is not public yet).")
    } else if (newest(there) > newest(mine)) {
      shown <- c(shown, "Newer than what you have installed:", entries(there, newest(mine)), "To update, run the install line again.")
    } else {
      shown <- c(shown, "Nothing newer online.")
    }
  }
  cat(shown, sep = "\n")
  invisible(shown)
}
