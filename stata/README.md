# gleanly

Collect public posts, comments, reviews, speeches, documents, news and research abstracts as Stata data.

```stata
net install gleanly, from("<this folder>") replace
gleanly hackernews, search(stata) limit(100) clear
help gleanly
```

Stata 17 or later. Licence: GPL-3 or later, with a linking permission for Stata (LICENSE, COPYING.exception; third-party code in gleanly_thirdparty.txt).

This folder of the gleanly repository is the Stata package (`gleanly.pkg`, `stata.toc`). `tx install` (of the tx suite) takes it
from a `gleanly` folder beside tx. The plugins in `lib/plugins/` are built by the repository's "Build and check" workflow, or
here with the commands below. The R package is in `../r`.

## Status (1.0.0)

Not released. Tested on macOS (StataNow and Stata 17) against made-up answers; no live service is called by the tests.
The plugins for Windows and Linux compile, but have not been run in Stata there.

## Build and test

```sh
cmake -S . -B build && cmake --build build -j8
stata -b do tests/stata/test_parse.do "<path to this folder>"   # one of tests/stata/test_*.do
```
