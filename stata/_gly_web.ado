*! version 1.0.0  29dec2026  _gly_web: Project Gutenberg books and web pages for gleanly, into the data
* Copyright (C) 2026 Thomas Grund. GPL-3 or later; see COPYING.exception.
* Books: the catalog file and the texts come from a mirror of Project Gutenberg, the way its robot access policy asks
* programs to fetch them (not from www.gutenberg.org). Pages: only the addresses given, robots.txt obeyed, no links followed.
program define _gly_web, rclass
    version 17.0
    syntax, PLATform(string) WHAT(string) [VALue(string) LIMit(integer -1) PAUse(real 1) LANGuage(string) ///
        SINce(string) UNTil(string)]
    tempname new
    frame create `new'
    frame `new' {
        foreach v in platform id author name date text replyto url language party title category {
            quietly generate strL `v' = ""
        }
        foreach v in likes reposts replies rating {
            quietly generate double `v' = .
        }
        quietly generate byte repost = 0
        if "`platform'" == "gutenberg" {
            quietly generate strL subjects = ""
            quietly generate strL locc = ""
            quietly generate strL rights = ""
        }
        else {
            quietly generate int status = .
            quietly generate strL problem = ""
        }
    }
    local requests 0
    if "`platform'" == "gutenberg" {
        if "`what'" == "search" _gly_gutenberg_search `new', value(`value') limit(`limit') language(`language') pause(`pause')
        else _gly_gutenberg_books `new', value(`value') pause(`pause')
    }
    else _gly_pages `new', what(`what') value(`value') limit(`limit') pause(`pause')
    local requests = r(requests)

    frame `new' {
        quietly replace date = date + "T00:00:00" if strlen(date) == 10
        quietly generate double time = clock(subinstr(substr(date, 1, 19), "T", " ", 1), "YMDhms")
        format time %tcCCYY-NN-DD_HH:MM:SS
        drop date
        rename time date
        local extra = cond("`platform'" == "gutenberg", "subjects locc rights", "status problem")
        order platform id author name date text replyto url likes reposts replies language repost rating party title category `extra'
        label variable date "posted (UTC)"
        label variable repost "shared by the account, written by someone else"
        label variable rating "rating given with a review"
        label variable party "party or group of the speaker"
        label variable category "what the source groups by (not a party)"
        label variable title "what it is about: film, market, debate, review title"
        if "`platform'" == "gutenberg" {
            label variable date "released on Project Gutenberg (not first publication)"
            label variable category "bookshelves of Project Gutenberg"
            label variable title "title of the book"
            label variable subjects "subject headings"
            label variable locc "Library of Congress class"
            label variable rights "copyright status according to Project Gutenberg (US law)"
        }
        else {
            label variable date "date the page gives (UTC)"
            label variable title "title of the page"
            label variable status "HTTP status of the answer"
            label variable problem "why there is no text"
        }
        if "`since'" != "" quietly drop if dofc(date) < `since'
        if "`until'" != "" quietly drop if dofc(date) > `until'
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
end

* ---- one request through curl, without following redirects. A header file holds the status line and the headers.
* r(status) is 0 when there was no complete answer. The global GLY_MOCK makes it read saved files, for the tests.
program define _gly_web_get, rclass
    args url dest platform n accept
    _gly_alive `platform' "fetching ..."
    tempfile hdr
    local kept ""
    if `"$GLY_CACHE"' != "" {
        mata: st_local("kept", _gly_cache(st_local("url") + st_local("accept")))
        capture confirm file `"`kept'.hdr"'
        if !_rc {
            capture copy `"`kept'"' `"`dest'"', replace
            mata: _gly_web_header(st_local("kept") + ".hdr")
            return scalar status = `status'
            return local type `"`ctype'"'
            return local location `"`location'"'
            exit
        }
    }
    if `"$GLY_MOCK"' != "" {
        global GLY_LAST`n' : copy local url
        capture copy `"$GLY_MOCK/`platform'_`n'.json"' `"`dest'"', replace
        local missing = _rc
        capture copy `"$GLY_MOCK/`platform'_`n'.hdr"' `"`hdr'"', replace
        if _rc & !`missing' mata: _gly_web_okheader(st_local("hdr"), st_local("accept"))
        mata: _gly_web_header(st_local("hdr"))
    }
    else {
        capture erase `"`dest'"'
        tempfile cfg ok
        mata: _gly_web_config(st_local("cfg"), st_local("url"), st_local("dest"), st_local("hdr"), st_local("accept"))
        local exe = cond("`c(os)'" == "Windows", "curl.exe", "curl")
        * -q: a .curlrc of the user (with its cookies or logins) is not read. The mark is written only if curl succeeded.
        quietly shell `exe' -q -K "`cfg'" && echo ok > "`ok'"
        capture erase `"`cfg'"'
        capture confirm file `"`ok'"'
        if _rc {
            capture erase `"`dest'"'
            return scalar status = 0
            return local type ""
            return local location ""
            exit
        }
        mata: _gly_web_header(st_local("hdr"))
    }
    * only answers that will not change by asking again
    if `"`kept'"' != "" & (inrange(`status', 200, 399) | `status' == 404) {
        capture copy `"`dest'"' `"`kept'"', replace
        capture copy `"`hdr'"' `"`kept'.hdr"', replace
    }
    return scalar status = `status'
    return local type `"`ctype'"'
    return local location `"`location'"'
end

* ---- Project Gutenberg

program define _gly_gutenberg_agreement
    display as text "Project Gutenberg books are free of copyright in the USA; elsewhere, check the law of your country."
end

* the catalog of all books, kept in ~/.gleanly and fetched again after 7 days; r(path)
program define _gly_gutenberg_catalog, rclass
    if `"$GLY_MOCK"' != "" {
        return local path `"$GLY_MOCK/gutenberg_catalog.csv"'
        return scalar requests = 0
        exit
    }
    local home : environment `=cond("`c(os)'" == "Windows", "USERPROFILE", "HOME")'
    local folder `"`home'/.gleanly"'
    mata: st_local("folder", subinstr(st_local("folder"), char(92), "/"))
    capture mkdir `"`folder'"'
    local path `"`folder'/pg_catalog.csv"'
    local stamp `"`folder'/pg_catalog.date"'
    local today = date("`c(current_date)'", "DMY")
    local age .
    capture confirm file `"`path'"'
    if !_rc {
        capture mata: st_local("when", cat(st_local("stamp"))[1])
        if !_rc local age = `today' - real("`when'")
    }
    local requests 0
    if `age' >= 7 {
        display as text "fetching the catalog of Project Gutenberg (about 6 MB, on Windows 21 MB; once a week) ..."
        tempfile fresh
        local url "https://gutenberg.pglaf.org/cache/epub/feeds/pg_catalog.csv"
        if "`c(os)'" == "Windows" {
            _gly_web_get "`url'" `"`fresh'"' gutenberg 0 "text/csv"
            local status = r(status)
        }
        else {
            * a quarter of the size; gzip comes with macOS and Linux
            tempfile packed
            _gly_web_get "`url'.gz" `"`packed'"' gutenberg 0 "application/gzip"
            local status = r(status)
            if `status' == 200 quietly shell gzip -dc < "`packed'" > "`fresh'"
        }
        local requests 1
        if `status' == 200 {
            quietly copy `"`fresh'"' `"`path'"', replace
            mata: _gly_web_put(st_local("stamp"), st_local("today"))
            sleep 2000
        }
        else if "`age'" == "." {
            display as error "the catalog of Project Gutenberg could not be fetched from gutenberg.pglaf.org; try again later"
            exit 677
        }
        else display as text "(the catalog could not be fetched again; using the copy of `age' days ago)"
    }
    return local path `"`path'"'
    return scalar requests = `requests'
end

* the catalog in a frame: one row per text, variables id date title language authors subjects locc shelves
program define _gly_gutenberg_load
    args frame path
    * the lines of the catalog end as on Windows, also inside a long title, which would lose the space there
    tempfile lines
    quietly filefilter `"`path'"' `"`lines'"', from(\W) to(\U)
    frame `frame' {
        quietly import delimited using `"`lines'"', clear varnames(nonames) rowrange(2) encoding(utf-8) ///
            bindquote(strict) maxquotedrows(unlimited) stringcols(_all)
        quietly keep if v2 == "Text"
        rename (v1 v3 v4 v5 v6 v7 v8 v9) (id date title language authors subjects locc shelves)
        drop v2
    }
