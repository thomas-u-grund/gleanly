# gleanly("report")
gly_report <- function(source = NULL) {
  shown <- c("Put these into the report form on the gleanly website (About and contact, Report a problem):",
    if (!is.null(source)) paste("Which source:", source),
    paste0("gleanly ", utils::packageVersion("gleanly"), ", ", R.version.string, ", ", Sys.info()[["sysname"]], " (", R.version$arch, ")"),
    paste("Date:", format(Sys.Date())))
  cat(shown, sep = "\n")
  invisible(shown)
}
