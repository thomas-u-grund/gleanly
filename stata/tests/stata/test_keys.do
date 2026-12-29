// keys: the keys file, and what curl is told, against a server on this computer (needs python3)
args repo
clear all
set more off
global GLY_CONFIG "`c(pwd)'/no_keys.txt"
adopath ++ "`repo'"
local dir "`c(pwd)'"
global GLY_CONFIG "`dir'/keys.txt"

gleanly keys, noedit
confirm file "`dir'/keys.txt"
gleanly config set youtube, key(made-up-key)
gleanly config show
assert "`r(filled)'" == "youtube"
gleanly config remove youtube
gleanly config show
assert "`r(filled)'" == ""
_gly_key youtube
assert "`r(value)'" == ""
gleanly config set guardian, key(made-up-guardian)
_gly_key guardian
assert "`r(value)'" == "made-up-guardian"
// a file others can read is refused
shell chmod 644 "`dir'/keys.txt"
capture noisily _gly_key guardian
assert _rc == 198
shell chmod 600 "`dir'/keys.txt"

// a missing key is said before anything is asked
capture noisily gleanly manifesto, party(41320_202109) clear
assert _rc == 601

capture erase "`dir'/port.txt"
shell (python3 "`repo'/tests/keyserver.py" "`dir'/port.txt" > /dev/null 2>&1 &)
forvalues i = 1/100 {
    capture confirm file "`dir'/port.txt"
    if !_rc continue, break
    sleep 100
}
sleep 200
file open f using "`dir'/port.txt", read text
file read f port
file close f
program drop _all
quietly do "`repo'/_gly_docs.ado"
capture program drop ask
program define ask
    args service url key want
    tempfile cfg
    tempname f
    file open `f' using `"`cfg'"', write text replace
    file close `f'
    capture erase answer.json
    mata: _gly_curlfile(st_local("cfg"), st_local("url"), "answer.json", st_local("service"), st_local("key"))
    quietly shell curl -K "`cfg'"
    mata: st_local("all", invtokens(cat("answer.json")'))
    display `"`all'"'
    assert strpos(`"`all'"', `"`want'"')
end
local at http://127.0.0.1:`port'
ask guardian "`at'/search?page=1" made-up "page=1&api-key=made-up"
ask courtlistener "`at'/search" made-up "Token made-up"
ask github "`at'/repos/a/b" made-up "Bearer made-up"
// a key is not sent anywhere else
capture noisily mata: _gly_curlfile("cfg.txt", "https://example.com/x", "answer.json", "guardian", "made-up")
assert _rc
capture shell curl -s "`at'/stop"

display "PASS test_keys"
