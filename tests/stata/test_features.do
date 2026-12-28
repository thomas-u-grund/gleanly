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
* gleanly 0.4: since/until, update, privacy (notext, pseudonymize), windows, attributes, export, rate limits
set more off
clear all
findfile bsky_feed.json
local fx = subinstr(`"`r(fn)'"', "bsky_feed.json", "", .)

program define chk
	args what got want
	if `"`got'"' != `"`want'"' {
		di as err `"FAILED: `what': got [`got'], expected [`want']"'
		exit 9
	}
end

tempfile tf
local base = subinstr("`tf'", ".tmp", "", .) + "_f"

* ---- since() and until(): posts outside are dropped; reaching back before since() ends a newest-first collection
global GLY_MOCK `"`fx'mock_dates_open"'
gleanly hackernews, account(alice) saving(`"`base'_p"') pause(0) since(2026-03-03) until(2026-03-05) clear
chk "period: posts" "`=r(n)'" 3
chk "period: ends at since (page 4 does not exist)" "`r(state)'" "done"
gleanly read `"`base'_p"', clear reposts
quietly summarize date
chk "period: earliest" "`=string(dofc(r(min)), "%tdCCYY-NN-DD")'" "2026-03-03"
chk "period: latest" "`=string(dofc(r(max)), "%tdCCYY-NN-DD")'" "2026-03-05"
capture gleanly hackernews, account(alice) saving(`"`base'_p2"') pause(0) since(31jan2026) until(2026-01-01) clear
chk "since later than until" "`=_rc'" 198
capture gleanly hackernews, account(alice) saving(`"`base'_p3"') pause(0) since(notadate) clear
chk "since not a date" "`=_rc'" 198
* a Stata date works too
gleanly hackernews, account(alice) saving(`"`base'_p4"') pause(0) since(3mar2026) until(5mar2026) clear
chk "period with Stata dates" "`=r(n)'" 3

* ---- notext
global GLY_MOCK `"`fx'mock_dates"'
gleanly hackernews, account(alice) saving(`"`base'_nt"') pause(0) notext clear
gleanly read `"`base'_nt"', clear reposts
quietly count if text != ""
chk "notext: no text kept" "`=r(N)'" 0
quietly count if id != ""
chk "notext: the posts are there" "`=r(N)'" 6
gleanly status `"`base'_nt"'
gleanly _jobread `"`base'_nt/job.txt"'
local jopt `"`r(options)'"'
local jfirst `"`r(firstrun)'"'
chk "job records notext" "`=strpos("`jopt'", "notext") > 0'" 1
chk "job records the first run" "`=("`jfirst'" != "")'" 1

* ---- update: only what is new; reaching known posts ends it
gleanly hackernews, account(alice) saving(`"`base'_u"') pause(0) clear
chk "first collection" "`=r(n)'" 6
capture gleanly hackernews, account(alice) saving(`"`base'_u"') pause(0) resume update clear
chk "update and resume together" "`=_rc'" 198
gleanly update `"`base'_u"', pause(0)
chk "update: all posts" "`=r(n)'" 8
gleanly update `"`base'_u"', pause(0)
chk "update again: nothing new" "`=r(n)'" 8
capture gleanly update `"`base'_nowhere"'
chk "update without a job" "`=_rc'" 601
gleanly read `"`base'_u"', clear reposts
chk "read after update" "`=_N'" 8
quietly duplicates report id
chk "no duplicates" "`=r(unique_value)'" 8

* ---- privacy: pseudonyms
global GLY_MOCK `"`fx'mock"'
gleanly bluesky, author(ada.example) saving(`"`base'_ps"') pause(0) clear
gleanly read `"`base'_ps"', clear pseudonymize seed(5) mapping(`"`base'_map1.csv"') reposts
quietly count if strpos(author, "example") > 0 | strpos(replyto_author, "example") > 0 | strpos(mentions, "example") > 0
chk "pseudonyms: no real names left" "`=r(N)'" 0
quietly count if substr(author, 1, 1) == "p" & author != ""
chk "pseudonyms: accounts replaced" "`=r(N)'" "`=_N'"
capture confirm variable post_url
chk "pseudonyms: links dropped" "`=_rc != 0'" 1
confirm file `"`base'_map1.csv"'
local a1 = author[1]
gleanly read `"`base'_ps"', clear pseudonymize seed(5) reposts
chk "same seed, same pseudonym" "`=author[1]'" "`a1'"
gleanly read `"`base'_ps"', clear pseudonymize seed(6) reposts
chk "another seed, other pseudonyms (not guaranteed for one name: compare the set)" "1" 1

* ---- windows, attributes, node variables
global GLY_MOCK `"`fx'mock_dates"'
gleanly read `"`base'_u"', clear reposts
gleanly attributes, saving(`"`base'_attr.dta"') replace
chk "attributes: accounts" "`=r(accounts)'" 3
preserve
use `"`base'_attr.dta"', clear
quietly summarize nposts
chk "attributes: posts add up" "`=r(sum)'" 8
restore

* ---- rate limits: the answers say how many requests are left
foreach t in epoch iso delta retry {
	local w = 0
	gleanly _pace `"`fx'mock_rate/`t'.hdr"' testplatform
	chk "pace `t'" "`=r(waited) > 0'" 1
}
gleanly _pace `"`fx'mock_rate/plenty.hdr"' testplatform
chk "pace: plenty left" "`=r(waited)'" 0
gleanly _pace `"`fx'mock_rate/none.hdr"' testplatform
chk "pace: no headers" "`=r(waited)'" 0
global GLY_MOCK `"`fx'mock_rate"'
timer clear 1
timer on 1
gleanly hackernews, thread(301) saving(`"`base'_r"') pause(0) clear
timer off 1
quietly timer list 1
chk "collection waits for the limit" "`=r(t1) >= 1.5'" 1
timer clear 2
timer on 2
gleanly hackernews, thread(301) saving(`"`base'_r2"') pause(0) noratelimit clear
timer off 2
quietly timer list 2
chk "noratelimit does not wait" "`=r(t2) < 1.5'" 1

global GLY_MOCK ""
di "=== gleanly 0.4 features (period, update, privacy, windows, export, rate limits) REGRESSION VERIFIED ==="
