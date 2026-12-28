# gleanly

Collect public posts, comments, reviews, speeches, documents, news and research abstracts as Stata data.

```stata
net install gleanly, from("<tx folder>/gleanly") replace
gleanly hackernews, search(stata) limit(100) clear
help gleanly
```

Stata 17 or later. Licence: GPL-3 or later, with a linking permission for Stata (LICENSE, COPYING.exception; third-party code in gleanly_thirdparty.txt).

This folder of the tx repository is a Stata package of its own (`gleanly.pkg`, `stata.toc`): `tx install` installs it, and
`net install gleanly, from("<tx folder>/gleanly")` installs it alone. The plugins in `lib/plugins/` are built by the
repository's "Build native plugins" workflow (macOS), or here with the commands below.

## Status (1.0.0)

Not released. Tested on macOS (StataNow and Stata 17) against made-up answers; no live service is called by the tests.
The plugins for Linux and Windows have not been built.

## Build and test

```sh
cmake -S . -B build && cmake --build build -j8
stata -b do tests/stata/test_parse.do "<path to this folder>"   # one of tests/stata/test_*.do
```
