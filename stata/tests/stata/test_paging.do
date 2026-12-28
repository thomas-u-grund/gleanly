// run from the package folder: stata -b do tests/stata/NAME.do "<package folder>"
// saved sample replies for: paging that repeats itself, Bluesky links, Stack Exchange comments, Wikipedia talk
// signatures, names inside pseudonymized text, and the command named in messages
args repo
clear all
set more off
global GLY_CONFIG "`c(pwd)'/no_keys.txt"
adopath ++ "`repo'"
foreach p in macos unix windows {
    adopath ++ "`repo'/lib/plugins/`p'"
}
local fx "`repo'/tests/fixtures"

// ---- a keys file named in GLY_CONFIG stays named after a collection
global GLY_MOCK "`fx'/mock_bsky_link"
gleanly bluesky, thread(at://ada.example/app.bsky.feed.post/abc) pause(0) noratelimit clear
assert `"$GLY_CONFIG"' == "`c(pwd)'/no_keys.txt"

// ---- a Lemmy thread whose service sends the same comments for every page: stops at the first such page
global GLY_MOCK "`fx'/mock_lemmy_repeat"
gleanly lemmy, thread(https://lem.example/post/5) pause(0) noratelimit clear
assert r(pages) == 3 & _N == 3
assert !strpos("$GLY_LAST2", "max_depth") & strpos("$GLY_LAST3", "&page=2")

// ---- the same for other sources, of both readers
global GLY_MOCK "`fx'/mock_repeat"
gleanly hackernews, search(stata) pause(0) noratelimit clear
assert r(pages) == 2 & _N == 2
gleanly federalregister, latest pause(0) clear
assert r(requests) == 2 & _N == 1

// ---- an ordinary link to a Bluesky post
global GLY_MOCK "`fx'/mock_bsky_link"
gleanly bluesky, thread(https://bsky.app/profile/ada.example/post/abc) pause(0) noratelimit clear
assert _N > 0
assert strpos("$GLY_LAST1", "uri=at%3A%2F%2Fada.example%2Fapp.bsky.feed.post%2Fabc")

// ---- Stack Exchange: the comments under the question and under the answers
global GLY_MOCK "`fx'/mock_se_comments"
gleanly stackexchange, thread(9001) pause(0) noratelimit clear
assert _N == 4 & r(pages) == 4
assert strpos("$GLY_LAST3", "/posts/9001;8001/comments?") & strpos("$GLY_LAST4", "&page=2")
sort date
assert id[3] == "c71" & replyto[3] == "q9001" & id[4] == "c72" & replyto[4] == "a8001"
assert text[3] == "Comment on the question" & likes[4] == 4
assert url[4] == "https://stackoverflow.com/questions/9001/how#comment72_8001"

// ---- Wikipedia talk: each comment keeps its own writer and time, or has none
global GLY_MOCK "`fx'/mock_wiki_talk"
gleanly wikipedia, thread(Sample) pause(0) clear
list author date text, string(50)
assert _N == 9
local who Alpha Beta Gamma 192.0.2.1 Delta . Epsilon Zeta Eta
forvalues i = 1/9 {
    local w : word `i' of `who'
    if "`w'" == "." local w
    assert author[`i'] == "`w'"
}
assert text[1] == "The article was kept." & dofc(date[1]) == mdy(5, 7, 2005)
assert text[2] == "still not good"
assert text[3] == "I added a source." & text[4] == "I removed it again."
assert text[5] == "Ask Alpha about this."
assert text[6] == "Nobody signed this remark." & missing(date[6])
assert text[8] == "This one has a name but no time." & missing(date[8])

// ---- pseudonymize: names written inside the texts
global GLY_MOCK "`fx'/mock_names"
gleanly hackernews, search(stata) pause(0) noratelimit pseudonymize clear
sort id
list author text, string(100)
foreach n in Ann_Smith bo77 zed99 Qwerty Walter example.org {
    assert !ustrregexm(text, "(?<![\p{L}\p{N}_])" + "`n'" + "(?![\p{L}\p{N}_])")
}
assert strpos(text[2], "As " + author[1] + " said")
assert strpos(text[3], "> " + author[2] + " wrote:") & strpos(text[3], "Dear " + author[1] + ",")
// a longer name that begins the same, and ordinary words, stay
assert strpos(text[3], "Ann_Smithson") & strpos(text[3], "the user asked")
global GLY_MOCK

// ---- messages name the command there is
foreach file in gleanly.ado _gly_docs.ado _gly_key.ado {
    findfile `file'
    local path `"`r(fn)'"'
    foreach phrase in "gleanly config set" "gleanly config edit" {
        mata: assert(!any(strpos(cat(st_local("path")), st_local("phrase"))))
    }
}
display "PASS test_paging"
