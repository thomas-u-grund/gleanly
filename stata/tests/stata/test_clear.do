* the plugins are read again after clear all
args repo
clear all
set more off
adopath ++ "`repo'"
foreach p in macos unix windows {
    adopath ++ "`repo'/lib/plugins/`p'"
}
global GLY_CONFIG "`c(pwd)'/no_keys.txt"
forvalues i = 1/2 {
    global GLY_MOCK "`repo'/tests/data/federalregister"
    gleanly federalregister, latest pause(0) clear
    assert _N == 1
    global GLY_MOCK "`repo'/tests/fixtures/mock_hn"
    gleanly hackernews, search(x) pause(0) clear
    assert _N > 0
    clear all
}
display "PASS test_clear"