end

program define _gly_gutenberg_search, rclass
    syntax name(name=new), VALue(string) LIMit(integer) PAUse(real) [LANGuage(string)]
    if `limit' == -1 local limit 100
    _gly_gutenberg_catalog
    local path `"`r(path)'"'
    local requests = r(requests)
    tempname cat
    frame create `cat'
    _gly_gutenberg_load `cat' `"`path'"'
    mata: st_local("words", ustrlower(_gly_web_unquote(st_local("value"))))
    frame `cat' {
        quietly generate strL hay = ustrlower(title + " " + authors)
        quietly generate byte wanted = 1
        foreach w of local words {
            quietly replace wanted = 0 if !strpos(hay, `"`w'"')
        }
        if "`language'" != "" quietly replace wanted = 0 if !strpos("; " + language + ";", "; " + lower("`language'") + ";")
        quietly keep if wanted
        local found = _N
        quietly destring id, generate(number)
        sort number
        if _N > `limit' quietly keep in 1/`limit'
    }
    mata: _gly_web_bookrows("`cat'", "`new'", "")
    display as text "Project Gutenberg: " as result `found' as text " books match; texts are fetched with book(number)"
    _gly_gutenberg_agreement
    return scalar requests = `requests'
end

program define _gly_gutenberg_books, rclass
    syntax name(name=new), VALue(string) PAUse(real)
    mata: _gly_web_bookids(st_local("value"))
    local n : word count `ids'
    if !`n' | "`bad'" != "" {
        display as error "book() takes numbers of Project Gutenberg books (such as 1342) or their addresses on gutenberg.org"
        exit 198
    }
    if `n' > 100 {
        display as error "book(): at most 100 books at a time; for more, Project Gutenberg asks that you mirror the collection"
        exit 198
    }
    _gly_gutenberg_catalog
    local path `"`r(path)'"'
    local requests = r(requests)
    tempname cat
    frame create `cat'
    _gly_gutenberg_load `cat' `"`path'"'
    local k 0
    local got 0
    foreach id of local ids {
        frame `cat': quietly count if id == "`id'"
        if !r(N) {
            display as text "book `id': " as error "not a text in the catalog of Project Gutenberg"
            continue
        }
        * Project Gutenberg asks programs to wait two seconds between files
        if `k' & `"$GLY_MOCK"' == "" sleep `=round(1000 * max(`pause', 2))'
        local ++k
        local ++requests
        tempfile page
        _gly_web_get "https://gutenberg.pglaf.org/cache/epub/`id'/pg`id'.txt" `"`page'"' gutenberg `k' "text/plain"
        if r(status) != 200 {
            display as text "book `id': " as error "no plain text could be fetched (status `=r(status)')"
            if inlist(r(status), 403, 429, 503) {
                display as error "the server asks to stop; try again much later"
                continue, break
            }
            continue
        }
        mata: _gly_web_bookrows("`cat'", "`new'", "`id'")
        mata: _gly_web_book(st_local("page"), st_local("new"))
        if !`stripped' {
            display as text "book `id': " as error "the start and end of the book were not found, so it is left out"
            frame `new': quietly drop in l
            continue
        }
        if `copyrighted' display as text "book `id': " as error "this book is under copyright (see the variable rights)"
        local ++got
    }
    if !`got' {
        display as error "no book could be fetched"
        exit 677
    }
    _gly_gutenberg_agreement
    return scalar requests = `requests'
end

* ---- web pages

