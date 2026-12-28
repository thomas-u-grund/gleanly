#include "tx/social.hpp"

#include <cstdio>
#include <cstdlib>
#include <ctime>
#include <fstream>
#include <iterator>
#include <stdexcept>

#include "posts.hpp"
#include "tx/convert.hpp"
#include "tx/xml.hpp"

namespace tx {
namespace {

// The member of an object, or null: interfaces leave out what they have nothing to say about.
const Json& at(const Json& j, const char* key) {
    static const Json none;
    if (!j.is_object()) return none;
    const auto it = j.find(key);
    return it == j.end() ? none : *it;
}

std::string str(const Json& j) {
    if (j.is_string()) return j.get<std::string>();
    return j.is_number() ? j.dump() : std::string();
}

// the text of a piece of HTML without the empty lines at its end
std::string plain(const std::string& html) {
    std::string s = html_fragment(html);
    while (!s.empty() && (s.back() == '\n' || s.back() == ' ' || s.back() == '\t')) s.pop_back();
    return s;
}

std::string number(const Json& j) { return j.is_number() ? j.dump() : std::string(); }

void bluesky_post(const Json& post, bool repost, Rows& rows) {
    Post p;
    p.id = str(at(post, "uri"));
    const Json& author = at(post, "author");
    const Json& record = at(post, "record");
    p.author = str(at(author, "handle"));
    p.name = str(at(author, "displayName"));
    p.date = str(at(record, "createdAt"));
    p.text = str(at(record, "text"));
    p.replyto = str(at(at(at(record, "reply"), "parent"), "uri"));
    p.url = "https://bsky.app/profile/" + p.author + "/post/" + p.id.substr(p.id.find_last_of('/') + 1);
    p.likes = number(at(post, "likeCount"));
    p.reposts = number(at(post, "repostCount"));
    p.replies = number(at(post, "replyCount"));
    const Json& langs = at(record, "langs");
    if (langs.is_array() && !langs.empty()) p.language = str(langs.front());
    p.repost = repost;
    rows.add(p);
}

void bluesky_replies(const Json& node, Rows& rows) {
    bluesky_post(at(node, "post"), false, rows);
    for (const Json& child : at(node, "replies")) bluesky_replies(child, rows);
}

void mastodon_post(const Json& status, const std::string& server, Rows& rows) {
    const bool repost = at(status, "reblog").is_object();
    const Json& s = repost ? at(status, "reblog") : status;
    Post p;
    p.id = str(at(s, "id"));
    const Json& account = at(s, "account");
    p.author = str(at(account, "acct"));
    if (!p.author.empty() && p.author.find('@') == std::string::npos && !server.empty()) p.author += "@" + server;
    p.name = str(at(account, "display_name"));
    p.date = str(at(s, "created_at"));
    p.text = plain(str(at(s, "content")));
    p.replyto = str(at(s, "in_reply_to_id"));
    p.url = str(at(s, "url"));
    p.likes = number(at(s, "favourites_count"));
    p.reposts = number(at(s, "reblogs_count"));
    p.replies = number(at(s, "replies_count"));
    p.language = str(at(s, "language"));
    p.repost = repost;
    rows.add(p);
}

// A story or comment of Hacker News, from the search (objectID, comment_text) or from an item (id, text).
void hacker_post(const Json& h, Rows& rows) {
    Post p;
    p.id = str(at(h, "objectID"));
    if (p.id.empty()) p.id = str(at(h, "id"));
    p.author = str(at(h, "author"));
    p.date = str(at(h, "created_at"));
    std::string body = str(at(h, "comment_text"));
    if (body.empty()) body = str(at(h, "story_text"));
    if (body.empty()) body = str(at(h, "text"));
    const std::string title = str(at(h, "title"));
    p.text = plain(body);
    if (!title.empty()) p.text = p.text.empty() ? title : title + "\n\n" + p.text;
    p.replyto = str(at(h, "parent_id"));
    p.url = "https://news.ycombinator.com/item?id=" + p.id;
    p.likes = number(at(h, "points"));
    p.replies = number(at(h, "num_comments"));
    if (!p.author.empty()) rows.add(p);  // deleted items have no author
}

void hacker_tree(const Json& node, Rows& rows) {
    hacker_post(node, rows);
    for (const Json& child : at(node, "children")) hacker_tree(child, rows);
}

void lemmy_entry(const Json& view, bool comment, Rows& rows) {
    const Json& item = at(view, comment ? "comment" : "post");
    const Json& counts = at(view, "counts");
    Post p;
    const std::string number_id = str(at(item, "id"));
    if (number_id.empty()) return;
    p.id = (comment ? "c" : "p") + number_id;
    const Json& creator = at(view, "creator");
    p.author = str(at(creator, "name"));
    const std::string home = str(at(creator, "actor_id"));  // https://server/u/name
    const std::size_t from = home.find("://"), to = home.find('/', from == std::string::npos ? 0 : from + 3);
    if (from != std::string::npos && to != std::string::npos) p.author += "@" + home.substr(from + 3, to - from - 3);
    p.name = str(at(creator, "display_name"));
    p.date = str(at(item, "published"));
    if (comment) {
        p.text = str(at(item, "content"));
        // the path is 0.<top comment>. ... .<this comment>
        const std::string path = str(at(item, "path"));
        const std::size_t last = path.find_last_of('.');
        const std::size_t before = last == std::string::npos || last == 0 ? std::string::npos : path.find_last_of('.', last - 1);
        if (before == std::string::npos) p.replyto = "p" + str(at(item, "post_id"));
        else p.replyto = "c" + path.substr(before + 1, last - before - 1);
    } else {
        p.text = str(at(item, "name"));
        const std::string body = str(at(item, "body"));
        if (!body.empty()) p.text += "\n\n" + body;
    }
    p.url = str(at(item, "ap_id"));
    p.likes = number(at(counts, "score"));
    p.replies = number(at(counts, comment ? "child_count" : "comments"));
    rows.add(p);
}

// seconds since 1970, and a date with an offset such as 2026-12-25T14:25:57-07:00, as UTC
std::string utc(long long seconds) {
    const std::time_t t = static_cast<std::time_t>(seconds);
    const std::tm* m = std::gmtime(&t);
    if (!m) return "";
    char out[32];
    std::strftime(out, sizeof out, "%Y-%m-%dT%H:%M:%SZ", m);
    return out;
}

std::string shifted(const std::string& s) {
    int y, mo, d, h, mi, sec, oh = 0, om = 0;
    char sign = 'Z';
    if (std::sscanf(s.c_str(), "%d-%d-%dT%d:%d:%d%c%d:%d", &y, &mo, &d, &h, &mi, &sec, &sign, &oh, &om) < 6) return s;
    // days since 1970 in the Gregorian calendar
    const int yy = y - (mo <= 2), era = yy / 400, yoe = yy - era * 400;
    const int doy = (153 * (mo + (mo > 2 ? -3 : 9)) + 2) / 5 + d - 1;
    const long long days = era * 146097LL + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719468;
    long long t = days * 86400 + h * 3600 + mi * 60 + sec;
    if (sign == '+') t -= oh * 3600 + om * 60;
    if (sign == '-') t += oh * 3600 + om * 60;
    return utc(t);
}

long long integer(const Json& j) {
    if (j.is_number()) return j.get<long long>();
    return j.is_string() ? std::atoll(j.get<std::string>().c_str()) : 0;
}

void youtube_comment(const Json& comment, const std::string& video, const std::string& replies, Rows& rows) {
    const Json& s = at(comment, "snippet");
    Post p;
    p.id = str(at(comment, "id"));
    p.author = str(at(s, "authorDisplayName"));
    p.date = str(at(s, "publishedAt"));
    p.text = str(at(s, "textOriginal"));
    if (p.text.empty()) p.text = plain(str(at(s, "textDisplay")));
    p.replyto = str(at(s, "parentId"));
    p.url = "https://www.youtube.com/watch?v=" + video + "&lc=" + p.id;
    p.likes = number(at(s, "likeCount"));
    p.replies = replies;
    rows.add(p);
}

// The words of a Manifold comment, which is a tree of pieces.
void tiptap(const Json& node, std::string& out) {
    if (node.is_string()) out += node.get<std::string>();
    if (!node.is_object()) return;
    const std::string type = str(at(node, "type"));
    if (type == "text") out += str(at(node, "text"));
    if (type == "mention") out += "@" + str(at(at(node, "attrs"), "label"));
    if (type == "hardBreak") out += "\n";
    for (const Json& child : at(node, "content")) tiptap(child, out);
    if ((type == "paragraph" || type == "heading") && !out.empty() && out.back() != '\n') out += "\n";
}

// ---- protocols of the German Bundestag
const XmlNode* child(const XmlNode& n, const char* name) {
    for (const XmlNode& c : n.children)
        if (c.name == name) return &c;
    return nullptr;
}

std::string attribute(const XmlNode& n, const char* name) {
    for (const auto& a : n.attributes)
        if (a.first == name) return a.second;
    return "";
}

std::string all_text(const XmlNode& n) {
    std::string s = n.text;
    for (const XmlNode& c : n.children) s += all_text(c);
    return s;
}

// Every <rede> is a turn at the desk. Questions from the floor are speeches of their own; what the chair says and the
// recorded interjections (<kommentar>) are left out.
void speeches(const XmlNode& node, const std::string& date, const std::string& url, std::string top, Rows& rows) {
    if (node.name == "tagesordnungspunkt") top = attribute(node, "top-id");
    if (node.name != "rede") {
        for (const XmlNode& c : node.children) speeches(c, date, url, top, rows);
        return;
    }
    Post p;
    int turn = 0;
    bool speaking = false;
    const auto finish = [&] {
        if (speaking && !p.text.empty()) rows.add(p);
        speaking = false;
    };
    for (const XmlNode& c : node.children) {
        if (c.name == "p" && attribute(c, "klasse") == "redner") {
            finish();
            const XmlNode* who = child(c, "redner");
            const XmlNode* name = who ? child(*who, "name") : nullptr;
            p = Post();
            p.id = attribute(node, "id") + "-" + std::to_string(++turn);
            if (name) {
                for (const char* part : {"titel", "vorname", "namenszusatz", "nachname"})
                    if (const XmlNode* n = child(*name, part)) p.author += (p.author.empty() ? "" : " ") + all_text(*n);
                if (const XmlNode* n = child(*name, "fraktion")) p.party = all_text(*n);
                if (const XmlNode* role = child(*name, "rolle"))
                    if (const XmlNode* n = child(*role, "rolle_lang")) p.name = all_text(*n);
            }
            p.date = date;
            p.url = url;
            p.title = top;
            p.language = "de";
            speaking = true;
        } else if (c.name == "name") {
            finish();  // the chair takes the word
        } else if (c.name == "p" && speaking) {
            std::string words = all_text(c);
            if (!words.empty()) p.text += (p.text.empty() ? "" : "\n") + words;
        }
    }
    finish();
}

std::string last_bracket(const std::string& s) {
    const std::size_t open = s.find_last_of('('), close = s.find_last_of(')');
    return open == std::string::npos || close == std::string::npos || close < open ? "" : s.substr(open + 1, close - open - 1);
}

// The last bracket of a Hansard label is the party only if it is one: "Ann Lee (Leeds) (Lab)", but also
// "The Minister for Housing (Ann Lee)" and "Ann Lee (Leeds)".
std::string hansard_party(const std::string& label) {
    static const char* const parties[] = {"Con",   "Lab",    "Lab/Co-op", "Lab Co-op", "LD",       "Lib Dem", "SNP",  "DUP",
                                          "PC",    "Plaid Cymru", "Green", "GP",       "Reform",   "Reform UK", "UKIP", "Alba",
                                          "SF",    "SDLP",   "UUP",       "TUV",       "Alliance", "Ind",     "CB",   "XB",
                                          "Non-Afl", "Con Ind", "Lab Ind", "Change UK", "Respect",  "Restore"};
    const std::string last = last_bracket(label);
    for (const char* party : parties)
        if (last == party) return last;
    return "";
}

const Json& list(const Json& j, const char* key) {
    const Json& v = key ? at(j, key) : j;
    if (!v.is_array()) throw std::runtime_error("the answer has no list of posts");
    return v;
}

}  // namespace

Rows::Rows(const std::string& path, const std::string& platform, bool append)
    : out_(path, std::ios::binary | (append ? std::ios::app : std::ios::trunc)), platform_(platform) {
    if (!out_) throw std::runtime_error("cannot write " + path);
    ids_ = path + ".ids";
    if (append) {
        std::ifstream known(ids_, std::ios::binary);
        for (std::string line; std::getline(known, line);) seen_.insert(line);
    } else {
        std::ofstream(ids_, std::ios::binary | std::ios::trunc);
    }
    if (!append) out_ << "platform,id,author,name,date,text,replyto,url,likes,reposts,replies,language,repost,rating,party,title\n";
}

void Rows::add(const Post& p) {
    if (p.id.empty()) return;
    std::string key = p.id;
    for (char& c : key)
        if (c == '\n' || c == '\r') c = ' ';
    if (!seen_.insert(key).second) {
        ++repeated;
        ++count;
        return;
    }
    fresh_ += key + "\n";
    const std::string* fields[] = {&platform_, &p.id, &p.author, &p.name, &p.date, &p.text, &p.replyto, &p.url};
    for (const std::string* v : fields)
        out_ << csv_quoted(*v) << ',';
    out_ << p.likes << ',' << p.reposts << ',' << p.replies << ',' << csv_quoted(p.language) << ','
         << (p.repost ? 1 : 0) << ',' << p.rating << ',' << csv_quoted(p.party) << ',' << csv_quoted(p.title) << '\n';
    ++count;
}

void Rows::close() {
    if (!out_.flush()) throw std::runtime_error("cannot write the posts");
    std::ofstream known(ids_, std::ios::binary | std::ios::app);
    known << fresh_;
    fresh_.clear();
}

std::size_t Rows::repeated = 0;

std::string plain_text(const std::string& html) { return plain(html); }
std::string utc_seconds(long long seconds) { return utc(seconds); }
std::string shifted_date(const std::string& s) { return shifted(s); }

Posts posts_to_csv(const std::string& kind, const std::string& in, const std::string& out, const std::string& server,
                   bool append) {
    std::ifstream file(in, std::ios::binary);
    if (!file) throw std::runtime_error("cannot read " + in);
    const std::string content((std::istreambuf_iterator<char>(file)), std::istreambuf_iterator<char>());
    if (kind == "bundestag.protocol") {
        const XmlNode root = parse_xml_document(content, in);
        if (root.name != "dbtplenarprotokoll") throw std::runtime_error("this is not a protocol of the Bundestag");
        const std::string day = attribute(root, "sitzung-datum");  // dd.mm.yyyy
        if (day.size() != 10) throw std::runtime_error("the protocol has no date");
        Rows rows(out, "bundestag", append);
        speeches(root, day.substr(6, 4) + "-" + day.substr(3, 2) + "-" + day.substr(0, 2), server, "", rows);
        rows.close();
        Posts result;
        result.rows = rows.count;
        return result;
    }
    if (kind.rfind("map.", 0) == 0) return mapped_rows(content, in, out, kind.substr(4), server, append);
    for (const char* own : {"austria.list", "austria.speeches", "austria.protocol", "norway.protocol", "finland.protocol", "sec.list",
                            "wikipedia.talk", "podcast.transcript", "congress.page", "sec.page"})
        if (kind == own) return record_rows(kind, content, in, out, server, append);
    const Json j = Json::parse(content, nullptr, false);
    if (j.is_discarded()) throw std::runtime_error("the answer is not JSON");
    if (j.is_object() && at(j, "error").is_string())
        throw std::runtime_error("the server answered: " + str(at(j, "error")));

    Rows rows(out, kind.substr(0, kind.find('.')), append);
    Posts result;
    if (kind == "bluesky.feed") {
        for (const Json& item : list(j, "feed"))
            bluesky_post(at(item, "post"), at(item, "reason").dump().find("reasonRepost") != std::string::npos,
                         rows);
        result.next = str(at(j, "cursor"));
    } else if (kind == "bluesky.thread") {
        const Json& thread = at(j, "thread");
        if (!at(thread, "post").is_object()) throw std::runtime_error("no such post");
        for (const Json* up = &at(thread, "parent"); at(*up, "post").is_object(); up = &at(*up, "parent"))
            bluesky_post(at(*up, "post"), false, rows);
        bluesky_replies(thread, rows);
    } else if (kind == "mastodon.list") {
        for (const Json& status : list(j, nullptr)) {
            mastodon_post(status, server, rows);
            result.next = str(at(status, "id"));
        }
    } else if (kind == "mastodon.status") {
        mastodon_post(j, server, rows);
    } else if (kind == "mastodon.context") {
        for (const char* side : {"ancestors", "descendants"})
            for (const Json& status : list(j, side)) mastodon_post(status, server, rows);
    } else if (kind == "hackernews.search") {
        for (const Json& hit : list(j, "hits")) hacker_post(hit, rows);
        const Json& page = at(j, "page");
        const Json& pages = at(j, "nbPages");
        if (page.is_number_integer() && pages.is_number_integer() && page.get<long long>() + 1 < pages.get<long long>())
            result.next = std::to_string(page.get<long long>() + 1);
    } else if (kind == "hackernews.item") {
        hacker_tree(j, rows);
    } else if (kind == "lemmy.posts") {
        for (const Json& view : list(j, "posts")) lemmy_entry(view, false, rows);
        result.next = str(at(j, "next_page"));
    } else if (kind == "lemmy.post") {
        lemmy_entry(at(j, "post_view"), false, rows);
    } else if (kind == "lemmy.comments") {
        for (const Json& view : list(j, "comments")) lemmy_entry(view, true, rows);
    } else if (kind == "bluesky.search") {
        for (const Json& post : list(j, "posts")) bluesky_post(post, false, rows);
        result.next = str(at(j, "cursor"));
    } else if (kind == "youtube.threads") {
        for (const Json& item : list(j, "items")) {
            const Json& s = at(item, "snippet");
            const Json& top = at(s, "topLevelComment");
            const std::string video = str(at(s, "videoId"));
            youtube_comment(top, video, number(at(s, "totalReplyCount")), rows);
            const Json& given = at(at(item, "replies"), "comments");
            if (integer(at(s, "totalReplyCount")) > static_cast<long long>(given.is_array() ? given.size() : 0))
                result.more += str(at(top, "id")) + "\n";
            for (const Json& reply : given) youtube_comment(reply, video, "", rows);
        }
        result.next = str(at(j, "nextPageToken"));
    } else if (kind == "youtube.replies") {
        for (const Json& reply : list(j, "items")) youtube_comment(reply, server, "", rows);
        result.next = str(at(j, "nextPageToken"));
    } else if (kind == "steam.reviews") {
        const Json& response = at(j, "response");
        const Json& reviews = at(response, "reviews");
        for (const Json& r : reviews) {
            Post p;
            p.id = str(at(r, "recommendationid"));
            p.author = str(at(at(r, "author"), "steamid"));
            p.date = utc(integer(at(r, "timestamp_created")));
            p.text = str(at(r, "review"));
            p.url = "https://steamcommunity.com/profiles/" + p.author + "/recommended/" + server;
            p.likes = number(at(r, "votes_up"));
            p.replies = number(at(r, "comment_count"));
            p.language = str(at(r, "language"));
            const Json& up = at(r, "voted_up");
            if (up.is_boolean()) p.rating = up.get<bool>() ? "1" : "0";
            rows.add(p);
        }
        if (!response.is_object()) throw std::runtime_error("the answer has no reviews");
        if (rows.count) result.next = str(at(response, "cursor"));
    } else if (kind == "appstore.reviews") {
        const Json& feed = at(j, "feed");
        if (!feed.is_object()) throw std::runtime_error("the answer has no reviews");
        const Json& entry = at(feed, "entry");
        std::vector<const Json*> entries;
        if (entry.is_array())
            for (const Json& e : entry) entries.push_back(&e);
        else if (entry.is_object()) entries.push_back(&entry);  // a single review is not put in a list
        const auto label = [](const Json& e, const char* key) { return str(at(at(e, key), "label")); };
        for (const Json* e : entries) {
            Post p;
            p.id = label(*e, "id");
            if (label(*e, "im:rating").empty()) continue;
            p.author = str(at(at(at(*e, "author"), "name"), "label"));
            p.date = shifted(label(*e, "updated"));
            p.title = label(*e, "title");
            p.text = label(*e, "content");
            p.rating = label(*e, "im:rating");
            p.likes = label(*e, "im:voteSum");
            p.url = str(at(at(at(*e, "author"), "uri"), "label"));
            rows.add(p);
        }
    } else if (kind == "tmdb.search") {
        const Json& found = list(j, "results");
        if (!found.empty()) {
            result.next = str(at(found.front(), "id"));
            result.more = str(at(found.front(), "title"));
            if (result.more.empty()) result.more = str(at(found.front(), "name"));
        }
    } else if (kind == "tmdb.reviews") {
        for (const Json& r : list(j, "results")) {
            Post p;
            p.id = str(at(r, "id"));
            p.author = str(at(r, "author"));
            p.date = str(at(r, "created_at"));
            p.text = str(at(r, "content"));
            p.url = str(at(r, "url"));
            p.rating = number(at(at(r, "author_details"), "rating"));
            p.title = server;
            rows.add(p);
        }
        if (integer(at(j, "page")) < integer(at(j, "total_pages"))) result.next = std::to_string(integer(at(j, "page")) + 1);
    } else if (kind == "hansard.spoken") {
        for (const Json& r : list(j, "Results")) {
            Post p;
            p.id = str(at(r, "ContributionExtId"));
            p.author = str(at(r, "MemberName"));
            if (p.author.empty()) p.author = str(at(r, "AttributedTo"));
            p.name = str(at(r, "AttributedTo"));
            p.party = hansard_party(p.name);
            p.date = str(at(r, "SittingDate"));
            p.text = plain(str(at(r, "ContributionTextFull")));
            p.title = str(at(r, "DebateSection"));
            p.url = "https://hansard.parliament.uk/" + str(at(r, "House")) + "/" + p.date.substr(0, 10) + "/debates/" +
                    str(at(r, "DebateSectionExtId")) + "/x#contribution-" + p.id;
            p.language = "en";
            rows.add(p);
        }
        result.next = std::to_string(integer(at(j, "TotalResultCount")));
    } else if (kind == "riksdag.list") {
        const Json& speeches_ = at(at(j, "anforandelista"), "anforande");
        if (!at(j, "anforandelista").is_object()) throw std::runtime_error("the answer has no list of speeches");
        for (const Json& s : speeches_) {
            const std::string address = str(at(s, "anforande_url_xml"));
            const std::size_t from = address.find("/anforande/");
            if (from != std::string::npos) result.more += address.substr(from + 11) + "\n";
        }
    } else if (kind == "riksdag.speech") {
        const Json& s = at(j, "anforande");
        Post p;
        p.id = str(at(s, "anforande_id"));
        p.author = str(at(s, "talare"));
        p.party = str(at(s, "parti"));
        p.date = str(at(s, "dok_datum")).substr(0, 10);
        p.title = str(at(s, "avsnittsrubrik"));
        p.text = plain(str(at(s, "anforandetext")));
        p.url = "https://data.riksdagen.se/anforande/" + str(at(s, "dok_id")) + "-" + str(at(s, "anforande_nummer"));
        p.language = "sv";
        if (!p.text.empty()) rows.add(p);
    } else if (kind == "polymarket.event") {
        if (!j.is_array() || j.empty()) throw std::runtime_error("no such Polymarket event");
        result.next = str(at(j.front(), "id"));
        result.more = str(at(j.front(), "title"));
        const Json& series = at(j.front(), "series");
        result.more += "\n" + (series.is_array() && !series.empty() ? str(at(series.front(), "id")) : std::string());
    } else if (kind == "polymarket.comments") {
        for (const Json& c : list(j, nullptr)) {
            Post p;
            p.id = str(at(c, "id"));
            const Json& profile = at(c, "profile");
            p.author = str(at(profile, "pseudonym"));
            if (p.author.empty()) p.author = str(at(c, "userAddress"));
            p.date = str(at(c, "createdAt"));
            p.text = str(at(c, "body"));
            p.replyto = str(at(c, "parentCommentID"));
            p.likes = number(at(c, "reactionCount"));
            p.title = server;
            rows.add(p);
        }
    } else if (kind == "manifold.market") {
        result.next = str(at(j, "id"));
        if (result.next.empty()) throw std::runtime_error("no such Manifold market");
        result.more = str(at(j, "question"));
    } else if (kind == "manifold.comments") {
        for (const Json& c : list(j, nullptr)) {
            Post p;
            p.id = str(at(c, "id"));
            p.author = str(at(c, "userUsername"));
            p.name = str(at(c, "userName"));
            p.date = utc(integer(at(c, "createdTime")) / 1000);
            if (at(c, "content").is_object()) tiptap(at(c, "content"), p.text);
            else p.text = str(at(c, "text"));
            while (!p.text.empty() && p.text.back() == '\n') p.text.pop_back();
            p.replyto = str(at(c, "replyToCommentId"));
            p.likes = number(at(c, "likes"));
            p.title = server;
            rows.add(p);
        }
    } else {
        throw std::runtime_error("unknown kind of answer: " + kind);
    }
    rows.close();
    result.rows = rows.count;
    return result;
}

}  // namespace tx
