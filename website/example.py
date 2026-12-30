#!/usr/bin/env python3
"""Turns the R package's vignette into the page "A worked example". Run after changing the vignette (needs R and pandoc)."""
import base64, pathlib, re, subprocess, tempfile

WEB = pathlib.Path(__file__).resolve().parent
VIG = WEB.parent / "r" / "vignettes" / "gleanly.Rmd"

with tempfile.TemporaryDirectory() as tmp:
    subprocess.run(["Rscript", "-e", 'rmarkdown::render("%s", output_dir="%s", intermediates_dir="%s", quiet=TRUE)' % (VIG, tmp, tmp)], check=True)
    doc = (pathlib.Path(tmp) / "gleanly.html").read_text()

body = doc.split("<body>", 1)[1].split("</body>", 1)[0]
body = re.sub(r'<h1 class="title.*?</h1>', "", body, count=1, flags=re.S)   # drop the title block, keep the introduction
body = re.sub(r"<script.*?</script>|<style.*?</style>|<!--.*?-->", "", body, flags=re.S)
body = re.sub(r'<a href="#cb[^"]*"[^>]*></a>', "", body)
body = re.sub(r'<div id="([^"]+)" class="section level2">\s*<h2>', r'<div><h2 id="\1">', body)
body = re.sub(r'<pre class="sourceCode[^"]*"[^>]*>', '<pre class="code">', body)
body = re.sub(r"<pre><code>", '<pre class="out"><code>', body)
# plots become files; <img .../> becomes <img ...>
for n, data in enumerate(re.findall(r'src="data:image/png;base64,([^"]+)"', body), 1):
    (WEB / "img" / ("example-%d.png" % n)).write_bytes(base64.b64decode(data))
    body = body.replace('src="data:image/png;base64,%s"' % data, 'src="img/example-%d.png" alt="Plot %d of the example"' % (n, n))
body = re.sub(r"(<img[^>]*?)\s*/>", r"\1>", body)
(WEB / "outputs" / "worked_example.html").write_text(body.strip() + "\n")
print("written")
