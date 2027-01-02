*! version 1.1.2  02jan2027  gleanly: collect posts, comments, reviews, speeches, news and documents from public sources into Stata
* Copyright (C) 2026 Thomas Grund. GPL-3 or later; see COPYING.exception.
program define gleanly, rclass
    version 17.0
    gettoken sub rest : 0, parse(" ,")
    local sub = lower(`"`sub'"')
    if inlist(`"`sub'"', "", "version") {
        display as text "gleanly version " as result "1.1.2" as text " (02jan2027)"
        if `"`sub'"' == "" display as text "see {help gleanly}"
        return local version "1.1.2"
        return local date "28dec2026"
        exit
    }
    if inlist(`"`sub'"', "read", "update") {
        _gly_again `sub' `rest'
        return add
        exit
    }
    if `"`sub'"' == "status" {
        _gly_status `rest'
        exit
    }
    if `"`sub'"' == "lookup" {
        preserve
        _gly_lookupcmd `rest'
        return add
        exit
    }
    if inlist(`"`sub'"', "instance", "login", "logout", "config", "attributes", "setkey") {
        _gly_`sub' `rest'
        return add
        exit
    }
    * used by the tests
    if inlist(`"`sub'"', "_jobread", "_pace", "_ensure", "_cfgperm") {
        _gly`sub' `rest'
        return add
        exit
    }
    if `"`sub'"' == "news" {
        _gly_news `rest'
        exit
    }
    if `"`sub'"' == "report" {
        _gly_report `rest'
        exit
    }
    if `"`sub'"' == "keys" {
        _gly_keys `rest'
        exit
    }
    _gly_get `sub' `rest'
    return add
end

* one collection
program define _gly_get, rclass
    gettoken platform 0 : 0, parse(" ,")
    local platform = lower(`"`platform'"')
    foreach pair in hn:hackernews ep:europarl eu:europarl us:congress ch:switzerland at:austria no:norway fi:finland ca:canada ///
        uk:hansard se:riksdag de:bundestag {
        gettoken short long : pair, parse(":")
        if "`platform'" == "`short'" local platform = substr("`long'", 2, .)
    }
    local social bluesky mastodon hackernews lemmy youtube github stackexchange wikipedia
    local other steam bundestag hansard riksdag manifold europarl congress canada austria switzerland norway finland parlamint regulations federalregister ungd manifesto centralbanks petitions gdelt rss openalex crossref arxiv pubmed discourse podcast sec courtlistener gutenberg web globalvoices govuk mediacloud
    if !`: list platform in social' & !`: list platform in other' {
        if inlist("`platform'", "guardian", "tmdb", "appstore", "polymarket", "nyt") {
            display as error "{p 0 0 2}gleanly no longer offers `platform': see {bf:gleanly news}.{p_end}"
            exit 198
        }
        display as error "{p 0 0 2}gleanly: `platform' is neither a subcommand nor a source. The sources are: `social' `other'. See {help gleanly}.{p_end}"
        exit 198
    }
    syntax [, ACCount(string) AUThor(string) THRead(string) SEArch(string) HASHtag(string) PUBlic FRONTpage LOCal HOMe TIMEline ///
        FOLLOWErs(string) FOLLOWIng(string) REPOSTERs(string) LIKers(string) QUOtes(string) FINDaccounts(string) ///
        LISTMembers(string) LISTPosts(string) PACKMembers(string) FEED(string) COMMunity(string) REPOSITory(string) ///
        HISTory(string) PRODuct(string) LATest PARty(string) COMPany(string) FOLDer(string) ///
        SITting(integer 0) SERVer(string) TITLEabstract SITE(string) TOKen LOGin LIMit(integer -1) MAXtime(real 0) PAUSe(real 1) ///
        SINCe(string) UNTil(string) NOTEXt PSEUdonymize SEED(integer 20261221) MAPping(string) REPosts SAVing(string) ///
        RESume UPDate NORATElimit NOLOAD LOAD APPend CLEAR LANGuage(string) SITTings(integer 1) ///
        TERm(integer 21) HOUse(string) KEYFile(string) FORM(string) YEAR(integer 0) VERSion(string) BOOK(string) URL(string) FILE(string)]

    * ---- what can go together
    if "`saving'" == "" & "`resume'`update'`noload'" != "" {
        display as error "resume, update and noload go with saving()"
        exit 198
    }
    if "`append'" != "" & "`noload'`pseudonymize'" != "" {
        display as error "append cannot be combined with noload or pseudonymize"
        exit 198
    }
    if "`noload'" == "" {
        if "`append'" != "" {
            if c(k) {
                capture confirm variable platform author text
                if _rc {
                    display as error "append adds to data collected with gleanly, which these data are not"
                    exit 111
                }
            }
        }
        else if c(changed) & "`clear'" == "" {
            display as error "no; data in memory would be lost (use the option clear, or append)"
            exit 4
        }
    }

    global GLY_T0 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
    _gly_alive `platform' "started; a line follows for each step"

    * ---- who reads it
    local reader = cond(`: list platform in social', "social", "other")
    if "`platform'" == "wikipedia" & `"`thread'"' != "" local reader other
    if "`platform'" == "wikipedia" & `"`history'"' != "" {
        if `"`thread'"' != "" {
            display as error "say thread() (the talk page) or history() (the revisions), not both"
            exit 198
        }
        local thread : copy local history
        local history
        local reader social
    }
    local keep
    if "`append'" != "" & c(k) {
        tempfile keep
        quietly save `"`keep'"', emptyok
    }

    if "`reader'" == "social" {
        if `"`repository'"' != "" {
            local community : copy local repository
            local repository
        }
        if "`platform'" == "stackexchange" & `"`site'"' != "" local server `"`site'"'
        if "`login'" != "" local token token
        if "`platform'" == "mastodon" & "`server'" == "" & ("`token'`home'`timeline'" != "") {
            _gly_key mastodon_server, keyfile(`"`keyfile'"')
            local server `"`r(value)'"'
        }
        foreach o in product latest party company folder history house form version book url file {
            if `"``o''"' != "" {
                display as error "`o'`=cond(inlist("`o'", "latest"), "", "()")' does not apply to `platform'"
                exit 198
            }
        }
        if `limit' == -1 local limit = cond(`"`thread'"' != "", 1000000, 100)
        // keyfile() holds for this command only: a GLY_CONFIG set before it stays
        local oldconfig `"$GLY_CONFIG"'
        if `"`keyfile'"' != "" global GLY_CONFIG `"`keyfile'"'
        local folder `"`saving'"'
        if `"`saving'"' == "" {
            tempfile t
            local folder `"`t'_job"'
        }
        local args saving(`"`folder'"') limit(`limit') maxtime(`maxtime') pause(`pause') server(`server') since(`since') until(`until')
        foreach o in account author thread search hashtag followers following reposters likers quotes findaccounts listmembers listposts packmembers feed community {
            if `"``o''"' != "" local args `"`args' `o'(`"``o''"')"'
        }
        global GLY_TEMP = cond(`"`saving'"' == "", "1", "")
        capture noisily _gly_collect `platform' , `args' `public' `frontpage' `local' `home' `timeline' `token' `resume' `update' `noratelimit' `notext'
        local rc = _rc
        global GLY_CONFIG : copy local oldconfig
        global GLY_TEMP
        local n 0
        local collected
        if !`rc' {
            local collected = r(n)
            local n = r(n)
            local pages = r(pages)
            local state "`r(state)'"
        }
        local pagefiles
        capture local pagefiles : dir `"`folder'/pages"' files "*.dta"
        if `rc' & !(`rc' == 677 & `"`pagefiles'"' != "") {
            if `"`saving'"' == "" _gly_erase `"`folder'"'
            exit `rc'
        }
        if `rc' display as error "(the collection stopped early; what had arrived is kept)"
        if "`noload'" == "" {
            if `"`pagefiles'"' == "" {
                if `"`saving'"' == "" _gly_erase `"`folder'"'
                if "`append'" == "" {
                    display as error "no posts found"
                    exit 2000
                }
                local n 0
            }
            else {
                quietly _gly_read `"`folder'"', clear
                _gly_shape
                if `"`saving'"' == "" _gly_erase `"`folder'"'
                if "`reposts'" == "" & `"`thread'"' == "" {
                    capture confirm variable repost
                    if !_rc {
                        quietly count if repost == 1
                        if r(N) display as text "(" r(N) " reposts left out: add {bf:reposts} to keep them)"
                        quietly drop if repost == 1
                    }
                }
                local n = _N
            }
        }
    }
    else {
        foreach o in author followers following reposters likers quotes findaccounts listmembers listposts packmembers timeline token noratelimit {
            if `"``o''"' != "" {
                display as error "`o' does not apply to `platform'"
                exit 198
            }
        }
        if `maxtime' {
            display as error "maxtime() does not apply to `platform'"
            exit 198
        }
        local args limit(`limit') pause(`pause') sitting(`sitting') sittings(`sittings') term(`term') year(`year')
        foreach o in account thread search hashtag feed community repository history product party company server site since until language house keyfile form version book url file {
            if `"``o''"' != "" local args `"`args' `o'(`"``o''"')"'
        }
        if `"`folder'"' != "" local args `"`args' folder(`"`folder'"')"'
        global GLY_CACHE
        local complete 0
        if `"`saving'"' != "" {
            local answers : copy local saving
            local answers `"`answers'/answers"'
            local pending
            capture local pending : dir `"`answers'"' files "*"
            capture confirm file `"`saving'/job.txt"'
            local hasjob = !_rc
            * a finished collection that limit() had cut short is carried on by asking again with a higher limit()
            if `hasjob' & `"`pending'"' == "" & "`resume'" != "" & `limit' != -1 {
                _gly_hadlimit `"`saving'"'
                if `limit' > r(had) {
                    display as text "(asking again with the higher limit; what is kept stays)"
                    local update update
                    local resume
                }
            }
            if `hasjob' & `"`pending'"' == "" & "`resume'" != "" local complete 1
            else if `"`pending'"' != "" & "`resume'`update'" == "" {
                display as error `"`saving' holds a collection that was not finished: add resume, or choose another folder"'
                exit 110
            }
            else if `hasjob' & `"`pending'"' == "" & "`update'" == "" {
                display as error `"`saving' already holds a collection: add update to add what is new, or choose another folder"'
                exit 110
            }
            * an update asks again
            if "`update'" != "" _gly_forget `"`answers'"'
        }
        if `complete' {
            display as text `"(the collection in `saving' is complete; nothing to resume)"'
            if "`noload'" == "" quietly use `"`saving'/posts.dta"', clear
            local pages 0
            local state done
            local n = _N
            local folder `"`saving'"'
        }
        else {
        if `"`saving'"' != "" {
            capture mkdir `"`saving'"'
            capture mkdir `"`answers'"'
            global GLY_CACHE `"`answers'"'
        }
        if "`noload'" != "" preserve
        capture noisily _gly_docs `platform', `args' `public' `frontpage' `local' `home' `latest' `login' `titleabstract'
        local rc = _rc
        local cut 0
        local asked
        if !`rc' {
            local cut = r(cut)
            local asked = r(limit)
        }
        global GLY_CACHE
        if `rc' {
            if `"`saving'"' != "" {
                local pending : dir `"`answers'"' files "*"
                if `"`pending'"' != "" display as text `"(what had arrived is kept in `saving': run the same command with {bf:resume})"'
                else capture rmdir `"`answers'"'
            }
            exit `rc'
        }
        local pages = r(requests)
        if "`reposts'" == "" & `"`thread'"' == "" quietly drop if repost == 1
        local state done
        if "`cut'" == "1" & `"`thread'"' == "" local state limit
        if "`notext'" != "" quietly replace text = ""
        if "`notext'" != "" capture quietly replace title = ""
        _gly_tidy
        local n = _N
        local folder `"`saving'"'
        if `"`saving'"' != "" {
            _gly_docjob `"`saving'"', platform(`platform') command(`"`platform' `0'"') limit(`asked') `update' `resume'
            _gly_forget `"`answers'"'
        }
        if "`noload'" != "" restore
        }
    }

    * ---- into the data
    local added `n'
    if "`noload'" == "" {
        if "`append'" != "" & "`keep'" != "" {
            if `n' {
                tempfile fresh
                quietly save `"`fresh'"'
                quietly use `"`keep'"', clear
                local before = _N
                quietly append using `"`fresh'"'
                _gly_unique
                local added = _N - `before'
            }
            else quietly use `"`keep'"', clear
        }
        if "`pseudonymize'" != "" _gly_pseudonymize, seed(`seed') mapping(`"`mapping'"')
        quietly compress
        display as text "gleanly: " as result `n' as text " from `platform'" _continue
        if "`append'" != "" display as text "; " as result `added' as text " new" _continue
        display as text "; " as result _N as text cond(_N == 1, " row", " rows") " in the data"
        return scalar N = _N
    }
    else display as text "gleanly: kept in " as result `"`saving'"' as text `"; load with {stata gleanly read "`saving'", clear:gleanly read}"'
    * n: what was collected, shared copies of other posts included; N: the rows now in the data
    if "`collected'" == "" local collected `n'
    return scalar n = `collected'
    return scalar posts = `collected'
    if "`followers'`following'`reposters'`likers'`findaccounts'`listmembers'`packmembers'" != "" return scalar accounts = `collected'
    return scalar added = `added'
    if "`pages'" != "" {
        return scalar pages = `pages'
        return scalar requests = `pages'
    }
    if "`state'" == "limit" & "`reader'" != "social" {
        if `asked' < 1000000 display as text "(stopped at limit(`asked'): there may be more; raise limit() to get them)"
    }
    return local state "`state'"
    return local platform "`platform'"
    if `"`saving'"' != "" return local folder `"`saving'"'
end

* the same columns under the same names, whatever the source
program define _gly_shape
    capture confirm variable post_id
    if !_rc {
        rename (post_id account created reply_to_post reply_to_account n_likes n_reposts n_replies n_quotes post_url display_name lang) ///
            (id author date replyto replyto_author likes reposts replies quotes url name language)
        rename (repost_of_post repost_of_account quote_of_post quote_of_account account_id) ///
            (repost_of repost_of_author quote_of quote_of_author author_id)
        capture drop reply_to_account_id
        quietly generate byte repost = repost_of != ""
        quietly generate double rating = .
        quietly generate str1 party = ""
        quietly generate str1 category = ""
        capture confirm variable title
        if _rc quietly generate str1 title = ""
        * the headline is known for the post that opens a thread: pass it on to the comments below it
        _gly_titles
        order platform id author name date text replyto url likes reposts replies language repost rating party title category ///
            replyto_author repost_of repost_of_author quote_of quote_of_author mentions hashtags urls quotes author_id
    }
    else {
        * accounts: followers of an account, the accounts it follows, members of a list
        rename (account created bio posts profile_url account_id) (author date text statuses url author_id)
        order platform author name date text followers following statuses url urls author_id from to target
        label variable date "account made (UTC)"
        exit
    }
    _gly_tidy
end

program define _gly_tidy
    label variable platform "source"
    label variable author "who wrote it"
    label variable date "posted (UTC)"
    label variable text "text"
    format date %tcCCYY-NN-DD_HH:MM:SS
    capture label variable repost "shared by the account, written by someone else"
    capture label variable rating "rating given with a review"
    capture label variable party "party or group of the speaker"
    capture label variable category "what the source groups by (not a party)"
    capture label variable title "what it is about: film, market, debate, review title"
end

