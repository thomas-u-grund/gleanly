*! version 1.0.0  28dec2026  _gly_parse: one saved answer of a social network into a table of posts (gleanly)
* Copyright (C) 2026 Thomas Grund. GPL-3 or later; see COPYING.exception.
program _gly_parse, rclass
	version 17.0
	syntax , MODE(integer) FILE(string) [MAXrows(integer 5000)]
	_gly_plugin
	confirm file `"`file'"'
	clear
	quietly set obs `maxrows'
	local i = 0
	foreach v in post_id account created reply_to_post reply_to_account repost_of_post repost_of_account quote_of_post quote_of_account mentions hashtags urls text lang account_id reply_to_account_id n_replies n_reposts n_likes n_quotes post_url display_name title {
		local ++i
		local w = cond(inlist(`i', 10, 11, 12, 13, 23), 2045, 244)
		quietly generate str`w' `v' = ""
	}
	scalar _gl_n = .
	capture erase `"`file'.long"'
	plugin call _gly_json post_id-title, `"`mode' `file'"'
	local n = scalar(_gl_n)
	if `n' == -2 {
		di as err `"the file is not valid JSON: `file'"'
		exit 3300
	}
	if `n' == -3 {
		di as err `"the response has an unknown form (an error message of the platform?): `file'"'
		exit 3300
	}
	if scalar(_gl_total) > `maxrows' {
		di as err "the response has " scalar(_gl_total) " posts; maxrows(`maxrows') is too small."
		exit 1003
	}
	if `n' == 0 quietly drop in 1/l
	else quietly keep in 1/`n'
	// texts longer than a str# variable holds
	if `n' > 0 {
		mata: _gly_long(st_local("file") + ".long")
	}
	capture erase `"`file'.long"'
	return scalar n = `n'
	return local cursor `"`gl_cursor'"'
end

program _gly_plugin
	version 17.0
	if strpos("`c(machine_type)'", "Mac") == 1 local plat "macos"
	else if "`c(os)'" == "Windows" local plat "windows"
	else local plat "unix"
	// load the plugin once per session
	if "$GLY_JSON" == "" {
		capture quietly findfile gly_json_`plat'.plugin
		if _rc {
			di as err "the plugin gly_json_`plat'.plugin was not found; reinstall gleanly"
			exit 601
		}
		global GLY_JSON `"`r(fn)'"'
	}
	// every time: clear all and program drop forget the plugin but keep the global (110: it is already there)
	capture program _gly_json, plugin using(`"$GLY_JSON"')
	if _rc & _rc != 110 exit _rc
end

version 17.0
mata:
void _gly_long(string scalar path)
{
    real scalar fh, row, n
    string scalar head, text
    string rowvector parts

    if (!fileexists(path)) return
    fh = fopen(path, "r")
    head = fget(fh)
    if (head != J(0, 0, "")) stata("quietly recast strL text")
    while (head != J(0, 0, "")) {
        parts = tokens(head)
        row = strtoreal(parts[1])
        n = strtoreal(parts[2])
        text = fread(fh, n)
        st_sstore(row, "text", text)
        (void) fread(fh, 1)
        head = fget(fh)
    }
    fclose(fh)
}
end
