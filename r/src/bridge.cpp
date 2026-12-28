// The one link between R and the readers of the Stata package (copied unchanged, see tools/sync-from-stata.sh).
#include <string>
#include <Rcpp.h>

#include "posts.hpp"
#include "tx/social.hpp"

// [[Rcpp::export]]
Rcpp::List gly_parse_cpp(std::string kind, std::string infile, std::string outfile, std::string server, bool append) {
  tx::Rows::repeated = 0;
  const tx::Posts posts = tx::posts_to_csv(kind, infile, outfile, server, append);
  return Rcpp::List::create(
    Rcpp::Named("rows") = static_cast<int>(posts.rows),
    Rcpp::Named("new") = static_cast<int>(posts.rows - tx::Rows::repeated),
    Rcpp::Named("next") = posts.next,
    Rcpp::Named("more") = posts.more);
}