* comments of a GitHub issue carry no headline of their own: take that of the issue they answer
program define _gly_titles
    capture confirm string variable replyto
    if _rc exit
    quietly count if title == "" & replyto != ""
    if !r(N) exit
    quietly count if title != ""
    if !r(N) exit
    tempfile heads
    tempvar row
    quietly generate long `row' = _n
    preserve
    quietly keep if title != "" & id != ""
    quietly keep id title
    capture quietly duplicates drop id, force
    quietly rename (id title) (replyto __head)
    quietly save `"`heads'"'
    restore
    quietly merge m:1 replyto using `"`heads'"', keep(1 3) nogenerate
    quietly replace title = __head if title == ""
    quietly drop __head
    sort `row'
end

* one row for each post (or account), the first one seen
program define _gly_unique
    tempvar order key
    quietly generate long `order' = _n
    quietly generate strL `key' = ""
    capture confirm variable id
    if !_rc quietly replace `key' = id
    capture confirm variable author_id
    if !_rc quietly replace `key' = author + "/" + author_id if `key' == ""
    capture confirm variable target
    if !_rc quietly replace `key' = `key' + "/" + target if target != ""
    quietly bysort platform `key' (`order'): keep if _n == 1
    sort `order'
    drop `order' `key'
end

program define _gly_erase
    args folder
    foreach sub in pages "" {
        local files
        capture local files : dir `"`folder'/`sub'"' files "*", respectcase
        foreach f of local files {
            capture erase `"`folder'/`sub'/`f'"'
        }
        capture rmdir `"`folder'/`sub'"'
    }
end

* the answers kept for resume are not needed once a collection is complete
program define _gly_forget
    args folder
    local files
    capture local files : dir `"`folder'"' files "*"
    foreach f of local files {
        capture erase `"`folder'/`f'"'
    }
    capture rmdir `"`folder'"'
end

* the job folder of a source that is not a social network: the command, and the data
program define _gly_docjob
    syntax anything(name=folder), PLATform(string) COMMAND(string) [UPDate RESume LIMit(string)]
    local folder `folder'
    capture mkdir `"`folder'"'
    capture confirm file `"`folder'/job.txt"'
    if !_rc & "`update'`resume'" == "" {
        display as error `"`folder' already holds a collection: add update to add what is new, or choose another folder"'
        exit 110
    }
    preserve
    if "`update'" != "" {
        capture confirm file `"`folder'/posts.dta"'
        if !_rc {
            tempfile fresh
            quietly save `"`fresh'"'
            quietly use `"`folder'/posts.dta"', clear
            * a web page that could not be read before is tried again
            if "`platform'" == "web" quietly drop if problem != ""
            quietly append using `"`fresh'"'
            _gly_unique
        }
    }
    quietly save `"`folder'/posts.dta"', replace
    tempname f
    quietly file open `f' using `"`folder'/job.txt"', write text replace
    file write `f' "platform=`platform'" _n
    file write `f' `"command=`command'"' _n
    file write `f' "kind=documents" _n
    file write `f' "state=done" _n
    file write `f' "limit=`limit'" _n
    file write `f' "updated=`c(current_date)' `c(current_time)'" _n
    file write `f' "gleanly=1.1.2" _n
    file close `f'
end

* gleanly read folder, gleanly update folder
program define _gly_again, rclass
    gettoken sub 0 : 0
    syntax anything(name=folder id="folder" everything) [, CLEAR APPend NOTEXt PSEUdonymize SEED(integer 20261221) MAPping(string) REPosts LIMit(integer 1000) MAXtime(real 0) PAUSe(real 1) NORATElimit NOLOAD KEYFile(string)]
    local folder `folder'
    local folder = regexr(subinstr(`"`folder'"', "\", "/", .), "/+$", "")
    capture confirm file `"`folder'/job.txt"'
    if _rc {
        display as error `"no collection in `folder'"'
        exit 601
    }
    _gly_jobread `"`folder'/job.txt"'
    local kind "`r(kind)'"
    local platform "`r(platform)'"
    local command `"`r(command)'"'
    if "`sub'" == "update" {
        local oldconfig `"$GLY_CONFIG"'
        if `"`keyfile'"' != "" global GLY_CONFIG `"`keyfile'"'
        if "`kind'" == "documents" {
            gettoken word command : command, parse(" ,")
            if !strpos(`"`command'"', "update") local command `"`command' update"'
            capture noisily _gly_get `word' `command' noload
        }
        else capture noisily _gly_update `"`folder'"', limit(`limit') maxtime(`maxtime') pause(`pause') `noratelimit'
        local rc = _rc
        global GLY_CONFIG : copy local oldconfig
        if `rc' exit `rc'
        return add
        exit
    }
    if c(changed) & "`clear'" == "" {
        display as error "no; data in memory would be lost (use the option clear)"
        exit 4
    }
    if "`kind'" == "documents" {
        quietly use `"`folder'/posts.dta"', clear
        if "`notext'" != "" quietly replace text = ""
        if "`notext'" != "" capture quietly replace title = ""
    }
    else {
        quietly _gly_read `"`folder'"', clear `notext'
        _gly_shape
        if "`reposts'" == "" {
            capture confirm variable repost
            _gly_jobread `"`folder'/job.txt"'
            if !strpos(`"`r(query)'"', "thread:") capture quietly drop if repost == 1
        }
    }
    if "`pseudonymize'" != "" _gly_pseudonymize, seed(`seed') mapping(`"`mapping'"')
    display as text "gleanly: " as result _N as text " rows from `platform'"
    return scalar N = _N
    return scalar n = _N
    capture confirm variable target
    if !_rc return scalar accounts = _N
    else return scalar posts = _N
    return local platform "`platform'"
    return local folder `"`folder'"'
end

* ---- the keys file
program define _gly_cfgpath, rclass
    local p `"$GLY_CONFIG"'
    if `"`p'"' == "" local p : environment GLEANLY_CONFIG
    if `"`p'"' == "" {
        local h : environment `=cond("`c(os)'" == "Windows", "USERPROFILE", "HOME")'
        local p `"`h'/.gleanly/keys.txt"'
    }
    local p = subinstr(`"`p'"', "\", "/", .)
    return local path `"`p'"'
end

* gleanly keys: make the file if it is not there, open it, and say by name what is filled in
program define _gly_keys
    syntax [, KEYFile(string) NOEDit]
    if `"`keyfile'"' != "" global GLY_CONFIG `"`keyfile'"'
    capture noisily {
        _gly_config init
        if "`noedit'" == "" _gly_config edit
        _gly_config show
    }
    local rc = _rc
    if `"`keyfile'"' != "" global GLY_CONFIG
    exit `rc'
end


* ---- the address of a page, and the fetch (the global GLY_MOCK makes the fetch read saved files, for the tests)
program _gly_urlenc, rclass
	args s
	local s = subinstr(`"`s'"', "%", "%25", .)
	local s = subinstr(`"`s'"', " ", "%20", .)
	local s = subinstr(`"`s'"', ":", "%3A", .)
	local s = subinstr(`"`s'"', "+", "%2B", .)
	local s = subinstr(`"`s'"', "/", "%2F", .)
	local s = subinstr(`"`s'"', "#", "%23", .)
	local s = subinstr(`"`s'"', "?", "%3F", .)
	local s = subinstr(`"`s'"', "&", "%26", .)
	local s = subinstr(`"`s'"', "=", "%3D", .)
	local s = subinstr(`"`s'"', "|", "%7C", .)
	return local enc `"`s'"'
end

program _gly_fetch, rclass
	args url dest n platform token hdr
	if `"$GLY_MOCK"' != "" {
		global GLY_LAST`n' : copy local url
		capture copy `"$GLY_MOCK/`platform'_`n'.json"' `"`dest'"', replace
		local rc = _rc
		if `"`hdr'"' != "" capture copy `"$GLY_MOCK/`platform'_`n'.hdr"' `"`hdr'"', replace
		return scalar rc = `rc'
		exit
	}
	local rc = 0
	forvalues try = 1/4 {
		// a request with a token or with the headers wanted goes through curl; a plain one through Stata's copy
		// (Wikipedia asks for a descriptive user agent, which only curl can send; a key is sent as a header, not in the address)
		if `"`token'"' == "" & `"`hdr'"' == "" & !inlist("`platform'", "wikipedia", "github", "stackexchange") capture copy `"`url'"' `"`dest'"', replace
		else if substr(`"`token'"', 1, 4) == "key:" {
			capture _gly_http, url(`"`url'"') dest(`"`dest'"') apikey(`"`=substr(`"`token'"', 5, .)'"') hdr(`"`hdr'"')
		}
		else {
			capture _gly_http, url(`"`url'"') dest(`"`dest'"') token(`"`token'"') hdr(`"`hdr'"')
		}
		local rc = _rc
		if `rc' == 0 continue, break
		// the platform does not answer, or says "too many requests": wait longer each time
		if `try' < 4 {
			_gly_alive `platform' "no answer yet; waiting `=5 * 4^(`try' - 1)' s, then attempt `=`try' + 1' of 4"
			sleep `=5000 * 4^(`try' - 1)'
		}
	}
	return scalar rc = `rc'
end

program _gly_collect, rclass
	version 17.0
	gettoken platform 0 : 0
	syntax , SAVing(string) [ACCount(string) AUThor(string) THREad(string) SEArch(string) HASHtag(string) PUBlic FRONTpage LOCal FOLLOWErs(string) FOLLOWIng(string) REPOSTers(string) LIKers(string) QUOtes(string) FINDaccounts(string) LISTMembers(string) LISTPosts(string) PACKMembers(string) FEED(string) COMMunity(string) HOMe TIMEline SERVer(string) TOKen LIMit(integer 1000) MAXtime(real 0) PAUSe(real 1) RESume CLEAR NOTEXt SINCe(string) UNTil(string) UPDate NORATElimit LOAD]
	// load: read the result into memory when done (the folder is written all the same)
	if "`load'" != "" & "`clear'" == "" & (c(N) > 0 | c(k) > 0) {
		di as err "{p 0 0 2}load replaces the data in memory. Add {bf:clear} if that is what you want.{p_end}"
		exit 4
	}
	// the same idea has the same name on every platform: account() (also author()), home (also timeline)
	if `"`account'"' != "" & `"`author'"' != "" {
		di as err "account() and author() are the same option: use one."
		exit 198
	}
	if `"`author'"' != "" local account `"`author'"'
	if "`timeline'" != "" local home home
	// what is collected: exactly one of these
	local what ""
	local value ""
	local nw = 0
	foreach w in account thread search hashtag public frontpage followers following reposters likers quotes findaccounts listmembers listposts packmembers feed community home {
		if `"``w''"' != "" {
			local ++nw
			local what "`w'"
			local value `"``w''"'
		}
	}
	if `nw' != 1 {
		if "`platform'" == "bluesky" di as err "{p 0 0 2}gleanly bluesky needs one of account(handle), thread(post), hashtag(tag), search(words), followers(handle), following(handle), reposters(post), likers(post), quotes(post), findaccounts(words), listmembers(list), listposts(list), packmembers(pack), feed(feed) or home. See {help gleanly##options:help gleanly}.{p_end}"
		else if "`platform'" == "mastodon" di as err "{p 0 0 2}gleanly mastodon needs one of account(name), thread(status), hashtag(tag), public, followers(name), following(name), reposters(status), likers(status), findaccounts(words) or home. See {help gleanly##options:help gleanly}.{p_end}"
		else {
			if "`platform'" == "hackernews" local needs "account(name), thread(link), search(words) or frontpage"
			if "`platform'" == "lemmy" local needs "account(name), thread(link), community(name), search(words) or public"
			if "`platform'" == "wikipedia" local needs "account(user), thread(page) or history(page)"
			if "`platform'" == "youtube" local needs "thread(video)"
			if "`platform'" == "github" local needs "repository(owner/name) or thread(link)"
			if "`platform'" == "stackexchange" local needs "search(words) or thread(question)"
			di as err "{p 0 0 2}gleanly `platform' needs exactly one of `needs'. See {help gleanly##options:help gleanly}.{p_end}"
		}
		exit 198
	}
	if "`platform'" != "wikipedia" & inlist("`what'", "account", "hashtag", "community", "repository", "followers", "following") {
		if strpos(strtrim(`"`value'"'), " ") {
			di as err "give one `what'() at a time. For several, collect each and join them with append."
			exit 198
		}
	}
	if "`update'" != "" & "`resume'" != "" {
		di as err "update and resume are different: resume continues a stopped job, update fetches what is new since the last collection."
		exit 198
	}
	local isosince ""
	local isountil ""
	if `"`since'"' != "" {
		_gly_isodate `"`since'"' since
		local isosince "`r(iso)'"
	}
	if `"`until'"' != "" {
		_gly_isodate `"`until'"' until
		local isountil "`r(iso)'"
	}
	if "`isosince'" != "" & "`isountil'" != "" & "`isosince'" > "`isountil'" {
		di as err "since() is later than until()."
		exit 198
	}
	if "`platform'" == "bluesky" {
		if "`what'" == "frontpage" {
			di as err "frontpage belongs to gleanly hackernews."
			exit 198
		}
		if "`server'`public'`local'`token'" != "" {
			di as err "server(), public, local and token belong to gleanly mastodon. (Bluesky has no servers; its login is {bf:gleanly login bluesky}.)"
			exit 198
		}
		if inlist("`what'", "search", "hashtag", "home") _gly_ensure bluesky
		if inlist("`what'", "search", "hashtag", "home") & `"$GLY_BSKY_JWT"' == "" {
			di as err "{p 0 0 2}`what' on Bluesky needs your login. Put your handle and an app password into the credentials file (type {bf:gleanly keys}); the login then happens by itself (see {help gleanly##login:Logins and keys}).{p_end}"
			exit 198
		}
	}
	else if "`platform'" == "mastodon" {
		if "`community'" != "" {
			di as err "community() belongs to gleanly lemmy."
			exit 198
		}
		if inlist("`what'", "search", "quotes", "listmembers", "listposts", "packmembers", "feed") {
			di as err "`what'() is available on Bluesky only. On Mastodon use account(), thread(), hashtag(), public, followers(), following(), reposters(), likers(), findaccounts() or home."
			exit 198
		}
		if "`local'" != "" & "`what'" != "public" {
			di as err "local belongs to public."
			exit 198
		}
		if "`what'" == "frontpage" {
			di as err "frontpage belongs to gleanly hackernews."
			exit 198
		}
		if "`what'" == "home" local token token
		if "`token'" != "" _gly_ensure mastodon
		if "`token'" != "" & `"$GLY_KEY_MASTODON"' == "" {
			di as err "{p 0 0 2}The token of your Mastodon account is not set. Make one in your account (Preferences, Development, New application; read access is enough) and put it into the keys file (type {bf:gleanly keys}). It is sent only to the server of the request.{p_end}"
			exit 198
		}
		// links and names that show the server make server() unnecessary
		_gly_mastoref `"`value'"' `what' "`server'"
		local server "`r(server)'"
		local value `"`r(value)'"'
		if "`server'" == "" {
			di as err "gleanly mastodon needs server(host), for example server(mastodon.social), unless a link or a name like user@mastodon.social shows it."
			exit 198
		}
	}
	else {
		// Hacker News, Lemmy, Wikipedia, YouTube
		if "`token'" != "" {
			di as err "token belongs to gleanly mastodon."
			exit 198
		}
		if "`platform'" == "hackernews" local avail "account thread search frontpage"
		if "`platform'" == "lemmy" local avail "account thread community public search"
		if "`platform'" == "wikipedia" local avail "account thread"
		if "`platform'" == "youtube" local avail "thread"
		if "`platform'" == "github" local avail "thread community"
		if "`platform'" == "stackexchange" local avail "thread search"
		local ok : list what in avail
		if !`ok' {
			di as err "{p 0 0 2}`what'() is not available on `platform'. There: `avail'. See {help gleanly##options:help gleanly}.{p_end}"
			exit 198
		}
		if "`local'" != "" & !("`what'" == "public" & "`platform'" == "lemmy") {
			di as err "local belongs to public (Mastodon and Lemmy)."
			exit 198
		}
		if inlist("`platform'", "hackernews", "youtube", "github") & "`server'" != "" {
			di as err "server() does not apply to `platform'."
			exit 198
		}
		if "`platform'" == "youtube" _gly_ensure youtube
		// GitHub works without a login (60 requests an hour); a token raises that to 5000
		if "`platform'" == "github" capture _gly_ensure github
		// Stack Exchange: an app key (free, from stackapps.com) raises the daily quota; it is not a secret and goes into the address
		if "`platform'" == "stackexchange" capture _gly_ensure stackexchange
		if "`platform'" == "youtube" & `"${GLY_KEY_YOUTUBE}"' == "" {
			di as err "{p 0 0 2}YouTube needs your own API key (Google Cloud, YouTube Data API v3). Put it into the keys file (type {bf:gleanly keys}). It is sent to Google as a header.{p_end}"
			exit 198
		}
		_gly_otherref `"`value'"' `platform' `what' "`server'"
		local server "`r(server)'"
		local value `"`r(value)'"'
		if "`platform'" == "github" & ("`what'" == "community" & !regexm(`"`value'"', "^[^/ #]+/[^/ #]+$")) {
			di as err "gleanly github community() needs a repository as owner/repo, for example community(torvalds/linux), or the address of one."
			exit 198
		}
		if "`platform'" == "github" & ("`what'" == "thread" & !regexm(`"`value'"', "^[^/ #]+/[^/ #]+#[0-9]+$")) {
			di as err "gleanly github thread() needs an issue or pull request as owner/repo#number or its address."
			exit 198
		}
		if "`platform'" == "stackexchange" & "`what'" == "thread" & !regexm(`"`value'"', "^[0-9]+$") {
			di as err "gleanly stackexchange thread() needs the number of a question (or the address of one); to look for questions use search()."
			exit 198
		}
		if "`platform'" == "lemmy" & "`server'" == "" {
			di as err "gleanly lemmy needs server(host), for example server(lemmy.world), unless a link or a name like user@lemmy.world shows it."
			exit 198
		}
	}
	if `limit' < 1 | `pause' < 0 | `maxtime' < 0 {
		di as err "limit() must be 1 or more; pause() and maxtime() cannot be negative."
		exit 198
	}
	// the job folder
	local dir = subinstr(`"`saving'"', "\", "/", .)
	local dir = regexr(`"`dir'"', "/+$", "")
	capture mkdir `"`dir'"'
	capture mkdir `"`dir'/pages"'
	local jobfile `"`dir'/job.txt"'
	local mode = cond("`platform'" == "bluesky", 1, cond("`platform'" == "hackernews", 4, cond("`platform'" == "lemmy", 5, cond("`platform'" == "wikipedia", 6, cond("`platform'" == "youtube", 7, cond("`platform'" == "github", 8, cond("`platform'" == "stackexchange", 9, cond(inlist("`what'", "followers", "following", "reposters", "likers", "findaccounts"), 3, 2))))))))
	local kind = cond(inlist("`what'", "followers", "following", "reposters", "likers", "findaccounts", "listmembers", "packmembers"), "accounts", "posts")
	local unit = cond("`kind'" == "accounts", "accounts", "posts")
	if "`kind'" == "accounts" & "`isosince'`isountil'" != "" {
		di as err "since() and until() select posts by their time; accounts (followers, following, lists) have no post time. Use them with posts."
		exit 198
	}
	local idvar = cond("`kind'" == "accounts", "account_id", "post_id")
	local optdesc "limit=`limit' pause=`pause'`=cond("`notext'" != "", " notext", "")'`=cond("`isosince'" != "", " since=`isosince'", "")'`=cond("`isountil'" != "", " until=`isountil'", "")'`=cond("`noratelimit'" != "", " noratelimit", "")'"
	local updflags "`=cond(inlist("`what'", "public", "home", "frontpage"), "`what'", "`what'(`value')")' `=cond("`local'" != "", "local", "")' `=cond("`token'" != "", "token", "")' `=cond("`server'" != "", "server(`server')", "")' `=cond("`notext'" != "", "notext", "")' `=cond("`isosince'" != "", "since(`isosince')", "")'"
	local query "`what': `value'"
	if "`what'" == "public" local query "public timeline`=cond("`local'" != "", " (local)", "")'"
	if "`what'" == "home" local query "home timeline"
	if "`what'" == "frontpage" local query "front page"
	local cursor ""
	local pages = 0
	local nposts = 0
	local firstrun "`c(current_date)' `c(current_time)'"
	capture confirm file `"`jobfile'"'
	if _rc == 0 {
		if "`resume'" == "" & "`update'" == "" {
			di as err `"{p 0 0 2}`dir' already holds a job. Use {bf:resume} to continue it, {bf:update} to fetch what is new, or choose another folder.{p_end}"'
			exit 110
		}
		_gly_jobread `"`jobfile'"'
		if "`r(platform)'" != "`platform'" | `"`r(query)'"' != `"`query'"' | "`r(server)'" != "`server'" {
			di as err `"{p 0 0 2}The job in `dir' is a different collection (`r(platform)' `r(query)'). Use another folder.{p_end}"'
			exit 198
		}
		local cursor `"`r(cursor)'"'
		local pages = r(pages)
		local nposts = r(posts)
		// the last page was cut at limit(): resume takes it again, whole
		if "`resume'" != "" & "`r(part)'" != "" {
			local --pages
			local nposts = `nposts' - `r(part)'
		}
		if `"`r(firstrun)'"' != "" local firstrun `"`r(firstrun)'"'
		if "`update'" != "" local cursor ""
		if "`r(state)'" == "done" & "`update'" == "" {
			di as txt `"(the job in `dir' is complete: `nposts' `unit'; nothing to resume)"'
			return scalar n = `nposts'
			return scalar `unit' = `nposts'
			exit
		}
	}
	else if "`resume'`update'" != "" {
		di as err `"no job in `dir' to `resume'`update'."'
		exit 601
	}

	// the data in memory stay as they are; every page is parsed into memory and saved as its own file
	preserve
	// update: the ids of what the folder already holds, to tell what is new
	tempfile known
	local nold = 0
	local upd0 = 0
	if "`update'" != "" {
		local upd0 = `pages'
		local ofiles : dir `"`dir'/pages"' files "*.dta"
		quietly clear
		quietly gen str244 `idvar' = ""
		foreach fl of local ofiles {
			quietly append using `"`dir'/pages/`fl'"', keep(`idvar')
		}
		quietly duplicates drop `idvar', force
		quietly drop if `idvar' == ""
		quietly rename `idvar' __kid
		local nold = _N
		quietly save `"`known'"'
		quietly clear
	}
	local early = ("`kind'" == "posts" & "`what'" != "thread") | ("`kind'" == "posts" & inlist("`platform'", "youtube", "wikipedia"))
	local started = clock("`c(current_date)' `c(current_time)'", "DMY hms")
	local state "running"
	local newposts = 0
	local fail = 0
	// Stack Exchange asks clients to slow down when it says so (field backoff); that field is not read, so never go faster than one request in two seconds
	if "`platform'" == "stackexchange" & `pause' < 2 & `"$GLY_MOCK"' == "" local pause = 2
	local pagemax = ceil(`limit' / cond(`mode' == 1, 100, cond(`mode' == 3, 80, 40))) + 3
	// what is looked up before the first page: an account (its id, its handle), the author and address of a post, a list, a pack
	local aid ""
	local target ""
	local pref ""
	local actor ""
	if "`platform'" == "bluesky" {
		if inlist("`what'", "followers", "following", "reposters", "likers", "quotes") {
			// the account (for a post: its author) is looked up first: its handle for the ties, its DID for the address of a post
			local actor `"`value'"'
			local actor = regexr(regexr(`"`actor'"', "^@", ""), "^https?://bsky\.app/profile/", "")
			local actor = regexr(`"`actor'"', "/+$", "")
			local rkey ""
			if inlist("`what'", "reposters", "likers", "quotes") {
				if regexm(`"`value'"', "^https?://bsky\.app/profile/([^/]+)/post/([^/?#]+)") {
					local actor = regexs(1)
					local rkey = regexs(2)
				}
				else if regexm(`"`value'"', "^at://([^/]+)/[^/]+/([^/]+)$") {
					local actor = regexs(1)
					local rkey = regexs(2)
				}
				else {
					di as err "A post is given as a bsky.app link or an at:// address."
					exit 198
				}
			}
			_gly_lookup `"`actor'"', platform(bluesky) dest(`"`dir'/lookup.json"')
			if r(rc) {
				di as err `"{p 0 0 2}The account `actor' was not found on Bluesky.{p_end}"'
				exit 111
			}
			local target "`r(acct)'"
			if "`rkey'" != "" local pref "at://`r(id)'/app.bsky.feed.post/`rkey'"
			local actor "`r(id)'"
		}
		if inlist("`what'", "listmembers", "listposts", "packmembers", "feed") {
			local ckind = cond("`what'" == "feed", "feed", cond("`what'" == "packmembers", "starterpack", "list"))
			_gly_bskyuri `"`value'"' `ckind' `"`dir'/lookup.json"'
			local pref `"`r(uri)'"'
			if "`what'" == "packmembers" {
				// a starter pack is a list of accounts, named in the record of the pack
				_gly_urlenc `"`pref'"'
				local spurl "https://public.api.bsky.app/xrpc/app.bsky.graph.getStarterPack?starterPack=`r(enc)'"
				_gly_fetch `"`spurl'"' `"`dir'/starterpack.json"' starterpack bluesky "" ""
				if r(rc) {
					di as err "The starter pack was not found."
					exit 111
				}
				_gly_findlist `"`dir'/starterpack.json"'
				local pref `"`r(list)'"'
				if `"`pref'"' == "" {
					di as err "The starter pack has no list of accounts."
					exit 111
				}
			}
			local target `"`value'"'
		}
		if "`what'" == "account" local actor `"`value'"'
		if "`what'" == "account" {
			local actor = regexr(regexr(`"`actor'"', "^@", ""), "^https?://bsky\.app/profile/", "")
			local actor = regexr(`"`actor'"', "/+$", "")
		}
	}
	else if "`platform'" == "mastodon" {
		if inlist("`what'", "account", "followers", "following") {
			_gly_lookup `"`value'"', server(`server') dest(`"`dir'/lookup.json"') `token'
			if r(rc) {
				di as err `"{p 0 0 2}The account `value' was not found on `server' (or the server refuses the request). Use the name as it is written on that server, such as {bf:name} or {bf:name@other.example}, or its link.{p_end}"'
				exit 111
			}
			local aid "`r(id)'"
			local target "`r(acct)'"
		}
		if inlist("`what'", "reposters", "likers") {
			// the author of the status is the one the ties point to
			local tk ""
			if "`token'" != "" local tk `"$GLY_KEY_MASTODON"'
			_gly_fetch "https://`server'/api/v1/statuses/`value'" `"`dir'/lookup.json"' status mastodon `"`tk'"' ""
			local tk ""
			if r(rc) {
				di as err `"The status `value' was not found on `server' (or the server refuses the request)."'
				exit 111
			}
			capture _gly_parse, mode(2) file(`"`dir'/lookup.json"') maxrows(5)
			if _rc | _N != 1 {
				di as err `"The status `value' could not be read."'
				exit 111
			}
			local target `"`=account[1]'"'
		}
	}
	local n = `pages'
	local first = 1
	// the ids this run has had: a page that brings nothing new ends the collection, so that no service is asked for ever
	tempfile seen thispage
	quietly clear
	quietly generate str244 `idvar' = ""
	quietly save `"`seen'"'
	local seids
	local qurl
	// a thread is one or two requests, a timeline many pages
	while "`state'" == "running" {
		local ++n
		local url ""
		local asked_cursor `"`cursor'"'
		if "`platform'" == "bluesky" {
			local bsk "https://public.api.bsky.app/xrpc/app.bsky"
			local cur ""
			if `"`cursor'"' != "" {
				_gly_urlenc `"`cursor'"'
				local cur "&cursor=`r(enc)'"
			}
			if inlist("`what'", "followers", "following") {
				local ep = cond("`what'" == "followers", "graph.getFollowers", "graph.getFollows")
				local url "`bsk'.`ep'?actor=`actor'&limit=100`cur'"
			}
			else if inlist("`what'", "reposters", "likers", "quotes") {
				local ep = cond("`what'" == "reposters", "feed.getRepostedBy", cond("`what'" == "likers", "feed.getLikes", "feed.getQuotes"))
				_gly_urlenc `"`pref'"'
				local url "`bsk'.`ep'?uri=`r(enc)'&limit=100`cur'"
			}
			else if inlist("`what'", "listmembers", "listposts", "packmembers", "feed") {
				local ep = cond(inlist("`what'", "listmembers", "packmembers"), "graph.getList", cond("`what'" == "listposts", "feed.getListFeed", "feed.getFeed"))
				local par = cond("`what'" == "feed", "feed", "list")
				_gly_urlenc `"`pref'"'
				local url "`bsk'.`ep'?`par'=`r(enc)'&limit=100`cur'"
			}
			else if "`what'" == "home" {
				local url "https://bsky.social/xrpc/app.bsky.feed.getTimeline?limit=100`cur'"
			}
			else if "`what'" == "findaccounts" {
				_gly_urlenc `"`value'"'
				local url "`bsk'.actor.searchActors?q=`r(enc)'&limit=100`cur'"
			}
			else if inlist("`what'", "search", "hashtag") {
				// a hashtag is a search for the tag
				local sq `"`value'"'
				if "`what'" == "hashtag" local sq "#`=subinstr(`"`value'"', "#", "", .)'"
				_gly_urlenc `"`sq'"'
				local url "https://bsky.social/xrpc/app.bsky.feed.searchPosts?q=`r(enc)'&limit=100&sort=latest`cur'"
			}
			else if "`what'" == "account" {
				local url "`bsk'.feed.getAuthorFeed?actor=`actor'&limit=100&filter=posts_with_replies`cur'"
			}
			else {
				local uri `"`value'"'
				if regexm(`"`value'"', "^https?://bsky\.app/profile/([^/]+)/post/([^/?#]+)") {
					local who = regexs(1)
					local rkey = regexs(2)
					local uri "at://`who'/app.bsky.feed.post/`rkey'"
				}
				_gly_urlenc `"`uri'"'
				local url "`bsk'.feed.getPostThread?uri=`r(enc)'&depth=100&parentHeight=100"
			}
		}
		else if "`platform'" == "hackernews" {
			local pg = cond("`cursor'" == "", 0, real("`cursor'"))
			if "`what'" == "thread" local url "https://hn.algolia.com/api/v1/items/`value'"
			else if "`what'" == "frontpage" local url "https://hn.algolia.com/api/v1/search?tags=front_page&hitsPerPage=100&page=`pg'"
			else if "`what'" == "account" local url "https://hn.algolia.com/api/v1/search_by_date?tags=author_`value'&hitsPerPage=100&page=`pg'"
			else {
				_gly_urlenc `"`value'"'
				local url "https://hn.algolia.com/api/v1/search_by_date?query=`r(enc)'&tags=%28story%2Ccomment%29&typoTolerance=false&queryType=prefixNone&advancedSyntax=true&restrictSearchableAttributes=title%2Ccomment_text%2Cstory_text&hitsPerPage=100&page=`pg'"
			}
		}
		else if "`platform'" == "lemmy" {
			local api "https://`server'/api/v3"
			if "`what'" == "public" local url "`api'/post/list?type_=`=cond("`local'" != "", "Local", "All")'&sort=New&limit=50&page=`=`n' - `upd0''"
			else if "`what'" == "community" {
				_gly_urlenc `"`value'"'
				local url "`api'/post/list?community_name=`r(enc)'&sort=New&limit=50&page=`=`n' - `upd0''"
			}
			else if "`what'" == "search" {
				_gly_urlenc `"`value'"'
				local url "`api'/search?q=`r(enc)'&type_=Posts&sort=New&limit=50&page=`=`n' - `upd0''"
			}
			else if "`what'" == "account" {
				_gly_urlenc `"`value'"'
				local url "`api'/user?username=`r(enc)'&sort=New&limit=50&page=`=`n' - `upd0''"
			}
			else if `n' - `pages' == 1 local url "`api'/post?id=`value'"
			else local url "`api'/comment/list?post_id=`value'&type_=All&sort=Old&limit=50&page=`=`n' - `pages' - 1'"
		}
		else if "`platform'" == "wikipedia" {
			local wk "https://`server'/w/api.php?action=query&format=json&formatversion=2"
			_gly_urlenc `"`value'"'
			if "`what'" == "thread" local url "`wk'&prop=revisions&titles=`r(enc)'&rvprop=ids%7Cuser%7Cuserid%7Ctimestamp%7Ccomment&rvlimit=500"
			else local url "`wk'&list=usercontribs&ucuser=`r(enc)'&uclimit=500&ucprop=ids%7Ctitle%7Ctimestamp%7Ccomment"
			if `"`cursor'"' != "" {
				_gly_urlenc `"`cursor'"'
				local url "`url'&`=cond("`what'" == "thread", "rvcontinue", "uccontinue")'=`r(enc)'"
			}
		}
		else if "`platform'" == "github" {
			// a repository's issues and pull requests, newest first; or one issue and then its comments
			if "`what'" == "community" local url "https://api.github.com/repos/`value'/issues?state=all&per_page=100&sort=created&direction=desc&page=`=`n' - `upd0''"
			else {
				local ok = regexm("`value'", "^([^#]+)#([0-9]+)$")
				local ghr = regexs(1)
				local ghn = regexs(2)
				if `n' - `pages' == 1 local url "https://api.github.com/repos/`ghr'/issues/`ghn'"
				else local url "https://api.github.com/repos/`ghr'/issues/`ghn'/comments?per_page=100&page=`=`n' - `pages' - 1'"
			}
		}
		else if "`platform'" == "stackexchange" {
			local asked `"`cursor'"'
			local se "https://api.stackexchange.com/2.3"
			local sf "site=`server'&filter=withbody"
			if `"${GLY_KEY_STACKEXCHANGE}"' != "" local sf "`sf'&key=${GLY_KEY_STACKEXCHANGE}"
			if "`what'" == "search" {
				_gly_urlenc `"`value'"'
				local url "`se'/search/advanced?q=`r(enc)'&`sf'&pagesize=100&order=desc&sort=creation&page=`=`n' - `upd0''"
			}
			else if substr("`asked'", 1, 2) == "c_" {
				// the comments of the question and of its answers, at most 100 posts a request
				gettoken c asked_rest : asked, parse("_")
				gettoken c asked_rest : asked_rest, parse("_")
				gettoken chunk asked_rest : asked_rest, parse("_")
				gettoken c asked_rest : asked_rest, parse("_")
				local cpage `asked_rest'
				if "`seids'" == "" {
					// resumed here: the ids are in the pages kept
					local ofiles : dir `"`dir'/pages"' files "*.dta"
					quietly clear
					foreach fl of local ofiles {
						quietly append using `"`dir'/pages/`fl'"', keep(post_id)
					}
					forvalues i = 1/`=_N' {
						if inlist(substr(post_id[`i'], 1, 1), "q", "a") local seids `seids' `=substr(post_id[`i'], 2, .)'
					}
					local seids : list uniq seids
					quietly clear
				}
				local ids
				forvalues i = `=(`chunk' - 1) * 100 + 1'/`=`chunk' * 100' {
					local one : word `i' of `seids'
					if "`one'" != "" local ids = "`ids'" + cond("`ids'" == "", "", ";") + "`one'"
				}
				local url "`se'/posts/`ids'/comments?`sf'&pagesize=100&order=asc&sort=creation&page=`cpage'"
			}
			else if `n' - `pages' == 1 local url "`se'/questions/`value'?`sf'"
			else local url "`se'/questions/`value'/answers?`sf'&pagesize=100&order=asc&sort=creation&page=`=`n' - `pages' - 1'"
		}
		else if "`platform'" == "youtube" {
			local url "https://www.googleapis.com/youtube/v3/commentThreads?part=snippet%2Creplies&videoId=`value'&maxResults=100&order=time&textFormat=plainText"
			if `"`cursor'"' != "" local url "`url'&pageToken=`cursor'"
		}
		else {
			local mid ""
			if "`cursor'" != "" local mid "&max_id=`cursor'"
			if inlist("`what'", "account", "followers", "following") {
				local url "https://`server'/api/v1/accounts/`aid'/`=cond("`what'" == "account", "statuses", "`what'")'?limit=`=cond("`what'" == "account", 40, 80)'`mid'"
			}
			else if inlist("`what'", "reposters", "likers") {
				local url "https://`server'/api/v1/statuses/`value'/`=cond("`what'" == "reposters", "reblogged_by", "favourited_by")'?limit=80`mid'"
			}
			else if "`what'" == "home" {
				local url "https://`server'/api/v1/timelines/home?limit=40`mid'"
			}
			else if "`what'" == "findaccounts" {
				_gly_urlenc `"`value'"'
				local url "https://`server'/api/v1/accounts/search?q=`r(enc)'&limit=40"
			}
			else if "`what'" == "hashtag" {
				local url "https://`server'/api/v1/timelines/tag/`=subinstr(`"`value'"', "#", "", .)'?limit=40`mid'"
			}
			else if "`what'" == "public" {
				local url "https://`server'/api/v1/timelines/public?limit=40`=cond("`local'" != "", "&local=true", "")'`mid'"
			}
			else {
				// n = 1: the status itself, n = 2: its context (ancestors and descendants)
				local url "https://`server'/api/v1/statuses/`value'`=cond(`n' - `pages' == 2, "/context", "")'"
			}
		}
		local pagefile `"`dir'/pages/`=string(`n', "%05.0f")'.json"'
		if !`first' & `pause' > 0 sleep `=round(`pause' * 1000)'
		local first = 0
		local hdrfile ""
		if `mode' == 3 | "`noratelimit'" == "" {
			if `mode' != 3 & "`noratelimit'" == "" & `"$GLY_MOCK"' == "" {
				_gly_havecurl
				if r(curl) tempfile hdrfile
			}
			else tempfile hdrfile
		}
		local tok ""
		if "`platform'" == "bluesky" & inlist("`what'", "search", "hashtag", "home") local tok `"$GLY_BSKY_JWT"'
		if "`token'" != "" local tok `"$GLY_KEY_MASTODON"'
		if "`platform'" == "youtube" local tok "key:${GLY_KEY_YOUTUBE}"
		if "`platform'" == "github" local tok `"${GLY_KEY_GITHUB}"'
		// these two always go through curl: GitHub wants a user agent and an accept header, Stack Exchange answers compressed
		if inlist("`platform'", "github", "stackexchange") & "`hdrfile'" == "" & `"$GLY_MOCK"' == "" tempfile hdrfile
		_gly_fetch `"`url'"' `"`pagefile'"' `n' `platform' `"`tok'"' `"`hdrfile'"'
		local frc = r(rc)
		local tok ""
		if "`hdrfile'" != "" & "`noratelimit'" == "" {
			// the platform tells how many requests are left: wait before it refuses
			capture _gly_pace `"`hdrfile'"' `platform'
		}
		if `mode' == 3 & `frc' == 0 {
			// the next page of followers and following is named in the Link header, not in the data
			_gly_linknext `"`hdrfile'"'
			local nextcur "`r(max_id)'"
		}
		if `frc' != 0 {
			di as err `"{p 0 0 2}The request failed (Stata error r(`frc')): `url'. The platform may be down, may refuse requests of this kind, or the name may not exist. Wait and run the same command with {bf:resume}.{p_end}"'
			local state "stopped"
			local fail = 1
			continue, break
		}
		capture noisily _gly_parse, mode(`mode') file(`"`pagefile'"') maxrows(2000)
		if _rc {
			di as err `"the response of page `n' could not be read (see above); the raw file is `pagefile'"'
			local state "stopped"
			local fail = 1
			continue, break
		}
		local got = r(n)
		local rawgot = `got'
		local cursor `"`r(cursor)'"'
		local repeated = 0
		local sethread = ("`platform'" == "stackexchange" & "`what'" == "thread")
		if `sethread' & `got' > 0 {
			forvalues i = 1/`got' {
				if inlist(substr(post_id[`i'], 1, 1), "q", "a") local seids `seids' `=substr(post_id[`i'], 2, .)'
				if substr(post_id[`i'], 1, 1) == "q" & `"`qurl'"' == "" local qurl = post_url[`i']
			}
			local seids : list uniq seids
			// a comment says which post it is under, not whether that is the question or an answer
			quietly replace reply_to_post = cond(substr(reply_to_post, 2, .) == "`value'", "q", "a") + substr(reply_to_post, 2, .) if substr(post_id, 1, 1) == "c"
			if `"`qurl'"' != "" quietly replace post_url = `"`qurl'"' + "#comment" + substr(post_id, 2, .) + "_" + substr(reply_to_post, 2, .) if substr(post_id, 1, 1) == "c" & post_url == ""
		}
		if `got' > 0 {
			tempvar o had
			quietly generate long `o' = _n
			quietly bysort `idvar' (`o'): keep if _n == 1
			quietly merge m:1 `idvar' using `"`seen'"', keep(1 3) generate(`had')
			quietly drop if `had' == 3
			quietly drop `had'
			sort `o'
			drop `o'
			local got = _N
			if `got' == 0 local repeated = 1
			else {
				quietly save `"`thispage'"', replace
				quietly keep `idvar'
				quietly append using `"`seen'"'
				quietly save `"`seen'"', replace
				quietly use `"`thispage'"', clear
			}
			if `repeated' di as txt "  (the service sent nothing that was not already there)"
		}
		if `mode' == 3 local cursor "`nextcur'"
		// the account search of Mastodon gives one page and no way to the next
		if "`platform'" == "mastodon" & "`what'" == "findaccounts" local cursor ""
		// Lemmy is paged by number: go on while a page brings something
		if "`platform'" == "lemmy" local cursor = cond(`rawgot' > 0, "1", "")
		// GitHub is paged by number (the next page is in the Link header): a full page of 100 means there may be more.
		// One issue is followed by its comments; Stack Exchange: a question is followed by its answers
		if "`platform'" == "github" local cursor = cond(`rawgot' >= 100 | ("`what'" == "thread" & `n' - `pages' == 1), "1", "")
		if `sethread' {
			// the question, the pages of answers, then the pages of comments (100 posts to a chunk)
			local more = ("`cursor'" == "next" & !`repeated')
			if substr("`asked'", 1, 2) == "c_" {
				if `more' local cursor "c_`chunk'_`=`cpage' + 1'"
				else if `: word count `seids'' > `chunk' * 100 local cursor "c_`=`chunk' + 1'_1"
				else local cursor ""
			}
			else if `n' - `pages' == 1 | `more' local cursor "next"
			else local cursor "c_1_1"
		}
		local reached = 0
		local part ""
		if `got' > 0 & "`notext'" != "" {
			quietly replace text = ""
			quietly replace display_name = ""
			capture quietly replace title = ""
		}
		// the period: posts outside since() and until() are dropped; a page that reaches back before since() ends a newest-first collection
		if `got' > 0 & "`isosince'`isountil'" != "" {
			if "`isosince'" != "" {
				quietly count if substr(created, 1, 10) < "`isosince'"
				if r(N) > 0 local reached = 1
				quietly drop if substr(created, 1, 10) < "`isosince'"
			}
			if "`isountil'" != "" quietly drop if substr(created, 1, 10) > "`isountil'"
			local got = _N
		}
		// update: only what the folder does not hold yet; reaching what it holds ends a newest-first collection
		if `got' > 0 & "`update'" != "" {
			quietly gen str244 __kid = `idvar'
			quietly merge m:1 __kid using `"`known'"', keep(1 3) generate(__kn)
			quietly count if __kn == 3
			local nknown = r(N)
			quietly drop if __kn == 3
			quietly drop __kid __kn
			local got = _N
			if `nknown' > 0 & `early' local reached = 1
		}
		// limit(): of the last page only what still fits, except in the conversations that are collected whole
		local room = max(0, `limit' - (`nposts' - `nold' * ("`update'" != "")))
		if `got' > `room' & !("`what'" == "thread" & inlist("`platform'", "bluesky", "mastodon", "hackernews", "lemmy", "stackexchange")) {
			quietly keep in 1/`=max(`room', 1)'
			if `room' == 0 quietly drop in 1
			local got = _N
			local part `got'
		}
		if `got' > 0 {
			quietly save `"`dir'/pages/`=string(`n', "%05.0f")'.dta"', replace
			local newposts = `newposts' + `got'
		}
		local nposts = `nposts' + `got'
		local noun = cond("`kind'" == "accounts", "accounts", "posts")
		di as txt "  page " as res `n' as txt ": " as res `got' as txt " `noun', " as res `nposts' as txt " in all"
		// the end: no more posts, no cursor, the limit, the time; a thread is complete after its requests
		if "`what'" == "thread" & inlist("`platform'", "bluesky", "hackernews") local state "done"
		else if "`what'" == "thread" & "`platform'" == "mastodon" & `n' - `pages' >= 2 local state "done"
		else if !("`what'" == "thread" & "`platform'" == "mastodon") & ((`rawgot' == 0 & !`sethread') | "`cursor'" == "") local state "done"
		if "`state'" == "running" & `repeated' & !`sethread' local state "done"
		if "`state'" == "running" & `reached' & `early' local state "done"
		if "`state'" == "running" & (`nposts' - `nold' * ("`update'" != "")) >= `limit' & "`update'" != "" local state "limit"
		if "`state'" == "running" & `nposts' >= `limit' & "`update'" == "" local state "limit"
		if "`state'" == "running" & `maxtime' > 0 {
			local now = clock("`c(current_date)' `c(current_time)'", "DMY hms")
			if (`now' - `started') / 60000 >= `maxtime' local state "time"
		}
		if "`state'" == "running" & `n' - `pages' > `pagemax' + 1000 local state "limit"
		// a page that was cut is asked for again by resume: keep the cursor that led to it
		if "`part'" != "" {
			local state "limit"
			local cursor `"`asked_cursor'"'
		}
		// the state of the job is kept on disk after every page, so that a stopped job can be resumed
		_gly_jobwrite `"`jobfile'"', platform(`platform') query(`"`query'"') server(`server') cursor(`"`cursor'"') pages(`n') posts(`nposts') state(running) kind(`kind') what(`what') target(`target') options(`"`optdesc'"') updflags(`"`updflags'"') firstrun(`"`firstrun'"') part(`part')
	}
	local jobstate = cond("`state'" == "done", "done", "partial")
	_gly_jobwrite `"`jobfile'"', platform(`platform') query(`"`query'"') server(`server') cursor(`"`cursor'"') pages(`n') posts(`nposts') state(`jobstate') kind(`kind') what(`what') target(`target') options(`"`optdesc'"') updflags(`"`updflags'"') firstrun(`"`firstrun'"') part(`part')
	restore
	local why = cond("`state'" == "done", "everything the platform offers for this request", cond("`state'" == "limit", "limit(`limit') reached", cond("`state'" == "time", "maxtime(`maxtime') minutes reached", "stopped after an error")))
	local noun = cond("`kind'" == "accounts", "accounts", "posts")
	if "`update'" != "" local why = cond("`state'" == "done", "caught up with what the platform offers (or reached what the folder already held)", "`why'")
	if "$GLY_TEMP" == "" di as txt `"(gleanly `platform': `nposts' `noun' in `dir' (`newposts' new); `why'. Load them with {stata gleanly read `dir', clear:gleanly read `dir', clear})"'
	if "`jobstate'" == "partial" & `fail' == 0 {
		if "$GLY_TEMP" == "" di as txt "(to get more, run the same command again with {bf:resume} and a higher limit())"
		else if "`state'" == "limit" di as txt "(stopped at limit(`limit'): there may be more; raise limit() to get them)"
	}
	return scalar n = `nposts'
	return scalar `unit' = `nposts'
	return scalar pages = `n'
	return local folder `"`dir'"'
	return local state "`jobstate'"
	if "`load'" != "" & `nposts' > 0 {
		local nn = `nposts'
		local jst "`jobstate'"
		local fdir `"`dir'"'
		_gly_read `"`fdir'"', clear
		return scalar n = `nn'
		return scalar `unit' = `nn'
		return scalar pages = `n'
		return local folder `"`fdir'"'
		return local state "`jst'"
	}
	if `fail' exit 677
end

program _gly_jobwrite
	syntax anything(name=file), PLATform(string) QUERY(string) [SERVer(string) CURsor(string) PAGes(integer 0) POSts(integer 0) STATE(string) KIND(string) WHAT(string) TARGET(string) OPTions(string) UPDFlags(string) FIRSTrun(string) PART(string)]
	tempname fh
	quietly file open `fh' using `file', write text replace
	file write `fh' "platform=`platform'" _n
	file write `fh' `"query=`query'"' _n
	file write `fh' "server=`server'" _n
	file write `fh' `"cursor=`cursor'"' _n
	file write `fh' "pages=`pages'" _n
	file write `fh' "posts=`posts'" _n
	file write `fh' "state=`state'" _n
	file write `fh' "updated=`c(current_date)' `c(current_time)'" _n
	file write `fh' "kind=`kind'" _n
	file write `fh' "what=`what'" _n
	file write `fh' `"target=`target'"' _n
	file write `fh' `"options=`options'"' _n
	file write `fh' `"updflags=`updflags'"' _n
	file write `fh' `"firstrun=`firstrun'"' _n
	if "`part'" != "" file write `fh' "part=`part'" _n
	file write `fh' "gleanly=1.1.2" _n
	file close `fh'
