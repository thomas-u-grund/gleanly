// Stata plugin gly_docs: one saved answer of a source (documents, reviews, speeches, news) into rows of a CSV file.
//   plugin call gly_docs, <kind> <append>
// The answer is the file named in global GLY_IN, the CSV file GLY_OUT; GLY_SERVER says what the answer does not
// (see tx/social.hpp). Writes <csv>.next and <csv>.more and leaves the number of rows in scalar _gly_n.
#include <cstring>
#include <exception>
#include <fstream>
#include <string>
#include <vector>

#include "posts.hpp"
#include "stplugin.h"
#include "tx/social.hpp"

namespace {

std::string global_text(const char* name) {
    std::vector<char> buf(1u << 16, 0), n(name, name + std::strlen(name) + 1);
    SF_macro_use(n.data(), buf.data(), static_cast<ST_int>(buf.size() - 1));
    return buf.data();
}

void error(const std::string& message) {
    std::string line = "gleanly: " + message + "\n";
    std::vector<char> buf(line.begin(), line.end());
    buf.push_back(0);
    SF_error(buf.data());
}

}  // namespace

STDLL stata_call(int argc, char* argv[]) {
    if (argc != 2) return 198;
    try {
        const std::string out = global_text("GLY_OUT");
        tx::Rows::repeated = 0;
        const tx::Posts posts = tx::posts_to_csv(argv[0], global_text("GLY_IN"), out, global_text("GLY_SERVER"),
                                                 std::strcmp(argv[1], "1") == 0);
        std::ofstream next(out + ".next", std::ios::binary);
        next << posts.next;
        std::ofstream more(out + ".more", std::ios::binary);
        more << posts.more;
        std::vector<char> name = {'_', 'g', 'l', 'y', '_', 'n', 0};
        SF_scal_save(name.data(), static_cast<ST_double>(posts.rows));
        std::vector<char> fresh = {'_', 'g', 'l', 'y', '_', 'n', 'e', 'w', 0};
        SF_scal_save(fresh.data(), static_cast<ST_double>(posts.rows - tx::Rows::repeated));
        return 0;
    } catch (const std::exception& e) {
        error(e.what());
        return 610;
    } catch (...) {
        return 610;
    }
}
