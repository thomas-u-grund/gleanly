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
// gleanly, on small made-up answers in place of the servers

// ---- the made-up answers: two pages of a Bluesky account, a Mastodon thread, Hacker News, Lemmy
local mock "`c(tmpdir)'/gleanly_mock"
capture mkdir "`mock'"

program define w
    args file line
    file open f using `"`file'"', write text replace
    file write f `"`line'"' _n
    file close f
end

local me `""author":{"handle":"ann.example","displayName":"Ann"}"'
w "`mock'/bluesky_1.json" `"{"feed":[{"post":{"uri":"at://did:x/app.bsky.feed.post/a1",`me',"record":{"createdAt":"2026-03-05T10:00:00.000Z","text":"Hello @bob.example, see https://x.example \"quoted\"\nsecond line","langs":["en"]},"likeCount":3,"repostCount":1,"replyCount":2}},{"post":{"uri":"at://did:y/app.bsky.feed.post/b1","author":{"handle":"bob.example"},"record":{"createdAt":"2026-03-04T10:00:00.000Z","text":"someone else"}},"reason":{"DOLLARtype":"app.bsky.feed.defs#reasonRepost","by":{"handle":"ann.example"},"indexedAt":"2026-03-04T11:00:00Z"}}],"cursor":"2026-03-04T10:00:00Z"}"'
filefilter "`mock'/bluesky_1.json" "`mock'/bluesky_1.tmp", from("DOLLAR") to("\036d") replace
copy "`mock'/bluesky_1.tmp" "`mock'/bluesky_1.json", replace
w "`mock'/bluesky_2.json" `"{"feed":[{"post":{"uri":"at://did:x/app.bsky.feed.post/a2",`me',"record":{"createdAt":"2026-03-01T09:00:00Z","text":"Grüße","reply":{"parent":{"uri":"at://did:x/app.bsky.feed.post/a1"}}}}}]}"'

