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
* the plugin gleanly_json on saved (made-up) responses of the Bluesky and Mastodon APIs: every field of every row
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

* ---- Bluesky feed: original with facets, reply, repost, quote, link card
_gly_parse, mode(1) file(`"`fx'bsky_feed.json"')
chk "bsky rows" `r(n)' 5
chk "bsky cursor" "`r(cursor)'" "next123"
chk "p1 id" `"`=post_id[1]'"' "at://did:plc:ada/app.bsky.feed.post/1"
chk "p1 account" `"`=account[1]'"' "ada.example"
chk "p1 account_id" `"`=account_id[1]'"' "did:plc:ada"
chk "p1 created" `"`=created[1]'"' "2026-03-02T09:00:00.000Z"
chk "p1 hashtags" `"`=hashtags[1]'"' "#seeds"
chk "p1 urls" `"`=urls[1]'"' "https://garden.example/a"
chk "p1 mentions" `"`=mentions[1]'"' "did:plc:ben"
chk "p1 lang" `"`=lang[1]'"' "en"
chk "reply parent post" `"`=reply_to_post[2]'"' "at://did:plc:ada/app.bsky.feed.post/1"
chk "reply parent account" `"`=reply_to_account[2]'"' "ada.example"
chk "reply parent account id" `"`=reply_to_account_id[2]'"' "did:plc:ada"
chk "lang first" `"`=lang[2]'"' "fr"
chk "unicode and escapes" `"`=text[2]'"' `"Café 😀 "quoted" \ done"'
chk "repost account" `"`=account[3]'"' "cy.example"
chk "repost of post" `"`=repost_of_post[3]'"' "at://did:plc:ada/app.bsky.feed.post/1"
chk "repost of account" `"`=repost_of_account[3]'"' "ada.example"
chk "repost created" `"`=created[3]'"' "2026-03-02T11:00:00.000Z"
chk "repost id" `"`=post_id[3]'"' "repost:did:plc:cy:at://did:plc:ada/app.bsky.feed.post/1"
chk "quote of post" `"`=quote_of_post[4]'"' "at://did:plc:ada/app.bsky.feed.post/1"
chk "quote of account" `"`=quote_of_account[4]'"' "ada.example"
chk "card url" `"`=urls[5]'"' "https://card.example/x"
chk "p1 replies" `"`=n_replies[1]'"' "1"
chk "p1 reposts" `"`=n_reposts[1]'"' "1"
chk "p1 likes" `"`=n_likes[1]'"' "0"
chk "p1 quotes (not given)" `"`=n_quotes[1]'"' ""
chk "p1 display name" `"`=display_name[1]'"' "Ada"
chk "p1 post url" `"`=post_url[1]'"' "https://bsky.app/profile/ada.example/post/1"
di "=== gleanly_json: Bluesky feed REGRESSION VERIFIED ==="

* ---- Bluesky thread: the post, its parent, its replies and their replies (a blocked post is skipped)
_gly_parse, mode(1) file(`"`fx'bsky_thread.json"')
chk "thread rows" `r(n)' 4
sort created
chk "thread root" `"`=text[1]'"' "root"
chk "thread middle parent" `"`=reply_to_account[2]'"' "ada.example"
chk "child 1 parent" `"`=reply_to_account[3]'"' "ben.example"
chk "grandchild parent" `"`=reply_to_account[4]'"' "cy.example"
di "=== gleanly_json: Bluesky thread REGRESSION VERIFIED ==="

* ---- Mastodon statuses: original, reply, boost, a plain status with null fields
_gly_parse, mode(2) file(`"`fx'masto_page.json"')
chk "masto rows" `r(n)' 4
chk "masto last id" "`r(cursor)'" "1001"
chk "m1 account" `"`=account[4]'"' "ada@masto.example"
chk "m1 account id" `"`=account_id[4]'"' "101"
chk "m1 hashtags" `"`=hashtags[4]'"' "#seeds"
chk "m1 mentions" `"`=mentions[4]'"' "ben@masto.example"
chk "m1 urls" `"`=urls[4]'"' "https://garden.example/p"
chk "m1 text" `"`=text[4]'"' "Hello #seeds & garden @ben"
chk "m1 lang" `"`=lang[4]'"' "en"
chk "reply to post" `"`=reply_to_post[3]'"' "1001"
chk "reply to account id" `"`=reply_to_account_id[3]'"' "101"
chk "remote account" `"`=account[3]'"' "cy@other.example"
chk "reply text" `"`=text[3]'"' "thanks <3 & more"
chk "reply mention" `"`=mentions[3]'"' "ada@masto.example"
chk "boost account" `"`=account[2]'"' "ben@masto.example"
chk "boost of post" `"`=repost_of_post[2]'"' "1001"
chk "boost of account" `"`=repost_of_account[2]'"' "ada@masto.example"
chk "plain account" `"`=account[1]'"' "dee@masto.example"
chk "plain lang" `"`=lang[1]'"' ""
di "=== gleanly_json: Mastodon statuses REGRESSION VERIFIED ==="

