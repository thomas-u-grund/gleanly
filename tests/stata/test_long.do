// texts longer than a str# variable holds are kept whole (strL), from every social reader
args repo
clear all
set more off
global GLY_CONFIG "`c(pwd)'/no_keys.txt"
adopath ++ "`repo'"
foreach p in macos unix windows {
    adopath ++ "`repo'/lib/plugins/`p'"
}
tempfile t
local mock "`t'_mock"
mkdir "`mock'"
mata:
void w(string scalar path, string scalar line)
{
    real scalar fh
    fh = fopen(path, "w")
    fput(fh, line)
    fclose(fh)
}
many = 3000 * "word "
w(st_local("mock") + "/github_1.json", `"{"id":1,"number":7,"title":"T","body":""' + many + `"","repository_url":"https://api.github.com/repos/a/b","user":{"login":"u","id":1},"created_at":"2026-03-01T10:00:00Z","comments":0}"')
w(st_local("mock") + "/github_2.json", "[]")
w(st_local("mock") + "/mastodon_1.json", `"[{"id":"1","created_at":"2026-03-01T10:00:00.000Z","account":{"acct":"u","display_name":"U"},"content":"<p>"' + many + "<b>end</b></p>" + `""}]"')
w(st_local("mock") + "/mastodon_2.json", "[]")
w(st_local("mock") + "/lemmy_1.json", `"{"post_view":{"post":{"id":1,"name":"T","body":""' + many + `"","published":"2026-03-01T10:00:00Z"},"creator":{"name":"u","actor_id":"https://l.example/u/u"},"counts":{},"community":{"name":"c","actor_id":"https://l.example/c/c"}}}"')
w(st_local("mock") + "/lemmy_2.json", `"{"comments":[]}"')
end
global GLY_MOCK "`mock'"
gleanly github, thread(a/b#7) pause(0) clear
assert _N == 1 & strlen(text) == 2 + 15000 - 1 | strlen(text) == 2 + 15000
assert "`: type text'" == "strL"
gleanly mastodon, server(m.example) hashtag(x) pause(0) clear
assert strlen(text) == 15000 + 3 & substr(text, -3, 3) == "end"
gleanly lemmy, server(l.example) thread(1) pause(0) clear
assert strlen(text) > 14000 & "`: type text'" == "strL"
// pseudonymize and append work on long texts too
gleanly github, thread(a/b#7) pause(0) append
assert _N == 2 & strlen(text[1]) > 14000 & strlen(text[2]) > 14000
display "PASS test_long"
