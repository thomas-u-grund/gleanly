// run from the package folder: stata -b do tests/stata/NAME.do "<package folder>"
// saved sample replies for: Hacker News search settings, GitHub titles and links, the category of sources
// that do not group by party, and date limits sent to the service
args repo
clear all
set more off
global GLY_CONFIG "`c(pwd)'/no_keys.txt"
adopath ++ "`repo'"
foreach p in macos unix windows {
    adopath ++ "`repo'/lib/plugins/`p'"
}
local mock "`c(tmpdir)'/gleanly_fixes"
capture mkdir "`mock'"
program define w
    args file line
    file open f using `"`file'"', write text replace
    file write f `"`line'"' _n
    file close f
end
global GLY_MOCK "`mock'"

// ---- Hacker News: the search asks for whole words in the text and headline, without spelling tolerance
w "`mock'/hackernews_1.json" `"{"hits":[{"objectID":"2","author":"ann","created_at":"2026-03-02T00:00:00Z","comment_text":"I use Stata","story_title":"Which software?","parent_id":1},{"objectID":"1","author":"bo","created_at":"2026-03-01T00:00:00Z","title":"Which software?","story_text":"<p>Stata or R?</p>"}],"page":0,"nbPages":1}"'
gleanly hackernews, search(stata) pause(0) clear
foreach p in typoTolerance=false queryType=prefixNone restrictSearchableAttributes=title%2Ccomment_text%2Cstory_text {
    assert strpos("$GLY_LAST1", "`p'")
}
assert _N == 2 & title == "Which software?"
assert strpos(text, "Stata")   // the body of a story is kept
gleanly hackernews, search(stata) pause(0) clear notext
assert title == "" & text == ""

// ---- GitHub: the headline of an issue, its link, the links in its text; comments take the headline of the issue
w "`mock'/github_1.json" `"{"number":7,"user":{"login":"dev","id":1},"created_at":"2026-01-01T00:00:00Z","title":"Crash on load","body":"See [the log](https://x.example/log_(1)) and https://y.example/a.","html_url":"https://github.com/o/r/issues/7","repository_url":"https://api.github.com/repos/o/r","comments":1}"'
w "`mock'/github_2.json" `"[{"id":9,"issue_url":"https://api.github.com/repos/o/r/issues/7","user":{"login":"ann","id":2},"created_at":"2026-01-02T00:00:00Z","body":"Same here","html_url":"https://github.com/o/r/issues/7#issuecomment-9"}]"'
gleanly github, thread(o/r#7) pause(0) clear
sort date
assert _N == 2 & title == "Crash on load"
assert url[1] == "https://github.com/o/r/issues/7" & url[2] == "https://github.com/o/r/issues/7#issuecomment-9"
assert urls[1] == "https://x.example/log_(1) https://y.example/a" & urls[2] == ""

// ---- what a source groups by is not a party
global GLY_MOCK "`repo'/tests/data/federalregister"
gleanly federalregister, latest pause(0) clear
assert category == "Rule" & party == ""
assert strpos("`: variable label category'", "not a party")

// ---- since() and until() go to the service
global GLY_MOCK "`repo'/tests/data/guardian"
gleanly guardian, search(x) since(2026-02-01) until(2026-03-31) limit(1) pause(0) clear
assert strpos("$GLY_LAST1", "&from-date=2026-02-01") & strpos("$GLY_LAST1", "&to-date=2026-03-31")
gleanly guardian, search(x) until(2026-03-31) limit(1) pause(0) clear
assert strpos("$GLY_LAST1", "&to-date=2026-03-31") & !strpos("$GLY_LAST1", "from-date")
gleanly guardian, latest limit(1) pause(0) clear
assert !strpos("$GLY_LAST1", "to-date")
global GLY_MOCK "`repo'/tests/data/federalregister"
gleanly federalregister, latest since(2026-12-01) until(2026-12-31) pause(0) clear
assert strpos("$GLY_LAST1", "%5Bpublication_date%5D%5Bgte%5D=2026-12-01") & strpos("$GLY_LAST1", "%5Bpublication_date%5D%5Blte%5D=2026-12-31")
global GLY_MOCK "`repo'/tests/data/nyt"
gleanly nyt, search(x) since(2000-01-01) until(2030-12-31) limit(1) pause(0) clear
assert strpos("$GLY_LAST1", "&begin_date=20000101&end_date=20301231")

global GLY_MOCK
display "PASS test_fixes"
