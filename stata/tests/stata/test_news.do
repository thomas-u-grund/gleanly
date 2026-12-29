// gleanly news, and what is said for a source that was removed
args repo
clear all
set more off
adopath ++ "`repo'"
gleanly news, offline
gleanly report
gleanly report youtube
tempname f
file open `f' using newer.txt, write text replace
file write `f' "# x" _n _n "2099-01-01  version 9" _n "  New: a source {with braces}" _n _n "2026-12-29  version 1.0.0" _n "  Old line" _n
file close `f'
global GLY_NEWS_URL "`c(pwd)'/newer.txt"
log using news_out.log, text replace name(n)
gleanly news
global GLY_NEWS_URL "`c(pwd)'/no_such_file.txt"
gleanly news
log close n
mata: t = invtokens(cat("news_out.log")', " ")
mata: assert(strpos(t, "Newer than what you have installed") > 0)
mata: assert(strpos(t, "New: a source (with braces)") > 0)
mata: assert(strpos(t, "Could not look online") > 0)
capture noisily gleanly guardian, search(x) clear
assert _rc == 198
global GLY_NEWS_URL

// each source names its own choices when none is given
log using needs.log, text replace name(m)
capture noisily gleanly hackernews, limit(5) clear
log close m
mata: assert(strpos(invtokens(cat("needs.log")', " "), "gleanly hackernews needs exactly one of") > 0)

// a date that could be read two ways is refused before anything is fetched
capture gleanly hackernews, search(x) since(3/1/2026) clear
assert _rc == 198
capture gleanly hackernews, search(x) since(1.3.2026) clear
assert _rc == 198

// an installation from the package file brings the list along
sysdir set PLUS "`c(pwd)'/plus"
net install gleanly, from("`repo'") replace
findfile gleanly_news.txt, path(PLUS)
display "PASS test_news"