end

program _gly_jobread, rclass
	args file
	tempname fh
	file open `fh' using `file', read text
	file read `fh' line
	while r(eof) == 0 {
		local p = strpos(`"`line'"', "=")
		if `p' > 0 {
			local k = substr(`"`line'"', 1, `p' - 1)
			local v = substr(`"`line'"', `p' + 1, .)
			if inlist("`k'", "pages", "posts") return scalar `k' = real("`v'")
			else return local `k' `"`v'"'
		}
		file read `fh' line
	}
	file close `fh'
end

program _gly_status
	args dir
	local dir = regexr(subinstr(`"`dir'"', "\", "/", .), "/+$", "")
	capture confirm file `"`dir'/job.txt"'
	if _rc {
		di as err `"no job in `dir'."'
		exit 601
	}
	_gly_jobread `"`dir'/job.txt"'
	di as txt "job in " as res `"`dir'"'
	di as txt "  platform " as res "`r(platform)'" as txt ", query " as res `"`r(query)'"' as txt cond("`r(server)'" != "", ", server `r(server)'", "")
	di as txt "  posts " as res r(posts) as txt " in " as res r(pages) as txt " pages, state " as res "`r(state)'" as txt ", updated `r(updated)'"
	if `"`r(firstrun)'"' != "" di as txt "  first collected `r(firstrun)'; options: `r(options)'"
	if `"`r(updflags)'"' != "" di as txt "  can be updated: {stata gleanly update `dir':gleanly update `dir'}"
end

program _gly_read, rclass
	version 17.0
	syntax anything(name=dir id="folder" everything) [, clear NOTEXt PSEudonymize SEED(integer 20261221) MAPping(string)]
	local dir `dir'
	local dir = regexr(subinstr(`"`dir'"', "\", "/", .), "/+$", "")
	local files : dir `"`dir'/pages"' files "*.dta"
	if `"`files'"' == "" {
		di as err `"no posts in `dir' (no page files). Collect first: gleanly bluesky or gleanly mastodon."'
		exit 601
	}
	if "`clear'" == "" & (c(N) > 0 | c(k) > 0) {
		di as err "no; data in memory would be lost (use the option clear)"
		exit 4
	}
	_gly_jobread `"`dir'/job.txt"'
	local platform "`r(platform)'"
	local server "`r(server)'"
	local kind "`r(kind)'"
	local what "`r(what)'"
	local target `"`r(target)'"'
	local query `"`r(query)'"'
	local files : list sort files
	quietly clear
	foreach fl of local files {
		quietly append using `"`dir'/pages/`fl'"'
	}
	if "`kind'" == "accounts" {
		quietly duplicates drop account_id, force
	}
	else quietly duplicates drop post_id, force
	// the time of the post
	quietly gen double __t = clock(substr(created, 1, 10) + " " + substr(created, 12, 8), "YMD hms")
	quietly drop created
	quietly rename __t created
	format created %tc
	label variable created "date and time of the post (UTC)"
	foreach v in n_replies n_reposts n_likes n_quotes {
		quietly gen double __x = real(`v')
		quietly drop `v'
		quietly rename __x `v'
	}
	if "`kind'" == "accounts" {
		// a table of accounts and the ties between them: followers of an account, or the accounts it follows
		label variable created "date and time the account was made (UTC)"
		quietly rename n_replies followers
		quietly rename n_reposts following
		quietly rename n_likes posts
		quietly rename text bio
		quietly rename display_name name
		quietly rename post_url profile_url
		quietly gen str244 target = `"`target'"'
		// followers, reposters and likers point to the account (or the author of the post); following starts at it
		quietly gen str244 from = cond("`what'" == "following", target, account)
		quietly gen str244 to = cond("`what'" == "following", account, target)
		if "`what'" == "likers" label variable created "date and time of the like (UTC)"
		local tp ""
		if inlist("`what'", "reposters", "likers") {
			quietly gen str244 target_post = substr(`"`query'"', strpos(`"`query'"', ": ") + 2, .)
			local tp target_post
		}
		if inlist("`what'", "findaccounts", "listmembers", "packmembers") {
			quietly replace from = ""
			quietly replace to = ""
		}
		quietly gen str10 platform = "`platform'"
		order from to account name created bio followers following posts urls profile_url account_id platform target `tp'
		keep from to account name created bio followers following posts urls profile_url account_id platform target `tp'
		sort created account_id
		if "`what'" == "findaccounts" di as txt `"(gleanly read: "' as res _N as txt `" accounts found on `platform' by searching for `target'`query' in `dir')"'
		else if inlist("`what'", "listmembers", "packmembers") di as txt `"(gleanly read: "' as res _N as txt `" accounts in the `what' `target' on `platform' in `dir')"'
		else di as txt `"(gleanly read: "' as res _N as txt " accounts that " as res "`what'" as txt " " as res `"`target'"' as txt `" on `platform' in `dir'; the ties are in {bf:from} and {bf:to})"'
		_gly_privacy, `notext' `=cond("`pseudonymize'" != "", "pseudo", "")' seed(`seed') mapping(`"`mapping'"')
		return scalar n = _N
		return scalar accounts = _N
		exit
	}
	// who is behind an id: the account of a reply, the accounts that are mentioned
	tempfile map
	preserve
	quietly keep account_id account
	quietly drop if account_id == "" | account == ""
	capture quietly duplicates drop account_id, force
	quietly rename account_id __key
	quietly rename account __handle
	quietly save `"`map'"'
	restore
	if _N > 0 {
		quietly gen long __row = _n
		quietly gen str244 __key = reply_to_account_id
		quietly merge m:1 __key using `"`map'"', keep(1 3) nogenerate
		quietly replace reply_to_account = __handle if reply_to_account == "" & __handle != ""
		quietly drop __key __handle
		quietly sort __row
		// mentions on Bluesky are DIDs: the handle where the account is known
		quietly count if strpos(mentions, "did:") > 0
		if r(N) > 0 {
			quietly split mentions, parse(" ") generate(__m)
			unab ms : __m*
			foreach m of local ms {
				quietly gen str244 __key = `m'
				quietly merge m:1 __key using `"`map'"', keep(1 3) nogenerate
				quietly replace `m' = __handle if strpos(`m', "did:") == 1 & __handle != ""
				quietly drop __key __handle
				quietly sort __row
			}
			quietly egen str2045 __mj = concat(__m*), punct(" ")
			quietly replace mentions = __mj
			quietly drop __m* __mj
		}
		quietly sort __row
		quietly drop __row
		// the account of the post that is answered, where that post is in the collection (Hacker News, Lemmy, YouTube, Wikipedia)
		quietly count if reply_to_post != "" & reply_to_account == ""
		if r(N) > 0 {
			tempfile pmap
			preserve
			quietly keep post_id account
			quietly drop if post_id == "" | account == ""
			capture quietly duplicates drop post_id, force
			quietly rename post_id __pk
			quietly rename account __pacc
			quietly save `"`pmap'"'
			restore
			quietly gen long __row2 = _n
			quietly gen str244 __pk = reply_to_post
			quietly merge m:1 __pk using `"`pmap'"', keep(1 3) nogenerate
			quietly replace reply_to_account = __pacc if reply_to_account == "" & __pacc != ""
			quietly drop __pk __pacc
			quietly sort __row2
			quietly drop __row2
		}
	}
	quietly gen str10 platform = "`platform'"
	order post_id account created text reply_to_post reply_to_account repost_of_post repost_of_account quote_of_post quote_of_account mentions hashtags urls lang n_replies n_reposts n_likes n_quotes post_url display_name platform account_id reply_to_account_id
	capture drop __page
	sort created post_id
	_gly_privacy, `notext' `=cond("`pseudonymize'" != "", "pseudo", "")' seed(`seed') mapping(`"`mapping'"')
	di as txt `"(gleanly read: "' as res _N as txt " posts from `platform' in `dir')"
	return scalar n = _N
	return scalar posts = _N
