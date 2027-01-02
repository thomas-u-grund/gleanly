*! version 1.1.2  02jan2027  _gly_docs: reviews, speeches, news and documents for gleanly, into the data
program define _gly_docs, rclass
    version 17.0
    syntax name(name=platform id="platform") [, ACCount(string) HASHtag(string) SEARch(string) THRead(string) ///
        COMmunity(string) PUBlic FRONTpage HOME PRODuct(string) LATest SITting(integer 0) ///
        LOCal SERVer(string) LIMit(integer -1) SINce(string) UNTil(string) PAUse(real 1) REPosts PSEUdonymize ///
        APPend CLEAR LOGin LANGuage(string) SITTings(integer 1) TERm(integer 21) HOUse(string) ///
        KEYFile(string) FOLder(string) FEED(string) PARty(string) HISTory(string) REPOSitory(string) COMPany(string) ///
        FORM(string) SITE(string) YEAR(integer 0) VERSion(string) BOOK(string) URL(string) FILE(string) TITLEabstract]
    global GLY_CUT
    if "`titleabstract'" != "" & "`platform'" != "openalex" {
        display as error "titleabstract goes with openalex"
        exit 198
    }

    local platform = lower("`platform'")
    if "`platform'" == "hn" local platform hackernews
    foreach pair in ep:europarl eu:europarl us:congress ch:switzerland at:austria no:norway fi:finland ca:canada ///
        uk:hansard se:riksdag de:bundestag {
        gettoken short long : pair, parse(":")
        if "`platform'" == "`short'" local platform = substr("`long'", 2, .)
    }
    local platforms steam bundestag hansard riksdag manifold
    local further europarl congress canada austria switzerland norway finland parlamint regulations federalregister ungd manifesto centralbanks petitions gdelt rss openalex crossref arxiv pubmed wikipedia stackexchange github discourse podcast sec courtlistener gutenberg web globalvoices govuk mediacloud
    local platforms `platforms' `further'
    if !`: list platform in platforms' {
        display as error "the platform is one of: `platforms' (or keys)"
        exit 198
    }
    local offered_steam product
    local offered_bundestag latest search sitting
    local offered_hansard latest search
    local offered_riksdag latest
    local offered_manifold thread
    local offered_europarl latest
    local offered_congress latest
    local offered_canada latest
    local offered_austria latest
    local offered_switzerland latest search
    local offered_norway latest
    local offered_finland latest
    local offered_parlamint folder
    local offered_regulations search
    local offered_federalregister latest search
    local offered_ungd folder
    local offered_manifesto party
    local offered_centralbanks latest
    local offered_petitions latest search
    local offered_gdelt search
    local offered_rss feed
    local offered_openalex search
    local offered_crossref search
    local offered_arxiv search
    local offered_pubmed search
    local offered_wikipedia thread history
    local offered_stackexchange search thread
    local offered_github repository thread
    local offered_discourse latest thread
    local offered_podcast feed
    local offered_sec company
    local offered_courtlistener search
    local offered_gutenberg search book
    local offered_web url file
    local offered_globalvoices latest search
    local offered_govuk latest search
    local offered_mediacloud search

    if `sitting' < 0 | `sittings' < 1 {
        display as error "sitting() and sittings() are positive numbers"
        exit 198
    }
    local sittingno = cond(`sitting', "`sitting'", "")
    local what
    foreach w in account hashtag search thread community public frontpage home product latest folder feed party history repository company book url file {
        if `"``w''"' != "" local what `what' `w'
    }
    if "`sittingno'" != "" local what `what' sitting
    if `: word count `what'' != 1 {
        display as error "say what to collect with one of: `offered_`platform''"
        exit 198
    }
    if !`: list what in offered_`platform'' {
        display as error "`platform' does not offer `what'() here; it offers: `offered_`platform''"
        exit 198
    }
    if (`limit' < 1 & `limit' != -1) | `pause' < 0 {
        display as error "limit() is 1 or more and pause() is 0 or more"
        exit 198
    }
    if "`local'" != "" & "`what'" != "public" {
        display as error "local goes with public"
        exit 198
    }
    if "`house'" != "" {
        local house = proper("`house'")
        if "`platform'" == "hansard" & !inlist("`house'", "Commons", "Lords") {
            display as error "house() is commons or lords"
            exit 198
        }
        if "`platform'" == "austria" & !inlist("`house'", "Nr", "Br") {
            display as error "house() is nr or br"
            exit 198
        }
    }
    foreach d in since until {
        if `"``d''"' != "" {
            local `d'd = date(`"``d''"', "YMD")
            if missing(``d'd') local `d'd = date(`"``d''"', "DMY")
            if missing(``d'd') {
                display as error "`d'() is a date such as 2026-03-01"
                exit 198
            }
        }
    }
    * books and web pages have their own reader (_gly_web.ado)
    if inlist("`platform'", "gutenberg", "web") {
        _gly_web, platform(`platform') what(`what') value(``what'') limit(`limit') pause(`pause') ///
            language(`language') since(`sinced') until(`untild')
        return scalar requests = r(requests)
        exit
    }

    * a conversation is collected whole; everything else stops at limit()
    local whole = 0
    if `limit' == -1 local limit = cond(inlist("`platform'", "bundestag", "parlamint", "ungd", "manifesto"), 1000000, 100)

    * notes on what a source does not do, said before collecting
    local period = "`sinced'`untild'" != ""
    if `period' & inlist("`platform'", "riksdag", "canada", "switzerland") {
        display as text "note: only the newest texts are fetched, as many as limit() says, and then those in your period are kept. An older period may give nothing."
    }
    if `period' & inlist("`platform'", "bundestag", "europarl", "congress", "austria", "norway", "finland") & "`what'" != "sitting" {
        display as text "note: your period is looked for only in the sitting days that are read, counted back from the newest. Raise sittings() to reach further back."
    }
    if !`period' & "`platform'" == "bundestag" & "`what'" == "search" {
        display as text "note: the word is looked for only in the sitting days that are read. Raise sittings() to search more of them."
    }
    if `period' & "`platform'" == "steam" {
        display as text "note: Steam sends the reviews it finds most helpful, not the newest, so a period can give few reviews or none."
    }
    if `period' & "`platform'" == "rss" {
        display as text "note: a feed holds only its newest items, so an older period gives nothing."
    }
    if `period' & "`platform'" == "pubmed" {
        display as text "note: PubMed chooses by its own publication date, which can differ from the date shown."
    }
    if !`period' & "`platform'" == "discourse" & "`what'" == "latest" {
        display as text "note: latest means conversations with recent activity, with all their posts, so older posts appear too. since() limits the dates."
    }
    if "`platform'" == "wikipedia" & !inlist(lower("`language'"), "", "en", "de", "fr") {
        display as text "note: comments on talk pages are recognised in English, German and French only."
    }

    local isfurther : list platform in further
    if `isfurther' {
        tempfile page csv
        _gly_doc_further, platform(`platform') what(`what') value(`"``what''"') page(`page') csv(`csv') ///
            limit(`limit') pause(`pause') keyfile(`"`keyfile'"') sittings(`sittings') term(`term') house(`house') ///
            since(`sinced') until(`untild') language(`language') server(`"`server'"') form(`"`form'"') ///
            site(`site') year(`year') version(`version') `titleabstract'
        local requests = r(requests)
    }
    else {

    * ---- what needs a key or a login
    local service

    * ---- the address of the first request
    local value
    if !inlist("`what'", "public", "frontpage", "home", "latest", "sitting") {
        local value `"``what''"'
        local value = strtrim(`"`value'"')
    }
    tempfile page csv
    local requests 0
    local appending 0
    local total 0
    local value_enc
    if `"`value'"' != "" {
        mata: st_local("value_enc", _gly_urlencode(st_local("value")))
    }
    * what every request of this collection shares
    local common platform(`platform') page(`page') csv(`csv') pause(`pause') service(`service') keyfile(`"`keyfile'"')

    local kind
    local first
    local second

    if "`platform'" == "steam" {
        local app = ustrregexra(`"`value'"', "^.*/app/([0-9]+).*$", "$1")
        if !ustrregexm("`app'", "^[0-9]+$") {
            display as error "product() is the link of a game in the Steam store, or its number"
            exit 198
        }
        local server `app'
        local lang = lower(cond(`"`language'"' == "", "english", `"`language'"'))
        local kind steam.reviews
    }
    else if "`platform'" == "hansard" {
        local first "https://hansard-api.parliament.uk/search/contributions/Spoken.json?queryParameters.take=100&queryParameters.orderBy=SittingDateDesc"
        if "`what'" == "search" local first "`first'&queryParameters.searchTerm=`value_enc'"
        if "`house'" != "" local first "`first'&queryParameters.house=`house'"
        if "`sinced'" != "" local first "`first'&queryParameters.startDate=`: display %tdCCYY-NN-DD `sinced''"
        if "`untild'" != "" local first "`first'&queryParameters.endDate=`: display %tdCCYY-NN-DD `untild''"
        local kind hansard.spoken
    }
    else if "`platform'" == "manifold" {
        local slug = ustrregexra(ustrregexra(`"`value'"', "[?#].*$", ""), "^.*/", "")
        mata: st_local("slug", _gly_urlencode(st_local("slug")))
        _gly_doc_page, url("https://api.manifold.markets/v0/slug/`slug'") kind(manifold.market) ///
            append(0) n(`++requests') `common'
        local market `r(next)'
        local server `"`r(more1)'"'
        local kind manifold.comments
    }

    tempfile who
    * ---- page by page, until there is enough or nothing further
    if "`platform'" == "riksdag" {
        local sz = min(`limit', 1000)
        _gly_doc_page, url("https://data.riksdagen.se/anforandelista/?sz=`sz'&utformat=json") kind(riksdag.list) ///
            append(0) n(`++requests') `common'
        local speeches `r(more)'
        display as text "reading " as result `: word count `speeches'' as text " speeches, one request each"
        foreach s of local speeches {
            _gly_doc_page, url("https://data.riksdagen.se/anforande/`s'/json") kind(riksdag.speech) ///
                append(`appending') n(`++requests') `common'
            local appending 1
        }
    }
    else if "`platform'" == "bundestag" {
        if `sitting' {
            local from `sitting'
            local to `sitting'
        }
        else {
            * the protocols are numbered through a term: the newest is the highest number there is
            local lo 0
            local hi 400
            while `hi' - `lo' > 1 {
                local mid = floor((`lo' + `hi') / 2)
                _gly_doc_protocol `term' `mid'
                capture _gly_doc_get "`r(url)'" `"`page'"' `platform' `++requests'
                if _rc == 1 exit 1
                if _rc local hi `mid'
                else local lo `mid'
            }
            if !`lo' {
                display as error "no protocol of term `term' could be read from dserver.bundestag.de"
                exit 677
            }
            local to `lo'
            local from = max(1, `to' - `sittings' + 1)
        }
        forvalues s = `to'(-1)`from' {
            _gly_doc_protocol `term' `s'
            local server `r(url)'
            _gly_doc_page, url("`server'") kind(bundestag.protocol) server(`server') append(`appending') ///
                n(`++requests') `common'
            local appending 1
            local total = `total' + r(N)
            if `total' >= `limit' global GLY_CUT 1
            if `total' >= `limit' continue, break
        }
        if `from' == `to' display as text "Bundestag, term `term', sitting `to'"
        else display as text "Bundestag, term `term', sittings `from' to `to'"
    }
    else if "`platform'" == "steam" {
        local cursor *
        while 1 {
            local input {"appid":`app',"filter":1,"purchase_type":1,"num_per_page":100,"languages":["`lang'"],"cursor":"`cursor'"}
            mata: st_local("enc", _gly_urlencode(st_local("input")))
            _gly_doc_page, url("https://api.steampowered.com/IUserReviewsService/GetAppReviews/v1/?input_json=`enc'") ///
                kind(steam.reviews) server(`app') append(`appending') n(`++requests') `common'
            local appending 1
            local total = `total' + r(new)
            if `total' >= `limit' global GLY_CUT 1
            if !r(new) | `total' >= `limit' | `"`r(next)'"' == "" | `"`r(next)'"' == `"`cursor'"' | `requests' >= 1000 continue, break
            local cursor `"`r(next)'"'
        }
    }
    else if "`platform'" == "manifold" {
        local pg 0
        while 1 {
            _gly_doc_page, url("https://api.manifold.markets/v0/comments?contractId=`market'&limit=1000&page=`pg'") ///
                kind(manifold.comments) server(`"`server'"') append(`appending') n(`++requests') `common'
            local appending 1
            local total = `total' + r(new)
            if `total' >= `limit' global GLY_CUT 1
            if r(N) < 1000 | !r(new) | `total' >= `limit' | `pg' >= 100 continue, break
            local ++pg
        }
    }
    else {
        local url `"`first'"'
        local pg 0
        local skip 0
        local stage 1
        while 1 {
            if "`kind'" == "hansard.spoken" & "`skip'" != "0" & "`sinced'`untild'" == "" {
                capture _gly_doc_page, url(`"`url'"') kind(`kind') server(`"`server'"') append(`appending') n(`++requests') `common'
                if _rc == 1 exit 1
                if _rc {
                    display as text "note: Parliament sends only the first 100 speeches unless you give a first day. For more, add since(2026-01-01), for example."
                    continue, break
                }
            }
            else {
                _gly_doc_page, url(`"`url'"') kind(`kind') server(`"`server'"') append(`appending') n(`++requests') `common'
            }
            local got = r(new)
            local next `"`r(next)'"'
            local appending 1
            local total = `total' + `got'
            * who spoke, by number: kept aside for the parties
            if "`kind'" == "hansard.spoken" {
                global GLY_IN : copy local page
                global GLY_OUT : copy local who
                global GLY_SERVER items=Results;id=ContributionExtId;author=MemberId
                _gly_posts map.hansard `="`skip'" != "0"'
                macro drop GLY_IN GLY_OUT GLY_SERVER
            }

            if `total' >= `limit' global GLY_CUT 1
            if !`got' | `total' >= `limit' | `requests' >= 1000 continue, break

            * newest first: stop once a whole page is older than since()
            if "`sinced'" != "" {
                mata: st_local("older", strofreal(_gly_allolder(st_local("page"), `sinced')))
                if `older' continue, break
            }
            if "`kind'" == "hansard.spoken" {
                local skip = `skip' + 100
                if `skip' >= real("`next'") continue, break
                local url `"`first'&queryParameters.skip=`skip'"'
            }
        }
    }

    }

    * ---- the rows as a dataset
    tempname new
    frame create `new'
    frame `new' {
        quietly import delimited using `"`csv'"', clear varnames(1) case(preserve) encoding(utf-8) ///
            bindquote(strict) maxquotedrows(unlimited) stringcols(1 2 3 4 5 6 7 8 12 15 16)
        foreach v of varlist platform id author name date text replyto url language party title {
            capture confirm string variable `v'
            if _rc {
                quietly tostring `v', replace
                quietly replace `v' = "" if `v' == "."
            }
            quietly replace `v' = subinstr(`v', char(31), char(34), .)
        }
        quietly replace date = date + "T00:00:00" if strlen(date) == 10
        generate double time = clock(subinstr(substr(date, 1, 19), "T", " ", 1), "YMDhms")
        format time %tcCCYY-NN-DD_HH:MM:SS
        drop date
        rename time date
        order platform id author name date text
        label variable date "posted (UTC)"
        label variable repost "shared by the account, written by someone else"
        label variable rating "rating given with a review"
        * some sources group by something other than a party: that goes into category, party stays empty
        quietly generate str1 category = ""
        if inlist("`platform'", "federalregister", "gdelt", "regulations", "pubmed", "openalex", "crossref", "arxiv") | inlist("`platform'", "govuk") | "`platform'" == "courtlistener" {
            quietly replace category = party
            quietly replace party = ""
        }
        order category, after(title)
        if "`platform'" == "hansard" {
            _gly_hansard_parties, who(`"`who'"') page(`"`page'"') n(`requests') pause(`pause') keyfile(`"`keyfile'"')
            local requests = r(n)
        }
        label variable party "party or group of the speaker"
        label variable category "what the source groups by (not a party)"
        label variable title "what it is about: film, market, debate, review title"
        if "`reposts'" == "" & "`what'" != "thread" quietly drop if repost == 1
        * PubMed has chosen by its own publication date, which counts online publication; the date shown is the journal
        * issue, often later
        if "`platform'" == "pubmed" {
            local sinced
            local untild
        }
        if "`sinced'" != "" quietly drop if dofc(date) < `sinced'
        if "`untild'" != "" quietly drop if dofc(date) > `untild'
        tempvar first_seen
        generate long `first_seen' = _n
        quietly bysort id (`first_seen'): keep if _n == 1
        sort `first_seen'
        drop `first_seen'
        if "`platform'" == "bundestag" & "`what'" == "search" {
            quietly keep if ustrpos(ustrlower(text), ustrlower(`"`value'"'))
        }
        if !`whole' & _N >= `limit' global GLY_CUT 1
        if !`whole' & _N > `limit' quietly keep in 1/`limit'
        local collected = _N
    }

    if !`collected' {
        display as error "no posts found"
        exit 2000
    }
    tempfile fresh
    frame `new': quietly save `"`fresh'"'
    quietly use `"`fresh'"', clear
    global S_FN
    return scalar requests = `requests'
    return scalar cut = ("$GLY_CUT" == "1")
    return scalar limit = `limit'
end

* One request. The global GLY_MOCK names a folder of saved answers (platform_1.json, ...) used by the tests.
* a collection kept in a folder keeps every answer until it is complete (GLY_CACHE), so that resume can carry on
program define _gly_doc_get
    args url dest platform n service keyfile
    if `"$GLY_CACHE"' != "" {
        mata: st_local("kept", _gly_cache(st_local("url") + st_global("GLY_POST")))
        capture copy `"`kept'"' `"`dest'"', replace
        if !_rc exit
    }
    _gly_doc_fetch `"`url'"' `"`dest'"' `platform' `n' "`service'" `"`keyfile'"'
    if `"$GLY_CACHE"' != "" quietly copy `"`dest'"' `"`kept'"', replace
end

program define _gly_doc_fetch
    args url dest platform n service keyfile
    _gly_alive `platform' "request `n' ..."
    if `"$GLY_MOCK"' != "" {
        global GLY_LAST`n' : copy local url
        quietly copy `"$GLY_MOCK/`platform'_`n'.json"' `"`dest'"', replace
        exit
    }
    local key ""
    if "`service'" != "" & "`service'" != "web" {
        local name = cond("`service'" == "sec", "sec_contact", "`service'")
        _gly_key `name', keyfile(`"`keyfile'"')
        local key `"`r(value)'"'
        if `"`key'"' == "" {
            * GitHub and OpenAlex work without a key
            * OpenAlex turns away Stata's own copy: ask with curl, without a key
            if inlist("`service'", "github", "openalex") local service = cond("`service'" == "openalex", "web", "")
            else {
                display as error "`name' is not set: type {bf:gleanly keys} and fill it in ({help gleanly##keys:how to get it})"
                exit 601
            }
        }
    }
    if "`service'" != "" {
        * a key, a request body or a header: curl, told through a file only the owner can read
        capture erase `"`dest'"'
        tempfile cfg
        tempname f
        quietly file open `f' using `"`cfg'"', write text replace
        file close `f'
        if "`c(os)'" != "Windows" quietly shell chmod 600 "`cfg'"
        mata: _gly_curlfile(st_local("cfg"), st_local("url"), st_local("dest"), st_local("service"), st_local("key"))
        local key
        local exe = cond("`c(os)'" == "Windows", "curl.exe", "curl")
        quietly shell `exe' -K "`cfg'"
        capture erase `"`cfg'"'
        capture confirm file `"`dest'"'
    }
    else capture copy `"`url'"' `"`dest'"', replace
    local rc = _rc
    if `rc' {
        if `rc' == 1 exit 1
        if "`platform'" == "wikipedia" {
            display as error "no talk page with this title could be read. Check the spelling; an article may also have no talk page yet."
            exit 677
        }
        mata: st_local("host", _gly_host(st_local("url")))
        display as error "`host' did not answer: check the name or address asked for, the key if one is used, and the connection;"
        display as error "a server also refuses when asked too often (try later, or a longer pause())"
        exit 677
    }
end

* One request turned into rows of the CSV file. r(N) rows, r(next) where the next page starts, r(more) further
* things to read, r(more1) and r(more2) its first two lines.
program define _gly_doc_page, rclass
    syntax, URL(string) KIND(string) APPend(integer) N(integer) PLATform(string) PAGE(string) CSV(string) ///
        PAUSE(real) [SERVER(string) SERVICE(string) KEYFile(string)]
    local kept ""
    if `"$GLY_CACHE"' != "" mata: st_local("kept", _gly_cache(st_local("url") + st_global("GLY_POST")))
    capture confirm file `"`kept'"'
    if `n' > 1 & (`"`kept'"' == "" | _rc) sleep `=round(1000 * `pause')'
    _gly_doc_get `"`url'"' `"`page'"' `platform' `n' "`service'" `"`keyfile'"'
    global GLY_IN : copy local page
    global GLY_OUT : copy local csv
    global GLY_SERVER : copy local server
    if inlist("`platform'", "rss", "podcast") & `n' == 1 {
        capture _gly_posts `kind' `append'
        local rc = _rc
        if `rc' > 1 display as error "the address does not lead to a feed (RSS or Atom). Copy the address of the RSS or Feed link of the site."
    }
    else {
        capture noisily _gly_posts `kind' `append'
        local rc = _rc
    }
    macro drop GLY_IN GLY_OUT GLY_SERVER
    if `rc' exit `rc'
    return scalar N = scalar(_gly_n)
    * rows that were not there yet: a page with rows and none of them new ends a paged collection
    return scalar new = scalar(_gly_new)
    mata: _gly_doc_side(st_local("csv"))
    return local next `"`next'"'
    return local more `"`more'"'
    return local more1 `"`more1'"'
    return local more2 `"`more2'"'
end

program define _gly_doc_protocol, rclass
    args term sitting
    return local url https://dserver.bundestag.de/btp/`term'/`term'`: display %03.0f `sitting''.xml
end

* the reader of answers, a plugin that is loaded once per session
program define _gly_posts
    if strpos("`c(machine_type)'", "Mac") == 1 local plat macos
    else if "`c(os)'" == "Windows" local plat windows
    else local plat unix
    if "$GLY_DOCS" == "" {
        capture quietly findfile gly_docs_`plat'.plugin
        if _rc {
            display as error "the plugin gly_docs_`plat'.plugin was not found; reinstall gleanly"
            exit 601
        }
        global GLY_DOCS `"`r(fn)'"'
    }
    // every time: clear all and program drop forget the plugin but keep the global (110: it is already there)
    capture program gly_docs, plugin using(`"$GLY_DOCS"')
    if _rc & _rc != 110 exit _rc
    plugin call gly_docs, `1' `2'
end

version 17.0
mata:
string scalar _gly_urlencode(string scalar s)
{
    real rowvector b
    real scalar i, c
    string scalar out

    b = ascii(s)
    out = ""
    for (i = 1; i <= cols(b); i++) {
        c = b[i]
        if ((c >= 48 & c <= 57) | (c >= 65 & c <= 90) | (c >= 97 & c <= 122) | c == 45 | c == 46 | c == 95 | c == 126) {
            out = out + char(c)
        }
        else out = out + "%" + substr("0123456789ABCDEF", floor(c / 16) + 1, 1) + substr("0123456789ABCDEF", mod(c, 16) + 1, 1)
    }
    return(out)
}

string scalar _gly_wholefile(string scalar path)
{
    string colvector x

    if (!fileexists(path)) return("")
    x = cat(path)
    return(rows(x) ? x[1] : "")
}

// the value of a text field near the start of a short answer
string scalar _gly_jsonfield(string scalar path, string scalar key)
{
    string scalar all, quote
    real scalar fh, at

    fh = fopen(path, "r")
    all = fread(fh, 100000)
    fclose(fh)
    if (all == J(0, 0, "")) return("")
    quote = char(34)
    at = strpos(all, quote + key + quote + ":" + quote)
    if (!at) return("")
    all = substr(all, at + strlen(key) + 4, .)
    return(substr(all, 1, strpos(all, quote) - 1))
}

// whether every post of a page is dated before the day given
real scalar _gly_allolder(string scalar path, real scalar day)
{
    string colvector lines
    string scalar all, rest, found
    real scalar fh, newest, d
    string scalar piece

    fh = fopen(path, "r")
    all = ""
    while ((piece = fread(fh, 1000000)) != J(0, 0, "")) all = all + piece
    fclose(fh)
    newest = .
    rest = all
    while (ustrregexm(rest, `""(createdAt|created_at|published)":"(\d{4}-\d\d-\d\d)"')) {
        found = ustrregexs(2)
        d = date(found, "YMD")
        if (newest == . | d > newest) newest = d
        rest = substr(rest, strpos(rest, ustrregexs(0)) + strlen(ustrregexs(0)), .)
    }
    return(newest != . & newest < day)
}

void _gly_doc_side(string scalar csv)
{
    string colvector x
    string scalar path

    x = J(0, 1, "")
    path = csv + ".next"
    if (fileexists(path)) x = cat(path)
    st_local("next", rows(x) ? x[1] : "")
    x = J(0, 1, "")
    path = csv + ".more"
    if (fileexists(path)) x = cat(path)
    st_local("more", rows(x) ? invtokens(x') : "")
    st_local("more1", rows(x) > 0 ? x[1] : "")
    st_local("more2", rows(x) > 1 ? x[2] : "")
}

string scalar _gly_host(string scalar url)
{
    string scalar rest

    rest = substr(url, strpos(url, "//") + 2, .)
    return(substr(rest, 1, strpos(rest + "/", "/") - 1))
}

end

* ---- the further sources: parliaments, government, news, research, communities, organisations
program define _gly_doc_further, rclass
    syntax, PLATform(string) WHAT(string) PAGE(string) CSV(string) LIMit(integer) PAUse(real) ///
        [KEYFile(string) VALue(string) SITTings(integer 1) TERm(integer 21) HOUse(string) SINce(string) UNTil(string) ///
        LANGuage(string) SERVer(string) FORM(string) SITE(string) YEAR(integer 0) VERSion(string) TITLEabstract]

    local value = strtrim(`"`value'"')
    local enc
    if !inlist("`what'", "latest") mata: st_local("enc", _gly_urlencode(st_local("value")))
    local today = date("`c(current_date)'", "DMY")
    if `year' == 0 local year = year(`today')
    local from : display %tdCCYY-NN-DD cond("`since'" != "", real("`since'"), `today' - 60)
    local to
    if "`until'" != "" local to : display %tdCCYY-NN-DD real("`until'")
    * the dates asked for, sent with the request: filtering afterwards would cut a list that limit() had already cut
    local day1
    local day2
    if "`since'" != "" local day1 : display %tdCCYY-NN-DD real("`since'")
    if "`until'" != "" local day2 : display %tdCCYY-NN-DD real("`until'")
    local n 0
    global GLY_POST

    * sources read from files on this computer
    if inlist("`platform'", "parlamint", "ungd", "centralbanks") {
        _gly_doc_files, platform(`platform') folder(`"`value'"') csv(`csv') year(`year') limit(`limit') ///
            since(`since') until(`until')
        return scalar requests = r(requests)
        exit
    }

    * what every request shares
    local common platform(`platform') page(`page') csv(`csv') pause(`pause') keyfile(`"`keyfile'"')

    * ---- parliaments that are read one sitting at a time
    if "`platform'" == "europarl" {
        local api https://data.europarl.europa.eu/api/v2
        local ld format=application%2Fld%2Bjson
        _gly_doc_page, url("`api'/meetings?year=`year'&limit=500&`ld'") kind(map.europarl) ///
            server("items=none;more=data.activity_id") append(0) n(`++n') `common'
        local days `r(more)'
        mata: _gly_doc_pick("days", "MTG-PL-", `sittings', st_local("since"), st_local("until"), `today')
        local spec items=data;id=activity_id;date=activity_start_date|activity_date;language==en
        local x recorded_in_a_realization_of.api:xmlFragment.*.oralStatements.speech
        local spec `spec';author=`x'.from.person;party=`x'.from.organization;text=`x'.blockContainer.p;drop=`x'.from.person=President
        local appending 0
        local total 0
        foreach id of local days {
            local offset 0
            while 1 {
                local url "`api'/speeches?sitting-date=`=substr("`id'", 8, 10)'&limit=100&offset=`offset'&include-output=xml_fragment&language=en&`ld'"
                * past the last page the service answers with nothing at all
                local n = `n' + 1
                capture _gly_doc_page, url("`url'") kind(map.europarl) server("`spec'") append(`appending') n(`n') `common'
                if _rc == 610 & `offset' > 0 continue, break
                if _rc _gly_doc_page, url("`url'") kind(map.europarl) server("`spec'") append(`appending') n(`n') `common'
                local appending 1
                local total = `total' + r(new)
                local offset = `offset' + 100
                * the chair's words are left out, so a page holds fewer than it was asked for
                if `total' >= `limit' global GLY_CUT 1
                if r(N) < 20 | !r(new) | `total' >= `limit' | `offset' >= 3000 continue, break
            }
            if `total' >= `limit' global GLY_CUT 1
            if `total' >= `limit' continue, break
        }
    }
    else if "`platform'" == "congress" {
        local api https://api.govinfo.gov
        _gly_doc_page, url("`api'/collections/CREC/`from'T00%3A00%3A00Z?offsetMark=%2A&pageSize=100") ///
            kind(map.congress) server("items=none;more=packages.packageId") append(0) n(`++n') service(datagov) `common'
        local days `r(more)'
        mata: _gly_doc_pick("days", "CREC-", `sittings', st_local("since"), st_local("until"), `today')
        local appending 0
        local total 0
        foreach day of local days {
            _gly_doc_page, url("`api'/packages/`day'/granules?offsetMark=%2A&pageSize=1000") kind(map.congress) ///
                server("items=none;more=granules.granuleId") append(`appending') n(`++n') service(datagov) `common'
            local appending 1
            local items `r(more)'
            foreach g of local items {
                if strpos("`g'", "FrontMatter") continue
                if `total' >= `limit' global GLY_CUT 1
                if `total' >= `limit' continue, break
                local where = cond(strpos("`g'", "-PgH"), "House", cond(strpos("`g'", "-PgS"), "Senate", "Congress"))
                local extra `g'||`=substr("`day'", 6, 10)'|`where'|https://www.govinfo.gov/app/details/`day'/`g'
                _gly_doc_page, url("`api'/packages/`day'/granules/`g'/htm") kind(congress.page) ///
                    server("`extra'") append(1) n(`++n') service(datagov) `common'
                local total = `total' + r(N)
            }
            if `total' >= `limit' global GLY_CUT 1
            if `total' >= `limit' continue, break
        }
    }
    else if "`platform'" == "austria" {
        local gp = cond(`term' == 21, "XXVIII", "")
        if "`gp'" == "" {
            mata: st_local("gp", strupper(_gly_roman(`term')))
        }
        local nr = cond("`house'" == "", "NR", strupper("`house'"))
        local q = char(34)
        global GLY_POST `"{`q'MODE`q':[`q'PLENAR`q'],`q'NRBR`q':[`q'NR`q'],`q'GP_CODE`q':[`q'`gp'`q']}"'
        _gly_doc_page, url("https://www.parlament.gv.at/Filter/api/filter/data/211?js=eval&showAll=false") ///
            kind(austria.list) server(`nr') append(0) n(`++n') service(web) `common'
        global GLY_POST
        mata: _gly_doc_lines(st_local("csv") + ".more", `sittings' + 10)
        local appending 0
        local total 0
        local done 0
        forvalues i = 1/`lines' {
            if `total' >= `limit' global GLY_CUT 1
            if `done' >= `sittings' | `total' >= `limit' continue, break
            gettoken day rest : line`i', parse("|")
            local rest = substr(`"`rest'"', 2, .)
            gettoken overview rest : rest, parse("|")
            local protocol = substr(`"`rest'"', 2, .)
            * a recent sitting: one document for each speech; an older one: the protocol in one piece
            _gly_doc_page, url("`overview'") kind(austria.speeches) server(-) append(1) n(`++n') `common'
            local speeches `r(more)'
            if "`speeches'" == "" {
                if "`protocol'" == "" continue
                local speeches `protocol'
            }
            local got 0
            foreach url of local speeches {
                if `total' >= `limit' global GLY_CUT 1
                if `total' >= `limit' continue, break
                _gly_doc_page, url("`url'") kind(austria.protocol) server("`day'|`url'") append(`appending') ///
                    n(`++n') `common'
                local appending 1
                local total = `total' + r(N)
                local got = `got' + r(N)
            }
            if `got' local ++done
        }
    }
    else if "`platform'" == "norway" {
        local start = year(`today') - (month(`today') < 10)
        local session `start'-`=`start' + 1'
        _gly_doc_page, url("https://data.stortinget.no/eksport/publikasjoner?publikasjontype=referat&sesjonid=`session'&format=json") ///
            kind(map.norway) server("items=none;more=publikasjoner_liste.id") append(0) n(`++n') `common'
        local days `r(more)'
        mata: _gly_doc_pick("days", "refs-", `sittings', "", "", .)
        local appending 0
        local total 0
        foreach id of local days {
            local m = substr("`id'", 13, 2)
            local y = real(substr("`id'", 6, 4)) + (real("`m'") < 10)
            local url https://data.stortinget.no/eksport/publikasjon?publikasjonid=`id'
            _gly_doc_page, url("`url'") kind(norway.protocol) server("`id'|`y'-`m'-`=substr("`id'", 16, 2)'|`url'") ///
                append(`appending') n(`++n') `common'
            local appending 1
            local total = `total' + r(N)
            if `total' >= `limit' global GLY_CUT 1
            if `total' >= `limit' continue, break
        }
    }
    else if "`platform'" == "finland" {
        local api https://avoindata.eduskunta.fi/api/v1/tables/VaskiData/rows?perPage=10&page=0&columnName=Eduskuntatunnus&columnValue=PTK%20
        * the sittings of a year are numbered: the newest is the highest number there is
        local hi 0
        forvalues y = `year'(-1)`=`year' - 1' {
            local lo 0
            local hi 250
            while `hi' - `lo' > 1 {
                local mid = floor((`lo' + `hi') / 2)
                _gly_doc_get "`api'`mid'%2F`y'%20vp" `"`page'"' finland `++n'
                mata: st_local("empty", strofreal(_gly_contains(st_local("page"), char(34) + "rowData" + char(34) + ":[]")))
                if `empty' local hi `mid'
                else local lo `mid'
                sleep `=round(1000 * `pause')'
            }
            if `lo' {
                local year `y'
                continue, break
            }
        }
        if !`lo' {
            display as error "no protocol of the Finnish parliament found"
            exit 677
        }
        * the newest sittings may not have their record yet: go back until there are enough with speeches
        local appending 0
        local total 0
        local done 0
        forvalues s = `lo'(-1)`=max(1, `lo' - `sittings' - 30)' {
            _gly_doc_page, url("`api'`s'%2F`year'%20vp") kind(finland.protocol) server("PTK `s'/`year'") ///
                append(`appending') n(`++n') `common'
            local appending 1
            local total = `total' + r(N)
            if r(N) local ++done
            if `total' >= `limit' global GLY_CUT 1
            if `done' >= `sittings' | `total' >= `limit' continue, break
        }
    }
    else if "`platform'" == "pubmed" {
        local api https://eutils.ncbi.nlm.nih.gov/entrez/eutils
        local dates
        if "`day1'`day2'" != "" {
            local low = subinstr(cond("`day1'" != "", "`day1'", "1800-01-01"), "-", "/", .)
            local high = subinstr(cond("`day2'" != "", "`day2'", "3000-01-01"), "-", "/", .)
            local dates &datetype=pdat&mindate=`low'&maxdate=`high'
        }
        _gly_doc_page, url("`api'/esearch.fcgi?db=pubmed&retmode=json&retmax=`=min(`limit', 9999)'&sort=pub+date&term=`enc'`dates'") ///
            kind(map.pubmed) server("items=none;more=esearchresult.idlist") append(0) n(`++n') `common'
        local ids `r(more)'
        local a MedlineCitation.Article
        local d `a'.Journal.JournalIssue.PubDate
        local spec items=PubmedArticleSet.PubmedArticle;id=MedlineCitation.PMID;author=`a'.AuthorList.Author.LastName
        local spec `spec';date={`d'.Year}-{`d'.Month}-{`d'.Day}|`d'.MedlineDate;title=`a'.ArticleTitle;text=`a'.Abstract.AbstractText
        local spec `spec';url=https://pubmed.ncbi.nlm.nih.gov/{MedlineCitation.PMID}/;party=`a'.Journal.Title
        local appending 0
        while "`ids'" != "" {
            local batch
            forvalues i = 1/150 {
                gettoken id ids : ids
                if "`id'" != "" local batch `batch'`id',
            }
            _gly_doc_page, url("`api'/efetch.fcgi?db=pubmed&retmode=xml&id=`batch'") kind(map.pubmed) server("`spec'") ///
                append(`appending') n(`++n') `common'
            local appending 1
        }
    }
    else if "`platform'" == "regulations" {
        local api https://api.regulations.gov/v4/comments
        local dates
        if "`day1'" != "" local dates `dates'&filter%5BpostedDate%5D%5Bge%5D=`day1'
        if "`day2'" != "" local dates `dates'&filter%5BpostedDate%5D%5Ble%5D=`day2'
        local spec items=data;id=id;author=attributes.firstName+attributes.lastName;name=attributes.organization
        local spec `spec';date=attributes.postedDate;title=attributes.title;text=attributes.comment;language==en
        local spec `spec';replyto=attributes.commentOnDocumentId;party=attributes.agencyId;url=https://www.regulations.gov/comment/{id}
        local appending 0
        local total 0
        local pg 1
        while 1 {
            _gly_doc_page, url("`api'?filter%5BsearchTerm%5D=`enc'`dates'&sort=-postedDate&page%5Bsize%5D=25&page%5Bnumber%5D=`pg'") ///
                kind(map.regulations) server("items=none;more=data.id") append(`appending') n(`++n') service(datagov) `common'
            local appending 1
            local ids `r(more)'
            if "`ids'" == "" continue, break
            local before = `total'
            foreach id of local ids {
                if `total' >= `limit' global GLY_CUT 1
                if `total' >= `limit' continue, break
                _gly_doc_page, url("`api'/`id'") kind(map.regulations) server("`spec'") append(1) n(`++n') ///
                    service(datagov) `common'
                local total = `total' + r(new)
            }
            if `total' >= `limit' global GLY_CUT 1
            if `total' >= `limit' | `pg' >= 20 | `total' == `before' continue, break
            local ++pg
        }
    }
    else if "`platform'" == "podcast" {
        local spec items=rss.channel.item;id=guid|link;title=title;date=pubDate;url=link
        local spec `spec';text=podcast:transcript[@type=text/vtt].@url|podcast:transcript.@url
        tempfile list
        _gly_doc_page, url(`"`value'"') kind(map.podcast) server("`spec'") append(0) n(`++n') ///
            platform(podcast) page(`page') csv(`list') pause(`pause') keyfile(`"`keyfile'"')
        mata: _gly_doc_episodes(st_local("list"), `limit')
        if !`episodes' {
            display as error "this feed offers no transcripts (no podcast:transcript in its items)"
            exit 2000
        }
        local appending 0
        forvalues i = 1/`episodes' {
            _gly_doc_page, url(`"`link`i''"') kind(podcast.transcript) server(`"`about`i''"') append(`appending') ///
                n(`++n') `common'
            local appending 1
        }
    }
    else if "`platform'" == "sec" {
        local cik `value'
        if !regexm("`cik'", "^[0-9]+$") {
            _gly_doc_get "https://www.sec.gov/files/company_tickers.json" `"`page'"' sec `++n' sec `"`keyfile'"'
            mata: st_local("cik", _gly_cik(st_local("page"), strupper(st_local("value"))))
            if "`cik'" == "" {
                display as error "the SEC lists no company with this ticker"
                exit 601
            }
        }
        local ten = substr("0000000000" + "`cik'", -10, 10)
        local form = cond("`form'" == "", "10-K", "`form'")
        _gly_doc_page, url("https://data.sec.gov/submissions/CIK`ten'.json") kind(sec.list) server("`form'") ///
            append(0) n(`++n') service(sec) `common'
        mata: _gly_doc_lines(st_local("csv") + ".more", `=min(`limit', 20)')
        local appending 0
        forvalues i = 1/`lines' {
            gettoken id rest : line`i', parse("|")
            local at = strpos(`"`rest'"', "|https://")
            local url = substr(`"`rest'"', `at' + 1, .)
            _gly_doc_page, url(`"`url'"') kind(sec.page) server(`"`line`i''"') append(`appending') n(`++n') ///
                service(sec) `common'
            local appending 1
        }
        if !`lines' {
            display as error "no filing of form `form' among the recent ones"
            exit 2000
        }
    }
    else if "`platform'" == "wikipedia" {
        local lang = cond("`language'" == "", "en", lower("`language'"))
        local value = ustrregexra(`"`value'"', "^.*/wiki/", "")
        local value = ustrregexra(`"`value'"', "^Talk:", "")
        local value = subinstr(`"`value'"', " ", "_", .)
        mata: st_local("enc", _gly_urlencode(st_local("value")))
        if "`what'" == "thread" {
            local url https://`lang'.wikipedia.org/w/index.php?title=Talk:`enc'&action=raw
            _gly_doc_page, url("`url'") kind(wikipedia.talk) server(`"`value'|https://`lang'.wikipedia.org/wiki/Talk:`enc'"') ///
                append(0) n(`++n') `common'
        }
        else {
            local first "https://`lang'.wikipedia.org/w/api.php?action=query&format=json&formatversion=2&prop=revisions&titles=`enc'&rvlimit=500&rvprop=ids%7Ctimestamp%7Cuser%7Ccomment"
            local spec items=query.pages.revisions;id=revid;author=user;date=timestamp;text=raw:comment;replyto=parentid
            local spec `spec';next=continue.rvcontinue;language==`lang'
            _gly_doc_pages, first("`first'") kind(map.wikipedia) spec("`spec'") paging(token) param(rvcontinue) ///
                limit(`limit') n(`n') `common'
            local n = r(n)
        }
    }
    else if "`platform'" == "stackexchange" {
        local site = cond("`site'" == "", "stackoverflow", "`site'")
        local api https://api.stackexchange.com/2.3
        local tail filter=withbody&pagesize=100&site=`site'
        local spec items=items;id=comment_id|answer_id|question_id;author=owner.display_name;date=creation_date;title=title
        local spec `spec';text=body;url=link;likes=score;replies=answer_count;next=has_more;language==en
        if "`what'" == "search" {
            _gly_doc_pages, first("`api'/search/advanced?order=desc&sort=creation&q=`enc'&`tail'") kind(map.stackexchange) ///
                spec("`spec'") paging(number) param(page) start(1) limit(`limit') n(`n') `common'
            local n = r(n)
        }
        else {
            local id = ustrregexra(`"`value'"', "^.*/(questions|q)/([0-9]+).*$", "$2")
            _gly_doc_page, url("`api'/questions/`id'?`tail'") kind(map.stackexchange) server("`spec'") append(0) ///
                n(`++n') `common'
            foreach part in answers comments {
                _gly_doc_page, url("`api'/questions/`id'/`part'?`tail'") kind(map.stackexchange) ///
                    server("`spec';replyto==`id'") append(1) n(`++n') `common'
            }
        }
    }
    else if "`platform'" == "github" {
        local api https://api.github.com/repos
        if "`what'" == "repository" {
            local value = ustrregexra(`"`value'"', "^https?://github\.com/|/$", "")
            local spec items=.;id=number;author=user.login;date=created_at;title=title;text=title+raw:body;url=html_url
            local spec `spec';replies=comments;likes=reactions.total_count
            _gly_doc_pages, first("`api'/`value'/issues?state=all&per_page=100") kind(map.github) spec("`spec'") ///
                paging(number) param(page) start(1) limit(`limit') n(`n') service(github) `common'
            local n = r(n)
        }
        else {
            local value = ustrregexra(`"`value'"', "^https?://github\.com/", "")
            local value = ustrregexra(`"`value'"', "/(pull|issues)/([0-9]+).*$", "/issues/$2")
            local spec items=.;id=id;author=user.login;date=created_at;title=title;text=title+raw:body;url=html_url
            _gly_doc_page, url("`api'/`value'") kind(map.github) server("`spec'") append(0) n(`++n') service(github) `common'
            _gly_doc_page, url("`api'/`value'/comments?per_page=100") kind(map.github) server("`spec'") append(1) ///
                n(`++n') service(github) `common'
        }
    }
    else if "`platform'" == "discourse" {
        local server = regexr(regexr(lower("`server'"), "^https?://", ""), "/$", "")
        * an address copied from the browser
        local server = regexr("`server'", "/(latest|top|categories|c/.*|t/.*)(\.json)?$", "")
        if "`what'" == "thread" & regexm(`"`value'"', "^https?://([^/]+)/t/(.*/)?([0-9]+)") {
            local server = regexs(1)
            local value = regexs(3)
        }
        else if "`what'" == "thread" {
            local value = regexr(`"`value'"', "^.*/", "")
        }
        if "`server'" == "" {
            display as error "say which forum to ask: server(meta.discourse.org), for example"
            exit 198
        }
        local topics `value'
        local appending 0
        if "`what'" == "latest" {
            _gly_doc_page, url("https://`server'/latest.json") kind(map.discourse) ///
                server("items=none;more=topic_list.topics.id") append(0) n(`++n') `common'
            local topics `r(more)'
            local appending 1
        }
        local spec items=post_stream.posts;id=id;author=username;name=name;date=created_at;title=topic_slug;text=cooked
        local spec `spec';url=https://`server'{post_url};replyto=reply_to_post_number
        local total 0
        foreach t of local topics {
            local pg 1
            while 1 {
                capture noisily _gly_doc_page, url("https://`server'/t/`t'.json?page=`pg'") kind(map.discourse) ///
                    server("`spec'") append(`appending') n(`++n') `common'
                if _rc exit _rc
                local appending 1
                local total = `total' + r(new)
                if `total' >= `limit' global GLY_CUT 1
                if r(N) < 20 | !r(new) | `total' >= `limit' | `pg' >= 50 continue, break
                local ++pg
            }
            if `total' >= `limit' global GLY_CUT 1
            if `total' >= `limit' continue, break
        }
    }
    else if "`platform'" == "globalvoices" {
        * the feed, not the other interface of the site: only the feed names the authors, which the licence asks for
        local lang = lower(cond("`language'" == "", "en", "`language'"))
        if !ustrregexm("`lang'", "^[a-z]{2,3}$") {
            display as error "language() is a code such as es or fr"
            exit 198
        }
        local host = cond("`lang'" == "en", "", "`lang'.") + "globalvoices.org"
        local first https://`host'/?feed=rss2
        if "`what'" == "search" local first `first'&s=`enc'
        local spec items=rss.channel.item;id=guid|link;author=dc:creator;date=pubDate;title=title
        local spec `spec';text=content:encoded|description;url=link;language==`lang'
        * the site asks for ten seconds between requests
        local wait = cond(`pause' == 0, 0, max(`pause', 10))
        local appending 0
        forvalues pg = 1/200 {
            _gly_doc_page, url("`first'&paged=`pg'") kind(map.globalvoices) server("`spec'") append(`appending') ///
                n(`++n') platform(`platform') page(`page') csv(`csv') pause(`wait') keyfile(`"`keyfile'"')
            local appending 1
            local got = r(N)
            * the feed cannot be asked for a period: count what falls inside, stop when the pages are older
            tempname seen
            frame create `seen'
            frame `seen' {
                quietly import delimited using `"`csv'"', clear varnames(1) case(preserve) encoding(utf-8) ///
                    bindquote(strict) maxquotedrows(unlimited) stringcols(_all)
                quietly generate double d = date(substr(date, 1, 10), "YMD")
                quietly count if (d >= real("`since'") | "`since'" == "") & (d <= real("`until'") | "`until'" == "")
                local inside = r(N)
                local older 0
                if "`since'" != "" {
                    quietly count if d >= `since' & _n > _N - `got'
                    local older = !r(N)
                }
            }
            frame drop `seen'
            if `inside' >= `limit' global GLY_CUT 1
            if `got' < 15 | `inside' >= `limit' | `older' continue, break
        }
    }
    else if "`platform'" == "govuk" {
        local api https://www.gov.uk/api/search.json?order=-public_timestamp&fields=link&count=50
        foreach type in press_release news_story speech written_statement {
            local api `api'&filter_content_store_document_type=`type'
        }
        if "`what'" == "search" local api `api'&q=`enc'
        local period
        if "`day1'" != "" local period from:`day1'
        if "`day2'" != "" local period `period'`=cond("`period'" != "", ",", "")'to:`day2'
        if "`period'" != "" local api `api'&filter_public_timestamp=`period'
        local spec items=.;id=content_id;author=links.organisations.title;date=public_updated_at|first_published_at;title=title
        local spec `spec';text=details.body|description;url=https://www.gov.uk{base_path};language=locale;party=document_type
        local appending 0
        local total 0
        local start 0
        while 1 {
            _gly_doc_page, url("`api'&start=`start'") kind(map.govuk) server("items=none;more=results.link") ///
                append(`appending') n(`++n') `common'
            local appending 1
            local links `r(more)'
            local listed : word count `links'
            foreach link of local links {
                if `total' >= `limit' continue, break
                if substr("`link'", 1, 1) != "/" continue
                _gly_doc_page, url("https://www.gov.uk/api/content`link'") kind(map.govuk) server("`spec'") append(1) ///
                    n(`++n') `common'
                local total = `total' + r(new)
            }
            if `total' >= `limit' global GLY_CUT 1
            local start = `start' + 50
            if `listed' < 50 | `total' >= `limit' | `start' >= 10000 continue, break
        }
    }
    else {
        * ---- sources read page by page from one address
        local service
        local start
        local param
        local paging none
        if "`platform'" == "canada" {
            local first https://api.openparliament.ca/speeches/?format=json&limit=100
            local spec items=objects;id=url;author=attribution.en;date=time;text=content.en|content.fr;language==en
            local spec `spec';url=https://openparliament.ca{url};next=pagination.next_url
            local paging link
            local param https://api.openparliament.ca
        }
        if "`platform'" == "switzerland" {
            local lang = cond("`language'" == "", "DE", strupper("`language'"))
            local filter Language%20eq%20'`lang''%20and%20Type%20eq%201
            if "`what'" == "search" local filter `filter'%20and%20substringof('`enc'',Text)
            local first https://ws.parlament.ch/odata.svc/Transcript?%24filter=`filter'&%24orderby=MeetingDate%20desc&%24top=100&%24format=json
            local spec items=d.results|d;id=ID;author=SpeakerFullName;name=SpeakerFunction;date=MeetingDate;text=Text
            local spec `spec';party=ParlGroupAbbreviation;title=CouncilName;language==`=lower("`lang'")'
            local paging offset
            local param %24skip
        }
        if "`platform'" == "federalregister" {
            local first https://www.federalregister.gov/api/v1/documents.json?per_page=100&order=newest
            if "`what'" == "search" local first `first'&conditions%5Bterm%5D=`enc'
            if "`since'" != "" local first `first'&conditions%5Bpublication_date%5D%5Bgte%5D=`from'
            if "`until'" != "" local first `first'&conditions%5Bpublication_date%5D%5Blte%5D=`to'
            local spec items=results;id=document_number;author=agencies.name;date=publication_date;title=title
            local spec `spec';text=title+abstract;url=html_url;party=type;next=next_page_url;language==en
            local paging link
        }
        if "`platform'" == "manifesto" {
            local version = cond("`version'" == "", "2025-1", "`version'")
            local first https://manifesto-project.wzb.eu/api/v1/texts_and_annotations?version=`version'
            foreach k of local value {
                local first `first'&keys%5B%5D=`k'
            }
            local spec items=items;id=key;author=key;title=key;text=items.text
            local service manifesto
        }
        if "`platform'" == "petitions" {
            local first https://petition.parliament.uk/petitions.json?state=all
            if "`what'" == "search" local first `first'&q=`enc'
            local spec items=data;id=id;date=attributes.created_at;title=attributes.action;likes=attributes.signature_count
            local spec `spec';text=attributes.action+attributes.background+attributes.additional_details;language==en
            local spec `spec';url=https://petition.parliament.uk/petitions/{id};next=links.next
            local paging link
        }
        if "`platform'" == "gdelt" {
            local first https://api.gdeltproject.org/api/v2/doc/doc?query=`enc'&mode=artlist&format=json&maxrecords=`=min(`limit', 250)'&sort=datedesc
            if "`day1'" != "" local first `first'&startdatetime=`=subinstr("`day1'", "-", "", .)'000000
            if "`day2'" != "" local first `first'&enddatetime=`=subinstr("`day2'", "-", "", .)'235959
            local spec items=articles;id=url;author=domain;date=seendate;title=title;text=title;url=url;language=language;party=sourcecountry
        }
        if "`platform'" == "mediacloud" {
            local from30 = cond("`day1'" != "", "`day1'", string(date(c(current_date), "DMY") - 30, "%tdCCYY-NN-DD"))
            local today = cond("`day2'" != "", "`day2'", string(date(c(current_date), "DMY"), "%tdCCYY-NN-DD"))
            local first https://search.mediacloud.org/api/search/story-list?q=`enc'&start=`from30'&end=`today'&platform=onlinenews-mediacloud&page_size=100
            local spec items=stories;id=id|url;author=media_name;date=publish_date;title=title;text=title;url=url
            local spec `spec';language=language;next=pagination_token
            local paging token
            local param pagination_token
            local service mediacloud
            * the service allows two requests a minute
            local common platform(`platform') page(`page') csv(`csv') pause(`=cond(`pause' == 0, 0, max(`pause', 30))') keyfile(`"`keyfile'"')
        }
        if "`platform'" == "rss" {
            local first `value'
            local spec items=rss.channel.item|rdf:RDF.item|feed.entry;id=guid|id|link;author=dc:creator|author.name|author
            local spec `spec';date=pubDate|dc:date|published|updated;title=title;text=content:encoded|description|content|summary|title
            local spec `spec';url=link[@rel=alternate].@href|link.@href|link
        }
        if "`platform'" == "openalex" {
            local period
            if "`day1'" != "" local period from_publication_date:`day1'
            if "`day2'" != "" local period `period'`=cond("`period'" != "", ",", "")'to_publication_date:`day2'
            local query search=`enc'&
            if "`titleabstract'" != "" {
                local words = subinstr(`"`value'"', ",", " ", .)
                mata: st_local("words", _gly_urlencode(st_local("words")))
                local period title_and_abstract.search:`words'`=cond("`period'" != "", ",", "")'`period'
                local query
            }
            if "`period'" != "" local query `query'filter=`period'&
            local first https://api.openalex.org/works?`query'per-page=100&select=id,title,publication_date,authorships,abstract_inverted_index,cited_by_count,language,doi,primary_location
            local spec items=results;id=id;author=authorships.author.display_name;date=publication_date;title=title
            local spec `spec';text=inverted:abstract_inverted_index;url=doi|id;likes=cited_by_count;language=language
            local spec `spec';party=primary_location.source.display_name;next=meta.next_cursor
            * without a key OpenAlex refuses its cursor after the first page: count pages instead
            _gly_key openalex, keyfile(`"`keyfile'"')
            if `"`r(value)'"' == "" {
                local paging number
                local start 1
                local param page
            }
            else {
                local first `first'&cursor=%2A
                local paging token
                local param cursor
            }
            local service openalex
        }
        if "`platform'" == "crossref" {
            local first https://api.crossref.org/works?query=`enc'&rows=100&filter=has-abstract:true
            if "`day1'" != "" local first `first',from-pub-date:`day1'
            if "`day2'" != "" local first `first',until-pub-date:`day2'
            local first `first'&select=DOI,title,author,issued,abstract,container-title,is-referenced-by-count,URL
            local spec items=message.items;id=DOI;author=author.family;date=issued.date-parts;title=title;text=abstract
            local spec `spec';url=URL;likes=is-referenced-by-count;party=container-title;next=message.next-cursor
            local first `first'&cursor=%2A
            local paging token
            local param cursor
        }
        if "`platform'" == "arxiv" {
            local first https://export.arxiv.org/api/query?search_query=all:%22`enc'%22
            if "`day1'`day2'" != "" {
                local low = subinstr(cond("`day1'" != "", "`day1'", "1900-01-01"), "-", "", .)
                local high = subinstr(cond("`day2'" != "", "`day2'", "2999-12-31"), "-", "", .)
                local first `first'+AND+submittedDate:%5B`low'0000+TO+`high'2359%5D
            }
            local first `first'&sortBy=submittedDate&sortOrder=descending&max_results=100
            local spec items=feed.entry;id=id;author=author.name;date=published;title=title;text=summary;url=id
            local spec `spec';party=arxiv:primary_category.@term|category.@term;language==en
            local paging offset
            local param start
            local common platform(`platform') page(`page') csv(`csv') pause(`=cond(`pause' == 0, 0, max(`pause', 3))') keyfile(`"`keyfile'"')
        }
        if "`platform'" == "courtlistener" {
            local first https://www.courtlistener.com/api/rest/v4/search/?type=o&order_by=dateFiled%20desc&q=`enc'
            if "`day1'" != "" local first `first'&filed_after=`day1'
            if "`day2'" != "" local first `first'&filed_before=`day2'
            local spec items=results;id=cluster_id;author=judge;date=dateFiled;title=caseName;text=opinions.snippet
            local spec `spec';url=https://www.courtlistener.com{absolute_url};party=court;next=next;language==en
            local paging link
            local service courtlistener
        }
        _gly_doc_pages, first(`"`first'"') kind(map.`platform') spec(`"`spec'"') paging(`paging') param(`param') ///
            start(`start') limit(`limit') n(`n') service(`service') `common'
        local n = r(n)
    }
    return scalar requests = `n'
end

* Page after page from one address. paging: none; link (next is the address of the following page, after param());
* token (next goes into the parameter param()); number (param() counts up from start()); offset (param() is the
* number of posts so far).
program define _gly_doc_pages, rclass
    syntax, FIRST(string) KIND(string) SPEC(string) PAGing(string) LIMit(integer) N(integer) PLATform(string) ///
        PAGE(string) CSV(string) PAUse(real) [PARAM(string) START(string) SERVICE(string) KEYFile(string)]
    if "`paging'" == "offset" local first_url `"`first'&`param'=0"'
    else if "`paging'" == "number" local first_url `"`first'&`param'=`start'"'
    else local first_url : copy local first
    local url : copy local first_url
    local total 0
    local raw 0
    local appending 0
    local at = cond("`start'" == "", "0", "`start'")
    while 1 {
        _gly_doc_page, url(`"`url'"') kind(`kind') server(`"`spec'"') append(`appending') n(`++n') ///
            platform(`platform') page(`page') csv(`csv') pause(`pause') service(`service') keyfile(`"`keyfile'"')
        * rows that are new: a page that only repeats what is there ends the collection
        local got = r(new)
        local raw = `raw' + r(N)
        local next `"`r(next)'"'
        local appending 1
        local total = `total' + `got'
        if `total' >= `limit' global GLY_CUT 1
        if !`got' | `total' >= `limit' | "`paging'" == "none" | `n' >= 500 continue, break
        if "`paging'" == "link" {
            if `"`next'"' == "" continue, break
            local url `"`param'`next'"'
        }
        if "`paging'" == "token" {
            if `"`next'"' == "" continue, break
            mata: st_local("enc", _gly_urlencode(st_local("next")))
            local base = subinstr(`"`first'"', "&`param'=%2A", "", 1)
            local url `"`base'&`param'=`enc'"'
        }
        if "`paging'" == "number" {
            if inlist(`"`next'"', "false") continue, break
            local ++at
            local url `"`first'&`param'=`at'"'
        }
        if "`paging'" == "offset" local url `"`first'&`param'=`raw'"'
    }
    return scalar n = `n'
end

* Collections that are files: ParlaMint and the UN General Debate corpus in a folder, the BIS speeches as a download.
program define _gly_doc_files, rclass
    syntax, PLATform(string) CSV(string) YEAR(integer) LIMit(integer) [FOLder(string) SINce(string) UNTil(string)]
    local requests 0
    tempname f
    frame create `f'
    frame `f' {
        if "`platform'" == "centralbanks" {
            tempfile zip
            local dir `"`c(tmpdir)'/gly_bis_`year'"'
            capture mkdir `"`dir'"'
            local url https://www.bis.org/pages/download-central-bankers-speeches/speeches-`year'.zip
            if `"$GLY_MOCK"' != "" local url `"$GLY_MOCK/speeches.zip"'
            capture copy `"`url'"' `"`zip'.zip"', replace
            if _rc {
                display as error "the speeches of `year' could not be downloaded from bis.org"
                exit 677
            }
            local requests 1
            local back `"`c(pwd)'"'
            quietly cd `"`dir'"'
            capture noisily unzipfile `"`zip'.zip"', replace
            local rc = _rc
            quietly cd `"`back'"'
            if `rc' exit `rc'
            local files : dir `"`dir'"' files "*.csv"
            local one : word 1 of `files'
            quietly import delimited using `"`dir'/`one'"', clear varnames(1) bindquote(strict) maxquotedrows(unlimited) ///
                encoding(utf-8) stringcols(_all)
            erase `"`dir'/`one'"'
            quietly generate str platform = "centralbanks"
            quietly generate str id = url
            quietly generate str name = ""
            quietly replace title = title
            quietly generate str party = ""
            quietly replace date = substr(date, 1, 10)
            quietly generate str language = "en"
        }
        else {
            if `"`folder'"' == "" {
                display as error "folder() is the folder that holds the collection"
                exit 198
            }
            clear
            foreach v in platform id author name date text party title language url {
                quietly generate strL `v' = ""
            }
            mata: _gly_doc_folder(st_local("folder"), st_local("platform"))
            if !_N {
                display as error "no files of this collection in `folder' (see help gleanly)"
                exit 601
            }
        }
        if "`since'" != "" quietly drop if date(date, "YMD") < `since'
        if "`until'" != "" quietly drop if date(date, "YMD") > `until'
        gsort -date id
        if _N > `limit' quietly keep in 1/`limit'
        foreach v in replyto likes reposts replies repost rating {
            quietly generate str `v' = ""
        }
        quietly replace repost = "0"
        foreach v in id author name text url party title {
            quietly replace `v' = subinstr(`v', char(34), char(31), .)
        }
        order platform id author name date text replyto url likes reposts replies language repost rating party title
        keep platform id author name date text replyto url likes reposts replies language repost rating party title
        quietly export delimited using `"`csv'"', replace quote
    }
    return scalar requests = `requests'
end

version 17.0
mata:
// the newest n of a list of ids that start with a prefix, within the dates asked for (the date ends or follows the id)
void _gly_doc_pick(string scalar name, string scalar prefix, real scalar n, string scalar since, string scalar until,
    real scalar today)
{
    string rowvector all
    string colvector kept
    real scalar i, day

    all = tokens(st_local(name))
    kept = J(0, 1, "")
    for (i = 1; i <= cols(all); i++) {
        if (substr(all[i], 1, strlen(prefix)) != prefix) continue
        day = date(substr(all[i], strlen(prefix) + 1, 10), "YMD")
        if (day != . & prefix != "refs-") {
            if (today != . & day > today) continue
            if (since != "") if (day < strtoreal(since)) continue
            if (until != "") if (day > strtoreal(until)) continue
        }
        kept = kept \ all[i]
    }
    if (rows(kept)) {
        kept = sort(kept, -1)
        kept = kept[|1 \ min((n, rows(kept)))|]
    }
    st_local(name, rows(kept) ? invtokens(kept') : "")
}

real scalar _gly_contains(string scalar path, string scalar what)
{
    real scalar fh
    string scalar piece

    fh = fopen(path, "r")
    piece = fread(fh, 100000)
    fclose(fh)
    return(piece != J(0, 0, "") ? strpos(piece, what) > 0 : 0)
}

string scalar _gly_roman(real scalar n)
{
    string rowvector ones, tens

    ones = ("", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX")
    tens = ("", "X", "XX", "XXX", "XL", "L")
    return(tens[floor(n / 10) + 1] + ones[mod(n, 10) + 1])
}

// the number of a company in the list of the SEC: {"cik_str":320193,"ticker":"AAPL",...
string scalar _gly_cik(string scalar path, string scalar ticker)
{
    real scalar fh, at
    string scalar all, piece, before, q

    fh = fopen(path, "r")
    all = ""
    while ((piece = fread(fh, 1000000)) != J(0, 0, "")) all = all + piece
    fclose(fh)
    q = char(34)
    at = strpos(all, q + "ticker" + q + ":" + q + ticker + q)
    if (!at) return("")
    before = substr(all, max((1, at - 60)), min((60, at - 1)))
    at = strrpos(before, q + "cik_str" + q + ":")
    if (!at) return("")
    before = substr(before, at + 10, .)
    return(substr(before, 1, strpos(before, ",") - 1))
}

void _gly_doc_lines(string scalar path, real scalar most)
{
    string colvector x
    real scalar i, n

    x = fileexists(path) ? cat(path) : J(0, 1, "")
    x = select(x, x :!= "")
    n = min((rows(x), most))
    for (i = 1; i <= n; i++) st_local("line" + strofreal(i), x[i])
    st_local("lines", strofreal(n))
}

// the episodes of a podcast that have a transcript: its address, and id|date|title|address of the episode
void _gly_doc_episodes(string scalar csv, real scalar most)
{
    string scalar frame, old
    string colvector id, date, title, url, link
    real scalar i, n

    frame = st_tempname()
    old = st_framecurrent()
    stata("frame create " + frame)
    st_framecurrent(frame)
    stata("quietly import delimited using " + char(96) + char(34) + csv + char(34) + char(39) +
        ", clear varnames(1) bindquote(strict) maxquotedrows(unlimited) encoding(utf-8) stringcols(_all)")
    n = 0
    if (st_nobs()) {
        id = st_sdata(., "id")
        date = st_sdata(., "date")
        title = st_sdata(., "title")
        url = st_sdata(., "url")
        link = st_sdata(., "text")
    }
    st_framecurrent(old)
    for (i = 1; i <= rows(link) & n < most; i++) {
        if (substr(link[i], 1, 4) != "http") continue
        n++
        st_local("link" + strofreal(n), subinstr(tokens(link[i])[1], ";", ""))
        st_local("about" + strofreal(n), subinstr(id[i], "|", " ") + "|" + date[i] + "|" +
            subinstr(subinstr(title[i], "|", " "), char(31), "'") + "|" + url[i])
    }
    st_local("episodes", strofreal(n))
    stata("frame drop " + frame)
}

string scalar _gly_readfile(string scalar path)
{
    real scalar fh
    string scalar all, piece

    fh = fopen(path, "r")
    all = ""
    while ((piece = fread(fh, 1000000)) != J(0, 0, "")) all = all + piece
    fclose(fh)
    if (substr(all, 1, 3) == char((239, 187, 191))) all = substr(all, 4, .)
    return(all)
}

void _gly_doc_row(string rowvector values)
{
    st_addobs(1)
    st_sstore(st_nobs(), ("platform", "id", "author", "name", "date", "text", "party", "title", "language", "url"), values)
}

// UN General Debate: files named COUNTRY_session_year.txt, one speech each
// ParlaMint: files ParlaMint-XX_date-...txt (id, tab, speech) with their ...-meta.tsv
void _gly_doc_folder(string scalar folder, string scalar platform)
{
    string colvector files, dirs, lines, meta
    string rowvector head, cells, parts
    string scalar path, base, key, lang
    transmorphic A
    real scalar i, j, c, at

    files = dir(folder, "files", "*.txt", 1)
    dirs = dir(folder, "dirs", "*", 1)
    for (i = 1; i <= rows(dirs); i++) {
        if (platform == "parlamint" & regexm(dirs[i], "/[0-9][0-9][0-9][0-9]$") == 0) {
            // a corpus keeps its files in one folder per year, sometimes a level down
            files = files \ dir(dirs[i], "files", "*.txt", 1)
        }
        else files = files \ dir(dirs[i], "files", "*.txt", 1)
    }
    if (rows(files)) files = uniqrows(files)
    for (i = 1; i <= rows(files); i++) {
        path = files[i]
        base = pathrmsuffix(pathbasename(path))
        if (platform == "ungd") {
            if (!regexm(base, "^([A-Z][A-Z][A-Z]?)_([0-9]+)_([0-9][0-9][0-9][0-9])$")) continue
            _gly_doc_row(("ungd", base, regexs(1), "", regexs(3) + "-09-01", _gly_readfile(path), "",
                "session " + regexs(2), "en", ""))
            continue
        }
        if (substr(base, 1, 9) != "ParlaMint" | !fileexists(pathrmsuffix(path) + "-meta.tsv")) continue
        meta = cat(pathrmsuffix(path) + "-meta.tsv")
        if (rows(meta) < 2) continue
        head = _gly_tabs(meta[1])
        A = asarray_create()
        for (j = 2; j <= rows(meta); j++) {
            cells = _gly_tabs(meta[j])
            at = _gly_column(head, "ID")
            if (at & at <= cols(cells)) asarray(A, cells[at], meta[j])
        }
        lines = cat(path)
        for (j = 1; j <= rows(lines); j++) {
            c = strpos(lines[j], char(9))
            if (!c) continue
            key = substr(lines[j], 1, c - 1)
            cells = asarray_contains(A, key) ? _gly_tabs(asarray(A, key)) : J(1, cols(head), "")
            lang = _gly_cell(head, cells, "Lang")
            _gly_doc_row(("parlamint", key, _gly_cell(head, cells, "Speaker_name"), _gly_cell(head, cells, "Speaker_role"),
                _gly_cell(head, cells, "Date"), substr(lines[j], c + 1, .), _gly_cell(head, cells, "Speaker_party"),
                _gly_cell(head, cells, "Title"), lang, ""))
        }
    }
}

// the cells of a line between tabs, empty ones kept
string rowvector _gly_tabs(string scalar line)
{
    string rowvector out
    string scalar rest
    real scalar at

    out = J(1, 0, "")
    rest = line
    while (at = strpos(rest, char(9))) {
        out = out, substr(rest, 1, at - 1)
        rest = substr(rest, at + 1, .)
    }
    return((out, rest))
}

real scalar _gly_column(string rowvector head, string scalar name)
{
    real scalar i

    for (i = 1; i <= cols(head); i++) if (head[i] == name) return(i)
    return(0)
}

string scalar _gly_cell(string rowvector head, string rowvector cells, string scalar name)
{
    real scalar at

    at = _gly_column(head, name)
    return(at & at <= cols(cells) ? (cells[at] == "-" ? "" : cells[at]) : "")
}

// what curl is told: the address, the answer's file, and the key where its service wants it
// where the answer to an address is kept; the address never holds a key
string scalar _gly_cache(string scalar what)
{
    return(st_global("GLY_CACHE") + "/" + strofreal(hash1(what), "%12.0f") + "_" + strofreal(strlen(what)))
}

void _gly_curlfile(string scalar cfg, string scalar url, string scalar dest, string scalar service, string scalar key)
{
    string scalar q, address, header, agent, body, bs
    string rowvector home
    real scalar fh, ok, i

    q = char(34)
    bs = char(92)
    address = url
    header = ""
    agent = "gleanly (Stata; research)"
    body = ""
    if (strpos(key, q) | strpos(key, char(10))) _error("the key is not one line of text")
    if (service == "datagov") home = ("https://api.govinfo.gov/", "https://api.regulations.gov/")
    else if (service == "manifesto") home = "https://manifesto-project.wzb.eu/"
    else if (service == "courtlistener") home = "https://www.courtlistener.com/"
    else if (service == "github") home = "https://api.github.com/"
    else if (service == "openalex") home = "https://api.openalex.org/"
    else if (service == "mediacloud") home = "https://search.mediacloud.org/"
    else if (service == "sec") home = ("https://data.sec.gov/", "https://www.sec.gov/")
    else home = "https://"
    // a key goes to the service it belongs to and nowhere else (this computer is accepted, for tests)
    ok = substr(url, 1, 17) == "http://127.0.0.1:"
    for (i = 1; i <= cols(home); i++) if (substr(url, 1, strlen(home[i])) == home[i]) ok = 1
    if (!ok) _error("the " + service + " key is only sent to " + home[1])
    if (service == "datagov" | service == "manifesto") address = address + (strpos(address, "?") ? "&" : "?") + "api_key=" + key
    if (service == "openalex") address = address + (strpos(address, "?") ? "&" : "?") + "api_key=" + key
    if (service == "courtlistener" | service == "mediacloud") header = "Authorization: Token " + key
    if (service == "github") header = "Authorization: Bearer " + key
    if (service == "sec") agent = "gleanly " + key
    if (service == "web") body = st_global("GLY_POST")

    fh = fopen(cfg, "rw")
    fput(fh, "url = " + q + address + q)
    // forward slashes: curl reads a backslash in a quoted value as an escape (Windows)
    fput(fh, "output = " + q + subinstr(dest, char(92), "/") + q)
    fput(fh, "silent")
    fput(fh, "fail")
    fput(fh, "compressed")
    fput(fh, "globoff")
    fput(fh, "max-time = 90")
    fput(fh, "user-agent = " + q + agent + q)
    fput(fh, "header = " + q + "Accept: application/json" + q)
    if (header != "") fput(fh, "header = " + q + header + q)
    if (body != "") {
        fput(fh, "header = " + q + "Content-Type: application/json" + q)
        body = subinstr(subinstr(body, bs, bs + bs), q, bs + q)
        fput(fh, "data = " + q + body + q)
    }
    fclose(fh)
}
end

* Hansard names the party only the first time a member speaks in a debate. Carry it to the member's other
* contributions, and ask the Members service about those never labelled: the party they belonged to on that day.
program define _gly_hansard_parties, rclass
    syntax, WHO(string) PAGE(string) N(integer) PAUse(real) [KEYFile(string)]
    return scalar n = `n'
    capture confirm file `"`who'"'
    if _rc | !_N exit
    tempfile members
    tempname w h
    frame create `w'
    frame `w' {
        quietly import delimited using `"`who'"', clear varnames(1) case(preserve) encoding(utf-8) bindquote(strict) stringcols(_all)
        keep id author
        rename author member
        quietly replace member = "" if member == "0"
        quietly bysort id (member): keep if _n == _N
        quietly save `"`members'"'
    }
    tempvar order labelled need
    generate long `order' = _n
    quietly merge m:1 id using `"`members'"', keep(master match) nogenerate
    generate byte `labelled' = party != ""
    gsort member -`labelled' `order'
    quietly by member: replace party = party[1] if party == "" & member != ""
    sort `order'
    quietly levelsof member if party == "" & member != "", local(ask) clean
    if "`ask'" != "" display as text "looking up the party of " as result `: word count `ask'' as text " members, one request each"
    local lost 0
    foreach m of local ask {
        tempfile answer
        capture _gly_doc_page, url("https://members-api.parliament.uk/api/Members/History?ids=`m'") kind(map.hansard) ///
            server("items=value.partyHistory;id=startDate;date=startDate;party=party.abbreviation") append(0) n(`++n') ///
            platform(hansard) page(`"`page'"') csv(`"`answer'"') pause(`pause') keyfile(`"`keyfile'"')
        if _rc {
            local ++lost
            continue
        }
        generate byte `need' = party == "" & member == "`m'"
        capture frame drop `h'
        frame create `h'
        frame `h' {
            quietly import delimited using `"`answer'"', clear varnames(1) case(preserve) encoding(utf-8) bindquote(strict) stringcols(_all)
            sort date
            local rows = _N
            forvalues k = 1/`rows' {
                local start`k' = date(substr(date[`k'], 1, 10), "YMD")
                local party`k' = party[`k']
            }
        }
        if !`rows' local ++lost
        forvalues k = 1/`rows' {
            quietly replace party = "`party`k''" if `need' & (`k' == 1 | dofc(date) >= `start`k'')
        }
        drop `need'
    }
    if `lost' display as text "(the party of " `lost' " members could not be looked up)"
    drop member `labelled' `order'
    return scalar n = `n'
end
