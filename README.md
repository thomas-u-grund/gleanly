<p align="center"><img src="r/man/figures/logo.png" alt="gleanly" width="200"></p>

# gleanly

**Documentation: https://thomas-u-grund.github.io/gleanly/**
Start there: it takes you from installing to your first table.

An R package that collects texts from the web as data: public posts, comments, reviews, speeches, documents, news and
research abstracts, books of Project Gutenberg and the text of web pages you list. One row is one text.

## Install

On Windows and Mac you need R 4.5 or later, and gleanly comes ready-built. On Linux you need R 4.1 or later and a C++
compiler, because it is built from source (see the documentation).

```r
install.packages("gleanly", repos = c("https://thomas-u-grund.r-universe.dev",
                                     "https://cloud.r-project.org"))
```

## First steps

```r
library(gleanly)
d <- gleanly("hackernews", search = "spreadsheet", limit = 20)
View(d)
?gleanly
```

Many sources work right away. Some need a free key or login: `?gly_keys` and the documentation say how to get each one.

## Status

Version 1.1.0; see [what's new](https://thomas-u-grund.github.io/gleanly/news.html). Services change: if a source stops working, or you miss one, use the
[report form](https://thomas-u-grund.github.io/gleanly/report.html) or
[suggest a source](https://thomas-u-grund.github.io/gleanly/suggest.html). What was added, changed or removed:
`gleanly("news")`.

What you may collect and analyse depends on the terms of each source, on data protection law and on the ethics review
of your institution.

## Stata

<details>
<summary>There is also a Stata package (Stata 17 or later)</summary>

```stata
net install gleanly, from("https://raw.githubusercontent.com/thomas-u-grund/gleanly/main/stata") replace
gleanly hackernews, search(spreadsheet) limit(20) clear
help gleanly
```

The sources that need a key have so far been run in Stata on macOS only. Choose "Stata version" at the top of the
documentation website.

</details>

## Licence

GPL-3 or later (`LICENSE`), with an additional permission for combining the Stata package with Stata
(`COPYING.exception`). Third-party code keeps its own licence (`stata/gleanly_thirdparty.txt`).

## Developing

| folder | what it is |
|---|---|
| `r/` | the R package |
| `stata/` | the Stata package; also holds the sources of the shared C++ parsers and the saved test answers |
| `website/` | the documentation website |
| `tools/` | keeping the R package's copies of shared files in step |

After changing the shared files in `stata/`:

```sh
sh tools/sync-from-stata.sh        # copy into r/
Rscript tools/document-r.R         # rebuild NAMESPACE, man/ and the C++ registration
```

The workflow builds the Stata plugins for macOS, Windows and Linux, commits them on `develop`, and checks the R package.
Work happens on `develop`; `main` receives what is promoted.
