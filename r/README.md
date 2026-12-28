# gleanly for R

Collect posts, comments, reviews, speeches, documents, news and research abstracts as a data frame.
The sources and column names are those of the Stata package in `../stata`; both read answers with the same C++ code.

```sh
R CMD INSTALL r        # from the root of the repository
```

```r
library(gleanly)
gly_sources()
d <- gleanly("hackernews", search = "stata", limit = 50)
?gleanly
vignette("gleanly")
```

Needs R 4.1 or later, a C++17 compiler, and the packages curl, jsonlite and Rcpp.
Tests run offline on made-up answers: `R CMD check` on the built package.
