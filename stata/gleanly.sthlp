{smcl}
{* *! version 1.1.1  02jan2027}{...}
{title:Title}

{p 4 8 2}{cmd:gleanly} {hline 2} Collect posts, comments, reviews, speeches, documents, news and research abstracts

{title:Syntax}

{p 8 16 2}{cmd:gleanly} {it:source}{cmd:,} {it:what} [{it:options}]

{p 8 16 2}{cmd:gleanly keys} [{cmd:,} {opt keyf:ile(filename)}]

{p2colset 5 22 24 2}{...}
{p2col:{it:source}}{it:what} (give exactly one){p_end}
{p2line}
{p2col:{help gleanly_sources##bluesky:bluesky}}{opt acc:ount(name)} {opt thr:ead(link)} {opt followe:rs(name)} {opt followi:ng(name)} {opt repost:ers(link)} {opt lik:ers(link)}
{opt quo:tes(link)} {opt find:accounts(words)} {opt listm:embers(list)} {opt listp:osts(list)} {opt pack:members(pack)} {opt feed(address)};
with a login {opt sea:rch(words)} {opt hash:tag(tag)} {opt home}{p_end}
{p2col:{help gleanly_sources##mastodon:mastodon}}{opt acc:ount(name)} {opt hash:tag(tag)} {opt thr:ead(link)} {opt pub:lic} {opt followe:rs(name)} {opt followi:ng(name)}
{opt repost:ers(link)} {opt lik:ers(link)} {opt find:accounts(words)}; with a token {opt home}{p_end}
{p2col:{help gleanly_sources##hackernews:hackernews} ({cmd:hn})}{opt acc:ount(name)} {opt sea:rch(words)} {opt thr:ead(link)} {opt front:page}{p_end}
{p2col:{help gleanly_sources##lemmy:lemmy}}{opt comm:unity(name)} {opt thr:ead(link)} {opt acc:ount(name)} {opt sea:rch(words)} {opt pub:lic}{p_end}
{p2col:{help gleanly_sources##youtube:youtube}}{opt thr:ead(video)}: comments and replies; API key{p_end}
{p2col:{help gleanly_sources##github:github}}{opt repos:itory(owner/name)}: issues and pull requests; {opt thr:ead(link)}: one with its comments{p_end}
{p2col:{help gleanly_sources##stackexchange:stackexchange}}{opt sea:rch(words)} or {opt thr:ead(question)}: the question, its answers and the comments under both{p_end}
{p2col:{help gleanly_sources##wikipedia:wikipedia}}{opt thr:ead(page)}: its talk page; {opt hist:ory(page)}: its revisions; {opt acc:ount(user)}: the edits of a user{p_end}
{p2col:{help gleanly_sources##steam:steam}}{opt prod:uct(game)}: reviews{p_end}
{p2col:{help gleanly_sources##bundestag:bundestag}}{opt lat:est}, {opt sea:rch(words)} or {opt sit:ting(#)}: speeches{p_end}
{p2col:{help gleanly_sources##hansard:hansard}}{opt lat:est} or {opt sea:rch(words)}: UK Parliament{p_end}
{p2col:{help gleanly_sources##riksdag:riksdag}}{opt lat:est}: Swedish parliament{p_end}
{p2col:{help gleanly_sources##manifold:manifold}}{opt thr:ead(market)}: comments under a prediction market{p_end}
{p2line}
{p2col:{it:Parliaments}}{p_end}
{p2col:{help gleanly_sources##europarl:europarl} ({cmd:ep}}{opt lat:est}: European Parliament{p_end}
{p2col:{help gleanly_sources##congress:congress} ({cmd:us}}{opt lat:est}: US Congressional Record; key{p_end}
{p2col:{help gleanly_sources##canada:canada} ({cmd:ca}}{opt lat:est}: House of Commons, through openparliament.ca{p_end}
{p2col:{help gleanly_sources##austria:austria} ({cmd:at}}{opt lat:est}: Nationalrat or Bundesrat{p_end}
{p2col:{help gleanly_sources##switzerland:switzerland} ({cmd:ch}}{opt lat:est} or {opt sea:rch(words)}{p_end}
{p2col:{help gleanly_sources##norway:norway} ({cmd:no}}{opt lat:est}: Storting{p_end}
{p2col:{help gleanly_sources##finland:finland} ({cmd:fi}}{opt lat:est}: Eduskunta{p_end}
{p2col:{help gleanly_sources##parlamint:parlamint}}{opt fol:der(path)}: ParlaMint files on your computer{p_end}
{p2col:{it:Government and politics}}{p_end}
{p2col:{help gleanly_sources##regulations:regulations}}{opt sea:rch(words)}: public comments on US rules; key{p_end}
{p2col:{help gleanly_sources##federalregister:federalregister}}{opt lat:est} or {opt sea:rch(words)}{p_end}
{p2col:{help gleanly_sources##ungd:ungd}}{opt fol:der(path)}: UN General Debate files on your computer{p_end}
{p2col:{help gleanly_sources##manifesto:manifesto}}{opt par:ty(keys)}: Manifesto Project texts; key{p_end}
{p2col:{help gleanly_sources##centralbanks:centralbanks}}{opt lat:est}: central bankers' speeches collected by the BIS{p_end}
{p2col:{help gleanly_sources##petitions:petitions}}{opt lat:est} or {opt sea:rch(words)}: UK Parliament petitions{p_end}
{p2col:{it:News}}{p_end}
{p2col:{help gleanly_sources##gdelt:gdelt}}{opt sea:rch(words)}: headlines of news worldwide{p_end}
{p2col:{help gleanly_sources##globalvoices:globalvoices}}{opt lat:est} or {opt sea:rch(words)}: stories of Global Voices (CC BY){p_end}
{p2col:{help gleanly_sources##govuk:govuk}}{opt lat:est} or {opt sea:rch(words)}: UK government news{p_end}
{p2col:{help gleanly_sources##mediacloud:mediacloud}}{opt sea:rch(words)}: news headlines; needs a free key{p_end}
{p2col:{help gleanly_sources##rss:rss}}{opt feed(address)}: any RSS or Atom feed{p_end}
{p2col:{it:Research}}{p_end}
{p2col:{help gleanly_sources##openalex:openalex}}{opt sea:rch(words)}: abstracts{p_end}
{p2col:{help gleanly_sources##crossref:crossref}}{opt sea:rch(words)}: abstracts{p_end}
{p2col:{help gleanly_sources##arxiv:arxiv}}{opt sea:rch(words)}: abstracts of preprints{p_end}
{p2col:{help gleanly_sources##pubmed:pubmed}}{opt sea:rch(words)}: biomedical abstracts{p_end}
{p2col:{it:Communities}}{p_end}
{p2col:{help gleanly_sources##discourse:discourse}}{opt lat:est} or {opt thr:ead(link)}: a Discourse forum{p_end}
{p2col:{help gleanly_sources##podcast:podcast}}{opt feed(address)}: transcripts a podcast offers{p_end}
{p2col:{it:Organisations}}{p_end}
{p2col:{help gleanly_sources##sec:sec}}{opt comp:any(ticker)}: company filings; your contact address{p_end}
{p2col:{help gleanly_sources##courtlistener:courtlistener}}{opt sea:rch(words)}: US court decisions, excerpts; token{p_end}
{p2col:{it:Books and web pages}}{p_end}
{p2col:{help gleanly_sources##gutenberg:gutenberg}}{opt sea:rch(words)}: find books by words of title and author; {opt book(numbers)}: their texts{p_end}
{p2col:{help gleanly_sources##web:web}}{opt url(addresses)} or {opt file(filename)}: the text of pages you list{p_end}
{p2line}
{p2colreset}{...}

{pstd}
Options:

{p2colset 5 30 32 2}{...}
{p2col:{opt sav:ing(folder)}}keep what was collected in a job folder; needed for {opt resume}, {cmd:gleanly read} and {cmd:gleanly update}{p_end}
{p2col:{opt res:ume} {opt upd:ate}}carry on a collection that broke off (every source), or one that {opt limit()} cut short, with a
higher {opt limit()}; add only what is new to a folder{p_end}
{p2col:{opt title:abstract}}OpenAlex: search titles and abstracts only, not full texts{p_end}
{p2col:{opt notex:t}}do not keep the text of posts{p_end}
{p2col:{opt max:time(#)}}stop after # minutes{p_end}
{p2col:{opt norate:limit}}do not wait when the service says that few requests are left{p_end}
{p2col:{opt lim:it(#)}}at most # texts; default 100, no limit for the Bundestag. A conversation on Bluesky, Mastodon,
Hacker News, Lemmy or Stack Exchange is collected whole{p_end}
{p2col:{opt sin:ce(date)} {opt unt:il(date)}}only texts of these days, such as 2026-03-01 (UTC){p_end}
{p2col:{opt app:end}}add only the new texts to those already in memory{p_end}
{p2col:{opt pseu:donymize}}account names become p000001, p000002, ...; display names and links go; see {help gleanly##privacy:names in texts}{p_end}
{p2col:{opt clear}}replace the data in memory{p_end}
{p2col:{opt pau:se(#)}}seconds between requests; default 1{p_end}
{p2col:{opt serv:er(host)}}Mastodon and Lemmy: the server to ask, when the link or name does not show it{p_end}
{p2col:{opt loc:al}}Mastodon {cmd:public}: only the server's own accounts{p_end}
{p2col:{opt login}}Mastodon: send your token, for servers that want one{p_end}
{p2col:{opt rep:osts}}keep what an account shared but did not write{p_end}
{p2col:{opt lang:uage(name)}}Steam: {cmd:english} (default), {cmd:german}, ..., or {cmd:all}{p_end}
{p2col:{opt sitt:ings(#)}}Bundestag: how many of the newest sittings; default 1{p_end}
{p2col:{opt ter:m(#)}}Bundestag: the electoral term; default 21{p_end}
{p2col:{opt hou:se(name)}}UK Parliament: {cmd:commons} or {cmd:lords}{p_end}
{p2col:{opt sitt:ings(#)}}European Parliament, Congress, Austria, Norway, Finland: how many of the newest sittings; default 1{p_end}
{p2col:{opt year(#)}}European Parliament, Finland, central banks: another year than this one{p_end}
{p2col:{opt lang:uage(name)}}Switzerland: {cmd:de} (default), {cmd:fr} or {cmd:it}; Wikipedia: its language code, default {cmd:en}{p_end}
{p2col:{opt term(#)}, {opt house(name)}}Austria: legislative period, default the current one; {cmd:nr} (default) or {cmd:br}{p_end}
{p2col:{opt serv:er(host)}}Discourse: the forum, when the link does not show it{p_end}
{p2col:{opt site(name)}}Stack Exchange: the site; default {cmd:stackoverflow}{p_end}
{p2col:{opt form(name)}}SEC: the kind of filing; default {cmd:10-K}{p_end}
{p2col:{opt vers:ion(name)}}Manifesto Project: version of the corpus; default {cmd:2025-1}{p_end}
{p2col:{opt keyf:ile(filename)}}another file of keys{p_end}
{p2colreset}{...}

{pstd}
{bf:Every source in detail} (what it gives, its key step by step, examples, limits and terms): {help gleanly_sources}. Click a source name above to go there.

{title:Description}

{pstd}
The texts become your data, one per observation. Data in memory are not thrown away: say {opt clear} or {opt append}.
The variables are {it:platform}, {it:id}, {it:author}, {it:name}, {it:date} (UTC), {it:text}, {it:replyto} (the {it:id}
of the text answered), {it:url}, {it:likes}, {it:reposts}, {it:replies}, {it:language}, {it:repost}, {it:rating}
(reviews), {it:party} (parliaments), {it:category} and {it:title} (the headline of a story, post or issue; the comments
of a GitHub issue thread carry that of the issue; a Hacker News comment in a search carries that of its story). Social sources add {it:replyto_author}, {it:repost_of},
{it:repost_of_author}, {it:quote_of}, {it:quote_of_author}, {it:mentions}, {it:hashtags}, {it:urls}, {it:quotes} and {it:author_id}.
Lists of accounts (followers, likers, ...) give one account per observation, with the tie in {it:from} and {it:to}.

{pstd}
A Bundestag speech is one turn at the desk or one question from the floor; what the chair says and the recorded
interjections are left out. A search, a hashtag or a timeline is a sample the service chooses; say so when you report it.
A Hacker News search keeps stories and comments whose headline or text holds every word as typed, newest first
(spelling variants, longer words that start with it, and matches only in the author name or the web address are left out).
Books and web pages: {opt limit()} is the number of books found by {opt search()} (default 100) or of addresses read (default
all). Without a date a page is dropped by {opt since()} and {opt until()}.
{opt since()} and {opt until()} are sent to the service by Hansard, the Federal Register, OpenAlex, Crossref, arXiv, PubMed,
CourtListener, Regulations.gov and GDELT (and choose the days read for the European Parliament and Congress); for other sources
posts outside the period are dropped after they arrive, so an old period may need a large {opt limit()}. PubMed selects by its
own publication date, which counts online publication; the {it:date} shown is the journal issue and can be later.

{pstd}
When {opt limit()} stopped a collection, a line says so: there may be more, and {cmd:r(state)} is {it:limit}.

{pstd}
{it:party} is the party or group of a speaker in a parliament or a manifesto. What other sources group by is in {it:category}: the
document type (Federal Register), the journal (PubMed, OpenAlex, Crossref), the
agency (regulations.gov), the subject class (arXiv), the court (CourtListener) or the source country (GDELT).
What a source does not give stays empty. For {cmd:hansard}, {it:party} is filled only when the speaker's label ends in
the abbreviation of a party, such as (Lab) or (CB); it is empty for ministers named by office and often for later
contributions of a speaker.

{marker back}{...}
{title:Parliaments: going back in time}

{pstd}
{opt latest} means start from the newest. Except for the Bundestag, you get 100 texts unless you set {opt limit()}.

{p2colset 5 24 26 2}{...}
{p2col:{help gleanly_sources##bundestag:bundestag}}{opt sittings(#)}, one {opt sitting(#)}, an earlier {opt term(#)}, or {opt search()}{p_end}
{p2col:{help gleanly_sources##hansard:hansard}}{opt since()}, {opt until()}, {opt house()}, {opt search()}{p_end}
{p2col:{help gleanly_sources##europarl:europarl}}{opt year(#)}, {opt sittings(#)}, {opt since()}, {opt until()}{p_end}
{p2col:{help gleanly_sources##congress:congress}}{opt since()}, {opt until()}, {opt sittings(#)}; without {opt since()}, the last 60 days{p_end}
{p2col:{help gleanly_sources##austria:austria}}{opt term(#)}, {opt house()}, {opt sittings(#)}{p_end}
{p2col:{help gleanly_sources##finland:finland}}{opt year(#)}, {opt sittings(#)}{p_end}
{p2col:{help gleanly_sources##switzerland:switzerland}}newest first, also with {opt search()}; a larger {opt limit()} goes further back{p_end}
{p2col:{help gleanly_sources##canada:canada}}newest first, so only the recent past is practical{p_end}
{p2col:{help gleanly_sources##norway:norway}}the current session only, {opt sittings(#)}{p_end}
{p2col:{help gleanly_sources##riksdag:riksdag}}the newest speeches only, at most 1,000{p_end}
{p2col:{help gleanly_sources##parlamint:parlamint}}all years in the files you download; the best choice for long series{p_end}
{p2colreset}{...}

{phang}{cmd:. gleanly hansard, search(housing) since(2020-01-01) until(2020-12-31) limit(2000) clear}{p_end}
{phang}{cmd:. gleanly bundestag, latest term(20) sittings(10) clear}{p_end}
{phang}{cmd:. gleanly europarl, latest year(2024) sittings(5) limit(1000) clear}{p_end}

{title:What some sources give, and do not}

{phang}{bf:Parliaments.} A sitting is read at a time, newest first. The record of the last few days is often not out yet. The European Parliament's words of the chair are dropped only when the record names them "President". Canada comes through openparliament.ca, which is run by volunteers, not by Parliament. The services of the European and the Swiss Parliament close over the new year; the Swiss source has not yet been tried against its service.{p_end}

{phang}{bf:News.} GDELT gives headlines only. A feed gives what its publisher puts in it, often a summary. GDELT and OpenAlex turn away frequent requests without a key; wait and try again.{p_end}

{phang}{bf:Courts and companies.} A CourtListener search returns excerpts, not whole opinions. SEC filings are long; {opt limit()} counts filings, at most 20 at a time.{p_end}

{phang}{bf:Central banks.} The file of a whole year is downloaded from the Bank for International Settlements. Page headings are sometimes left in the text.{p_end}

{marker gutenberg}{...}
{title:Books from Project Gutenberg}

{phang}{cmd:. gleanly gutenberg, search(wonderland carroll) language(en) clear}{p_end}
{phang}{cmd:. gleanly gutenberg, book(11 1342) clear}{p_end}

{pstd}
{opt search()} looks for every word in the title and author of each book and returns one observation per book, without
text. {opt book()} takes numbers of books (or their addresses on gutenberg.org), at most 100 at a time, and puts the whole
text of each into {it:text}. The header and the licence that Project Gutenberg adds at the start and end are removed; a
book in which their marks cannot be found is left out. Notes of transcribers and printers that are part of the book stay.

{pstd}
Variables besides the usual ones: {it:subjects}, {it:locc} (Library of Congress class), {it:rights}, and {it:category}
holds the bookshelves. {it:date} is the day the book was released on Project Gutenberg, {bf:not} the year it was first
published; the catalog does not give that.

{pstd}
{bf:Copyright.} Public-domain status is that of the law of the {bf:United States}. A book that is free there may be
under copyright where you are: check the law of your country. A few books on Project Gutenberg are under copyright also in
the USA; {it:rights} says so once the text is fetched. The name Project Gutenberg is a trademark; its licence governs
redistribution under that name ({it:https://www.gutenberg.org/policy/license.html}).

{pstd}
Project Gutenberg does not allow programs to use its website. {cmd:gleanly} therefore reads the catalog file and the texts
from one of its mirrors, {it:gutenberg.pglaf.org}, waits at least 2 seconds between books and names itself as
{it:gleanly (Stata; research)}. The catalog (about 6 MB to download on macOS and Linux, 21 MB on Windows) is kept in
{it:~/.gleanly} and fetched again after 7 days; the mirror can be slow, so the first call may take some minutes. It needs
{cmd:curl}, and {cmd:gzip} on macOS and Linux. For more than some 100 books a day Project Gutenberg asks you to mirror the
collection ({it:https://www.gutenberg.org/policy/robot_access.html}).

{marker web}{...}
{title:Web pages}

{phang}{cmd:. gleanly web, url(https://example.com/ https://www.iana.org/help/example-domains) clear}{p_end}
{phang}{cmd:. gleanly web, file(addresses.txt) clear}{p_end}

{pstd}
{cmd:web} reads the pages whose addresses you give, separated by spaces in {opt url()} or one per line in the file of
{opt file()} (lines that begin with # are skipped). It follows redirects but no links. Each address gives one observation:
{it:id} is the address as you gave it, {it:url} the one that answered, {it:title}, {it:date} (only if the page says one),
{it:language} (as the page declares it), {it:status} (the HTTP status) and {it:problem}. A page that cannot be read does not
stop the rest: it has empty {it:text}, and {it:problem} says why. {opt update} with {opt saving()} asks such pages again.

{pstd}
Only {it:http} and {it:https} addresses are read. {it:robots.txt} of each site is obeyed (rules for {it:gleanly}, else for
all; its {it:Crawl-delay} up to 60 seconds); a page is not asked for if that file cannot be read. There is at least 1
second between requests to one site, or {opt pause()} if that is longer. {cmd:gleanly} names itself as
{it:gleanly (Stata; research)}, with nothing about you, and sends no cookies or logins.

{pstd}
The text is that of the page's {it:main} or {it:article} part if it has one, else of the whole page, without scripts,
menus, footers and similar. This is done by simple rules: menus and notices may remain and parts of the text may be lost,
so read some pages against the data. Pages that build their text with JavaScript give little or nothing, and PDF files and
pictures are not read. A page over 20 MB is not read.

{pstd}
{bf:Your responsibility.} That a page can be fetched does not mean you may collect it. You are responsible for keeping to
the terms of each site, to copyright, and to data protection law for any personal data in the pages.

{title:Collections you download yourself}

{phang}{cmd:parlamint}: download a country's corpus of speeches in plain text with its {it:-meta.tsv} files from the CLARIN repository (see {it:https://www.clarin.eu/parlamint}), unzip it and name the folder in {opt folder()}.{p_end}

{phang}{cmd:ungd}: download the UN General Debate Corpus from the Harvard Dataverse ({it:https://doi.org/10.7910/DVN/0TJX8Y}), unzip it and name the folder. Its files give the year but not the day; {it:date} is set to 1 September of that year, when the debate opens each year. Do not analyse the day or month.{p_end}

{pstd}
Both are read whole; use {opt since()}, {opt until()} and {opt limit()} to take a part.

{title:While it works}

{pstd}
{cmd:gleanly} says that it has started, then prints a line for each request or page, and when it has to wait, with the
seconds gone by. A single slow request prints nothing until the answer is there. {cmd:quietly} turns the lines off.

{title:Keys and logins}

{pstd}
Type {cmd:gleanly keys} once. It makes the file {it:~/.gleanly/keys.txt}, opens it in the editor
and lists which entries are filled in. Put each value after its {cmd:=} and save. The plugin reads the file itself, so a
key never appears in commands, logs or datasets, and each is sent only to its own service. The file is plain text: keep
it to yourself. An environment variable such as {cmd:GLEANLY_YOUTUBE} takes precedence. Keyed sources are
asked through the {cmd:curl} program that comes with macOS, Windows 10 and later and most Linux systems.

{pstd}
How to get each key, step by step, with its cost, limits, terms and what to do when it fails, is in the entry of the source. Click a name:

{p2colset 5 22 24 2}{...}
{p2col:{help gleanly_sources##bluesky:bluesky}}{cmd:bluesky_handle =, bluesky_app_password =}: only for search, hashtag and home{p_end}
{p2col:{help gleanly_sources##mastodon:mastodon}}{cmd:mastodon_server =, mastodon_token =}: only for home and servers that ask{p_end}
{p2col:{help gleanly_sources##youtube:youtube}}{cmd:youtube =}: required{p_end}
{p2col:{help gleanly_sources##congress:congress}}{cmd:datagov =}: required{p_end}
{p2col:{help gleanly_sources##regulations:regulations}}{cmd:datagov =}: required (the same key as congress){p_end}
{p2col:{help gleanly_sources##manifesto:manifesto}}{cmd:manifesto =}: required{p_end}
{p2col:{help gleanly_sources##courtlistener:courtlistener}}{cmd:courtlistener =}: required{p_end}
{p2col:{help gleanly_sources##sec:sec}}{cmd:sec_contact =}: required: your name and e-mail, not a key{p_end}
{p2col:{help gleanly_sources##github:github}}{cmd:github =}: optional{p_end}
{p2col:{help gleanly_sources##stackexchange:stackexchange}}{cmd:stackexchange =}: optional{p_end}
{p2col:{help gleanly_sources##openalex:openalex}}{cmd:openalex =}: optional{p_end}
{p2colreset}{...}

{pstd}
Each source has its own terms on keeping, sharing and reusing what you collect, and news and research texts are usually under copyright. Read them.

{title:Other commands}

{p2colset 5 36 38 2}{...}
{p2col:{cmd:gleanly news} [{cmd:, offline}]}what was added, changed or removed; also looks online for newer entries{p_end}
{p2col:{cmd:gleanly report} [{it:source}]}something does not work? shows the details for the report form on the website; sends nothing{p_end}
{p2col:{cmd:gleanly read} {it:folder}{cmd:, clear}}the posts of a job folder as data; {opt rep:osts}, {opt pseu:donymize} with {opt seed(#)}{p_end}
{p2col:{cmd:gleanly update} {it:folder}}ask again for what is new{p_end}
{p2col:{cmd:gleanly status} {it:folder}}what a folder holds{p_end}
{p2col:{cmd:gleanly lookup} {it:platform}{cmd:,} ...}the profile of one account{p_end}
{p2col:{cmd:gleanly instance mastodon,} {opt server(host)}}facts about a server{p_end}
{p2col:{cmd:gleanly login} and {cmd:logout}}a Bluesky session for this Stata session{p_end}
{p2col:{cmd:gleanly attributes}}one observation per account, from the posts in memory{p_end}
{p2colreset}{...}

{title:Networks}

{pstd}
{cmd:gleanly} collects; {cmd:nwgleanly}, part of {cmd:nwcommands}, turns posts into networks of replies, mentions, reposts and hashtags.

{title:Before you collect}

{pstd}
Texts are written by people who did not ask to be studied. Read the terms of the service and the rules of your
institution, collect no more than your question needs, and treat the data as personal data. {opt pseudonymize} hides
names, but it does not make the data anonymous.

{marker privacy}{...}
{pstd}
{opt pseudonymize} also goes through {it:text} and {it:title}. It replaces {it:@names} and e-mail addresses; the names of
accounts in the collection wherever they are written; and names of others where the writing shows that they are one
({it:u/name}, {it:User:name}, "name wrote:", a signature at the end of a line, and on a Discourse forum the line above a
quotation). It cannot find every name: a first name, a nickname, a misspelling or a person who has no account in the data
stays. A user name that is an ordinary word is replaced where the word is written the same way. Read the texts before you
pass them on, or use {opt notext}.

{title:Long collections}

{pstd}
A collection stops when a request brings nothing that was not already collected, whatever the service says about further pages.

{title:Wikipedia talk pages}

{pstd}
A talk page has no record of its comments: they are told apart by signatures. A comment marked as unsigned has the
writer named in that mark, and no time or only the day; a signature without a time gives no {it:date}; and text nobody
signed that is followed by an indented reply has neither {it:author} nor {it:date}. Unsigned text followed by a signed
comment at the same indentation cannot be told from it and is counted as part of it. Compare with the page before you
attribute a sentence to anyone. {opt history(page)} gives the revisions instead.

{title:Stored results}

{p 4 4 2}{cmd:r(N)} observations in the data, {cmd:r(n)}, {cmd:r(added)} added, {cmd:r(pages)} and {cmd:r(requests)} requests, {cmd:r(state)} {cmd:done} or {cmd:partial},
{cmd:r(platform)}, {cmd:r(folder)}.

{title:Author}

{pstd}Thomas U. Grund, RWTH Aachen University. Free software under the GNU General Public License, version 3 or later.{p_end}

{hline}
{pstd}{it:gleanly version 1.1.1, 2 January 2027}{p_end}