end

* ---- an HTTP request with a header and/or a body, through curl. The secret goes into a short-lived configuration file
* (readable by the owner only, deleted afterwards), never onto the command line, where other programs could see it.
program _gly_http
	syntax , URL(string) DEST(string) [TOKEN(string) POST(string) HDR(string) APIKEY(string)]
	// Windows: in a quoted value curl reads a backslash as an escape, so C:\Users\... must be written with slashes
	local dest = subinstr(`"`dest'"', char(92), "/", .)
	local hdr = subinstr(`"`hdr'"', char(92), "/", .)
	capture erase `"`dest'"'
	tempfile cfg
	local q = char(34)
	quietly file open fh using `"`cfg'"', write text replace
	file close fh
	if "`c(os)'" != "Windows" quietly shell chmod 600 "`cfg'"
	// appending keeps the permissions; replace would make a new file that others could read
	quietly file open fh using `"`cfg'"', write text append
	file write fh `"url = `q'`url'`q'"' _n
	file write fh `"output = `q'`dest'`q'"' _n
	file write fh "silent" _n "show-error" _n "fail" _n "compressed" _n "max-time = 90" _n
	if strpos(`"`url'"', "api.github.com") > 0 file write fh `"header = `q'Accept: application/vnd.github+json`q'"' _n
	// Wikimedia and others ask for contact details in the user agent: GLEANLY_CONTACT (for example an e-mail address or a project page) is added when set
	local ua "gleanly (Stata; research"
	local contact : environment GLEANLY_CONTACT
	if `"`contact'"' != "" local ua `"`ua'; `contact'"'
	file write fh `"user-agent = `q'`ua')`q'"' _n
	if `"`token'"' != "" file write fh `"header = `q'Authorization: Bearer `token'`q'"' _n
	if `"`apikey'"' != "" file write fh `"header = `q'x-goog-api-key: `apikey'`q'"' _n
	if `"`hdr'"' != "" file write fh `"dump-header = `q'`hdr'`q'"' _n
	if `"`post'"' != "" {
		local bs = char(92)
		local p = subinstr(`"`post'"', "`bs'", "`bs'`bs'", .)
		local p = subinstr(`"`p'"', char(34), "`bs'" + char(34), .)
		file write fh `"header = `q'Content-Type: application/json`q'"' _n
		file write fh `"data = `q'`p'`q'"' _n
	}
	file close fh
	local exe = cond("`c(os)'" == "Windows", "curl.exe", "curl")
	quietly shell `exe' -K "`cfg'"
	capture erase `"`cfg'"'
	capture confirm file `"`dest'"'
	if _rc exit 677
end

* ---- login and keys. Details are read from environment variables, not typed into a command, and kept for the session only.
program _gly_login
	syntax anything(name=platform) [, HANDLE(string) QUIet]
	local platform = lower(`"`platform'"')
	if "`platform'" != "bluesky" {
		di as err "login is available for bluesky; for other platforms use gleanly setkey."
		exit 198
	}
	if `"$GLY_MOCK"' != "" {
		tempfile resp
		copy `"$GLY_MOCK/bluesky_login.json"' `"`resp'"', replace
	}
	else {
		if `"`handle'"' == "" local handle : environment GLEANLY_BLUESKY_HANDLE
		if `"`handle'"' == "" {
			_gly_key bluesky_handle
			local handle `"`r(value)'"'
		}
		if `"`pw'"' == "" {
			_gly_key bluesky_app_password
			local pw `"`r(value)'"'
		}
		if `"`handle'"' == "" | `"`pw'"' == "" {
			di as err "{p 0 0 2}Put your handle and an app password into the credentials file (type {bf:gleanly keys}), or set the environment variables {bf:GLEANLY_BLUESKY_HANDLE} (your handle, such as name.bsky.social) and {bf:GLEANLY_BLUESKY_APP_PASSWORD} (an {it:app password}, made at bsky.app under Settings, Privacy and security, App passwords; never your main password) before you start Stata, then run {bf:gleanly login bluesky} again. The password is not typed into Stata, and not written to any file.{p_end}"
			exit 198
		}
		tempfile resp
		_gly_http, url("https://bsky.social/xrpc/com.atproto.server.createSession") dest(`"`resp'"') post(`"{"identifier":"`handle'","password":"`pw'"}"')
		local pw ""
		if _rc {
			di as err "The login failed. Check the handle and the app password (and that the app password is allowed to be used)."
			exit 677
		}
	}
	tempname fh
	file open `fh' using `"`resp'"', read text
	file read `fh' line
	local jwt ""
	while r(eof) == 0 & "`jwt'" == "" {
		if regexm(`"`line'"', `""accessJwt" *: *"([^"]+)""') local jwt = regexs(1)
		file read `fh' line
	}
	file close `fh'
	capture erase `"`resp'"'
	if "`jwt'" == "" {
		di as err "The login did not return a session."
		exit 677
	}
	global GLY_BSKY_JWT "`jwt'"
	global GLY_BSKY_T = clock("`c(current_date)' `c(current_time)'", "DMY hms")
	if "`quiet'" == "" di as txt "(logged in at Bluesky for this Stata session; the session ends after a few hours or with {bf:gleanly logout}; gleanly logs in again by itself when it needs to)"
end

* a key for this session only (typed, so it stays in the log): the keys file is the better place
program _gly_setkey
	syntax anything(name=name), KEY(string)
	local up = strupper(`"`name'"')
	global GLY_KEY_`up' `"`key'"'
	di as txt "(key for `name' kept for this Stata session)"
end

program _gly_logout
	global GLY_BSKY_JWT ""
	global GLY_BSKY_T ""
	di as txt "(Bluesky session removed from memory)"
end

* ---- one account of Mastodon, by name: its id (needed for followers, following and the posts of an account) and its figures
program _gly_lookup, rclass
	syntax anything(name=who), DEST(string) [SERVer(string) TOKen PLATform(string)]
	local who `who'
	local platform = cond("`platform'" == "", "mastodon", "`platform'")
	_gly_urlenc `"`who'"'
	if "`platform'" == "bluesky" local url "https://public.api.bsky.app/xrpc/app.bsky.actor.getProfile?actor=`r(enc)'"
	else local url "https://`server'/api/v1/accounts/lookup?acct=`r(enc)'"
	local tok ""
	if "`token'" != "" local tok `"$GLY_KEY_MASTODON"'
	_gly_fetch `"`url'"' `"`dest'"' lookup `platform' `"`tok'"' ""
	local fr = r(rc)
	local tok ""
	if `fr' {
		return scalar rc = 1
		exit
	}
	capture _gly_parse, mode(`=cond("`platform'" == "bluesky", 1, 3)') file(`"`dest'"') maxrows(5)
	if _rc | _N != 1 {
		return scalar rc = 1
		exit
	}
	return scalar rc = 0
	return local id `"`=account_id[1]'"'
	return local acct `"`=account[1]'"'
	return local name `"`=display_name[1]'"'
	return local created `"`=substr(created[1], 1, 10)'"'
	return scalar followers = real(n_replies[1])
	return scalar following = real(n_reposts[1])
	return scalar posts = real(n_likes[1])
