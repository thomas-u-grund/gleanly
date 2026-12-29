#!/usr/bin/env python3
"""Builds the website from content.py and the saved outputs, and runs the examples.

  python3 build.py                 write the pages (into this folder) and check the links
  python3 build.py --run r         run the R examples (needs the installed package; GLEANLY_RLIB names another library)
  python3 build.py --run stata     run the Stata examples, one Stata at a time (GLEANLY_STATA_LOCK: lock folder)
  add ids after r or stata to run only those

Examples marked "live" send small requests to the services; "mock" ones read made-up answers and their output is not
shown. No example reads the keys file: it is pointed at a file that does not exist.
"""
import glob, html, json, os, pathlib, re, shutil, subprocess, sys, tempfile, time, zipfile

sys.dont_write_bytecode = True
import content
from content import SOURCES, GROUPS, E
import pages

WEB = pathlib.Path(__file__).resolve().parent
REPO = WEB.parent
OUT = WEB / "outputs"
TESTS = REPO / "stata" / "tests"
BT = chr(96)


def all_examples():
    out = [e for s in SOURCES for e in s["examples"]]
    return out + pages.EXTRA


# ------------------------------------------------------------------ made-up answers for what needs a key or files
def mock_dir(spec, work, stata):
    if not spec:
        return ""
    if spec.startswith("data:"):
        return str(TESTS / "data" / spec[5:])
    if spec.startswith("files:"):
        name = "UNGDC" if "ungd" in spec else "ParlaMint-GB.txt"
        shutil.copytree(TESTS / "data" / spec[6:], work / name)
        return ""
    if spec.startswith("inline:"):
        d = work / "mock"
        d.mkdir()
        kind = spec[7:]
        if kind == "bis":
            with zipfile.ZipFile(d / "speeches.zip", "w") as z:
                z.writestr("speeches.csv", "url,title,description,date,text,author\nu1,A speech,d,2026-03-01,Some words.,A Banker\n")
        else:
            files = {
                "tmdb": ['{"results":[{"id":603,"title":"A Film"}]}',
                         '{"page":1,"total_pages":1,"results":[{"id":"r1","author":"lee","author_details":{"rating":7},"content":"Long review","created_at":"2026-01-02T00:00:00.000Z","url":"u"}]}'],
                "appstore": ['{"feed":{"entry":{"author":{"name":{"label":"kim"}},"updated":{"label":"2026-03-01T20:30:00-07:00"},"im:rating":{"label":"4"},"id":{"label":"8"},"title":{"label":"Fine"},"content":{"label":"Works"},"im:voteSum":{"label":"0"}}}}',
                             '{"feed":{}}'],
                "polymarket": ['[{"id":"77","title":"Who wins?","series":[]}]',
                               '[{"id":"1","body":"no chance","createdAt":"2026-03-01T00:00:00.5Z","profile":{"pseudonym":"Grey-Owl"},"reactionCount":2}]'],
            }[kind]
            for i, text in enumerate(files, 1):
                (d / ("%s_%d.json" % (kind, i))).write_text(text)
        return str(d)
    return str(TESTS / "fixtures" / spec)


# the made-up answers hold one item each and a made-up company: a command that is only checked asks for that
def for_check(ex, code):
    if ex["mode"] != "mock":
        return code
    code = re.sub(r"(limit = |limit\()\d+", r"\g<1>1", code)
    return code.replace('"AAPL"', '"ACME"').replace("company(AAPL)", "company(ACME)")


# invented values, so that a command that needs a key can be checked against made-up answers
FAKE = dict(GLEANLY_MASTODON_TOKEN="made-up", GLEANLY_YOUTUBE="made-up", GLEANLY_BLUESKY_HANDLE="made-up.example",
            GLEANLY_BLUESKY_APP_PASSWORD="made-up")


def save(ex, lang, text, ok):
    OUT.mkdir(exist_ok=True)
    f = OUT / ("%s.%s.txt" % (ex["id"], lang))
    if ex["mode"] == "live":
        f.write_text(text.rstrip() + "\n")
    elif f.exists():
        f.unlink()
    status = json.loads((OUT / "status.json").read_text()) if (OUT / "status.json").exists() else {}
    status["%s.%s" % (ex["id"], lang)] = dict(ok=ok, mode=ex["mode"], date=time.strftime("%-d %B %Y"))
    (OUT / "status.json").write_text(json.dumps(status, indent=1, sort_keys=True) + "\n")
    print("%-6s %-24s %s" % (lang, ex["id"], "ok" if ok else "FAILED"))