program define _gly_pages, rclass
    syntax name(name=new), WHAT(string) VALue(string) LIMit(integer) PAUse(real)
    if "`what'" == "file" {
        mata: st_local("name", _gly_web_unquote(st_local("value")))
        capture confirm file `"`name'"'
        if _rc {
            display as error `"file(): `name' not found"'
            exit 601
        }
        mata: _gly_web_list(cat(st_local("name")), `limit')
    }
    else mata: _gly_web_list(_gly_web_words(st_local("value")), `limit')
    if !`count' {
        display as error "no addresses given"
        exit 198
    }
    local n 0
    forvalues i = 1/`count' {
        mata: _gly_web_start(st_local("i"))
        local hop 0
        local status .
        local problem
        local done 0
        while !`done' {
            mata: _gly_web_split(st_local("url"))
            if "`problem'" != "" continue, break
            * ---- may this address be asked? robots.txt of its site, read once per call
            mata: _gly_web_knows()
            if !`known' {
                local rurl `"`site'/robots.txt"'
                local rhop 0
                while 1 {
                    mata: st_local("wait", strofreal(_gly_web_wait(st_local("host"), strtoreal(st_local("pause")))))
                    if `wait' & `"$GLY_MOCK"' == "" sleep `wait'
                    tempfile robots
                    _gly_web_get `"`rurl'"' `"`robots'"' web `++n' "text/plain"
                    local rstatus = r(status)
                    local location `"`r(location)'"'
                    if !inrange(`rstatus', 300, 399) | `rhop' >= 5 continue, break
                    mata: _gly_web_join(st_local("rurl"), st_local("location"))
                    if "`joined'" == "" continue, break
                    local rurl `"`joined'"'
                    local ++rhop
                }
                mata: _gly_web_learn(st_local("robots"), `rstatus')
            }
            mata: _gly_web_may()
            if "`problem'" != "" continue, break
            * ---- the page
            mata: st_local("wait", strofreal(_gly_web_wait(st_local("host"), max((strtoreal(st_local("pause")), strtoreal(st_local("delay")))))))
            if `wait' & `"$GLY_MOCK"' == "" sleep `wait'
            tempfile page
            _gly_web_get `"`url'"' `"`page'"' web `++n' "text/html,application/xhtml+xml,text/plain"
            local status = r(status)
            local type `"`r(type)'"'
            local location `"`r(location)'"'
            if inrange(`status', 300, 399) {
                mata: _gly_web_join(st_local("url"), st_local("location"))
                if "`joined'" == "" local problem "redirected to an address that is not http or https"
                else if `hop' >= 5 local problem "too many redirects"
                else {
                    local url `"`joined'"'
                    local ++hop
                    continue
                }
                continue, break
            }
            if `status' == 0 {
                local problem "no complete answer (unknown host, no connection, too slow or over 20 MB)"
                local status .
            }
            else if `status' == 429 | `status' == 503 {
                local problem "the site asks to wait; no more requests to it in this collection"
                mata: _gly_web_shut(st_local("host"))
            }
            else if !inrange(`status', 200, 299) local problem "the site answered with status `status'"
            local done 1
        }
        frame `new' {
            quietly set obs `=_N + 1'
            quietly replace platform = "web" in l
            quietly replace repost = 0 in l
            mata: _gly_web_row()
        }
        if `"`problem'"' != "" {
            mata: st_local("shown", _gly_web_safe(st_local("given")))
            display as text `"`shown': "' as error `"`problem'"'
        }
    }
    mata: _gly_web_forget()
    return scalar requests = `n'
end

version 17.0
mata:

// ------------------------------------------------------------------ files and requests

string scalar _gly_web_read(string scalar path)
{
    real scalar fh
    string scalar all, piece

    if (!fileexists(path)) return("")
    fh = fopen(path, "r")
    all = ""
    while ((piece = fread(fh, 1000000)) != J(0, 0, "")) all = all + piece
    fclose(fh)
    if (substr(all, 1, 3) == char((239, 187, 191))) all = substr(all, 4, .)
    return(all)
}

void _gly_web_put(string scalar path, string scalar line)
{
    real scalar fh

    if (fileexists(path)) unlink(path)
    fh = fopen(path, "w")
    fput(fh, line)
    fclose(fh)
}

// what curl is told. The address has no quote, space or backslash (see _gly_web_clean).
void _gly_web_config(string scalar cfg, string scalar url, string scalar dest, string scalar hdr, string scalar accept)
{
    string scalar q
    real scalar fh

    q = char(34)
    if (fileexists(cfg)) unlink(cfg)
    fh = fopen(cfg, "w")
    fput(fh, "url = " + q + url + q)
    fput(fh, "output = " + q + subinstr(dest, char(92), "/") + q)
    fput(fh, "dump-header = " + q + subinstr(hdr, char(92), "/") + q)
    fput(fh, "silent")
    fput(fh, "globoff")
    fput(fh, "compressed")
    fput(fh, "proto = " + q + "=http,https" + q)
    // the catalog is large and the mirror can be slow
    fput(fh, "max-time = " + (strpos(url, "pg_catalog") ? "1800" : "120"))
    fput(fh, "max-filesize = " + (strpos(url, "pg_catalog") ? "200000000" : "20000000"))
    // a generic name: no name, address or e-mail of whoever runs it
    fput(fh, "user-agent = " + q + "gleanly (Stata; research)" + q)
    fput(fh, "header = " + q + "Accept: " + accept + q)
    fclose(fh)
}

// for the tests: a saved answer without a header file is a 200 of the type asked for
void _gly_web_okheader(string scalar hdr, string scalar accept)
{
    real scalar fh

    fh = fopen(hdr, "w")
    fput(fh, "HTTP/1.1 200 OK")
    fput(fh, "Content-Type: " + (strpos(accept, "text/html") ? "text/html" : "text/plain"))
    fclose(fh)
}

// status, content type and location of the last answer in a header file
// where an answer is kept for resume (as in _gly_docs.ado: a Mata function of an ado file is private to it)
string scalar _gly_cache(string scalar what)
{
    return(st_global("GLY_CACHE") + "/" + strofreal(hash1(what), "%12.0f") + "_" + strofreal(strlen(what)))
}

void _gly_web_header(string scalar path)
{
    string colvector lines
    string scalar line, low, type, location
    real scalar i, status

    status = 0
    type = location = ""
    lines = _gly_web_cut(subinstr(_gly_web_read(path), char(13), ""), char(10))
    for (i = 1; i <= rows(lines); i++) {
        line = strtrim(lines[i])
        low = strlower(line)
        if (substr(low, 1, 5) == "http/") {
            status = strtoreal(tokens(line)[2])
            type = location = ""
        }
        else if (substr(low, 1, 13) == "content-type:") type = strtrim(substr(line, 14, .))
        else if (substr(low, 1, 9) == "location:") location = strtrim(substr(line, 10, .))
    }
    st_local("status", strofreal(status == . ? 0 : status))
    st_local("ctype", subinstr(subinstr(subinstr(type, char(34), ""), char(96), ""), char(36), ""))
    st_local("location", _gly_web_clean(location))
}

// ------------------------------------------------------------------ addresses

// an address as it can be handed on: the characters that could break a command or a file are percent-encoded
string scalar _gly_web_clean(string scalar url)
{
    string rowvector bad, code
    real scalar i

    url = strtrim(url)
    bad = (char(9), char(10), char(13), " ", char(34), char(92), char(96), char(36), "<", ">", "{", "}", "|", "^")
    code = ("%09", "%0A", "%0D", "%20", "%22", "%5C", "%60", "%24", "%3C", "%3E", "%7B", "%7D", "%7C", "%5E")
    for (i = 1; i <= cols(bad); i++) url = subinstr(url, bad[i], code[i])
    return(url)
}

string scalar _gly_web_safe(string scalar s)
{
    return(_gly_web_clean(s))
}

// the words of an option, without the quotes around them
string colvector _gly_web_words(string scalar value)
{
    return(cols(tokens(value)) ? tokens(value)' : J(0, 1, ""))
}

string scalar _gly_web_unquote(string scalar value)
{
    return(cols(tokens(value)) ? invtokens(tokens(value)) : "")
}

// the addresses of a list: blank lines, lines that begin with # and repeats are left out
void _gly_web_list(string colvector x, real scalar limit)
{
    string scalar line
    real scalar i, n
    transmorphic seen

    seen = asarray_create()
    n = 0
    for (i = 1; i <= rows(x); i++) {
        line = strtrim(subinstr(subinstr(x[i], char(13), ""), char(9), " "))
        if (substr(line, 1, 3) == char((239, 187, 191))) line = substr(line, 4, .)
        if (line == "" | substr(line, 1, 1) == "#") continue
        if (asarray_contains(seen, line)) continue
        if (limit > 0 & n >= limit) break
        asarray(seen, line, 1)
        st_local("address" + strofreal(++n), line)
    }
    st_local("count", strofreal(n))
    // what is known about sites, for this call only
    rmexternal("gly_web_rules")
    rmexternal("gly_web_seen")
}

void _gly_web_start(string scalar i)
{
    string scalar given

    given = st_local("address" + i)
    st_local("given", given)
    st_local("url", _gly_web_clean(given))
}

// scheme, host and path of an address; problem says why it is refused. The fragment is dropped.
void _gly_web_split(string scalar url)
{
    string scalar scheme, host, path, rest
    real scalar at

    if (!ustrregexm(url, "^([a-zA-Z][a-zA-Z0-9+.\-]*)://([^/?#]*)([^#]*)")) {
        st_local("problem", "not an http or https address")
        return
    }
    scheme = strlower(ustrregexs(1))
    host = strlower(ustrregexs(2))
    path = ustrregexs(3)
    if (scheme != "http" & scheme != "https") {
        st_local("problem", "only http and https addresses are read")
        return
    }
    if (strpos(host, "@")) {
        st_local("problem", "an address with a user name or password is not read")
        return
    }
    if (host == "") {
        st_local("problem", "the address names no site")
        return
    }
    if (substr(path, 1, 1) != "/") path = "/" + path
    st_local("host", host)
    st_local("site", scheme + "://" + host)
    st_local("path", path)
    st_local("url", scheme + "://" + host + path)
}

// the address a redirect leads to; empty if it is not http or https
void _gly_web_join(string scalar base, string scalar to)
{
    string scalar out, site, path
    real scalar at

    out = ""
    if (ustrregexm(base, "^(https?://[^/?#]*)([^?#]*)")) {
        site = ustrregexs(1)
        path = ustrregexs(2)
        if (to == "") out = ""
        else if (ustrregexm(to, "^[a-zA-Z][a-zA-Z0-9+.\-]*:")) out = ustrregexm(to, "^(?i)https?://") ? to : ""
        else if (substr(to, 1, 2) == "//") out = substr(site, 1, strpos(site, ":")) + to
        else if (substr(to, 1, 1) == "/") out = site + to
        else if (substr(to, 1, 1) == "?") out = site + (path == "" ? "/" : path) + to
        else {
            at = strrpos(path, "/")
            out = site + (at ? substr(path, 1, at) : "/") + to
        }
    }
    st_local("joined", out)
}

// ------------------------------------------------------------------ robots.txt (RFC 9309)

// rows: "allow <pattern>", "disallow <pattern>", "delay <seconds>", of the group for gleanly, else of the group for *
string colvector _gly_web_rules(string scalar text)
{
    string colvector lines, mine, star
    string scalar line, key, value
    real scalar i, at, named, ours, any, open, found

    mine = star = J(0, 1, "")
    ours = any = open = found = 0
    lines = _gly_web_cut(subinstr(text, char(13), char(10)), char(10))
    for (i = 1; i <= rows(lines); i++) {
        line = lines[i]
        if (at = strpos(line, "#")) line = substr(line, 1, at - 1)
        if (!(at = strpos(line, ":"))) continue
        key = strlower(strtrim(substr(line, 1, at - 1)))
        value = strtrim(substr(line, at + 1, .))
        if (key == "user-agent") {
            // several names in a row share one group
            if (!open) ours = any = 0
            open = 1
            named = strlower(value) == "gleanly"
            if (named) ours = found = 1
            if (value == "*") any = 1
            continue
        }
        if (key != "allow" & key != "disallow" & key != "crawl-delay") continue
        open = 0
        if (value == "") continue
        line = (key == "crawl-delay" ? "delay" : key) + " " + value
        if (ours) mine = mine \ line
        if (any) star = star \ line
    }
    return(found ? mine : star)
}

real scalar _gly_web_matches(string scalar pattern, string scalar path)
{
    string scalar re
    string rowvector special
    real scalar i, whole

    whole = substr(pattern, strlen(pattern), 1) == "$"
    if (whole) pattern = substr(pattern, 1, strlen(pattern) - 1)
    re = subinstr(pattern, char(92), char(92) + char(92))
    special = (".", "+", "?", "(", ")", "[", "]", "{", "}", "|", "^", "$")
    for (i = 1; i <= cols(special); i++) re = subinstr(re, special[i], char(92) + special[i])
    re = "^" + subinstr(re, "*", ".*") + (whole ? "$" : "")
    return(ustrregexm(path, re))
}

// the longest rule that matches decides; on a tie, allow
real scalar _gly_web_allowed(string colvector rules, string scalar path)
{
    string scalar pattern
    real scalar i, allow, disallow, at

    allow = disallow = -1
    for (i = 1; i <= rows(rules); i++) {
        at = strpos(rules[i], " ")
        pattern = substr(rules[i], at + 1, .)
        if (substr(rules[i], 1, at - 1) == "delay") continue
        if (!_gly_web_matches(pattern, path)) continue
        if (substr(rules[i], 1, at - 1) == "allow") allow = max((allow, strlen(pattern)))
        else disallow = max((disallow, strlen(pattern)))
    }
    return(disallow < 0 | allow >= disallow)
}

// what is known of the sites met in this call
void _gly_web_knows()
{
    external transmorphic gly_web_rules

    if (eltype(gly_web_rules) == "real") gly_web_rules = asarray_create()
    st_local("known", strofreal(asarray_contains(gly_web_rules, st_local("site"))))
}

// status 2xx: the rules of the file; 4xx: everything allowed; anything else: nothing (RFC 9309)
void _gly_web_learn(string scalar file, real scalar status)
{
    external transmorphic gly_web_rules
    string colvector rules

    if (status >= 200 & status < 300) rules = _gly_web_rules(_gly_web_read(file))
    else if (status >= 400 & status < 500 & status != 429) rules = J(0, 1, "")
    else rules = "unreachable"
    asarray(gly_web_rules, st_local("site"), rules)
}

void _gly_web_may()
{
    external transmorphic gly_web_rules, gly_web_seen
    string colvector rules
    real scalar i, delay

    rules = asarray(gly_web_rules, st_local("site"))
    delay = 0
    if (rows(rules) == 1) if (rules[1] == "unreachable") {
        st_local("problem", "robots.txt of the site could not be read, so the page is not asked for")
        return
    }
    for (i = 1; i <= rows(rules); i++) if (substr(rules[i], 1, 6) == "delay ") delay = strtoreal(substr(rules[i], 7, .))
    if (delay == .) delay = 0
    if (delay > 60) {
        st_local("problem", "robots.txt asks for more than 60 seconds between requests; fetch this page yourself")
        return
    }
    st_local("delay", strofreal(delay))
    if (!_gly_web_allowed(rules, st_local("path"))) st_local("problem", "robots.txt of the site does not allow it")
    else if (asarray_contains(gly_web_seen, "shut " + st_local("host"))) st_local("problem", "not asked: the site asked to wait")
}

// milliseconds to wait before the next request to a host: 0 for the first
real scalar _gly_web_wait(string scalar host, real scalar pause)
{
    external transmorphic gly_web_seen
    real scalar before

    if (eltype(gly_web_seen) == "real") gly_web_seen = asarray_create()
    before = asarray_contains(gly_web_seen, host)
    asarray(gly_web_seen, host, 1)
    // at least one second between requests to one host
    return(before ? round(1000 * max((pause, 1))) : 0)
}

void _gly_web_shut(string scalar host)
{
    external transmorphic gly_web_seen

    asarray(gly_web_seen, "shut " + host, 1)
}

void _gly_web_forget()
{
    rmexternal("gly_web_rules")
    rmexternal("gly_web_seen")
}

// ------------------------------------------------------------------ text

string scalar _gly_web_utf8(string scalar s, string scalar type)
{
    string scalar charset, out

    charset = ""
    if (ustrregexm(type, "(?i)charset\s*=\s*[" + char(34) + "']?([A-Za-z0-9_\-:]+)")) charset = strlower(ustrregexs(1))
    else if (ustrregexm(substr(s, 1, 5000), "(?i)<meta[^>]{0,200}?charset\s*=\s*[" + char(34) + "']?([A-Za-z0-9_\-:]+)")) charset = strlower(ustrregexs(1))
    if (charset == "utf-8" | charset == "utf8") return(ustrfix(s))
    if (charset == "" & !ustrinvalidcnt(s)) return(s)
    if (charset == "" | charset == "iso-8859-1" | charset == "us-ascii") charset = "windows-1252"
    out = ustrfrom(s, charset, 1)
    return(out == "" ? ustrfix(s) : out)
}

// the characters written as &name; or &#number; (the common ones)
string scalar _gly_web_entities(string scalar s)
{
    string rowvector name
    real rowvector code
    string scalar found
    real scalar i, c, n

    if (!strpos(s, "&")) return(s)
    n = 0
    while (n++ < 2000 & ustrregexm(s, "&#([xX][0-9a-fA-F]{1,6}|[0-9]{1,7});")) {
        found = ustrregexs(1)
        if (strlower(substr(found, 1, 1)) == "x") c = _gly_web_hex(substr(found, 2, .))
        else c = strtoreal(found)
        // some pages give the numbers of windows-1252
        if (c >= 128 & c <= 159) s = subinstr(s, "&#" + found + ";", ustrfrom(char(c), "windows-1252", 1))
        else s = subinstr(s, "&#" + found + ";", c > 8 & c < 1114112 ? uchar(c) : " ")
    }
    name = ("lt", "gt", "quot", "apos", "nbsp", "mdash", "ndash", "hellip", "lsquo", "rsquo", "ldquo", "rdquo", "sbquo", "bdquo",
        "laquo", "raquo", "bull", "middot", "copy", "reg", "trade", "deg", "euro", "pound", "yen", "cent", "sect", "para", "times",
        "divide", "plusmn", "frac12", "auml", "ouml", "uuml", "Auml", "Ouml", "Uuml", "szlig", "aacute", "eacute", "iacute",
        "oacute", "uacute", "agrave", "egrave", "ograve", "ugrave", "acirc", "ecirc", "icirc", "ocirc", "ucirc", "ntilde",
        "ccedil", "aring", "oslash", "aelig", "Eacute", "Aring", "Oslash", "AElig", "Ccedil", "shy", "larr", "rarr", "prime", "iuml", "euml", "yuml")
    code = (60, 62, 34, 39, 32, 8212, 8211, 8230, 8216, 8217, 8220, 8221, 8218, 8222, 171, 187, 8226, 183, 169, 174, 8482, 176,
        8364, 163, 165, 162, 167, 182, 215, 247, 177, 189, 228, 246, 252, 196, 214, 220, 223, 225, 233, 237, 243, 250, 224, 232,
        242, 249, 226, 234, 238, 244, 251, 241, 231, 229, 248, 230, 201, 197, 216, 198, 199, 173, 8592, 8594, 8242, 239, 235, 255)
    for (i = 1; i <= cols(name); i++) {
        s = subinstr(s, "&" + name[i] + ";", name[i] == "shy" ? "" : uchar(code[i]))
    }
    return(subinstr(s, "&amp;", "&"))
}

real scalar _gly_web_hex(string scalar h)
{
    real scalar i, v

    v = 0
    h = strlower(h)
    for (i = 1; i <= strlen(h); i++) v = 16 * v + strpos("0123456789abcdef", substr(h, i, 1)) - 1
    return(v)
}

// spaces squeezed, lines trimmed, empty lines removed
string scalar _gly_web_squeeze(string scalar s)
{
    s = subinstr(s, uchar(160), " ")
    s = ustrregexra(s, "[ \t\f\x0B\r]+", " ")
    s = ustrregexra(s, " ?\n[ \n]*", char(10))
    return(ustrregexra(s, "^[ \n]+|[ \n]+$", ""))
}

// the pieces of a text between a separator: lines, or what stands between the "<" of a page
string colvector _gly_web_cut(string scalar s, string scalar sep)
{
    string colvector out
    string scalar window
    real scalar at, from, n, len, size

    out = J(1024, 1, "")
    n = 0
    len = strlen(s)
    from = 1
    size = 4096
    while (from <= len) {
        window = substr(s, from, size)
        at = strpos(window, sep)
        if (!at & from + size <= len) {
            size = 2 * size
            continue
        }
        if (n >= rows(out)) out = out \ J(rows(out), 1, "")
        out[++n] = at ? substr(window, 1, at - 1) : window
        from = at ? from + at : len + 1
        size = 4096
    }
    return(n ? out[|1 \ n|] : J(1, 1, ""))
}

string scalar _gly_web_attr(string scalar tag, string scalar name)
{
    if (!ustrregexm(tag, "(?i)[\s/]" + name + "\s*=\s*(?:" + char(34) + "([^" + char(34) + "]*)" + char(34) + "|'([^']*)'|([^\s" + char(34) + "'>]+))")) return("")
    return(ustrregexs(1) + ustrregexs(2) + ustrregexs(3))
}

// a date as written in a page, as UTC "YYYY-MM-DDTHH:MM:SS"; empty if it is not of that form
string scalar _gly_web_date(string scalar x)
{
    string scalar day, zone
    real scalar t, shift

    x = strtrim(x)
    if (!ustrregexm(x, "^([0-9]{4}-[0-9]{2}-[0-9]{2})(?:[T ]([0-9]{2}:[0-9]{2})(:[0-9]{2})?(?:\.[0-9]+)?\s*(Z|[+\-][0-9]{2}:?[0-9]{2})?)?")) return("")
    day = ustrregexs(1)
    if (date(day, "YMD") == .) return("")
    t = clock(day + " " + (ustrregexs(2) == "" ? "00:00" : ustrregexs(2)) + (ustrregexs(3) == "" ? ":00" : ustrregexs(3)), "YMDhms")
    if (t == .) return("")
    zone = subinstr(ustrregexs(4), ":", "")
    if (strlen(zone) == 5) {
        shift = 3600000 * strtoreal(substr(zone, 2, 2)) + 60000 * strtoreal(substr(zone, 4, 2))
        t = substr(zone, 1, 1) == "+" ? t - shift : t + shift
    }
    return(subinstr(strofreal(t, "%tcCCYY-NN-DD_HH:MM:SS"), " ", "T"))
}

// the readable text of a page: scripts, menus, footers and forms' controls left out; main or article if it has one.
// Returns (title, date, language, text)
string rowvector _gly_web_extract(string scalar html)
{
    string colvector part, stack
    string scalar chunk, tag, name, after, raw, held, all, main, article, title, h1, date, lang, ld, timed, key, content, meta_title,
        classes, role
    real scalar i, j, depth, closing, skip, inmain, inarticle, inh1, comment, drop, at

    part = _gly_web_cut(html, "<")
    stack = J(512, 1, "")
    depth = skip = inmain = inarticle = inh1 = comment = 0
    raw = held = all = main = article = title = h1 = date = lang = ld = timed = meta_title = ""
    for (i = 1; i <= rows(part); i++) {
        chunk = part[i]
        if (comment) {
            if (!(at = strpos(chunk, "-->"))) continue
            comment = 0
            after = substr(chunk, at + 3, .)
        }
        else if (raw != "") {
            // inside script, style, title and the like only their end counts
            if (strlower(substr(chunk, 1, strlen(raw) + 1)) != "/" + raw) {
                held = held + (held == "" ? "" : "<") + chunk
                continue
            }
            if (raw == "title" & title == "") title = held
            if (raw == "script" & date == "") {
                if (ustrregexm(held, char(34) + "datePublished" + char(34) + "\s*:\s*" + char(34) + "([^" + char(34) + "]+)" + char(34))) ld = ustrregexs(1)
            }
            raw = held = ""
            at = strpos(chunk, ">")
            after = at ? substr(chunk, at + 1, .) : ""
        }
        else if (i == 1) after = chunk
        else if (substr(chunk, 1, 3) == "!--") {
            if (!(at = strpos(chunk, "-->"))) {
                comment = 1
                continue
            }
            after = substr(chunk, at + 3, .)
        }
        else if (!ustrregexm(substr(chunk, 1, 1), "[A-Za-z/!?]")) after = "<" + chunk
        else if (ustrregexm(chunk, "^([^>" + char(34) + "']*+(?:(?:" + char(34) + "[^" + char(34) + "]*+" + char(34) + "|'[^']*+')[^>" + char(34) + "']*+)*+)>")) {
            tag = ustrregexs(1)
            after = substr(chunk, strlen(tag) + 2, .)
            closing = substr(tag, 1, 1) == "/"
            name = ustrregexm(tag, "^/?([A-Za-z][A-Za-z0-9:\-]*)") ? strlower(ustrregexs(1)) : ""
            if (name == "") {
            }
            else if (closing) {
                for (j = depth; j >= 1; j--) if (stack[j] == name) break
                if (j >= 1) {
                    depth = j - 1
                    if (skip > depth) skip = 0
                    if (inmain > depth) inmain = 0
                    if (inarticle > depth) inarticle = 0
                    if (inh1 > depth) inh1 = 0
                }
                if (ustrregexm(name, "^(p|div|li|h[1-6]|tr|table|section|article|main|ul|ol|blockquote|pre|header|dt|dd|figcaption)$")) after = char(10) + after
            }
            else {
                if (name == "html" & lang == "") lang = _gly_web_attr(tag, "lang")
                if (name == "meta") {
                    key = strlower(_gly_web_attr(tag, "property"))
                    if (key == "") key = strlower(_gly_web_attr(tag, "name"))
                    if (key == "") key = strlower(_gly_web_attr(tag, "itemprop"))
                    content = _gly_web_attr(tag, "content")
                    if (key == "og:title") meta_title = content
                    if (date == "" & ustrregexm(key, "^(article:published_time|datepublished|date|dc\.date|dc\.date\.issued|dcterms\.date|dcterms\.created|pubdate|publishdate|citation_publication_date|parsely-pub-date)$")) date = _gly_web_date(content)
                }
                if (name == "time" & timed == "") timed = _gly_web_date(_gly_web_attr(tag, "datetime"))
                if (ustrregexm(name, "^(p|div|br|li|h[1-6]|tr|table|section|article|main|ul|ol|blockquote|pre|header|dt|dd|figcaption|hr)$")) {
                    after = char(10) + after
                    // a paragraph or list item left open ends where the next block begins
                    if (depth) if (stack[depth] == "p" | (stack[depth] == "li" & name == "li")) {
                        depth--
                        if (skip > depth) skip = 0
                    }
                }
                else if (name == "td" | name == "th") after = " " + after
                if (!ustrregexm(name, "^(area|base|br|col|embed|hr|img|input|link|meta|param|source|track|wbr)$") & substr(tag, strlen(tag), 1) != "/") {
                    if (depth >= rows(stack)) stack = stack \ J(rows(stack), 1, "")
                    stack[++depth] = name
                    if (!skip & !ustrregexm(name, "^(html|body|main|article)$")) {
                        drop = ustrregexm(name, "^(noscript|template|svg|canvas|iframe|object|nav|aside|footer|button|select|dialog)$")
                        if (name == "header" & !inarticle & !inmain) drop = 1
                        role = strlower(_gly_web_attr(tag, "role"))
                        if (ustrregexm(role, "^(navigation|banner|contentinfo|complementary|search|dialog|menu)$")) drop = 1
                        if (strlower(_gly_web_attr(tag, "aria-hidden")) == "true" | ustrregexm(" " + tag + " ", "(?i)\shidden(\s|=|/)") & !ustrregexm(tag, "=\s*[" + char(34) + "'][^" + char(34) + "']*\shidden")) drop = 1
                        classes = " " + strlower(_gly_web_attr(tag, "class") + " " + _gly_web_attr(tag, "id")) + " "
                        if (ustrregexm(classes, " (nav|navbar|navigation|menu|sidebar|footer|breadcrumb|breadcrumbs|cookie|cookie-banner|cookies|share|sharing|social|advert|advertisement|ads|skip-link) ")) drop = 1
                        if (drop) skip = depth
                    }
                    if (name == "main" & !inmain) inmain = depth
                    if (name == "article" & !inarticle) inarticle = depth
                    if (name == "h1" & !inh1 & h1 == "") inh1 = depth
                    if (ustrregexm(name, "^(script|style|title|textarea)$")) {
                        raw = name
                        held = after
                        continue
                    }
                }
            }
        }
        else after = "<" + chunk
        if (skip | after == "") continue
        chunk = subinstr(after, char(13), " ")
        // the line breaks of the source are spaces; those put in above stay
        if (substr(chunk, 1, 1) == char(10)) chunk = char(10) + subinstr(substr(chunk, 2, .), char(10), " ")
        else chunk = subinstr(chunk, char(10), " ")
        all = all + chunk
        if (inmain) main = main + chunk
        if (inarticle) article = article + chunk
        if (inh1) h1 = h1 + chunk
    }
    all = _gly_web_squeeze(_gly_web_entities(all))
    main = _gly_web_squeeze(_gly_web_entities(main))
    article = _gly_web_squeeze(_gly_web_entities(article))
    if (main != "") all = main
    else if (article != "") all = article
    if (meta_title != "") title = meta_title
    if (title == "") title = h1
    title = subinstr(_gly_web_squeeze(_gly_web_entities(title)), char(10), " ")
    if (date == "") date = _gly_web_date(ld)
    if (date == "") date = timed
    return((title, date, strlower(lang), all))
}

// the row of one address
void _gly_web_row()
{
    string scalar problem, type, body, file
    string rowvector got
    real scalar n, status

    n = st_nobs()
    problem = st_local("problem")
    status = strtoreal(st_local("status"))
    st_sstore(n, "id", st_local("given"))
    st_sstore(n, "url", st_local("url"))
    st_store(n, "status", status)
    if (problem == "") {
        type = strlower(st_local("type"))
        file = st_local("page")
        body = _gly_web_read(file)
        if (type != "" & !strpos(type, "text/html") & !strpos(type, "xhtml") & !strpos(type, "text/plain")) {
            problem = "not a web page or a plain text (" + ustrregexra(type, ";.*$", "") + ")"
        }
        else {
            body = _gly_web_utf8(body, type)
            if (strpos(type, "text/plain")) got = ("", "", "", _gly_web_squeeze(subinstr(body, char(13), "")))
            else got = _gly_web_extract(body)
            st_sstore(n, "title", got[1])
            st_sstore(n, "date", got[2])
            st_sstore(n, "language", got[3])
            st_sstore(n, "text", got[4])
            if (got[4] == "") problem = "no text found (the page may be built by JavaScript)"
        }
        st_local("problem", problem)
    }
    st_sstore(n, "problem", problem)
}

// ------------------------------------------------------------------ Project Gutenberg

// numbers from what book() was given: numbers or addresses of gutenberg.org
void _gly_web_bookids(string scalar value)
{
    string rowvector words
    string scalar ids, bad, w
    real scalar i

    words = tokens(subinstr(value, ",", " "))
    ids = bad = ""
    for (i = 1; i <= cols(words); i++) {
        w = words[i]
        if (ustrregexm(w, "^[0-9]{1,7}$")) ids = ids + " " + w
        else if (ustrregexm(w, "^(?i)https?://(?:www\.)?gutenberg\.org/(?:ebooks|cache/epub|files)/([0-9]{1,7})(?:[/.?#].*)?$")) ids = ids + " " + ustrregexs(1)
        else bad = "yes"
    }
    st_local("ids", invtokens(_gly_web_once(tokens(ids))))
    st_local("bad", bad)
}

string rowvector _gly_web_once(string rowvector x)
{
    string rowvector out
    real scalar i

    out = J(1, 0, "")
    for (i = 1; i <= cols(x); i++) if (!anyof(out, x[i])) out = out, x[i]
    return(out)
}

// the rows of the catalog frame (all, or the one of a number), added to the result
void _gly_web_bookrows(string scalar cat, string scalar res, string scalar id)
{
    string scalar old
    string matrix x
    real scalar i, n

    old = st_framecurrent()
    st_framecurrent(cat)
    x = st_nobs() ? st_sdata(., ("id", "date", "title", "language", "authors", "subjects", "locc", "shelves")) : J(0, 8, "")
    st_framecurrent(res)
    for (i = 1; i <= rows(x); i++) {
        if (id != "" & x[i, 1] != id) continue
        st_addobs(1)
        n = st_nobs()
        st_sstore(n, ("platform", "id", "date", "title", "language", "author", "subjects", "locc", "category"),
            ("gutenberg", x[i, 1], x[i, 2], subinstr(subinstr(x[i, 3], char(13), ""), char(10), " "), x[i, 4], x[i, 5], x[i, 6], x[i, 7], x[i, 8]))
        st_sstore(n, "url", "https://www.gutenberg.org/ebooks/" + x[i, 1])
    }
    st_framecurrent(old)
}

// the text of a book without the header and the licence of Project Gutenberg, into the last row of the result
void _gly_web_book(string scalar file, string scalar res)
{
    string scalar s, head, line, body, old, rights
    real scalar at, nl, i

    st_local("stripped", "0")
    st_local("copyrighted", "0")
    s = subinstr(_gly_web_read(file), char(13), "")
    if (ustrinvalidcnt(s)) s = ustrfix(s)
    if (!ustrregexm(s, "(?m)^\*\*\* ?START OF (?:THE|THIS) PROJECT GUTENBERG E(?:BOOK|TEXT)[^\n]*$")) return
    line = ustrregexs(0)
    at = strpos(s, line)
    head = substr(s, 1, at - 1)
    body = substr(s, at + strlen(line), .)
    // a long title can carry the end of that line onto the next ones
    if (!ustrregexm(line, "\*\*\*\s*$")) {
        for (i = 1; i <= 3; i++) {
            if (!(nl = strpos(substr(body, 2, .), char(10)))) break
            line = substr(body, 2, nl - 1)
            body = substr(body, nl + 1, .)
            if (strpos(line, "***")) break
        }
    }
    if (!ustrregexm(body, "(?m)^\*\*\* ?END OF (?:THE|THIS) PROJECT GUTENBERG E(?:BOOK|TEXT)")) return
    body = substr(body, 1, strpos(body, ustrregexs(0)) - 1)
    // older files close with one more line of their own
    body = ustrregexra(body, "(?i)\n[ \t]*End of (?:the |this )?Project Gutenberg[^\n]*\s*$", "")
    body = ustrregexra(body, "^\n+|\s+$", "")
    if (body == "") return
    rights = "public domain in the USA"
    if (ustrregexm(head, "(?i)copyrighted project gutenberg")) {
        rights = "copyrighted: see the licence on the page of the book"
        st_local("copyrighted", "1")
    }
    old = st_framecurrent()
    st_framecurrent(res)
    st_sstore(st_nobs(), "text", body)
    st_sstore(st_nobs(), "rights", rights)
    st_framecurrent(old)
    st_local("stripped", "1")
}
end
