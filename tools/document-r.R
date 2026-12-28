# rebuilds the C++ registration, NAMESPACE and man/ of the R package; run from the repository
Rcpp::compileAttributes('r')
roxygen2::roxygenise('r')