end

program _gly_lookupcmd, rclass
	gettoken platform 0 : 0, parse(" ,")
	local platform = lower(`"`platform'"')
	if !inlist("`platform'", "bluesky", "mastodon") {
		di as err "gleanly lookup {it:platform} {it:name}: the platform is bluesky or mastodon, for example {bf:gleanly lookup mastodon user@mastodon.social}."
		exit 198
	}
	syntax anything(name=who) [, SERVer(string) TOKen]
	tempfile resp
	if "`platform'" == "bluesky" {
		if "`server'`token'" != "" {
			di as err "server() and token belong to gleanly mastodon."
			exit 198
		}
		local who = regexr(regexr(`"`who'"', "^@", ""), "^https?://bsky\.app/profile/", "")
		_gly_lookup `"`who'"', platform(bluesky) dest(`"`resp'"')
		local where "Bluesky"
	}
	else {
		if "`token'" != "" _gly_ensure mastodon
		if "`token'" != "" & `"$GLY_KEY_MASTODON"' == "" {
			di as err "The token of your Mastodon account is not set: see {help gleanly##login:Logins and keys}."
			exit 198
		}
		_gly_mastoref `"`who'"' account "`server'"
		local server "`r(server)'"
		local who `"`r(value)'"'
		if "`server'" == "" {
			di as err "gleanly lookup mastodon needs server(host), unless a link or a name like user@mastodon.social shows it."
			exit 198
		}
		_gly_lookup `"`who'"', server(`server') dest(`"`resp'"') `token'
		local where "`server'"
	}
	if r(rc) {
		di as err `"The account `who' was not found on `where' (or it refuses the request)."'
		exit 111
	}
	di as txt "account " as res `"`r(acct)'"' as txt " on `where': id " as res `"`r(id)'"' as txt cond(`"`r(name)'"' != "", `", name `r(name)'"', "")
	di as txt "  followers " as res r(followers) as txt ", following " as res r(following) as txt ", posts " as res r(posts) as txt ", account made " as res `"`r(created)'"'
	return add
end

* ---- a Mastodon reference: a link or a name shows the server; a status link gives its number
program _gly_mastoref, rclass
	args value what server
	local server = lower(regexr(regexr(`"`server'"', "^https?://", ""), "/.*$", ""))
	if inlist("`what'", "thread", "reposters", "likers") {
		// a link to a status, or its number
		if regexm(`"`value'"', "^https?://([^/]+)/.*/([0-9]+)/?([?#].*)?$") {
			if "`server'" == "" local server = lower(regexs(1))
			local value = regexs(2)
		}
	}
	else if inlist("`what'", "account", "followers", "following") {
		local ok = 0
		if regexm(`"`value'"', "^https?://([^/]+)/@([^/?#]+)") local ok = 1
		else if regexm(`"`value'"', "^https?://([^/]+)/users/([^/?#]+)") local ok = 1
		if `ok' {
			local h = lower(regexs(1))
			local u = regexs(2)
			if "`server'" == "" local server "`h'"
			local value = cond("`h'" == "`server'", "`u'", "`u'@`h'")
		}
		else {
			local value = regexr(`"`value'"', "^@", "")
			if regexm(`"`value'"', "^([^@/]+)@([^@/]+)$") {
				local u = regexs(1)
				local h = lower(regexs(2))
				// a name with its server: that server is the one to ask, unless server() names another
				if "`server'" == "" local server "`h'"
				if "`h'" == "`server'" local value "`u'"
			}
		}
	}
	return local server "`server'"
	return local value `"`value'"'
