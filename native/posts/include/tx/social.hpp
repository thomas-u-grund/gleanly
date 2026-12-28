#pragma once
// Answers of public social media interfaces turned into rows of posts.
#include <cstddef>
#include <string>

namespace tx {

struct Posts {
    std::size_t rows = 0;  // posts written
    std::string next;      // where the following page starts; empty when there is none
    std::string more;      // one per line: further things to read (reply threads, speeches), or a title
};

// Reads one answer (the file in) of the given kind and writes, or appends, its posts to a CSV file with the columns
// platform id author name date text replyto url likes reposts replies language repost rating party title.
// Kinds: bluesky.feed, bluesky.thread, mastodon.list, mastodon.status, mastodon.context, hackernews.search,
// hackernews.item, lemmy.posts, lemmy.post, lemmy.comments, youtube.threads, youtube.replies, steam.reviews,
// appstore.reviews, tmdb.search, tmdb.reviews, bluesky.search, hansard.spoken, riksdag.list, riksdag.speech,
// bundestag.protocol, polymarket.event, polymarket.comments, manifold.market, manifold.comments.
// Also map.<platform> (server is then the description of the fields, see mapped.cpp) and the kinds of records.cpp.
// server is what the answer itself does not say: the Mastodon server, the Steam app, the film's title, the market
// question, the address of the protocol.
// Throws std::runtime_error when the answer is not what the kind expects.
Posts posts_to_csv(const std::string& kind, const std::string& in, const std::string& out, const std::string& server,
                   bool append);

}  // namespace tx
