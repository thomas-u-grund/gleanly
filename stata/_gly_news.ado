*! version 1.0.0  29dec2026  gleanly news: what was added, changed or removed
program define _gly_news
    version 17.0
    syntax [, OFFline]
    quietly findfile gleanly_news.txt
    local mine `"`r(fn)'"'
    mata: _gly_news_show(st_local("mine"), "")
    if "`offline'" != "" exit
    local url "$GLY_NEWS_URL"
    if `"`url'"' == "" local url "https://raw.githubusercontent.com/thomas-u-grund/gleanly/main/stata/gleanly_news.txt"
    tempfile online
    capture quietly copy `"`url'"' `"`online'"', replace
    display ""
    if _rc {
        display as text "Could not look online for newer entries (no connection, or the repository is not public yet)."
        exit
    }
    mata: st_local("have", _gly_news_date(st_local("mine")))
    mata: st_local("there", _gly_news_date(st_local("online")))
    if "`there'" > "`have'" {
        display as result "Newer than what you have installed:"
        mata: _gly_news_show(st_local("online"), st_local("have"))
        display as text "To update, run the install line again with replace (see help gleanly)."
    }
    else display as text "Nothing newer online."
end

version 17.0
mata:
// the date of the newest entry
string scalar _gly_news_date(string scalar file)
{
    string colvector lines
    string scalar best
    real scalar i

    lines = cat(file)
    best = ""
    for (i = 1; i <= rows(lines); i++) {
        if (regexm(lines[i], "^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]")) {
            if (regexs(0) > best) best = regexs(0)
        }
    }
    return(best)
}

// the entries after a date ("" for all); braces from a downloaded file are not read as markup
void _gly_news_show(string scalar file, string scalar after)
{
    string colvector lines
    real scalar i, show

    lines = cat(file)
    show = 0
    for (i = 1; i <= rows(lines); i++) {
        if (regexm(lines[i], "^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]")) {
            show = regexs(0) > after
            if (show) printf("\n")
        }
        if (show & strtrim(lines[i]) != "") printf("{txt}%s\n", subinstr(subinstr(lines[i], "{", "("), "}", ")"))
    }
}
end