global GLY_MOCK "`mock'"
gleanly bluesky, account(@ann.example) pause(0)
assert r(requests) == 2 & r(N) == 2
gsort -date
assert author[1] == "ann.example" & name[1] == "Ann" & likes[1] == 3 & language[1] == "en"
assert strpos(text[1], `""quoted""') & strpos(text[1], char(10) + "second line")
assert text[2] == "Grüße" & replyto[2] == id[1] & date[1] == clock("2026-03-05 10:00:00", "YMDhms")
assert url[1] == "https://bsky.app/profile/ann.example/post/a1"
assert strpos("$GLY_LAST2", "&cursor=2026-03-04T10%3A00%3A00Z")
// reposts are kept on request; since() and limit()
gleanly bluesky, account(ann.example) pause(0) reposts clear
assert _N == 3 & repost[2] == 1
gleanly bluesky, account(ann.example) pause(0) since(2026-03-02) clear
assert _N == 1
gleanly bluesky, account(ann.example) pause(0) limit(1) clear
assert _N == 1 & r(requests) == 1

// data in memory are not thrown away
quietly replace likes = 9
capture noisily gleanly bluesky, account(ann.example) pause(0)
assert _rc == 4 & likes[1] == 9

// append adds only what is new
gleanly bluesky, account(ann.example) pause(0) append
assert r(added) == 1 & _N == 2 & likes[1] == 9

// pseudonyms
gleanly bluesky, account(ann.example) pause(0) reposts pseudonymize clear
assert substr(author[1], 1, 1) == "p" & name[1] == "" & url[1] == ""
assert text[3] == "Hello @someone, see (link) " + `""quoted""' + char(10) + "second line"
assert id[1] == "post1" & replyto[1] == id[3]

// ---- reviews
w "`mock'/steam_1.json" `"{"response":{"reviews":[{"recommendationid":"5","author":{"steamid":"99"},"language":"english","review":"good","timestamp_created":86400,"voted_up":true,"votes_up":3}],"cursor":"AoJ+x=="}}"'
w "`mock'/steam_2.json" `"{"response":{"reviews":[],"cursor":"AoJ+x=="}}"'
gleanly steam, product(https://store.steampowered.com/app/413150/Stardew_Valley/) pause(0) clear
assert _N == 1 & rating == 1 & date == clock("1970-01-02 00:00:00", "YMDhms") & likes == 3
assert strpos("$GLY_LAST2", "AoJ%2Bx%3D%3D")

w "`mock'/appstore_1.json" `"{"feed":{"entry":{"author":{"name":{"label":"kim"},"uri":{"label":"u"}},"updated":{"label":"2026-03-01T20:30:00-07:00"},"im:rating":{"label":"4"},"id":{"label":"8"},"title":{"label":"Fine"},"content":{"label":"Works"},"im:voteSum":{"label":"0"}}}}"'
w "`mock'/appstore_2.json" `"{"feed":{}}"'
gleanly appstore, product(https://apps.apple.com/de/app/x/id310633997) pause(0) clear
assert _N == 1 & rating == 4 & title == "Fine" & date == clock("2026-03-02 03:30:00", "YMDhms")
assert strpos("$GLY_LAST1", "/de/rss/")

w "`mock'/tmdb_1.json" `"{"results":[{"id":603,"title":"The Film"}]}"'
w "`mock'/tmdb_2.json" `"{"page":1,"total_pages":1,"results":[{"id":"r1","author":"lee","author_details":{"rating":7.5},"content":"Long review","created_at":"2026-01-02T00:00:00.000Z","url":"u"}]}"'
gleanly tmdb, movie(the film) pause(0) clear
assert _N == 1 & rating == 7.5 & title == "The Film"

// ---- parliaments
w "`mock'/hansard_1.json" `"{"TotalResultCount":1,"Results":[{"ContributionExtId":"E1","MemberName":"Ann Lee","AttributedTo":"Ann Lee (Leeds) (Lab)","ContributionTextFull":"Housing &amp; homes","SittingDate":"2026-12-17T00:00:00","DebateSection":"Plan","House":"Commons"}]}"'
gleanly hansard, search(housing) house(commons) pause(0) clear
assert _N == 1 & party == "Lab" & text == "Housing & homes" & title == "Plan"
assert strpos("$GLY_LAST1", "searchTerm=housing&queryParameters.house=Commons")

// the last bracket is a party only if it is one: not the name of a minister or a constituency
w "`mock'/hansard_1.json" `"{"TotalResultCount":3,"Results":[{"ContributionExtId":"E1","MemberName":"Ann Lee","AttributedTo":"The Minister for Housing (Ann Lee)","ContributionTextFull":"a"},{"ContributionExtId":"E2","MemberName":"Bo Ng","AttributedTo":"Bo Ng (Leeds)","ContributionTextFull":"b"},{"ContributionExtId":"E3","MemberName":"Cy Day","AttributedTo":"Lord Day (CB)","ContributionTextFull":"c"}]}"'
gleanly hansard, search(housing) pause(0) clear
assert _N == 3 & party[1] == "" & party[2] == "" & party[3] == "CB"

w "`mock'/riksdag_1.json" `"{"anforandelista":{"anforande":[{"anforande_url_xml":"https://data.riksdagen.se/anforande/HE0938-132"}]}}"'
w "`mock'/riksdag_2.json" `"{"anforande":{"anforande_id":"a1","dok_id":"HE0938","anforande_nummer":"132","talare":"N (C)","parti":"C","dok_datum":"2026-12-21 00:00:00","avsnittsrubrik":"Kultur","anforandetext":"<p>Fru talman!</p><p>Tack.</p>"}}"'
gleanly riksdag, latest limit(1) pause(0) clear
assert _N == 1 & party == "C" & text == "Fru talman!" + 2 * char(10) + "Tack."

w "`mock'/bundestag_1.json" `"<dbtplenarprotokoll sitzung-datum="10.07.2026"><sitzungsverlauf><tagesordnungspunkt top-id="Tagesordnungspunkt 1"><rede id="ID1"><p klasse="redner"><redner id="1"><name><vorname>Eva</vorname><nachname>Roth</nachname><fraktion>SPD</fraktion></name></redner>Eva Roth (SPD):</p><p klasse="J">Das Klima.</p><kommentar>(Beifall)</kommentar><p klasse="J">Danke.</p><name>Präsidentin X:</name><p klasse="J">Zwischenfrage?</p><p klasse="redner"><redner id="2"><name><titel>Dr.</titel><vorname>Jan</vorname><nachname>Koch</nachname><fraktion>AfD</fraktion></name></redner>Dr. Jan Koch (AfD):</p><p klasse="J">Eine Frage.</p></rede></tagesordnungspunkt></sitzungsverlauf></dbtplenarprotokoll>"'
gleanly bundestag, sitting(90) pause(0) clear
assert _N == 2 & author[1] == "Eva Roth" & party[2] == "AfD" & author[2] == "Dr. Jan Koch"
assert text[1] == "Das Klima." + char(10) + "Danke." & text[2] == "Eine Frage." & id[2] == "ID1-2"
assert title[1] == "Tagesordnungspunkt 1" & date[1] == clock("2026-07-10 00:00:00", "YMDhms")
assert strpos("$GLY_LAST1", "/btp/21/21090.xml")

// ---- prediction markets
w "`mock'/polymarket_1.json" `"[{"id":"77","title":"Who wins?","series":[]}]"'
w "`mock'/polymarket_2.json" `"[{"id":"1","body":"no chance","createdAt":"2026-03-01T00:00:00.5Z","profile":{"pseudonym":"Grey-Owl"},"reactionCount":2}]"'
gleanly polymarket, thread(https://polymarket.com/event/who-wins) pause(0) clear
assert _N == 1 & author == "Grey-Owl" & title == "Who wins?" & likes == 2
assert strpos("$GLY_LAST2", "parent_entity_id=77")

w "`mock'/manifold_1.json" `"{"id":"m1","question":"Will it?"}"'
w "`mock'/manifold_2.json" `"[{"id":"c1","userUsername":"max","createdTime":86400000,"content":{"type":"doc","content":[{"type":"paragraph","content":[{"type":"text","text":"Yes "},{"type":"mention","attrs":{"label":"bo"}}]},{"type":"paragraph","content":[{"type":"text","text":"surely"}]}]}}]"'
gleanly manifold, thread(https://manifold.markets/sam/will-it) pause(0) clear
assert _N == 1 & text == "Yes @bo" + char(10) + "surely" & title == "Will it?"

// ---- what is refused
capture noisily gleanly imdb, movie(x) clear
assert _rc == 198
capture noisily gleanly mastodon, hashtag(x) clear
assert _rc == 198
capture noisily gleanly twitter, account(x) clear
assert _rc == 198
capture noisily gleanly hn, search(x) account(y) clear
assert _rc == 198
w "`mock'/hackernews_1.json" `"<html>busy</html>"'
capture noisily gleanly hn, frontpage pause(0) clear
assert _rc == 677
global GLY_MOCK

display "PASS test_gleanly"