end

* ---- the page of followers or following after this one: named in the Link header of the response
program _gly_linknext, rclass
	args file
	local m ""
	capture confirm file `"`file'"'
	if _rc == 0 {
		tempname fh
		file open `fh' using `"`file'"', read text
		file read `fh' line
		while r(eof) == 0 {
			if regexm(lower(`"`line'"'), "^link:") & regexm(`"`line'"', `"<([^>]*)>; *rel="next""') {
				local u = regexs(1)
				if regexm(`"`u'"', "max_id=([0-9A-Za-z_-]+)") local m = regexs(1)
			}
			file read `fh' line
		}
		file close `fh'
	}
	return local max_id "`m'"
end

* ---- information about a Mastodon server (title, version, active users), its trending hashtags and its weekly activity
program _gly_instance, rclass
	gettoken platform 0 : 0, parse(" ,")
	if lower(`"`platform'"') != "mastodon" {
		di as err "Server information exists for Mastodon: {bf:gleanly instance mastodon, server(host)} [trends activity]."
		exit 198
	}
	syntax , SERVer(string) [TRENds ACTivity]
	local server = lower(regexr(regexr("`server'", "^https?://", ""), "/.*$", ""))
	tempfile resp split
	_gly_fetch "https://`server'/api/v2/instance" `"`resp'"' instance mastodon "" ""
	if r(rc) {
		di as err "The server `server' did not answer (or it is not a Mastodon server)."
		exit 677
	}
	// the answer is one long line: it is cut at the commas, so that every value is on a line of its own
	quietly filefilter `"`resp'"' `"`split'"', from(",") to("\n") replace
	local title ""
	local version ""
	local users ""
	local domain ""
	tempname fh
	file open `fh' using `"`split'"', read text
	file read `fh' line
	while r(eof) == 0 {
		if "`title'" == "" & regexm(`"`line'"', `""title" *: *"([^"]*)""') local title = regexs(1)
		if "`version'" == "" & regexm(`"`line'"', `""version" *: *"([^"]*)""') local version = regexs(1)
		if "`domain'" == "" & regexm(`"`line'"', `""domain" *: *"([^"]*)""') local domain = regexs(1)
		if "`users'" == "" & regexm(`"`line'"', `""active_month" *: *([0-9]+)"') local users = regexs(1)
		file read `fh' line
	}
	file close `fh'
	di as txt "server " as res "`server'" as txt cond(`"`title'"' != "", `": `title'"', "") as txt cond("`version'" != "", ", Mastodon `version'", "") as txt cond("`users'" != "", ", `users' active users in the last month", "")
	return local title `"`title'"'
	return local version "`version'"
	return local domain "`domain'"
	return local users "`users'"
	if "`trends'" != "" {
		tempfile resp2 split2
		_gly_fetch "https://`server'/api/v1/trends/tags?limit=20" `"`resp2'"' trends mastodon "" ""
		if r(rc) di as err "(the trending hashtags of `server' could not be fetched)"
		else {
			quietly filefilter `"`resp2'"' `"`split2'"', from(",") to("\n") replace
			local tags ""
			file open `fh' using `"`split2'"', read text
			file read `fh' line
			while r(eof) == 0 {
				if regexm(`"`line'"', `"^[\[ {]*"name" *: *"([^"]*)""') {
					local t1 = regexs(1)
					local tags "`tags' #`t1'"
				}
				file read `fh' line
			}
			file close `fh'
			local tags = trim("`tags'")
			di as txt "  trending: " as res "`tags'"
			return local trends "`tags'"
		}
	}
	if "`activity'" != "" {
		tempfile resp3 split3
		_gly_fetch "https://`server'/api/v1/instance/activity" `"`resp3'"' activity mastodon "" ""
		if r(rc) di as err "(the weekly activity of `server' could not be fetched; many servers show it only to logged-in users)"
		else {
			quietly filefilter `"`resp3'"' `"`split3'"', from(",") to("\n") replace
			local st ""
			local lg ""
			local rg ""
			file open `fh' using `"`split3'"', read text
			file read `fh' line
			while r(eof) == 0 {
				if regexm(`"`line'"', `""statuses" *: *"?([0-9]+)"') {
					local t1 = regexs(1)
					local st "`st' `t1'"
				}
				if regexm(`"`line'"', `""logins" *: *"?([0-9]+)"') {
					local t1 = regexs(1)
					local lg "`lg' `t1'"
				}
				if regexm(`"`line'"', `""registrations" *: *"?([0-9]+)"') {
					local t1 = regexs(1)
					local rg "`rg' `t1'"
				}
				file read `fh' line
			}
			file close `fh'
			local st = trim("`st'")
			local lg = trim("`lg'")
			local rg = trim("`rg'")
			di as txt "  posts per week (latest first): " as res "`st'"
			di as txt "  logins per week:               " as res "`lg'"
			di as txt "  new accounts per week:         " as res "`rg'"
			return local weekly_posts "`st'"
			return local weekly_logins "`lg'"
			return local weekly_registrations "`rg'"
		}
	}
end