* ---- errors: not JSON, an error object, a missing file
tempfile bad
tempname fh
file open `fh' using `"`bad'"', write text replace
file write `fh' "this is not json {" _n
file close `fh'
capture _gly_parse, mode(1) file(`"`bad'"')
assert _rc == 3300
file open `fh' using `"`bad'"', write text replace
file write `fh' `"{"error":"InvalidRequest","message":"Profile not found"}"' _n
file close `fh'
capture _gly_parse, mode(1) file(`"`bad'"')
assert _rc == 3300
capture _gly_parse, mode(1) file(`"`bad'.nothere"')
assert _rc == 601
di "=== gleanly_json: errors REGRESSION VERIFIED ==="

* ---- Mastodon: the context of a status (ancestors, descendants) and a single status
_gly_parse, mode(2) file(`"`fx'masto_context.json"')
chk "context rows" `r(n)' 2
chk "context ancestor" `"`=account[1]'"' "ada@masto.example"
chk "context descendant parent" `"`=reply_to_post[2]'"' "2002"
_gly_parse, mode(2) file(`"`fx'masto_status.json"')
chk "status rows" `r(n)' 1
chk "status reply" `"`=reply_to_post[1]'"' "2001"
di "=== gleanly_json: Mastodon context and single status REGRESSION VERIFIED ==="

* ---- Mastodon counts, address and display name of the author
_gly_parse, mode(2) file(`"`fx'masto_page.json"')
chk "m1 replies" `"`=n_replies[4]'"' "1"
chk "m1 reposts" `"`=n_reposts[4]'"' "2"
chk "m1 favourites" `"`=n_likes[4]'"' "5"
chk "m1 url" `"`=post_url[4]'"' "https://masto.example/@ada/1001"
chk "m1 display" `"`=display_name[4]'"' "Ada M"
di "=== gleanly_json: counts REGRESSION VERIFIED ==="

* ---- Mastodon accounts (followers, following): a list, and one account (lookup)
_gly_parse, mode(3) file(`"`fx'masto_accounts.json"')
chk "acc rows" `r(n)' 3
chk "acc 1 acct (local name gets the host)" `"`=account[1]'"' "ada@masto.example"
chk "acc 1 id" `"`=account_id[1]'"' "301"
chk "acc 1 followers" `"`=n_replies[1]'"' "120"
chk "acc 1 following" `"`=n_reposts[1]'"' "45"
chk "acc 1 posts" `"`=n_likes[1]'"' "900"
chk "acc 1 name" `"`=display_name[1]'"' "Ada"
chk "acc 1 bio" `"`=text[1]'"' "Gardener & site"
chk "acc 1 bio link" `"`=urls[1]'"' "https://garden.example"
chk "acc 1 profile" `"`=post_url[1]'"' "https://masto.example/@ada"
chk "acc 2 acct (remote)" `"`=account[2]'"' "ben@other.example"
chk "acc 2 name (unicode)" `"`=display_name[2]'"' "Ben Ö"
chk "acc 3 empty bio" `"`=text[3]'"' ""
_gly_parse, mode(3) file(`"`fx'masto_lookup.json"')
chk "lookup rows" `r(n)' 1
chk "lookup id" `"`=account_id[1]'"' "301"
capture _gly_parse, mode(3) file(`"`fx'masto_page.json"')
* a list of statuses is not a list of accounts, but it has no 'acct' at the top: the plugin reads the objects without error
di "=== gleanly_json: accounts REGRESSION VERIFIED ==="

