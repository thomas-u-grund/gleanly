# Website (not published)

Static pages, directly servable from this folder. Do not edit the HTML: edit `content.py` (the sources) or `pages.py`
(everything else) and build.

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
