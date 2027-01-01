// run from the package folder: stata -b do tests/stata/test_news_sources.do "<package folder>"
args repo
clear all
set more off
global GLY_CONFIG "`c(pwd)'/no_keys.txt"
adopath ++ "`repo'"
foreach p in macos unix windows {
    adopath ++ "`repo'/lib/plugins/`p'"
}
// Global Voices, GOV.UK and Media Cloud on the made-up answers in tests/data

global GLY_MOCK "`repo'/tests/data/globalvoices"
gleanly globalvoices, latest pause(0) clear
assert _N == 2 & author[1] == "Ana Writer" & text[1] == "Full text 1." & language[1] == "en"
gleanly globalvoices, latest since(2026-03-02) pause(0) clear
assert _N == 1 & title[1] == "One"

global GLY_MOCK "`repo'/tests/data/govuk"
gleanly govuk, search(x) pause(0) clear
assert _N == 2 & text[1] == "Body of A." & text[2] == "Summary B." & author[1] == "Home Office"
assert category[1] == "press_release" & url[1] == "https://www.gov.uk/government/news/a"

global GLY_MOCK "`repo'/tests/data/mediacloud"
gleanly mediacloud, search(x) since(2026-03-01) until(2026-03-31) pause(0) clear
assert _N == 1 & author[1] == "example.org" & text[1] == "A headline"
assert strpos(`"$GLY_LAST1"', "start=2026-03-01&end=2026-03-31")

global GLY_MOCK ""
display "ALL OK"
