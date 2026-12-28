*! version 1.0.0  28dec2026  _gly_key: one key or login for gleanly: from the environment, else from the keys file
* r(value) is empty if there is none. Never displays a value.
program define _gly_key, rclass
    version 17.0
    syntax name(name=key id="key") [, KEYFile(string)]
    local up = strupper("`key'")
    local v : environment GLEANLY_`up'
    if `"`v'"' == "" local v : environment TX_`up'
    * names that nwgleanly uses for the same things
    local old = cond("`key'" == "bluesky_app_password", "bluesky_password", cond("`key'" == "mastodon_token", "mastodon_key", "`key'_key"))
    if inlist("`key'", "bluesky_handle", "mastodon_server", "sec_contact") local old `key'
    if `"`v'"' == "" {
        _gly_keypath, keyfile(`"`keyfile'"')
        local path `"`r(path)'"'
        local own = `r(default)'
        _gly_keyread `"`path'"' `key'
        local v `"`r(value)'"'
        * files of nwgleanly and of tx gleanly are still read, but only when no other file is named
        if `"`v'"' == "" & `own' {
            local home : environment `=cond("`c(os)'" == "Windows", "USERPROFILE", "HOME")'
            _gly_keyread `"`home'/.nwgleanly/credentials"' `old'
            local v `"`r(value)'"'
            if `"`v'"' == "" {
                _gly_keyread `"`c(sysdir_personal)'tx_keys.txt"' `key'
                local v `"`r(value)'"'
            }
        }
    }
    return local value `"`v'"'
end

* the keys file: keyfile(), else GLEANLY_CONFIG, else ~/.gleanly/keys.txt
program define _gly_keypath, rclass
    syntax [, KEYFile(string)]
    local p `"`keyfile'"'
    if `"`p'"' == "" local p `"$GLY_CONFIG"'
    if `"`p'"' == "" local p : environment GLEANLY_CONFIG
    local default = `"`p'"' == ""
    if `default' {
        local h : environment `=cond("`c(os)'" == "Windows", "USERPROFILE", "HOME")'
        local p `"`h'/.gleanly/keys.txt"'
    }
    local p = subinstr(`"`p'"', "\", "/", .)
    return local path `"`p'"'
    return scalar default = `default'
end

* one value from a file of "name = value" lines; a file that others can read is refused (macOS, Linux)
program define _gly_keyread, rclass
    args path key
    return local value ""
    capture confirm file `"`path'"'
    if _rc exit
    local val ""
    mata: _gly_keyline(st_local("path"), st_local("key"))
    if `"`val'"' == "" exit
    if "`c(os)'" != "Windows" {
        tempfile t
        if strpos("`c(machine_type)'", "Mac") == 1 quietly shell stat -f %Lp "`path'" > "`t'" 2>&1
        else quietly shell stat -c %a "`path'" > "`t'" 2>&1
        mata: st_local("mode", strtrim(invtokens(cat(st_local("t"))')))
        if !regexm("`mode'", "^[0-7]*[0-7]00$") {
            display as error "{p 0 0 2}The keys file `path' can be read by other users (permissions `mode'). Run {bf:shell chmod 600 `path'} and try again.{p_end}"
            exit 198
        }
    }
    return local value `"`val'"'
end

version 17.0
mata:
void _gly_keyline(string scalar path, string scalar key)
{
    string colvector x
    string scalar value
    real scalar i, at

    x = cat(path)
    for (i = 1; i <= rows(x); i++) {
        at = strpos(x[i], "=")
        if (!at | substr(strtrim(x[i]), 1, 1) == "#") continue
        if (strlower(strtrim(substr(x[i], 1, at - 1))) != key) continue
        value = strtrim(substr(x[i], at + 1, .))
        if (strlen(value) > 1) if (substr(value, 1, 1) == substr(value, -1, 1) & (substr(value, 1, 1) == char(34) | substr(value, 1, 1) == char(39))) value = substr(value, 2, strlen(value) - 2)
        st_local("val", value)
    }
}
end
