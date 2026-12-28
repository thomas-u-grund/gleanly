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
* gleanly bluesky / mastodon: paging, job folder, resume, read; the requests are replaced by saved responses (GLEANLY_MOCK)
set more off
clear all
findfile bsky_feed.json
local fx = subinstr(`"`r(fn)'"', "bsky_feed.json", "", .)
global GLY_MOCK `"`fx'mock"'

program define chk
	args what got want
	if `"`got'"' != `"`want'"' {
		di as err `"FAILED: `what': got [`got'], expected [`want']"'
		exit 9
	}
end

tempfile tf
local base = subinstr("`tf'", ".tmp", "", .) + "_g"
local job1 "`base'_b"
local job2 "`base'_m"

* ---- Bluesky: two pages (5 + 2 posts), the second without cursor ends the job
gleanly bluesky, author(ada.example) saving(`"`job1'"') pause(0) clear
chk "b posts" "`=r(n)'" 7
chk "b state" "`r(state)'" "done"
confirm file `"`job1'/job.txt"'
confirm file `"`job1'/pages/00001.dta"'
confirm file `"`job1'/pages/00001.json"'
gleanly status `"`job1'"'
* again without resume is refused, with resume it says complete
capture gleanly bluesky, author(ada.example) saving(`"`job1'"') pause(0) clear
chk "existing job refused" "`=_rc'" 110
gleanly bluesky, author(ada.example) saving(`"`job1'"') pause(0) resume clear
chk "resume of a complete job" "`=r(n)'" 7
capture gleanly bluesky, author(someone.else) saving(`"`job1'"') pause(0) resume clear
chk "different job refused" "`=_rc'" 198

* ---- read: ids of mentions and of reply accounts become handles where known
clear
set obs 3
gen x = 1
gleanly read `"`job1'"', clear reposts
chk "read posts" "`=r(n)'" 7
assert _N == 7
confirm numeric variable date
assert date > mdy(3, 1, 2026) * 86400000 + tc(01jan1960 00:00:00) * 0 if !missing(date)
quietly count if mentions == "ben.example"
chk "mention resolved to handle" "`=r(N)'" 2
quietly count if replyto_author == "ada.example"
assert r(N) >= 1
di "=== gleanly bluesky collect REGRESSION VERIFIED ==="

* ---- limit and resume: limit(3) keeps 3 of the 5 entries of page 1, resume takes that page again and continues
local job3 "`base'_c"
gleanly bluesky, author(ada.example) saving(`"`job3'"') pause(0) limit(3) clear
chk "limit state" "`r(state)'" "partial"
chk "limit posts" "`=r(n)'" 3
// the third of them is a repost of the first: one row each
chk "limit rows" "`=_N'" 2
gleanly bluesky, author(ada.example) saving(`"`job3'"') pause(0) limit(100) resume clear
chk "resumed posts" "`=r(n)'" 7
chk "resumed state" "`r(state)'" "done"
di "=== gleanly limit and resume REGRESSION VERIFIED ==="

* ---- Mastodon: page 1 has 4 statuses, page 2 is empty
gleanly mastodon, server(https://Masto.Example/) hashtag(seeds) saving(`"`job2'"') pause(0) clear
chk "m posts" "`=r(n)'" 4
chk "m state" "`r(state)'" "done"
gleanly read `"`job2'"', clear reposts
chk "m read" "`=r(n)'" 4
quietly count if repost_of == "1001"
chk "m boosts" "`=r(N)'" 1
quietly levelsof replyto_author if replyto == "1001", local(rt)
local rt `rt'
chk "reply account known from the id" "`rt'" "ada@masto.example"
di "=== gleanly mastodon collect REGRESSION VERIFIED ==="

* ---- option errors
capture gleanly bluesky, saving(`"`base'_e"') clear
chk "needs author or thread" "`=_rc'" 198
capture gleanly mastodon, saving(`"`base'_e"') hashtag(x) clear
chk "needs server" "`=_rc'" 198
capture gleanly mastodon, server(a.b) saving(`"`base'_e"') clear
chk "needs what" "`=_rc'" 198
capture gleanly nonsense
chk "unknown subcommand" "`=_rc'" 198
capture gleanly read `"`base'_nothing"', clear
chk "read without job" "`=_rc'" 601
di "=== gleanly option errors REGRESSION VERIFIED ==="

* ---- Bluesky search needs a login; the login keeps a session token, never the password
capture gleanly bluesky, search(garden) saving(`"`base'_s"') pause(0) clear
chk "search needs login" "`=_rc'" 198
global GLY_MOCK `"`fx'mock_search"'
gleanly login bluesky
chk "token kept" `"`=cond(`"$GLY_BSKY_JWT"' == "mock.jwt.token", "yes", "no")'"' "yes"
gleanly config show
gleanly bluesky, search(garden) saving(`"`base'_s"') pause(0) clear
chk "search posts" "`=r(n)'" 4
gleanly read `"`base'_s"', clear reposts
chk "search read" "`=_N'" 4
gleanly logout
chk "token removed" `"$GLY_BSKY_JWT"' ""
capture gleanly login nothing
chk "login other platform" "`=_rc'" 198
di "=== gleanly login, search and keys REGRESSION VERIFIED ==="

* ---- Mastodon accounts: lookup, followers (two pages, the next page named in the Link header), following, the posts of an account
global GLY_MOCK `"`fx'mock_ties"'
preserve
gleanly lookup mastodon ada, server(Masto.Example)
chk "lookup id" `"`r(id)'"' "301"
chk "lookup acct" `"`r(acct)'"' "ada@masto.example"
chk "lookup followers" "`=r(followers)'" 120
restore
gleanly mastodon, server(masto.example) followers(@ada) saving(`"`base'_f"') pause(0) clear
chk "followers n" "`=r(n)'" 3
chk "followers pages" "`=r(pages)'" 2
gleanly read `"`base'_f"', clear reposts
chk "followers rows" "`=_N'" 3
quietly count if to == "ada@masto.example"
chk "followers point to the account" "`=r(N)'" 3
chk "follower from" `"`=from[1]'"' "ada@masto.example"
quietly levelsof from if author == "ben@other.example", local(fr)
local fr `fr'
chk "remote follower" `"`fr'"' "ben@other.example"
chk "followers variable" "`=followers[1]'" 120
gleanly mastodon, server(masto.example) following(ada) saving(`"`base'_g"') pause(0) clear
gleanly read `"`base'_g"', clear reposts
quietly count if from == "ada@masto.example"
chk "following start at the account" "`=r(N)'" 3
chk "following to" `"`=to[2]'"' "ben@other.example"
* the pages of an account
global GLY_MOCK `"`fx'mock_acct"'
gleanly mastodon, server(masto.example) account(ada) saving(`"`base'_a"') pause(0) clear
chk "account posts" "`=r(n)'" 4
gleanly read `"`base'_a"', clear reposts
chk "account read" "`=_N'" 4
confirm variable likes reposts replies url name
quietly summarize likes
chk "favourites" "`=r(sum)'" 5
di "=== gleanly Mastodon accounts REGRESSION VERIFIED ==="

* ---- home timeline and token: no token, no home; the token is set from the environment or key()
capture gleanly mastodon, server(masto.example) home saving(`"`base'_h"') pause(0) clear
chk "home needs token" "`=_rc'" 198
capture gleanly mastodon, server(masto.example) hashtag(seeds) token saving(`"`base'_h"') pause(0) clear
chk "token flag needs token" "`=_rc'" 198
global GLY_MOCK `"`fx'mock"'
gleanly setkey mastodon, key(dummy-token)
gleanly keys, noedit
gleanly mastodon, server(masto.example) home saving(`"`base'_h"') pause(0) clear
chk "home posts" "`=r(n)'" 4
global GLY_KEY_MASTODON ""
capture gleanly mastodon, server(masto.example) followers(a) following(b) saving(`"`base'_x"') clear
chk "two kinds" "`=_rc'" 198
capture gleanly mastodon, server(masto.example) hashtag(a) local saving(`"`base'_x"') clear
chk "local needs public" "`=_rc'" 198
capture gleanly bluesky, author(a) followers(b) saving(`"`base'_x"') clear
chk "bluesky has no followers option" "`=_rc'" 198
di "=== gleanly home and token REGRESSION VERIFIED ==="

* ---- server information
global GLY_MOCK `"`fx'mock_ties"'
gleanly instance mastodon, server(masto.example) trends activity
chk "instance title" `"`r(title)'"' "Masto Example"
chk "instance version" "`r(version)'" "4.3.1"
chk "instance users" "`r(users)'" "4321"
chk "trends" `"`r(trends)'"' "#seeds #gardening"
chk "weekly posts" "`r(weekly_posts)'" "100 90"
di "=== gleanly instance REGRESSION VERIFIED ==="

* ---- Bluesky: profile, followers, following, reposters, likers, quotes, account search
global GLY_MOCK `"`fx'mock_bsky_followers"'
preserve
gleanly lookup bluesky ada.example
chk "bsky lookup id" `"`r(id)'"' "did:plc:ada"
chk "bsky lookup followers" "`=r(followers)'" 3
restore
gleanly bluesky, followers(@ada.example) saving(`"`base'_bf"') pause(0) clear
chk "bsky followers n" "`=r(n)'" 3
gleanly read `"`base'_bf"', clear reposts
chk "bsky followers rows" "`=_N'" 3
quietly count if to == "ada.example"
chk "bsky followers to" "`=r(N)'" 3
quietly count if name == "Ben Ö" & author_id == "did:plc:ben"
chk "bsky follower name and id" "`=r(N)'" 1
global GLY_MOCK `"`fx'mock_bsky_follows"'
gleanly bluesky, following(ada.example) saving(`"`base'_bg"') pause(0) clear
gleanly read `"`base'_bg"', clear reposts
quietly count if from == "ada.example"
chk "bsky following from" "`=r(N)'" 2
global GLY_MOCK `"`fx'mock_bsky_reposts"'
gleanly bluesky, reposters(https://bsky.app/profile/ada.example/post/1) saving(`"`base'_br"') pause(0) clear
gleanly read `"`base'_br"', clear reposts
chk "bsky reposters" "`=_N'" 3
quietly count if to == "ada.example"
chk "reposters point to the author" "`=r(N)'" 3
chk "reposters post" `"`=target_post[1]'"' "https://bsky.app/profile/ada.example/post/1"
global GLY_MOCK `"`fx'mock_bsky_likes"'
gleanly bluesky, likers(at://did:plc:ada/app.bsky.feed.post/1) saving(`"`base'_bl"') pause(0) clear
gleanly read `"`base'_bl"', clear reposts
chk "bsky likers" "`=_N'" 2
sort date
chk "like time" `"`=string(date[1], "%tc")'"' "03mar2026 10:00:00"
global GLY_MOCK `"`fx'mock_bsky_quotes"'
gleanly bluesky, quotes(https://bsky.app/profile/ada.example/post/1) saving(`"`base'_bq"') pause(0) clear
gleanly read `"`base'_bq"', clear reposts
chk "bsky quotes are posts" "`=_N'" 2
confirm variable id text
global GLY_MOCK `"`fx'mock_bsky_find"'
gleanly bluesky, findaccounts(garden) saving(`"`base'_bs"') pause(0) clear
gleanly read `"`base'_bs"', clear reposts
chk "bsky account search" "`=_N'" 2
quietly count if author == "ben.example"
chk "search account" "`=r(N)'" 1
capture gleanly bluesky, followers(a) likers(at://x/y/z) saving(`"`base'_x"') clear
chk "bsky two kinds" "`=_rc'" 198
capture gleanly bluesky, likers(notapost) saving(`"`base'_x"') clear
chk "bsky bad post" "`=_rc'" 198
capture gleanly mastodon, server(a.b) quotes(x) saving(`"`base'_x"') clear
chk "quotes only on bluesky" "`=_rc'" 198
di "=== gleanly Bluesky graph REGRESSION VERIFIED ==="

* ---- Bluesky: members and posts of a list, a starter pack, a custom feed, your timeline
global GLY_MOCK `"`fx'mock_bsky_list"'
gleanly bluesky, listmembers(https://bsky.app/profile/ada.example/lists/abc) saving(`"`base'_l1"') pause(0) clear
chk "list members" "`=r(n)'" 3
chk "list pages" "`=r(pages)'" 2
gleanly read `"`base'_l1"', clear reposts
chk "list rows" "`=_N'" 3
quietly count if author == "dee.example"
chk "list member 2nd page" "`=r(N)'" 1
global GLY_MOCK `"`fx'mock_bsky_pack"'
gleanly bluesky, packmembers(https://bsky.app/starter-pack/ada.example/sp1) saving(`"`base'_l2"') pause(0) clear
gleanly read `"`base'_l2"', clear reposts
chk "pack members" "`=_N'" 3
global GLY_MOCK `"`fx'mock_bsky_listposts"'
gleanly bluesky, listposts(at://did:plc:ada/app.bsky.graph.list/abc) saving(`"`base'_l3"') pause(0) clear
gleanly read `"`base'_l3"', clear reposts
chk "list posts" "`=_N'" 3
global GLY_MOCK `"`fx'mock_bsky_feed"'
gleanly bluesky, feed(https://bsky.app/profile/ada.example/feed/hot) saving(`"`base'_l4"') pause(0) clear
gleanly read `"`base'_l4"', clear reposts
chk "feed posts" "`=_N'" 3
* the timeline needs the login
capture gleanly bluesky, home saving(`"`base'_l5"') pause(0) clear
chk "timeline needs login" "`=_rc'" 198
global GLY_BSKY_JWT "mock.jwt"
global GLY_MOCK `"`fx'mock_bsky_timeline"'
gleanly bluesky, home saving(`"`base'_l5"') pause(0) clear
gleanly read `"`base'_l5"', clear reposts
chk "timeline posts" "`=_N'" 3
global GLY_BSKY_JWT ""
capture gleanly bluesky, listmembers(notalist) saving(`"`base'_x"') clear
chk "bad list" "`=_rc'" 198
capture gleanly bluesky, listmembers(a) feed(b) saving(`"`base'_x"') clear
chk "two kinds again" "`=_rc'" 198
di "=== gleanly Bluesky lists, packs, feeds REGRESSION VERIFIED ==="

* ---- one name for one idea, on both platforms; links and names show the server
global GLY_MOCK `"`fx'mock"'
gleanly bluesky, account(ada.example) saving(`"`base'_u1"') pause(0) clear
chk "account() on bluesky" "`=r(n)'" 7
capture gleanly bluesky, account(a) author(b) saving(`"`base'_x"') clear
chk "account and author together" "`=_rc'" 198
* a status link carries the server and the number; a name with its server needs no server()
gleanly mastodon, thread(https://masto.example/@ada/1001) saving(`"`base'_u2"') pause(0) clear
chk "thread by link" "`=r(n)'" 4
global GLY_MOCK `"`fx'mock_acct"'
gleanly mastodon, account(@ada@masto.example) saving(`"`base'_u3"') pause(0) clear
chk "account by name with server" "`=r(n)'" 4
gleanly mastodon, account(https://masto.example/@ada) saving(`"`base'_u4"') pause(0) clear
chk "account by link" "`=r(n)'" 4
* home and timeline are the same on Mastodon
global GLY_KEY_MASTODON "dummy"
gleanly mastodon, server(masto.example) timeline saving(`"`base'_u5"') pause(0) clear
chk "timeline is home" "`=r(n)'" 4
global GLY_KEY_MASTODON ""
* lookup: the platform comes first; a name shows the server
global GLY_MOCK `"`fx'mock_ties"'
preserve
gleanly lookup mastodon @ada@masto.example
chk "lookup by name only" `"`r(id)'"' "301"
restore
capture gleanly lookup ada
chk "lookup without platform" "`=_rc'" 198
capture gleanly lookup bluesky ada, server(x.y)
chk "lookup bluesky with server" "`=_rc'" 198
capture gleanly instance bluesky, server(x.y)
chk "instance only mastodon" "`=_rc'" 198
* who boosted or favourited a status (Mastodon), pointing to its author
global GLY_MOCK `"`fx'mock_masto_reposts"'
gleanly mastodon, reposters(https://masto.example/@ada/1001) saving(`"`base'_u6"') pause(0) clear
chk "mastodon reposters" "`=r(n)'" 2
gleanly read `"`base'_u6"', clear reposts
quietly count if to == "ada@masto.example"
chk "reposters point to the author" "`=r(N)'" 2
gleanly mastodon, server(masto.example) likers(1001) saving(`"`base'_u7"') pause(0) clear
chk "mastodon likers" "`=r(n)'" 2
* hashtag on Bluesky is a search: it needs the login
global GLY_MOCK `"`fx'mock_search"'
capture gleanly bluesky, hashtag(garden) saving(`"`base'_x"') clear
chk "bluesky hashtag needs login" "`=_rc'" 198
gleanly login bluesky
gleanly bluesky, hashtag(garden) saving(`"`base'_u8"') pause(0) clear
chk "bluesky hashtag" "`=r(n)'" 4
gleanly logout
di "=== gleanly one vocabulary REGRESSION VERIFIED ==="

* ---- a Mastodon thread is the status and then its context (the status alone carries no cursor)
global GLY_MOCK `"`fx'mock_masto_thread"'
gleanly mastodon, server(masto.example) thread(1001) saving(`"`base'_t1"') pause(0) clear
chk "thread pages" "`=r(pages)'" 2
chk "thread posts" "`=r(n)'" 3
di "=== gleanly Mastodon thread REGRESSION VERIFIED ==="

* ---- GitHub and Stack Exchange
global GLY_MOCK `"`fx'mock_github"'
gleanly github, community(https://github.com/example/garden) saving(`"`base'_g1"') pause(0) noratelimit clear
chk "github issues n" "`=r(n)'" 3
chk "github issues pages" "`=r(pages)'" 1
gleanly read `"`base'_g1"', clear reposts
quietly count if id == "example/garden#7"
chk "github post id" "`=r(N)'" 1
global GLY_MOCK `"`fx'mock_github_thread"'
gleanly github, thread(example/garden#7) saving(`"`base'_g2"') pause(0) noratelimit clear
chk "github thread n" "`=r(n)'" 3
chk "github thread pages" "`=r(pages)'" 2
gleanly read `"`base'_g2"', clear reposts
quietly count if replyto == "example/garden#7"
chk "github comments answer the issue" "`=r(N)'" 2
capture gleanly github, community(nonsense) saving(`"`base'_gx"') clear
chk "github needs owner/repo" "`=_rc'" 198
capture gleanly github, thread(example/garden) saving(`"`base'_gx"') clear
chk "github thread needs a number" "`=_rc'" 198
capture gleanly github, community(a/b) server(x.y) saving(`"`base'_gx"') clear
chk "github has no server" "`=_rc'" 198
global GLY_MOCK `"`fx'mock_se_thread"'
gleanly stackexchange, thread(https://stackoverflow.com/questions/9001/how-to) saving(`"`base'_s1"') pause(0) noratelimit clear
chk "se thread n" "`=r(n)'" 3
chk "se thread pages" "`=r(pages)'" 3
gleanly read `"`base'_s1"', clear reposts
quietly count if replyto == "q9001"
chk "se answers answer the question" "`=r(N)'" 2
global GLY_MOCK `"`fx'mock_se_search"'
gleanly stackexchange, search(stata network) server(stats) saving(`"`base'_s2"') pause(0) noratelimit clear
chk "se search n" "`=r(n)'" 4
chk "se search pages" "`=r(pages)'" 2
capture gleanly stackexchange, thread(abc) saving(`"`base'_sx"') clear
chk "se thread needs a number" "`=_rc'" 198
gleanly stackexchange, search(stata network) server(stats) saving(`"`base'_s2"') resume clear
chk "se job resumes with its site" "`=r(n)'" 4
di "=== gleanly GitHub and Stack Exchange REGRESSION VERIFIED ==="

* ---- Hacker News, Lemmy, Wikipedia, YouTube
global GLY_MOCK `"`fx'mock_hn"'
gleanly hackernews, search(garden) saving(`"`base'_h1"') pause(0) clear
chk "hn search n" "`=r(n)'" 3
chk "hn pages" "`=r(pages)'" 2
gleanly read `"`base'_h1"', clear reposts
quietly count if replyto_author == "alice"
chk "hn reply account from the collection" "`=r(N)'" 1
quietly count if replyto_author == "bob"
chk "hn second-level reply account" "`=r(N)'" 1

* ---- the credentials file
tempfile cfgf
global GLY_CONFIG `"`cfgf'"'
gleanly config path
gleanly config init
capture confirm file `"`cfgf'"'
chk "config init made the file" "`=_rc'" 0
gleanly config set bluesky, handle(alice.test) password(abcd-efgh-ijkl-mnop)
_gly_key bluesky_handle
chk "handle in the file" `"`r(value)'"' "alice.test"
_gly_key bluesky_app_password
chk "password in the file" `"`r(value)'"' "abcd-efgh-ijkl-mnop"
gleanly config set mastodon, key(tok123)
gleanly config set mastodon, key(tok456)
_gly_key mastodon_token
chk "a second set replaces, not duplicates" `"`r(value)'"' "tok456"
gleanly config show
chk "three settings" "`: word count `r(filled)''" 3
* a login by itself, from the file
global GLY_MOCK `"`fx'mock_search"'
global GLY_BSKY_JWT ""
global GLY_BSKY_T ""
gleanly _ensure bluesky
chk "automatic login from the file" "`=("$GLY_BSKY_JWT" != "")'" 1
global GLY_KEY_MASTODON ""
gleanly _ensure mastodon
chk "token from the file" `"$GLY_KEY_MASTODON"' "tok456"
gleanly config show
gleanly config remove mastodon
_gly_key mastodon_token
chk "removed" `"`r(value)'"' ""
_gly_key bluesky_handle
chk "others stay" `"`r(value)'"' "alice.test"
capture gleanly config set youtube, key(a"b)
chk "a quote in a value is refused" "`=_rc'" 198
capture gleanly config bogus
chk "unknown config command" "`=_rc'" 198
* a file that others can read is refused
if "`c(os)'" != "Windows" {
	quietly shell chmod 644 "`cfgf'"
	capture _gly_key bluesky_handle
	chk "a readable-by-others file is refused" "`=_rc'" 198
	quietly shell chmod 600 "`cfgf'"
}
erase `"`cfgf'"'
global GLY_CONFIG "`c(pwd)'/no_keys.txt"
global GLY_BSKY_JWT ""
global GLY_KEY_MASTODON ""
global GLY_MOCK ""
di "=== gleanly credentials file REGRESSION VERIFIED ==="

* ---- Hacker News front page, Lemmy search, Mastodon account search
global GLY_MOCK `"`fx'mock_hn"'
gleanly hackernews, frontpage saving(`"`base'_hf"') pause(0) clear
chk "hn front page n" "`=r(n)'" 3
gleanly status `"`base'_hf"'
global GLY_MOCK `"`fx'mock_lemmy"'
gleanly lemmy, server(lem.example) search(garden) saving(`"`base'_ls"') pause(0) clear
chk "lemmy search n" "`=r(n)'" 2
global GLY_MOCK `"`fx'mock_masto_find"'
gleanly mastodon, server(masto.example) findaccounts(garden) saving(`"`base'_mf"') pause(0) clear
chk "mastodon account search n" "`=r(n)'" 3
chk "mastodon account search done in one page" "`=r(pages)'" 1
gleanly read `"`base'_mf"', clear reposts
chk "mastodon account search read" "`=_N'" 3
capture gleanly mastodon, server(masto.example) frontpage saving(`"`base'_x"') pause(0) clear
assert _rc == 198
capture gleanly bluesky, frontpage saving(`"`base'_x"') pause(0) clear
assert _rc == 198
capture gleanly lemmy, server(lem.example) frontpage saving(`"`base'_x"') pause(0) clear
assert _rc == 198
di "=== gleanly front page and searches REGRESSION VERIFIED ==="

* ---- load: collect and load in one command
global GLY_MOCK `"`fx'mock_hn"'
clear
gleanly hackernews, frontpage saving(`"`base'_ld"') pause(0) load
chk "load gives data" "`=_N'" "`=r(n)'"
set obs 3
gen zz = 1
capture gleanly hackernews, frontpage saving(`"`base'_ld2"') pause(0) load
chk "load needs clear" "`=_rc'" 4

