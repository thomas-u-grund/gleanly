// a source without pages to resume: a run that breaks is carried on from the kept answers
args repo
clear all
adopath ++ "`repo'"
capture adopath ++ "`repo'/lib/plugins/macos"
capture adopath ++ "`repo'/lib/plugins/unix"
capture adopath ++ "`repo'/lib/plugins/windows"
global GLY_CONFIG "no_such_keys.txt"

mkdir broken
copy "`repo'/tests/data/pubmed/pubmed_1.json" broken/pubmed_1.json
mkdir rest
copy "`repo'/tests/data/pubmed/pubmed_2.json" rest/pubmed_2.json

// the second request has no answer: the run fails and keeps the first
global GLY_MOCK "broken"
capture noisily gleanly pubmed, search(x) limit(1) pause(0) saving(job) clear
assert _rc != 0
local kept : dir "job/answers" files "*"
assert `: word count `kept'' == 1

// without resume it is refused
global GLY_MOCK "rest"
capture gleanly pubmed, search(x) limit(1) pause(0) saving(job) clear
assert _rc == 110

// the first answer is not asked for again: the folder of answers no longer has it
gleanly pubmed, search(x) limit(1) pause(0) saving(job) resume clear
assert _N == 1 & title[1] == "On words here."
local kept : dir "job" dirs "answers"
assert `"`kept'"' == ""

// a finished collection has nothing to resume, and is loaded
clear
gleanly pubmed, search(x) limit(1) pause(0) saving(job) resume
assert _N == 1

display "PASS test_resume_docs"
