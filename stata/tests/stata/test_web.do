// run from the package folder: stata -b do tests/stata/test_web.do "<package folder>"
args repo
clear all
set more off
global GLY_CONFIG "`c(pwd)'/no_keys.txt"
adopath ++ "`repo'"
// gleanly gutenberg and gleanly web, on made-up answers in tests/data

global GLY_MOCK "`repo'/tests/data/gutenberg"
gleanly gutenberg, search(alice wonderland) clear
assert _N == 1 & id[1] == "11" & text[1] == "" & language[1] == "en"
assert title[1] == "Alice's Adventures in Wonderland" & author[1] == "Carroll, Lewis, 1832-1898"
assert category[1] == "Children's Literature" & subjects[1] == "Fantasy fiction" & dofc(date[1]) == td(27jun2008)
gleanly gutenberg, search(muster) language(de) clear
assert _N == 1 & id[1] == "22"
capture gleanly gutenberg, search(alice) language(de) clear
assert _rc == 2000

gleanly gutenberg, book(https://www.gutenberg.org/ebooks/22) clear
assert _N == 1 & title[1] == "A " + char(34) + "Made-Up" + char(34) + " Book" & rights[1] == "public domain in the USA"
assert text[1] == "CHAPTER I" + char(10) + char(10) + "She said " + char(34) + "yes" + char(34) + " and left."
// the second file has no start and end: left out; the number 99 is not in the catalog
gleanly gutenberg, book(22 11 99) pause(0) clear
assert _N == 1 & r(N) == 1
capture gleanly gutenberg, book(alice) clear
assert _rc == 198

global GLY_MOCK "`repo'/tests/data/web"
gleanly web, url("https://a.example/page" https://a.example/missing https://a.example/private/x ftp://a.example/f http://u:p@a.example/ https://a.example/move) clear
assert _N == 6
assert status[1] == 200 & problem[1] == "" & title[1] == "A made-up page & more" & language[1] == "en"
assert date[1] == clock("2026-03-05 09:00:00", "YMDhms")
assert strpos(text[1], "Headline") & strpos(text[1], "Second paragraph, naïve café.") & strpos(text[1], "a" + char(10) + "break.")
foreach w in "Menu item" "Share this" "Related" "Footer" "Site name" "not text" "hidden" "color: red" {
    assert !strpos(text[1], "`w'")
}
assert status[2] == 404 & text[2] == "" & strpos(problem[2], "404")
assert strpos(problem[3], "robots.txt") & status[3] == .
assert strpos(problem[4], "http and https") & strpos(problem[5], "password")
assert url[6] == "https://b.example/new" & id[6] == "https://a.example/move" & text[6] == "Plain words." + char(10) + "Second line."
assert "$GLY_LAST1" == "https://a.example/robots.txt" & "$GLY_LAST5" == "https://b.example/robots.txt"

// a list in a file, and saving with update
tempfile list
tempname f
file open `f' using "`list'", write text
file write `f' "# pages" _n "https://a.example/page" _n _n "https://a.example/page" _n
file close `f'
tempfile job
gleanly web, file("`list'") saving("`job'_web") clear
assert _N == 1
gleanly read "`job'_web", clear
assert _N == 1 & title[1] == "A made-up page & more"

// no robots.txt (404): allowed. The title of the head, the date of a time element
global GLY_MOCK "`repo'/tests/data/web_plain"
gleanly web, url(https://c.example) clear
assert title[1] == "Only a title" & text[1] == "Body words." + char(10) + "1 February" & problem[1] == ""
assert dofc(date[1]) == td(1feb2026) & url[1] == "https://c.example/"

display "ALL TESTS PASSED"