def run_r(ids):
    lib = os.environ.get("GLEANLY_RLIB", "")
    for ex in all_examples():
        if ex["r"] is None or ex.get("no_r") or (ids and ex["id"] not in ids):
            continue
        with tempfile.TemporaryDirectory() as tmp:
            work = pathlib.Path(tmp)
            mock = mock_dir(ex["mock"], work, False)
            (work / "ex.R").write_text(for_check(ex, ex["r"]) + "\n")
            prelude = [
                "library(gleanly%s)" % (', lib.loc = "%s"' % lib if lib else ""),
                'Sys.setenv(GLEANLY_CONFIG = "")',
                'options(width = 100, gleanly.config = file.path(tempdir(), "no_keys.txt"))']
            if mock:
                prelude.append('options(gleanly.mock = "%s")' % mock)
                prelude.append("Sys.setenv(%s)" % ", ".join('%s = "%s"' % kv for kv in FAKE.items()))
            prelude.append('source("ex.R", print.eval = TRUE)')
            prelude.append('if (exists("d") && is.data.frame(d) && nrow(d)) cat("<<<FILLED>>>", names(d)[vapply(d, function(x) any(!is.na(x) & nzchar(as.character(x))), TRUE)], "\\n")')
            (work / "run.R").write_text("\n".join(prelude) + "\n")
            p = subprocess.run(["Rscript", "run.R"], cwd=tmp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=600)
            text = p.stdout.replace(tmp, ".").replace("/private.", ".")
            if ex.get("error"):
                text = re.sub(r"(?s)\nCalls:.*", "", text).replace("Execution halted", "")
                save(ex, "r", text, p.returncode != 0)
            else:
                save(ex, "r", text, p.returncode == 0)


def clean_stata(log):
    keep = []
    for line in log.split("\n"):
        if re.match(r"^(\. |> |\.$|  ?\d+\. (?!\|))", line) or line.startswith("end of do-file") or line.startswith("running "):
            continue
        keep.append(line)
    return re.sub(r"\n{3,}", "\n\n", "\n".join(keep)).strip("\n")


def run_stata(ids):
    chosen = [e for e in all_examples() if e["st"] is not None and (not ids or e["id"] in ids)]
    stata = os.environ.get("STATA", "/Applications/StataNow/StataMP.app/Contents/MacOS/stata-mp")
    lock = os.environ.get("GLEANLY_STATA_LOCK")
    base = pathlib.Path(tempfile.mkdtemp(prefix="gly_web"))
    for d in ("home", "plus", "personal"):
        (base / d).mkdir()
    # made-up keys for the commands that are only checked
    fake = base / "made_up_keys.txt"
    fake.write_text("".join("%s = %s\n" % (k[8:].lower(), v) for k, v in FAKE.items()))
    fake.chmod(0o600)
    # an example marked nwg reads the key saved for nwgleanly: gleanly finds it itself under HOME. Nothing here opens it.
    if any(ex.get("nwg") for ex in chosen):
        (base / "home" / ".nwgleanly").symlink_to(pathlib.Path.home() / ".nwgleanly")
    master = ['sysdir set PLUS "%s/plus"' % base, 'sysdir set PERSONAL "%s/personal"' % base, "set more off", "set linesize 100",
              'adopath ++ "%s/stata"' % REPO]
    master += ['adopath ++ "%s/stata/lib/plugins/%s"' % (REPO, p) for p in ("macos", "unix", "windows")]
    for ex in chosen:
        work = base / ex["id"]
        work.mkdir()
        mock = mock_dir(ex["mock"], work, True)
        (work / "ex.do").write_text(for_check(ex, ex["st"]).replace("{REPO}", str(REPO)) + "\n")
        config = str(fake) if ex["mode"] == "mock" else "" if ex.get("nwg") else "%s/no_keys.txt" % base
        master += ["clear all", 'global GLY_MOCK "%s"' % mock, 'global GLY_CONFIG "%s"' % config,
                   'cd "%s"' % work, 'display "<<<" "%s" ">>>"' % ex["id"], "capture noisily do ex.do",
                   'display "<<<" "end %s rc=" _rc ">>>"' % ex["id"]]
    (base / "run.do").write_text("\n".join(master) + "\n")
    if lock:
        while True:
            try:
                os.mkdir(lock)
                break
            except FileExistsError:
                time.sleep(1)
        pathlib.Path(lock, "pid").write_text(str(os.getpid()))
    try:
        p = subprocess.Popen([stata, "-b", "do", "run.do"], cwd=base, env={k: v for k, v in dict(os.environ, HOME=str(base / "home")).items() if not k.startswith(("GLEANLY_", "TX_"))},
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        start = time.time()
        while p.poll() is None:
            rss = subprocess.run(["ps", "-o", "rss=", "-p", str(p.pid)], capture_output=True, text=True).stdout.strip()
            if (rss and int(rss) > 6000000) or time.time() - start > 1500:
                p.kill()
                print("Stata stopped by the watchdog")
            time.sleep(0.5)
    finally:
        link = base / "home" / ".nwgleanly"
        if link.is_symlink():
            link.unlink()
        if lock:
            os.unlink(os.path.join(lock, "pid"))
            os.rmdir(lock)
    read_log(base, chosen)


def read_log(base, chosen):
    """The output of each example from the log of a run (also: --reread log-folder, without asking the services again)."""
    log = (base / "run.log").read_text(errors="replace")
    for ex in chosen:
        m = re.search(r"\n<<<%s>>>\n(.*?)\n<<<end %s rc=(\d+)>>>" % (ex["id"], ex["id"]), log, re.S)
        if not m:
            save(ex, "stata", "", False)
            continue
        text = clean_stata(m.group(1)).replace(str(base / ex["id"]), ".").replace(str(REPO), "/path/to/gleanly").replace(str(base), ".")
        save(ex, "stata", text, (m.group(2) != "0") if ex.get("error") else m.group(2) == "0")


if __name__ == "__main__":
    if sys.argv[1:2] == ["--run"]:
        {"r": run_r, "stata": run_stata}[sys.argv[2]](sys.argv[3:])
    else:
        pages.build()