* ---- Bluesky profiles: followers, likes (who and when), a single profile
_gly_parse, mode(1) file(`"`fx'mock_bsky_followers/bluesky_1.json"')
chk "bsky followers rows" `r(n)' 2
chk "bsky cursor" "`r(cursor)'" "c1"
chk "bsky follower handle" `"`=account[2]'"' "cy.example"
chk "bsky follower profile" `"`=post_url[1]'"' "https://bsky.app/profile/ben.example"
chk "bsky follower bio" `"`=text[1]'"' "I am Ben Ö"
_gly_parse, mode(1) file(`"`fx'mock_bsky_likes/bluesky_1.json"')
chk "likes rows" `r(n)' 2
chk "like time" `"`=created[2]'"' "2026-03-03T11:00:00.000Z"
_gly_parse, mode(1) file(`"`fx'mock_bsky_followers/bluesky_lookup.json"')
chk "profile rows" `r(n)' 1
chk "profile followers" `"`=n_replies[1]'"' "3"
chk "profile posts" `"`=n_likes[1]'"' "10"
di "=== gleanly_json: Bluesky profiles REGRESSION VERIFIED ==="

* ---- Hacker News: search hits (with the page cursor) and the item tree
_gly_parse, mode(4) file(`"`fx'hn_search.json"')
chk "hn rows" `r(n)' 2
chk "hn next page" "`r(cursor)'" "1"
chk "hn story" `"`=text[1]'"' "Show HN: A garden"
chk "hn story url" `"`=urls[1]'"' "https://garden.example/x"
chk "hn points" `"`=n_likes[1]'"' "10"
chk "hn comments" `"`=n_replies[1]'"' "2"
chk "hn comment text" `"`=text[2]'"' "Nice & link"
chk "hn comment link" `"`=urls[2]'"' "https://ex.example/a"
chk "hn parent" `"`=reply_to_post[2]'"' "101"
chk "hn post url" `"`=post_url[2]'"' "https://news.ycombinator.com/item?id=102"
_gly_parse, mode(4) file(`"`fx'hn_item.json"')
chk "hn tree rows (deleted item skipped)" `r(n)' 3
chk "hn tree parent account" `"`=reply_to_account[3]'"' "bob"
chk "hn tree first reply parent" `"`=reply_to_account[2]'"' "alice"
chk "hn tree no cursor" "`r(cursor)'" ""
di "=== gleanly_json: Hacker News REGRESSION VERIFIED ==="

* ---- Lemmy: posts, comments (the parent from the path)
_gly_parse, mode(5) file(`"`fx'lemmy_posts.json"')
chk "lemmy rows" `r(n)' 2
chk "lemmy post id" `"`=post_id[1]'"' "p5"
chk "lemmy account" `"`=account[1]'"' "ada@lem.example"
chk "lemmy remote account" `"`=account[2]'"' "ben@other.example"
chk "lemmy text" `"`=text[1]'"' "Seeds swap seeds"
chk "lemmy url" `"`=urls[1]'"' "https://seeds.example"
chk "lemmy community" `"`=hashtags[1]'"' "#garden"
chk "lemmy score" `"`=n_likes[1]'"' "9"
chk "lemmy address" `"`=post_url[1]'"' "https://lem.example/post/5"
_gly_parse, mode(5) file(`"`fx'lemmy_comments.json"')
chk "lemmy comments" `r(n)' 2
chk "top comment answers the post" `"`=reply_to_post[1]'"' "p5"
chk "reply answers the comment" `"`=reply_to_post[2]'"' "c11"
di "=== gleanly_json: Lemmy REGRESSION VERIFIED ==="

* ---- Wikipedia: revisions of a page, contributions of a user
_gly_parse, mode(6) file(`"`fx'wiki_rev.json"')
chk "wiki rows" `r(n)' 2
chk "wiki continue" "`r(cursor)'" "20250101000000|90"
chk "wiki editor" `"`=account[1]'"' "ada"
chk "wiki revision" `"`=post_id[1]'"' "300"
chk "wiki parent revision" `"`=reply_to_post[1]'"' "200"
chk "wiki page tag" `"`=hashtags[1]'"' "#Garden_tool"
chk "wiki comment" `"`=text[1]'"' "fix typo"
_gly_parse, mode(6) file(`"`fx'wiki_contribs.json"')
chk "wiki contribs" `r(n)' 2
chk "contrib page" `"`=hashtags[2]'"' "#Seed_bank"
di "=== gleanly_json: Wikipedia REGRESSION VERIFIED ==="

* ---- YouTube: threads with replies, mentions, the page token
_gly_parse, mode(7) file(`"`fx'yt_threads.json"')
chk "yt rows" `r(n)' 3
chk "yt token" "`r(cursor)'" "tok2"
chk "yt account" `"`=account[1]'"' "@ada"
chk "yt reply parent" `"`=reply_to_post[2]'"' "T1"
chk "yt mention" `"`=mentions[2]'"' "@ada"
chk "yt likes" `"`=n_likes[1]'"' "5"
chk "yt reply count" `"`=n_replies[1]'"' "1"
chk "yt channel" `"`=account_id[1]'"' "UCada"
di "=== gleanly_json: YouTube REGRESSION VERIFIED ==="

