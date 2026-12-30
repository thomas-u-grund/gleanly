// 1.0.1: parties in Hansard, a limit that is said and can be raised, no title passed off as an abstract
args repo
clear all
adopath ++ "`repo'"
capture adopath ++ "`repo'/lib/plugins/macos"
capture adopath ++ "`repo'/lib/plugins/unix"
capture adopath ++ "`repo'/lib/plugins/windows"
global GLY_CONFIG "no_such_keys.txt"

mkdir mock
mata:
function speech(id, member, label, day) return(`"{"ContributionExtId":""' + id + `"","MemberName":"M"' + member + `"","MemberId":"' + member + `","AttributedTo":""' + label + `"","ContributionTextFull":"Homes","SittingDate":""' + day + `"T00:00:00","House":"Commons"}"')
function save(f, s) { fh = fopen(f, "w"); fput(fh, s); fclose(fh); }
save("mock/hansard_1.json", `"{"TotalResultCount":3,"Results":["' + speech("a","1","M1 (Leeds) (Lab)","2026-12-17") + "," + speech("b","1","M1","2026-12-17") + "," + speech("c","2","The Minister (M2)","2020-01-05") + "]}")
save("mock/hansard_2.json", `"[{"value":{"id":2,"partyHistory":[{"startDate":"2015-01-01T00:00:00","party":{"abbreviation":"Con"}},{"startDate":"2023-01-01T00:00:00","party":{"abbreviation":"LD"}}]}}]"')
save("mock/openalex_1.json", `"{"meta":{},"results":[{"id":"W1","title":"Only a title","publication_date":"2024-05-01","abstract_inverted_index":null}]}"')
save("mock/openalex_2.json", `"{"meta":{},"results":[]}"')
end
global GLY_MOCK "mock"

gleanly hansard, search(homes) pause(0) clear
sort id
assert _N == 3 & party[1] == "Lab" & party[2] == "Lab" & party[3] == "Con"

gleanly hansard, search(homes) limit(3) pause(0) clear
sort id
assert party[3] == "LD" | party[3] == "Con"

gleanly openalex, search(text as data) since(2024-01-01) until(2024-12-31) titleabstract pause(0) clear
assert _N == 1 & text == "" & title == "Only a title"
capture gleanly hansard, search(x) titleabstract clear
assert _rc == 198

// cut at limit(): said, and carried on with a higher one
gleanly hansard, search(homes) limit(1) pause(0) saving(job) clear
assert _N == 1 & r(state) == "limit"
gleanly hansard, search(homes) limit(9) pause(0) saving(job) resume clear
assert _N == 3 & r(state) == "done"

display "PASS test_101"
