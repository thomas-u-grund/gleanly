#pragma once
// Shared by the readers of collected answers (social.cpp, mapped.cpp, records.cpp).
#include <cstddef>
#include <fstream>
#include <string>
#include <unordered_set>

#include "json.hpp"
#include "tx/social.hpp"

namespace tx {

using Json = nlohmann::json;

struct Post {
    std::string id, author, name, date, text, replyto, url, likes, reposts, replies, language;
    bool repost = false;
    std::string rating, party, title;
};

// The CSV file the posts go to.
class Rows {
public:
    Rows(const std::string& path, const std::string& platform, bool append);
    void add(const Post& p);
    void close();
    std::size_t count = 0;
    // of the rows added since the last reset, how many were in the file already (and so were not written again)
    static std::size_t repeated;

private:
    std::string ids_;  // the file that keeps the ids written
    std::unordered_set<std::string> seen_;
    std::string fresh_;
    std::ofstream out_;
    std::string platform_;
};

std::string plain_text(const std::string& html);        // HTML as text
std::string utc_seconds(long long seconds);            // seconds since 1970 as 2026-03-01T10:00:00Z
std::string shifted_date(const std::string& s);        // a date with an offset (+01:00) as UTC
std::string any_date(const std::string& s);            // whatever way a date is written
Posts mapped_rows(const std::string& content, const std::string& in, const std::string& out, const std::string& platform,
                  const std::string& spec, bool append);
Posts record_rows(const std::string& kind, const std::string& content, const std::string& in, const std::string& out,
                  const std::string& extra, bool append);

}  // namespace tx
