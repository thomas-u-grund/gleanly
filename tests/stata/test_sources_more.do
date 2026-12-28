// run from the package folder: stata -b do tests/stata/NAME.do "<package folder>"
args repo
clear all
set more off
global GLY_CONFIG "`c(pwd)'/no_keys.txt"
adopath ++ "`repo'"
adopath ++ "`repo'/tests/fixtures"
foreach p in macos unix windows {
    adopath ++ "`repo'/lib/plugins/`p'"
}
// gleanly, the further sources, on small made-up answers in tests/data

// switzerland
global GLY_MOCK "`repo'/tests/data/switzerland"
gleanly switzerland, latest limit(1) pause(0) clear
assert author[1] == "Anna Muster" & party[1] == "S" & text[1] == "Erste Rede." & dofc(date[1]) == td(1mar2026)

// canada
global GLY_MOCK "`repo'/tests/data/canada"
gleanly canada, latest pause(0) clear
assert _N == 1 & text[1] == "Hello & welcome." & url[1] == "https://openparliament.ca/debates/x/1/"

// guardian
global GLY_MOCK "`repo'/tests/data/guardian"
gleanly guardian, latest limit(1) pause(0) clear
assert author[1] == "Sam Writer" & title[1] == "A headline" & text[1] == "Body of the article." & category[1] == "World" & party[1] == ""

// nyt
global GLY_MOCK "`repo'/tests/data/nyt"
gleanly nyt, search(x) limit(1) pause(0) clear
assert title[1] == "Head" & strpos(text[1], "Short.") & strpos(text[1], "Lead.")

// manifesto
global GLY_MOCK "`repo'/tests/data/manifesto"
gleanly manifesto, party(41113_202109) pause(0) clear
assert _N == 1 & text[1] == "First sentence." + char(10) + "Second sentence." & id[1] == "41113_202109"

// courtlistener
global GLY_MOCK "`repo'/tests/data/courtlistener"
gleanly courtlistener, search(x) limit(1) pause(0) clear
assert title[1] == "A v. B" & text[1] == "The court holds." & url[1] == "https://www.courtlistener.com/opinion/7/a-v-b/"

// petitions
global GLY_MOCK "`repo'/tests/data/petitions"
gleanly petitions, latest pause(0) clear
assert _N == 1 & likes[1] == 12 & strpos(text[1], "Because.")

// gdelt
global GLY_MOCK "`repo'/tests/data/gdelt"
gleanly gdelt, search(x) pause(0) clear
assert title[1] == "Title one" & dofc(date[1]) == td(20dec2026) & category[1] == "Norway" & party[1] == ""

// openalex
global GLY_MOCK "`repo'/tests/data/openalex"
gleanly openalex, search(x) pause(0) clear
assert text[1] == "Text analysis works" & author[1] == "A One; B Two" & likes[1] == 3 & category[1] == "A Journal" & party[1] == ""

// crossref
global GLY_MOCK "`repo'/tests/data/crossref"
gleanly crossref, search(x) limit(1) pause(0) clear
assert author[1] == "One; Two" & text[1] == "An abstract." & dofc(date[1]) == td(1mar2026)

// arxiv
global GLY_MOCK "`repo'/tests/data/arxiv"
gleanly arxiv, search(x) limit(1) pause(0) clear
assert text[1] == "We study things here." & author[1] == "X Y; Z W" & category[1] == "cs.CL" & party[1] == ""

// rss
global GLY_MOCK "`repo'/tests/data/rss"
gleanly rss, feed(https://r.example/feed) pause(0) clear
assert title[1] == "News one" & text[1] == "What happened." & url[1] == "https://r.example/1" & date[1] == clock("2026-12-27 06:14:00", "YMDhms")

// pubmed
global GLY_MOCK "`repo'/tests/data/pubmed"
gleanly pubmed, search(x) limit(1) pause(0) clear
assert title[1] == "On words here." & text[1] == "First part." + char(10) + "Second part." & author[1] == "Lee" & dofc(date[1]) == td(1mar2026)

// europarl
global GLY_MOCK "`repo'/tests/data/europarl"
gleanly europarl, latest limit(1) year(2026) pause(0) clear
assert _N == 1 & author[1] == "Ana Speaker" & party[1] == "S&D" & text[1] == "The vote matters."

// regulations
global GLY_MOCK "`repo'/tests/data/regulations"
gleanly regulations, search(x) limit(1) pause(0) clear
assert author[1] == "Kim Park" & category[1] == "EPA" & party[1] == "" & strpos(text[1], "Strongly.")

// congress
global GLY_MOCK "`repo'/tests/data/congress"
gleanly congress, latest limit(1) pause(0) clear
assert _N == 1 & title[1] == "House: PRAYER" & strpos(text[1], "The Chaplain offered a prayer.") & !strpos(text[1], "gpo.gov")

// austria
global GLY_MOCK "`repo'/tests/data/austria"
gleanly austria, latest limit(1) pause(0) clear
assert _N == 1 & author[1] == "Dr. Max Muster" & party[1] == "FPÖ" & strpos(text[1], "Zweiter Absatz.") & !strpos(text[1], "Beifall")

// norway
global GLY_MOCK "`repo'/tests/data/norway"
gleanly norway, latest pause(0) clear
assert _N == 1 & author[1] == "Hans Askjer" & party[1] == "KrF" & strpos(text[1], "et forslag") & dofc(date[1]) == td(17dec2026)

// wikipedia
global GLY_MOCK "`repo'/tests/data/wikipedia"
gleanly wikipedia, thread(Sociology) pause(0) clear
assert _N == 2 & author[2] == "Bob" & replyto[2] == id[1] & strpos(text[2], "I think so.") & title[1] == "A question"

// podcast
global GLY_MOCK "`repo'/tests/data/podcast"
gleanly podcast, feed(https://p.example/feed) pause(0) clear
assert _N == 2 & author[1] == "Alban" & text[1] == "All right. Let us start." & author[2] == "Jordan"

// sec
global GLY_MOCK "`repo'/tests/data/sec"
gleanly sec, company(ACME) limit(1) pause(0) clear
assert _N == 1 & author[1] == "Acme Inc." & title[1] == "10-K" & text[1] == "Risk factors."

// stackexchange
global GLY_MOCK "`repo'/tests/data/stackexchange"
gleanly stackexchange, search(x) limit(1) pause(0) clear
assert text[1] == "How & why Help." & likes[1] == 2

// github
global GLY_MOCK "`repo'/tests/data/github"
gleanly github, repository(o/r) limit(1) pause(0) clear
assert author[1] == "dev" & strpos(text[1], "a < b fails")

// discourse
global GLY_MOCK "`repo'/tests/data/discourse"
gleanly discourse, latest server(f.example) pause(0) clear
assert _N == 1 & author[1] == "u" & text[1] == "Hello." & url[1] == "https://f.example/t/hi/9/1"

// federalregister
global GLY_MOCK "`repo'/tests/data/federalregister"
gleanly federalregister, latest pause(0) clear
assert _N == 1 & author[1] == "EPA" & strpos(text[1], "It rules.")

// collections read from folders
global GLY_MOCK
gleanly ungd, folder("`repo'/tests/data/ungd_files") clear
assert _N == 1 & author[1] == "NOR" & strpos(text[1], char(34) + "quotes" + char(34)) & year(dofc(date[1])) == 2023
gleanly parlamint, folder("`repo'/tests/data/parlamint_files") clear
assert _N == 1 & author[1] == "Doe, Jane" & party[1] == "LAB" & strpos(text[1], char(34) + "quoted" + char(34))

display "PASS test_sources_more"