* ---- the address (at://did/collection/key) of a list, a starter pack or a feed given as a bsky.app link or as an at:// address
program _gly_bskyuri, rclass
	args ref kind dest
	local coll = cond("`kind'" == "list", "app.bsky.graph.list", cond("`kind'" == "starterpack", "app.bsky.graph.starterpack", "app.bsky.feed.generator"))
	local actor ""
	local rkey ""
	if regexm(`"`ref'"', "^https?://bsky\.app/profile/([^/]+)/(lists|feed)/([^/?#]+)") {
		local actor = regexs(1)
		local rkey = regexs(3)
	}
	else if regexm(`"`ref'"', "^https?://bsky\.app/starter-pack(-short)?/([^/]+)/([^/?#]+)") {
		local actor = regexs(2)
		local rkey = regexs(3)
	}
	else if regexm(`"`ref'"', "^at://([^/]+)/[^/]+/([^/]+)$") {
		local actor = regexs(1)
		local rkey = regexs(2)
	}
	else {
		di as err "A list, starter pack or feed is given as a bsky.app link or an at:// address."
		exit 198
	}
	if substr("`actor'", 1, 4) != "did:" {
		_gly_lookup `"`actor'"', platform(bluesky) dest(`"`dest'"')
		if r(rc) {
			di as err `"The account `actor' was not found on Bluesky."'
			exit 111
		}
		local actor "`r(id)'"
	}
	return local uri "at://`actor'/`coll'/`rkey'"
end

* ---- the list of a starter pack (the first at://...graph.list/... in the response)
program _gly_findlist, rclass
	args file
	tempfile split
	quietly filefilter `"`file'"' `"`split'"', from(",") to("\n") replace
	local found ""
	tempname fh
	file open `fh' using `"`split'"', read text
	file read `fh' line
	while r(eof) == 0 & "`found'" == "" {
		if regexm(`"`line'"', `""list" *: *"(at://[^"]+app\.bsky\.graph\.list/[^"]+)""') local found = regexs(1)
		file read `fh' line
	}
	file close `fh'
	return local list "`found'"
end

* ---- a reference on Hacker News, Lemmy, Wikipedia or YouTube: a link or a name shows the server and the item
program _gly_otherref, rclass
	args value platform what server
	local server = lower(regexr(regexr(`"`server'"', "^https?://", ""), "/.*$", ""))
	if "`platform'" == "hackernews" {
		if regexm(`"`value'"', "^https?://news\.ycombinator\.com/item\?id=([0-9]+)") local value = regexs(1)
		else if regexm(`"`value'"', "^https?://news\.ycombinator\.com/user\?id=([^&]+)") local value = regexs(1)
		else local value = regexr(`"`value'"', "^@", "")
	}
	else if "`platform'" == "lemmy" {
		if regexm(`"`value'"', "^https?://([^/]+)/post/([0-9]+)") {
			if "`server'" == "" local server = lower(regexs(1))
			local value = regexs(2)
		}
		else if regexm(`"`value'"', "^https?://([^/]+)/(c|u)/([^/?#]+)") {
			local h = lower(regexs(1))
			local u = regexs(3)
			if "`server'" == "" local server "`h'"
			local value = cond(strpos("`u'", "@") > 0 | "`h'" == "`server'", "`u'", "`u'@`h'")
		}
		else if "`what'" != "thread" {
			local value = regexr(regexr(`"`value'"', "^[@!]", ""), "^[@!]", "")
			if regexm(`"`value'"', "^([^@/]+)@([^@/]+)$") {
				local u = regexs(1)
				local h = lower(regexs(2))
				if "`server'" == "" local server "`h'"
				if "`h'" == "`server'" local value "`u'"
			}
		}
	}
	else if "`platform'" == "wikipedia" {
		if "`server'" == "" local server "en"
		if strpos("`server'", ".") == 0 local server "`server'.wikipedia.org"
		if regexm(`"`value'"', "^https?://([^/]+)/wiki/([^?#]+)") {
			local server = lower(regexs(1))
			local value = subinstr(regexs(2), "_", " ", .)
		}
		else if "`what'" == "account" {
			local value = regexr(`"`value'"', "^[Uu]ser:", "")
		}
		else local value = subinstr(`"`value'"', "_", " ", .)
	}
	else if "`platform'" == "github" {
		// owner/repo, owner/repo#N, or the address of a repository, an issue or a pull request
		if regexm(`"`value'"', "^https?://(www\.)?github\.com/([^/]+)/([^/#?]+)/(issues|pull)/([0-9]+)") local value = regexs(2) + "/" + regexs(3) + "#" + regexs(5)
		else if regexm(`"`value'"', "^https?://(www\.)?github\.com/([^/]+)/([^/#?]+)") local value = regexs(2) + "/" + regexr(regexs(3), "\.git$", "")
		if "`what'" == "community" & strpos(`"`value'"', "#") > 0 local value = substr(`"`value'"', 1, strpos(`"`value'"', "#") - 1)
	}
	else if "`platform'" == "stackexchange" {
		// a question id, or the address of a question: the site comes from the host
		if regexm(`"`value'"', "^https?://([^/]+)/(questions|q|a)/([0-9]+)") {
			local h = lower(regexs(1))
			local value = regexs(3)
			if "`server'" == "" {
				if regexm("`h'", "^([a-z0-9]+)\.stackexchange\.com$") local server = regexs(1)
				else if "`h'" == "stackoverflow.com" local server "stackoverflow"
				else local server = regexr("`h'", "\.com$", "")
			}
		}
		if "`server'" == "" local server "stackoverflow"
		local server = regexr("`server'", "\.(stackexchange)?\.?com$", "")
	}
	else if "`platform'" == "youtube" {
		if regexm(`"`value'"', "[?&]v=([A-Za-z0-9_-]+)") local value = regexs(1)
		else if regexm(`"`value'"', "youtu\.be/([A-Za-z0-9_-]+)") local value = regexs(1)
	}
	return local server "`server'"
	return local value `"`value'"'
end

* make sure a login or key is in the session; log in to Bluesky by itself (again after 90 minutes)
program _gly_ensure
	args what
	if "`what'" == "bluesky" {
		local fresh = 0
		if `"$GLY_BSKY_JWT"' != "" & real("$GLY_BSKY_T") < . {
			local now = clock("`c(current_date)' `c(current_time)'", "DMY hms")
			local fresh = (`now' - real("$GLY_BSKY_T")) / 60000 < 90
		}
		if `fresh' exit
		if `"`h'"' == "" {
			_gly_key bluesky_handle
			local h `"`r(value)'"'
		}
		if `"`pw'"' == "" {
			_gly_key bluesky_app_password
			local pw `"`r(value)'"'
		}
		local haspw = (`"`pw'"' != "")
		local pw ""
		if `"`h'"' != "" & `haspw' {
			capture _gly_login bluesky, quiet
		}
	}
	else {
		local up = upper("`what'")
		if `"${GLY_KEY_`up'}"' == "" {
			_gly_key `=cond("`what'" == "mastodon", "mastodon_token", "`what'")'
			if `"`r(value)'"' != "" global GLY_KEY_`up' `"`r(value)'"'
		}
	}
end

* create the file (and its folder) closed to everybody but the owner BEFORE anything secret is written into it
program _gly_cfgprepare
	args path
	local dir = regexr(`"`path'"', "/[^/]*$", "")
	capture mkdir `"`dir'"'
	capture confirm file `"`path'"'
	if _rc {
		tempname fh
		quietly file open `fh' using `"`path'"', write text replace
		file close `fh'
	}
	if "`c(os)'" != "Windows" {
		quietly shell chmod 600 "`path'"
		if regexm(`"`dir'"', "/\.gleanly$") quietly shell chmod 700 "`dir'"
	}
end

* set (value) or delete (empty value) one setting; every other line stays as it is
program _gly_cfgupdate
	args key value
	local key = lower(`"`key'"')
	if strpos(`"`value'"', char(34)) > 0 | strpos(`"`value'"', char(39)) > 0 | strpos(`"`value'"', char(96)) > 0 | strpos(`"`value'"', "$") > 0 {
		di as err "A value cannot contain quotes, a backtick or a dollar sign."
		exit 198
	}
	_gly_cfgpath
	local path `"`r(path)'"'
	_gly_cfgprepare `"`path'"'
	local n 0
	tempname fh
	file open `fh' using `"`path'"', read text
	file read `fh' line
	while r(eof) == 0 {
		local ++n
		local L`n' `"`line'"'
		file read `fh' line
	}
	file close `fh'
	tempname fo
	quietly file open `fo' using `"`path'"', write text replace
	local done 0
	forvalues i = 1/`n' {
		local l = strtrim(`"`L`i''"')
		local eq = strpos(`"`l'"', "=")
		local keep 1
		if substr(`"`l'"', 1, 1) != "#" & `eq' > 1 {
			local k = lower(strtrim(substr(`"`l'"', 1, `eq' - 1)))
			if "`k'" == "`key'" {
				local keep 0
				if `"`value'"' != "" & !`done' {
					file write `fo' `"`key' = `value'"' _n
					local done 1
				}
			}
		}
		if `keep' file write `fo' `"`L`i''"' _n
	}
	if `"`value'"' != "" & !`done' file write `fo' `"`key' = `value'"' _n
	file close `fo'
	if "`c(os)'" != "Windows" quietly shell chmod 600 "`path'"
end

program _gly_config, rclass
    gettoken sub 0 : 0, parse(" ,")
    local sub = lower(`"`sub'"')
    _gly_cfgpath
    local path `"`r(path)'"'
    local plain bluesky_handle mastodon_server sec_contact
    local secret bluesky_app_password mastodon_token youtube github stackexchange datagov manifesto courtlistener openalex mediacloud
    if "`sub'" == "path" {
        display as text "keys file: " as result `"`path'"'
        return local path `"`path'"'
    }
    else if "`sub'" == "init" {
        capture confirm file `"`path'"'
        if !_rc exit
        _gly_cfgprepare `"`path'"'
        tempname f
        quietly file open `f' using `"`path'"', write text replace
        foreach line in "# Keys and logins of gleanly. Keep this file to yourself; see help gleanly." ///
            "# Put the value after the = sign and save. Leave empty what you do not use." "" ///
            "# Bluesky: Settings, Privacy and security, App passwords (never your own password)" ///
            "bluesky_handle =" "bluesky_app_password =" "" ///
            "# Mastodon: Preferences, Development, New application (scope read)" "mastodon_server =" "mastodon_token =" "" ///
            "# YouTube: console.cloud.google.com, YouTube Data API v3, Create credentials, API key" "youtube =" "" ///
            "# Optional, for higher limits. GitHub: a token without scopes; Stack Exchange: stackapps.com; OpenAlex" ///
            "github =" "stackexchange =" "openalex =" "" ///
            "# US Congressional Record and regulations.gov: api.data.gov/signup" "datagov =" "" ///
            "# Manifesto Project: manifesto-project.wzb.eu, account, API key" "manifesto =" "" ///
            "# CourtListener: courtlistener.com, account, API token" "courtlistener =" "" ///
            "# Media Cloud: search.mediacloud.org, account, API key" "mediacloud =" "" ///
            "# SEC filings: no key, but the SEC wants to know who asks: your name and e-mail" "sec_contact =" {
            file write `f' `"`line'"' _n
        }
        file close `f'
        * writing with replace makes a new file: close it to others again
        if "`c(os)'" != "Windows" quietly shell chmod 600 "`path'"
    }
    else if "`sub'" == "edit" {
        _gly_config init
        if "`c(mode)'" == "batch" display as text "(batch mode: not opening an editor; the file is " as result `"`path'"' as text ")"
        else if strpos("`c(machine_type)'", "Mac") == 1 quietly shell open -t "`path'"
        else if "`c(os)'" == "Windows" winexec notepad "`path'"
        else quietly shell xdg-open "`path'" &
    }
    else if "`sub'" == "set" | "`sub'" == "remove" {
        gettoken service 0 : 0, parse(" ,")
        local service = lower(`"`service'"')
        local name = cond("`service'" == "mastodon", "mastodon_token", cond("`service'" == "sec", "sec_contact", "`service'"))
        if "`service'" != "bluesky" & !`: list name in secret' & !`: list name in plain' {
            display as error "{p 0 0 2}gleanly config `sub' needs one of: bluesky `plain' `secret'{p_end}"
            exit 198
        }
        if "`sub'" == "remove" {
            if "`service'" == "bluesky" {
                _gly_cfgupdate bluesky_handle ""
                _gly_cfgupdate bluesky_app_password ""
            }
            else _gly_cfgupdate `name' ""
            display as text "(removed `service')"
            exit
        }
        syntax [, HANDLE(string) PASSword(string) KEY(string) FROMenv]
        if "`service'" == "bluesky" {
            if "`fromenv'" != "" {
                local handle : environment GLEANLY_BLUESKY_HANDLE
                local password : environment GLEANLY_BLUESKY_APP_PASSWORD
            }
            if `"`handle'`password'"' != "" {
                if `"`handle'"' != "" _gly_cfgupdate bluesky_handle `"`handle'"'
                if `"`password'"' != "" _gly_cfgupdate bluesky_app_password `"`password'"'
                local done 1
            }
        }
        else {
            if "`fromenv'" != "" local key : environment GLEANLY_`=strupper("`name'")'
            if `"`key'"' != "" {
                _gly_cfgupdate `name' `"`key'"'
                local done 1
            }
        }
        if "`done'" == "" {
            display as error "{p 0 0 2}Nothing to set. Use fromenv (takes the environment variable GLEANLY_ and the name in capitals) or {bf:gleanly keys} to type into the file.{p_end}"
            exit 198
        }
        if "`fromenv'" == "" display as text "(a value typed into a command stays in your log and command history; fromenv and gleanly keys avoid that)"
        display as text "(saved in " as result `"`path'"' as text ")"
    }
    else if "`sub'" == "show" | "`sub'" == "check" {
        capture confirm file `"`path'"'
        if _rc {
            display as text "no keys file at " as result `"`path'"' as text "; {stata gleanly keys} makes one"
            exit
        }
        if "`c(os)'" != "Windows" {
            tempfile t
            if strpos("`c(machine_type)'", "Mac") == 1 quietly shell stat -f %Lp "`path'" > "`t'" 2>&1
            else quietly shell stat -c %a "`path'" > "`t'" 2>&1
            tempname m
            file open `m' using `"`t'"', read text
            file read `m' mode
            file close `m'
            if !regexm("`mode'", "^[0-7]*[0-7]00$") {
                display as error "other users can read the keys file (permissions `mode'): shell chmod 600 `path'"
                exit 198
            }
        }
        local filled
        tempname f
        file open `f' using `"`path'"', read text
        file read `f' line
        while r(eof) == 0 {
            local l = strtrim(`"`line'"')
            local eq = strpos(`"`l'"', "=")
            if substr(`"`l'"', 1, 1) != "#" & `eq' > 1 {
                if strtrim(substr(`"`l'"', `eq' + 1, .)) != "" local filled `filled' `=strtrim(substr(`"`l'"', 1, `eq' - 1))'
            }
            local l
            local line
            file read `f' line
        }
        file close `f'
        display as text "keys file: " as result `"`path'"'
        display as text "filled in: " as result cond("`filled'" == "", "nothing yet", "`filled'")
        return local filled `filled'
    }
    else {
        display as error "gleanly config: path, init, edit, show, set service, or remove service"
        exit 198
    }
end

* ---- a date as YYYY-MM-DD: given in that form, or as a Stata date such as 31jan2026
program _gly_isodate, rclass
	args s what
	local s = strtrim(`"`s'"')
	if regexm(`"`s'"', "^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$") local d = date(`"`s'"', "YMD")
	// 3/1/2026 means January to some and March to others: only the two clear forms
	else if regexm(strlower(`"`s'"'), "^[0-9][0-9]?(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[0-9][0-9][0-9][0-9]$") local d = date(`"`s'"', "DMY")
	else local d = .
	if missing(`d') {
		di as err `"`what'(`s') is not a date. Write it as 2026-01-31 or 31jan2026."'
		exit 198
	}
	return local iso = string(`d', "%tdCCYY-NN-DD")
end

* ---- is curl there? (needed to read the rate-limit headers; asked once per session)
program _gly_havecurl, rclass
	if "$GLY_CURL" == "" {
		tempfile t
		local exe = cond("`c(os)'" == "Windows", "curl.exe", "curl")
		capture quietly shell `exe' --version > "`t'" 2>&1
		global GLY_CURL 0
		capture confirm file `"`t'"'
		if _rc == 0 {
			tempname fh
			file open `fh' using `"`t'"', read text
			file read `fh' line
			file close `fh'
			if strpos(lower(`"`line'"'), "curl") == 1 global GLY_CURL 1
		}
	}
	return scalar curl = $GLY_CURL
end

* ---- rate limits: the platforms report in the headers of every answer how many requests are left and when the count starts again.
* Seen: Bluesky (ratelimit-remaining, ratelimit-reset as a Unix time), Mastodon (x-ratelimit-remaining, x-ratelimit-reset as an ISO time),
* GitHub (x-ratelimit-remaining, x-ratelimit-reset as a Unix time), and Retry-After after a refusal. The server's own Date header is the clock.
program _gly_pace, rclass
	args hdr platform retry
	return scalar waited = 0
	capture confirm file `"`hdr'"'
	if _rc exit
	local remaining ""
	local reset ""
	local retryafter ""
	local nowclock ""
	local is429 = 0
	tempname fh
	file open `fh' using `"`hdr'"', read text
	file read `fh' line
	while r(eof) == 0 {
		local line = lower(strtrim(subinstr(`"`line'"', char(13), "", .)))
		if substr(`"`line'"', 1, 5) == "http/" {
			// a new answer (after a redirect): its headers count
			local remaining ""
			local reset ""
			local retryafter ""
			local is429 = strpos(`"`line'"', " 429") > 0
		}
		if regexm(`"`line'"', "^(x-)?ratelimit-remaining: *([0-9]+)") {
			local remaining = regexs(2)
		}
		if regexm(`"`line'"', "^(x-)?ratelimit-reset: *([^ ]+)") {
			local reset = regexs(2)
		}
		if regexm(`"`line'"', "^retry-after: *([0-9]+)") {
			local retryafter = regexs(1)
		}
		if regexm(`"`line'"', "^date: *[a-z]+, *([0-9]+) ([a-z]+) ([0-9]+) ([0-9:]+)") {
			local dd = regexs(1)
			local mm = regexs(2)
			local yy = regexs(3)
			local tt = regexs(4)
			local nowclock = clock("`dd' `mm' `yy' `tt'", "DMY hms")
		}
		file read `fh' line
	}
	file close `fh'
	local epoch0 = clock("01jan1970 00:00:00", "DMY hms")
	local wait = 0
	local low = 0
	if "`remaining'" != "" {
		if real("`remaining'") <= 1 local low = 1
	}
	if `low' | `is429' {
		// until the count starts again
		local wait = 5
		if "`retryafter'" != "" local wait = real("`retryafter'")
		if "`reset'" != "" {
			local rs = .
			if strpos("`reset'", "t") > 0 & strpos("`reset'", "-") > 0 {
				local rs = (clock(substr("`reset'", 1, 10) + " " + substr("`reset'", 12, 8), "YMD hms") - `epoch0') / 1000
			}
			else {
				local rv = real("`reset'")
				if `rv' < . {
					if `rv' > 1000000000 local rs = `rv'
					else local rs = -`rv'
				}
			}
			if `rs' < . & `rs' < 0 local wait = -`rs'
			else if `rs' < . & "`nowclock'" != "" local wait = `rs' - (`nowclock' - `epoch0') / 1000
		}
		if "`retryafter'" != "" local wait = max(`wait', real("`retryafter'"))
	}
	if "`retryafter'" != "" & ("`retry'" != "" | `is429') local wait = max(`wait', real("`retryafter'"))
	if `wait' > 0 {
		local wait = min(max(ceil(`wait') + 1, 1), 900)
		di as txt "(rate limit on `platform': `=cond("`remaining'" == "", "the platform asks to wait", "`remaining' requests left")'; waiting `wait' seconds)"
		sleep `=`wait' * 1000'
		return scalar waited = `wait'
	}
end

* ---- update: fetch what is new since the last collection into the same folder
program _gly_update, rclass
	version 17.0
	syntax anything(name=dir id="folder" everything) [, LIMit(integer 1000) MAXtime(real 0) PAUse(real 1) NORATElimit]
	local dir `dir'
	local dir = regexr(subinstr(`"`dir'"', "\", "/", .), "/+$", "")
	capture confirm file `"`dir'/job.txt"'
	if _rc {
		di as err `"no job in `dir' to update."'
		exit 601
	}
	_gly_jobread `"`dir'/job.txt"'
	local platform "`r(platform)'"
	local flags `"`r(updflags)'"'
	if `"`flags'"' == "" {
		di as err "{p 0 0 2}This folder was made by an older gleanly, which did not keep the request. Repeat the original command with the option {bf:update} instead of {bf:resume}.{p_end}"
		exit 198
	}
	_gly_collect `platform' , `flags' saving(`"`dir'"') update limit(`limit') maxtime(`maxtime') pause(`pause') `noratelimit'
	return add
end

* ---- privacy: no text, and pseudonyms for the accounts
program _gly_privacy
	syntax , [NOTEXT PSEUDO SEED(integer 20261221) MAPping(string)]
	if "`notext'" != "" {
		foreach v in text name title {
			capture confirm string variable `v'
			if _rc == 0 quietly replace `v' = ""
		}
	}
	if "`pseudo'" != "" _gly_pseudonymize, seed(`seed') mapping(`"`mapping'"')
end

program _gly_pseudonymize
	syntax , SEED(integer) [MAPping(string)]
	local cols ""
	foreach v in author replyto_author repost_of_author quote_of_author from to target {
		capture confirm string variable `v'
		if _rc == 0 local cols "`cols' `v'"
	}
	capture confirm string variable mentions
	local hasm = (_rc == 0)
	if `hasm' {
		quietly count if mentions != ""
		if !r(N) local hasm = 0
	}
	tempfile names map
	// every account __nm that occurs, in any of the columns, once
	preserve
	quietly clear
	quietly gen str244 __nm = ""
	quietly save `"`names'"'
	restore
	foreach v of local cols {
		preserve
		quietly keep `v'
		quietly rename `v' __nm
		quietly append using `"`names'"'
		quietly replace __nm = lower(strtrim(regexr(__nm, "^@", "")))
		quietly drop if __nm == ""
		if _N > 0 quietly duplicates drop __nm, force
		quietly save `"`names'"', replace
		restore
	}
	if `hasm' {
		preserve
		quietly keep mentions
		quietly drop if mentions == ""
		if _N > 0 {
			quietly split mentions, parse(" ") generate(__mt)
			quietly gen long __r = _n
			quietly drop mentions
			quietly reshape long __mt, i(__r) j(__k)
			quietly keep __mt
			quietly rename __mt __nm
			quietly append using `"`names'"'
			quietly replace __nm = lower(strtrim(regexr(__nm, "^@", "")))
			quietly drop if __nm == ""
			if _N > 0 quietly duplicates drop __nm, force
			quietly save `"`names'"', replace
		}
		restore
	}
	// pseudonyms in a random order that depends only on the seed and the set of names
	local rngstate = c(rngstate)
	preserve
	quietly use `"`names'"', clear
	sort __nm
	set seed `seed'
	quietly gen double __u = runiform()
	sort __u __nm
	quietly gen str12 pseudonym = "p" + string(_n, "%06.0f")
	quietly drop __u
	quietly save `"`map'"'
	if `"`mapping'"' != "" {
		rename __nm name
		quietly export delimited using `"`mapping'"', replace
		rename name __nm
		di as txt `"(the mapping from names to pseudonyms is saved in `mapping'; keep it apart from the data or destroy it)"'
	}
	else di as txt "(the mapping from names to pseudonyms is not kept)"
	restore
	set rngstate `rngstate'
	// the names as they are written, for the text: taken before they are replaced
	mata: _gly_keepnames(st_local("cols"), `hasm')
	quietly gen long __row = _n
	foreach v of local cols {
		quietly gen str244 __nm = lower(strtrim(regexr(`v', "^@", "")))
		quietly merge m:1 __nm using `"`map'"', keep(1 3) nogenerate
		quietly replace `v' = pseudonym if `v' != "" & pseudonym != ""
		quietly drop __nm pseudonym
		quietly sort __row
	}
	if `hasm' {
		quietly split mentions, parse(" ") generate(__mt)
		capture unab ms : __mt*
		foreach m of local ms {
			quietly gen str244 __nm = lower(strtrim(regexr(`m', "^@", "")))
			quietly merge m:1 __nm using `"`map'"', keep(1 3) nogenerate
			quietly replace `m' = pseudonym if `m' != "" & pseudonym != ""
			quietly drop __nm pseudonym
			quietly sort __row
		}
		if "`ms'" != "" {
			quietly egen str2045 __mj = concat(`ms'), punct(" ")
			quietly replace mentions = __mj
			quietly drop `ms' __mj
		}
	}
	quietly drop __row
	// what still names a person
	local platform
	capture local platform = platform[1]
	// post ids name the account on some platforms: they become post1, post2, ...
	capture confirm variable id
	if !_rc {
		quietly generate long __post = _n
		mata: _gly_renumber()
		quietly drop __post
	}
	capture confirm variable text
	if !_rc {
		quietly replace text = ustrregexra(text, "(?<![@\w.\-])[\w.+\-]+@[\w\-]+\.[\w.\-]+", "@someone")
		quietly replace text = ustrregexra(text, "@[\w.\-]+(@[\w.\-]+)?", "@someone")
		quietly replace text = ustrregexra(text, "https?://\S+", "(link)")
		capture confirm string variable title
		if !_rc quietly replace title = ustrregexra(ustrregexra(title, "@[\w.\-]+(@[\w.\-]+)?", "@someone"), "https?://\S+", "(link)")
		// names written without an @: those of accounts in these data, and names standing where a name is written
		mata: _gly_scrub(st_local("cols"), "`platform'" == "discourse")
	}
	// kept, but empty, so that the table has the same columns as always
	foreach v in name url {
		capture confirm variable `v'
		if _rc == 0 quietly replace `v' = ""
	}
	foreach v in urls author_id target_post {
		capture confirm variable `v'
		if _rc == 0 quietly drop `v'
	}
	di as txt "(pseudonymized: names of accounts replaced in `cols'`=cond(`hasm', " mentions", "")'; links, display names and account ids dropped. The text of posts, if kept, can still name people: use {bf:notext} to drop it)"
end

* ---- one row per account from a posts table: what the account did and what it received
program _gly_attributes, rclass
	version 17.0
	syntax [, SAVing(string) replace]
	capture confirm string variable author
	if _rc {
		di as err "attributes needs the posts table of {bf:gleanly read} in memory."
		exit 111
	}
	preserve
	quietly drop if author == ""
	quietly gen double nposts = 1
	capture confirm string variable replyto
	quietly gen double replies_sent = cond(_rc == 0, replyto != "", 0)
	capture confirm string variable repost_of
	quietly gen double reposts_made = cond(_rc == 0, repost_of != "", 0)
	local rec ""
	foreach v in likes reposts replies {
		capture confirm numeric variable `v'
		if _rc == 0 {
			local nv = subinstr("`v'", "n_", "", 1) + "_received"
			quietly gen double `nv' = `v'
			local rec "`rec' `nv'"
		}
	}
	local tm ""
	capture confirm numeric variable date
	if _rc == 0 {
		quietly gen double first_post = date
		quietly gen double last_post = date
		local tm "(min) first_post (max) last_post"
	}
	quietly collapse (sum) nposts replies_sent reposts_made `rec' `tm', by(author)
	capture format first_post last_post %tc
	label variable nposts "number of posts"
	label variable replies_sent "posts that answer another post"
	label variable reposts_made "posts that repost another"
	quietly count
	local n = r(N)
	if `"`saving'"' != "" {
		quietly save `"`saving'"', `replace'
		di as txt `"(gleanly attributes: `n' accounts saved in `saving')"'
		restore
	}
	else {
		restore, not
		di as txt "(gleanly attributes: `n' accounts; the posts in memory were replaced by this table)"
	}
	return scalar accounts = `n'
end

version 17.0
mata:
// the columns that name accounts, as they are before pseudonyms take their place
void _gly_keepnames(string scalar cols, real scalar hasm)
{
    external pointer(string colvector) rowvector _gly_orig
    string rowvector v
    real scalar k

    v = tokens(cols)
    if (_st_varindex("name") < . & st_isstrvar("name")) v = v, "name"
    if (hasm) v = v, "mentions"
    _gly_orig = J(1, 0, NULL)
    for (k = 1; k <= cols(v); k++) _gly_orig = _gly_orig, &(v[k] \ st_sdata(., v[k]))
}

// a name that can be looked for in a text without taking ordinary words with it
void _gly_addname(transmorphic exact, transmorphic anycase, string scalar name, string scalar pseud)
{
    string scalar n

    n = strtrim(name)
    if (substr(n, 1, 1) == "@") n = substr(n, 2, .)
    if (ustrlen(n) < 3 | ustrregexm(n, "^[0-9]{1,4}$")) return
    if (anyof(("the", "and", "you", "user", "admin", "anonymous", "deleted", "someone", "post", "link", "not", "all"), ustrlower(n))) return
    asarray(exact, n, pseud)
    // names with digits, dots, dashes or inner capitals are no ordinary words: found however they are written
    if (ustrregexm(n, "[0-9_.\-]") | ustrregexm(n, "^.+[\p{Lu}]")) asarray(anycase, ustrlower(n), pseud)
}

string scalar _gly_replacename(string scalar s, string scalar name, string scalar pseud)
{
    string scalar esc

    esc = ustrregexra(name, "([.\\^" + char(36) + "*+?()\[\]{}|\-])", "\\" + char(36) + "1")
    return(ustrregexra(s, "(?<![\p{L}\p{N}_])" + esc + "(?![\p{L}\p{N}_])", pseud, 0))
}

void _gly_scrub(string scalar cols, real scalar discourse)
{
    external pointer(string colvector) rowvector _gly_orig
    transmorphic exact, anycase
    string colvector old, now, author, s, keys
    string rowvector phrases, a, b, words, vars
    string scalar v, t, w, p
    real scalar i, j, k

    exact = asarray_create()
    anycase = asarray_create()
    author = (_st_varindex("author") < .) ? st_sdata(., "author") : J(st_nobs(), 1, "")
    for (k = 1; k <= cols(_gly_orig); k++) {
        v = (*_gly_orig[k])[1]
        old = rows(*_gly_orig[k]) > 1 ? (*_gly_orig[k])[|2 \ .|] : J(0, 1, "")
        now = v == "name" ? author : st_sdata(., v)
        for (i = 1; i <= rows(old); i++) {
            if (old[i] == "" | now[i] == "") continue
            if (v == "mentions") {
                a = tokens(old[i]); b = tokens(now[i])
            }
            else {
                a = old[i]; b = now[i]
            }
            for (j = 1; j <= min((cols(a), cols(b))); j++) {
                _gly_addname(exact, anycase, a[j], b[j])
                // user@server is often written as user, name.bsky.social as name
                if (v != "name" & ustrregexm(a[j], "^@?([^@ ]+)@[^@ ]+" + char(36))) _gly_addname(exact, anycase, ustrregexs(1), b[j])
                if (v != "name" & ustrregexm(a[j], "^@?([^.@ ]+)\.bsky\.social" + char(36))) _gly_addname(exact, anycase, ustrregexs(1), b[j])
            }
        }
    }
    _gly_orig = J(1, 0, NULL)

    // names of more than one word are looked for as a whole
    phrases = J(1, 0, "")
    keys = asarray_keys(exact)
    for (i = 1; i <= rows(keys); i++) if (!ustrregexm(keys[i], "^[\p{L}\p{N}_.\-]+" + char(36))) phrases = phrases, keys[i]

    vars = ("text", "title")
    for (k = 1; k <= 2; k++) {
        if (_st_varindex(vars[k]) >= .) continue
        if (!st_isstrvar(vars[k])) continue
        s = st_sdata(., vars[k])
        for (i = 1; i <= rows(s); i++) {
            t = s[i]
            if (t == "") continue
            for (j = 1; j <= cols(phrases); j++) if (strpos(t, phrases[j])) t = _gly_replacename(t, phrases[j], asarray(exact, phrases[j]))
            words = tokens(ustrregexra(t, "[^\p{L}\p{N}_.\-]+", " "))
            for (j = 1; j <= cols(words); j++) {
                w = ustrregexra(words[j], "^[.\-]+|[.\-]+" + char(36), "")
                p = ""
                if (asarray_contains(exact, w)) p = asarray(exact, w)
                else if (asarray_contains(anycase, ustrlower(w))) p = asarray(anycase, ustrlower(w))
                if (p != "") t = _gly_replacename(t, w, p)
            }
            // people who are not in these data: u/name, User:name, a signature at the end of a line, "name wrote:"
            t = ustrregexra(t, "(?<![\p{L}\p{N}_/])/?u/[\w\-]{3,}", "u/someone")
            t = ustrregexra(t, "(?i)\b(User(?: talk)?):[\w.\-]*\w", char(36) + "1:someone")
            t = ustrregexra(t, "(?m)([.!?)\]]\s*)(--|\x{2014}|~)[ ]?[\p{Lu}][\w.\-]{2,30}[ ]*" + char(36), char(36) + "1" + char(36) + "2someone")
            t = ustrregexra(t, "(?m)^([> ]*)(?!p[0-9]{6} )[\w.\-]{3,40} (said|wrote|writes):", char(36) + "1someone " + char(36) + "2:")
            // a forum prints the name above what it quotes
            if (discourse) t = ustrregexra(t, "(?m)^(?!(?:p[0-9]{6}|someone|edit|note|example|update|ps|tl|source):)[\p{L}\p{N}_.\-]{3,30}:[ ]*" + char(36), "someone:")
            s[i] = t
        }
        st_sstore(., vars[k], s)
    }
}

void _gly_renumber()
{
    string colvector ids, ref
    string scalar v
    transmorphic A
    real scalar i, k
    string rowvector others

    ids = st_sdata(., "id")
    A = asarray_create()
    for (i = 1; i <= rows(ids); i++) if (ids[i] != "") asarray(A, ids[i], "post" + strofreal(i, "%12.0f"))
    others = ("replyto", "repost_of", "quote_of")
    for (k = 1; k <= cols(others); k++) {
        if (_st_varindex(others[k]) >= .) continue
        ref = st_sdata(., others[k])
        for (i = 1; i <= rows(ref); i++) if (ref[i] != "") ref[i] = asarray_contains(A, ref[i]) ? asarray(A, ref[i]) : "elsewhere"
        st_sstore(., others[k], ref)
    }
    for (i = 1; i <= rows(ids); i++) if (ids[i] != "") ids[i] = asarray(A, ids[i])
    st_sstore(., "id", ids)
}
end

* the limit() a finished collection was made with; without a note of it, the number of rows it holds
program define _gly_hadlimit, rclass
    args folder
    local had
    tempname f
    capture file open `f' using `"`folder'/job.txt"', read text
    if !_rc {
        file read `f' line
        while r(eof) == 0 {
            if substr(`"`macval(line)'"', 1, 6) == "limit=" local had = substr(`"`macval(line)'"', 7, .)
            file read `f' line
        }
        file close `f'
    }
    if "`had'" == "" {
        capture describe using `"`folder'/posts.dta"', short
        if !_rc local had = r(N)
    }
    if "`had'" == "" local had .
    return scalar had = `had'
end
