# Website (not published)

Static pages, directly servable from this folder. Do not edit the HTML: edit `content.py` (the sources), `guide.py`
(start page, "I want to ...", install, source pages, keys, troubleshooting) or `pages.py` (reference pages) and build.

The troubleshooting messages in `guide.py` were copied from real runs; run them again when a message changes in a
package. Before the repository is made public, promote `develop` to `main`: the install lines take `main`.

How to get each key is in `keyinfo.py`. The build also writes `stata/gleanly_sources.sthlp` and the key sections of
`r/R/keys.R` from it (`helpfiles.py`): after changing keys run `roxygen2::roxygenise("r")` too.

Every source added, changed or removed gets a line in `stata/gleanly_news.txt` (shown by `gleanly news` and
`gleanly("news")`); the build copies it to `r/inst/news.txt`.

```sh
python3 website/build.py                 # write the pages and check the links
python3 website/build.py --run r         # run the R examples (the package must be installed)
GLEANLY_STATA_LOCK=/some/folder python3 website/build.py --run stata    # run the Stata examples
python3 -m http.server --bind 127.0.0.1 --directory website 8000        # preview
```

Examples marked "live" send small requests to the services, and their output is kept in `outputs/` and shown with the
date. "mock" examples need a key, a login, files or permission: they are checked against made-up answers and no output
is shown. The runs never read the keys file.

Artwork: put `img/logo.svg` (header) and `img/hero.svg` (start page) here and build; until then the pages show empty
slots.
