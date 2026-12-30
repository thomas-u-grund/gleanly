#!/usr/bin/env python3
"""Turns the R vignette and the tutorials into website pages. Run after changing one (needs R, pandoc and gleanly).

The tutorials read saved collections from tutorials/data (not in git: they hold other people's texts). Each tutorial
shows the call that makes its file."""
import base64, pathlib, re, subprocess, sys, tempfile

WEB = pathlib.Path(__file__).resolve().parent
PAGES = {"worked_example": WEB.parent / "r" / "vignettes" / "gleanly.Rmd",
         "reviews": WEB / "tutorials" / "reviews.Rmd",
         "stackexchange": WEB / "tutorials" / "stackexchange.Rmd",
         "youtube": WEB / "tutorials" / "youtube.Rmd",
         "conversations": WEB / "tutorials" / "conversations.Rmd"}

for name, source in PAGES.items():
    if sys.argv[1:] and name not in sys.argv[1:]:
        continue
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["Rscript", "-e", 'rmarkdown::render("%s", output_dir="%s", intermediates_dir="%s", output_file="page.html", quiet=TRUE)'
                        % (source, tmp, tmp)], check=True)
        doc = (pathlib.Path(tmp) / "page.html").read_text()
    body = doc.split("<body>", 1)[1].split("</body>", 1)[0]
    body = re.sub(r'<h1 class="title.*?</h1>', "", body, count=1, flags=re.S)   # drop the title block, keep the introduction
    body = re.sub(r"<script.*?</script>|<style.*?</style>|<!--.*?-->", "", body, flags=re.S)
    body = re.sub(r'<a href="#cb[^"]*"[^>]*></a>', "", body)
    body = re.sub(r'<div id="([^"]+)" class="section level2">\s*<h2>', r'<div><h2 id="\1">', body)
    body = re.sub(r'<pre class="sourceCode[^"]*"[^>]*>', '<pre class="code">', body)
    body = re.sub(r"<pre><code>", '<pre class="out"><code>', body)
    # plots become files; <img .../> becomes <img ...>
    stem = "example" if name == "worked_example" else name
    for n, data in enumerate(re.findall(r'src="data:image/png;base64,([^"]+)"', body), 1):
        (WEB / "img" / ("%s-%d.png" % (stem, n))).write_bytes(base64.b64decode(data))
        body = body.replace('src="data:image/png;base64,%s"' % data, 'src="img/%s-%d.png" alt="Plot %d"' % (stem, n, n))
    body = re.sub(r"(<img[^>]*?)\s*/>", r"\1>", body)
    (WEB / "outputs" / (name + ".html")).write_text(body.strip() + "\n")
    print("written", name)