* ---- GitHub: issues and pull requests, issue comments
_gly_parse, mode(8) file(`"`fx'github_issues.json"')
chk "gh rows" `r(n)' 3
chk "gh no cursor" "`r(cursor)'" ""
chk "gh issue id" `"`=post_id[1]'"' "example/garden#7"
chk "gh account" `"`=account[1]'"' "ada"
chk "gh account id" `"`=account_id[1]'"' "101"
chk "gh created" `"`=created[1]'"' "2026-03-01T10:00:00Z"
chk "gh text" `"`=substr(text[1], 1, 31)'"' "Seeds do not sprout Thanks @ben"
chk "gh mentions" `"`=mentions[1]'"' "@ben-x @cy"
chk "gh labels" `"`=hashtags[1]'"' "#bug #good_first_issue"
chk "gh comments" `"`=n_replies[1]'"' "2"
chk "gh reactions" `"`=n_likes[1]'"' "4"
chk "gh url" `"`=post_url[1]'"' "https://github.com/example/garden/issues/7"
chk "gh pr id" `"`=post_id[2]'"' "example/garden#8"
chk "gh pr text" `"`=text[2]'"' "Add watering schedule"
chk "gh ghost" `"`=account[3]'"' "ghost"
chk "gh plain label" `"`=hashtags[3]'"' "#docs"
chk "gh utf8" `"`=ustrpos(text[3], "été")>0'"' "1"
_gly_parse, mode(8) file(`"`fx'github_comments.json"')
chk "ghc rows" `r(n)' 2
chk "ghc id" `"`=post_id[1]'"' "example/garden#7-c5001"
chk "ghc reply to" `"`=reply_to_post[1]'"' "example/garden#7"
chk "ghc reply account empty" `"`=reply_to_account[1]'"' ""
chk "ghc account" `"`=account[2]'"' "ada"
chk "ghc mention" `"`=mentions[1]'"' "@ada"
chk "ghc likes" `"`=n_likes[1]'"' "2"
capture _gly_parse, mode(8) file(`"`fx'yt_threads.json"')
assert _rc == 3300
capture _gly_parse, mode(8) file(`"`fx'se_questions.json"')
assert _rc == 3300
di "=== gleanly_json: GitHub REGRESSION VERIFIED ==="

* ---- Stack Exchange: questions, answers
_gly_parse, mode(9) file(`"`fx'se_questions.json"')
chk "se rows" `r(n)' 2
chk "se cursor" "`r(cursor)'" "next"
chk "se q id" `"`=post_id[1]'"' "q9001"
chk "se q account" `"`=account[1]'"' "Ada O'Neil"
chk "se q account id" `"`=account_id[1]'"' "201"
chk "se q created" `"`=created[1]'"' "2023-11-14T22:13:20Z"
chk "se q text" `"`=text[1]'"' `"How do I use "water" & soil? I tried a < b and the docs. Café ☺"'
chk "se q url list" `"`=urls[1]'"' "https://example.org/doc"
chk "se q tags" `"`=hashtags[1]'"' "#python #c#"
chk "se q answers" `"`=n_replies[1]'"' "2"
chk "se q score" `"`=n_likes[1]'"' "5"
chk "se q link" `"`=post_url[1]'"' "https://stackoverflow.com/questions/9001/how-do-i-water"
chk "se q anon" `"`=account[2]'"' "anon guest"
chk "se q anon id" `"`=account_id[2]'"' ""
chk "se q negative score" `"`=n_likes[2]'"' "-1"
_gly_parse, mode(9) file(`"`fx'se_answers.json"')
chk "se a rows" `r(n)' 2
chk "se a cursor" "`r(cursor)'" ""
chk "se a id" `"`=post_id[1]'"' "a8001"
chk "se a reply to" `"`=reply_to_post[1]'"' "q9001"
chk "se a text" `"`=text[1]'"' "Use more water."
chk "se a account" `"`=account[1]'"' "Ben"
chk "se a fallback name" `"`=account[2]'"' "user203"
chk "se a created" `"`=created[2]'"' "2023-11-15T01:13:20Z"
capture _gly_parse, mode(9) file(`"`fx'github_issues.json"')
assert _rc == 3300
capture _gly_parse, mode(9) file(`"`fx'yt_threads.json"')
assert _rc == 3300
di "=== gleanly_json: Stack Exchange REGRESSION VERIFIED ==="
