<p align="center"><img src="r/man/figures/logo.png" alt="gleanly" width="200"></p>

# gleanly

**Documentation: https://thomas-u-grund.github.io/gleanly/**
Start there: it takes you from installing to your first table, in Stata or in R.

Collect public posts, comments, reviews, speeches, documents, news and research abstracts, books of Project Gutenberg and
the text of web pages you list, as data, in Stata and in R.

| folder | what it is |
|---|---|
| `stata/` | the Stata package (Stata 17 or later), with its C and C++ sources and tests |
| `r/` | the R package (R 4.1 or later) |
| `website/` | the [documentation website](https://thomas-u-grund.github.io/gleanly/) |
| `tools/` | keeping the R package's copies of shared files in step |

```stata
net install gleanly, from("https://raw.githubusercontent.com/thomas-u-grund/gleanly/main/stata") replace
gleanly hackernews, search(stata) limit(100) clear
help gleanly
```

```sh
Rscript -e 'remotes::install_github("thomas-u-grund/gleanly", subdir = "r")'
```

```r
library(gleanly)
d <- gleanly("hackernews", search = "stata", limit = 100)
?gleanly
```

Both packages use the same source names and variable names, and read answers with the same C++ code. Saved
collections are not interchangeable between them, and the pseudonym numbering differs.

## Status (1.0.0)

Version 1.0.0, the first public version. The tests run offline on made-up answers. The Stata package has been run on macOS,
Windows and Linux (the sources that need a key only on macOS). Services change: if a source stops working, see the
report page of the documentation.

Every source and how to get its key: `help gleanly_sources` in Stata, `?gly_keys` in R. What was added, changed or
removed: `gleanly news`, or `gleanly("news")` in R.

## Developing

The sources of the shared parsers and the saved answers live in `stata/`. After changing them:

```sh
sh tools/sync-from-stata.sh        # copy into r/
Rscript tools/document-r.R         # rebuild NAMESPACE, man/ and the C++ registration
```

The workflow builds the Stata plugins for macOS, Windows and Linux, commits them on `develop`, and checks the R package.
Work happens on `develop`; `main` receives what is promoted.

## Licence

GPL-3 or later (`LICENSE`), with an additional permission for combining the Stata package with Stata
(`COPYING.exception`). Third-party code keeps its own licence (`stata/gleanly_thirdparty.txt`).

What you may collect and analyse depends on the terms of each source, on data protection law and on the ethics review
of your institution.
