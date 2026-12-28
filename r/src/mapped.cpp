// Answers of further sources turned into the same rows of posts as social.cpp writes: one reader driven by a short
// description of where each field sits (JSON, XML and RSS alike), and readers for the formats that need their own.
#include <algorithm>
#include <cctype>
#include <cstdio>
#include <cstdlib>
#include <deque>
#include <map>
#include <stdexcept>

#include "posts.hpp"
#include "tx/xml.hpp"

namespace tx {
namespace {

std::string lower(std::string s) {
    for (char& c : s) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    return s;
}

std::string trim(const std::string& s) {
    const std::size_t from = s.find_first_not_of(" \t\r\n");
    return from == std::string::npos ? "" : s.substr(from, s.find_last_not_of(" \t\r\n") - from + 1);
}

std::vector<std::string> split(const std::string& s, char at) {
    std::vector<std::string> out{""};
    int depth = 0;
    for (char c : s) {
        if (c == '{' || c == '[') ++depth;
        if ((c == '}' || c == ']') && depth) --depth;
        if (c == at && !depth) out.emplace_back();
        else out.back() += c;
    }
    return out;
}

// Tags that only mark up words inside a sentence are taken out before reading, so that the sentence stays in order.
std::string without_inline(const std::string& s) {
    static const char* const inline_tags[] = {"i", "b", "u", "em", "sup", "sub", "strong", "time", "recordedTime", "Uth", "italic", "bold"};
    std::string out;
    out.reserve(s.size());
    for (std::size_t i = 0; i < s.size(); ++i) {
        if (s[i] == '<') {
            if (s.compare(i, 9, "<![CDATA[") == 0) {
                const std::size_t end = s.find("]]>", i);
                if (end != std::string::npos) {
                    out.append(s, i, end + 3 - i);
                    i = end + 2;
                    continue;
                }
            }
            std::size_t j = i + 1;
            if (j < s.size() && s[j] == '/') ++j;
            std::size_t k = j;
            while (k < s.size() && std::isalpha(static_cast<unsigned char>(s[k]))) ++k;
            const std::string name = s.substr(j, k - j);
            bool drop = false;
            if (k < s.size() && (s[k] == '>' || s[k] == ' ' || s[k] == '/'))
                for (const char* t : inline_tags)
                    if (name == t) drop = true;
            const std::size_t close = drop ? s.find('>', k) : std::string::npos;
            if (close != std::string::npos) {
                i = close;
                continue;
            }
        }
        out += s[i];
    }
    return out;
}

std::string deep_text(const XmlNode& n) {
    std::string s = n.text;
    for (const XmlNode& c : n.children) {
        const std::string inner = deep_text(c);
        if (!inner.empty()) s += (s.empty() ? "" : " ") + inner;
    }
    return s;
}

// An element as JSON: a string when it holds only text, else its attributes (@name), its text (#text) and its
// children, each name an array.
Json from_xml(const XmlNode& n) {
    if (n.children.empty() && n.attributes.empty()) return Json(trim(n.text));
    Json out = Json::object();
    for (const auto& a : n.attributes) out["@" + a.first] = a.second;
    out["#text"] = trim(deep_text(n));
    for (const XmlNode& c : n.children) out[c.name].push_back(from_xml(c));
    return out;
}

Json xml_json(const std::string& content, const std::string& name) {
    const XmlNode root = parse_xml_document(without_inline(content), name);
    Json out = Json::object();
    out[root.name].push_back(from_xml(root));
    return out;
}

// ---- paths: a.b.c through objects and arrays; * any member; [key=value] keeps the elements that have it
class Paths {
public:
    std::vector<const Json*> find(const Json& from, const std::string& path) {
        std::vector<const Json*> now{&from};
        flatten(now);
        for (std::string part : split(path, '.')) {
            std::string key, value;
            const std::size_t open = part.find('[');
            if (open != std::string::npos && part.back() == ']') {
                const std::string test = part.substr(open + 1, part.size() - open - 2);
                part = part.substr(0, open);
                const std::size_t eq = test.find('=');
                key = test.substr(0, eq);
                value = eq == std::string::npos ? "" : test.substr(eq + 1);
            }
            std::vector<const Json*> next;
            for (const Json* j : now) {
                if (j->is_string()) j = inside(j->get_ref<const std::string&>());
                if (!j || !j->is_object()) continue;
                if (part == "*") {
                    for (const auto& member : j->items()) next.push_back(&member.value());
                } else {
                    const auto it = j->find(part);
                    if (it != j->end()) next.push_back(&*it);
                }
            }
            flatten(next);
            if (!key.empty()) {
                std::vector<const Json*> kept;
                for (const Json* j : next)
                    if (j->is_object() && j->contains(key) && text_of((*j)[key]) == value) kept.push_back(j);
                next.swap(kept);
            }
            now.swap(next);
        }
        return now;
    }

    static std::string text_of(const Json& j) {
        if (j.is_string()) return j.get<std::string>();
        if (j.is_number() || j.is_boolean()) return j.dump();
        if (j.is_object() && j.contains("#text")) return text_of(j["#text"]);
        return "";
    }

private:
    // JSON or XML kept in a string, as some services do
    const Json* inside(const std::string& s) {
        const std::string t = trim(s);
        if (t.empty()) return nullptr;
        if (t.front() == '<') {
            try {
                held_.push_back(xml_json(t, "a field of the answer"));
            } catch (const std::exception&) {
                return nullptr;
            }
        } else {
            Json j = Json::parse(t, nullptr, false);
            if (j.is_discarded()) return nullptr;
            held_.push_back(std::move(j));
        }
        return &held_.back();
    }

    static void flatten(std::vector<const Json*>& all) {
        std::vector<const Json*> out;
        for (const Json* j : all) add(j, out);
        all.swap(out);
    }
    static void add(const Json* j, std::vector<const Json*>& out) {
        if (j->is_array())
            for (const Json& e : *j) add(&e, out);
        else if (!j->is_null())
            out.push_back(j);
    }

    std::deque<Json> held_;
};

bool looks_html(const std::string& s) {
    for (const char* mark : {"</", "<br", "<p>", "<p ", "&amp;", "&#", "&quot;", "&lt;", "&gt;", "&nbsp;"})
        if (s.find(mark) != std::string::npos) return true;
    return false;
}

// One value of one field. path: found values joined with join. {path}... a text with values put in. =text literal.
// inverted:path an abstract given as word -> positions. raw:path no reading of HTML.
std::string value_of(Paths& paths, const Json& item, std::string expr, const std::string& join) {
    if (expr.empty()) return "";
    if (expr.front() == '=') return expr.substr(1);
    if (expr.find('{') != std::string::npos) {
        std::string out;
        bool found = false;
        for (std::size_t i = 0; i < expr.size(); ++i) {
            const std::size_t close = expr[i] == '{' ? expr.find('}', i) : std::string::npos;
            if (close == std::string::npos) {
                out += expr[i];
                continue;
            }
            const std::string v = value_of(paths, item, expr.substr(i + 1, close - i - 1), join);
            found = found || !v.empty();
            out += v;
            i = close;
        }
        return found ? out : "";
    }
    if (expr.rfind("inverted:", 0) == 0) {
        std::map<long long, std::string> words;
        for (const Json* index : paths.find(item, expr.substr(9)))
            if (index->is_object())
                for (const auto& w : index->items())
                    for (const Json& at : w.value())
                        if (at.is_number()) words[at.get<long long>()] = w.key();
        std::string out;
        for (const auto& w : words) out += (out.empty() ? "" : " ") + w.second;
        return out;
    }
    const bool raw = expr.rfind("raw:", 0) == 0;
    if (raw) expr = expr.substr(4);
    std::string out;
    for (const Json* j : paths.find(item, expr)) {
        std::string v = trim(Paths::text_of(*j));
        if (!raw && looks_html(v)) v = plain_text(v);
        if (!v.empty()) out += (out.empty() ? "" : join) + v;
    }
    return out;
}

// alternatives a|b (the first that has something) of pieces a+b (all, joined)
std::string field(Paths& paths, const Json& item, const std::string& expr, const std::string& within, const std::string& between) {
    for (const std::string& alternative : split(expr, '|')) {
        std::string out;
        for (const std::string& piece : split(alternative, '+')) {
            const std::string v = value_of(paths, item, piece, within);
            if (!v.empty()) out += (out.empty() ? "" : between) + v;
        }
        if (!out.empty()) return out;
    }
    return "";
}

int month_number(const std::string& name) {
    static const char* const months[] = {"jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"};
    const std::string m = lower(name.substr(0, 3));
    for (int i = 0; i < 12; ++i)
        if (m == months[i]) return i + 1;
    return std::atoi(name.c_str());
}

std::string ymd(int y, int m, int d) {
    if (y < 1000 || y > 9999) return "";
    char out[16];
    std::snprintf(out, sizeof out, "%04d-%02d-%02d", y, m < 1 || m > 12 ? 1 : m, d < 1 || d > 31 ? 1 : d);
    return out;
}

}  // namespace

// Whatever way a service writes a date, as 2026-03-01 or 2026-03-01T10:00:00Z.
std::string any_date(const std::string& given) {
    const std::string s = trim(given);
    if (s.empty()) return "";
    int y = 0, m = 0, d = 0, h = 0, mi = 0, sec = 0;
    char name[16] = {0}, month[16] = {0};
    if (s.rfind("/Date(", 0) == 0) return utc_seconds(std::atoll(s.c_str() + 6) / 1000);
    const bool digits = s.find_first_not_of("0123456789") == std::string::npos;
    if (digits && s.size() == 8) return ymd(std::atoi(s.substr(0, 4).c_str()), std::atoi(s.substr(4, 2).c_str()), std::atoi(s.substr(6).c_str()));
    if (digits && s.size() == 14)  // 20261227T101500 without the T
        return ymd(std::atoi(s.substr(0, 4).c_str()), std::atoi(s.substr(4, 2).c_str()), std::atoi(s.substr(6, 2).c_str()));
    if (digits && s.size() >= 9) {
        const long long t = std::atoll(s.c_str());
        return utc_seconds(t > 100000000000LL ? t / 1000 : t);
    }
    if (digits && s.size() == 4) return ymd(std::atoi(s.c_str()), 1, 1);
    if (s.size() >= 15 && s[8] == 'T' && s.find('-') == std::string::npos)  // 20261227T101500Z
        return any_date(s.substr(0, 8)) + "T" + s.substr(9, 2) + ":" + s.substr(11, 2) + ":" + s.substr(13, 2) + "Z";
    if (std::sscanf(s.c_str(), "%d-%d-%d", &y, &m, &d) == 3 && y > 999) {
        if (s.size() > 18 && (s[10] == 'T' || s[10] == ' ')) {
            std::string t = s;
            t[10] = 'T';
            const std::size_t dot = t.find('.', 11);
            if (dot != std::string::npos) {
                std::size_t end = dot + 1;
                while (end < t.size() && std::isdigit(static_cast<unsigned char>(t[end]))) ++end;
                t.erase(dot, end - dot);
            }
            return t.size() > 19 ? shifted_date(t) : t;
        }
        return ymd(y, m, d);
    }
    if (std::sscanf(s.c_str(), "%d-%15[A-Za-z]-%d", &y, month, &d) >= 2 && y > 999) return ymd(y, month_number(month), d);
    if (std::sscanf(s.c_str(), "%d; %d; %d", &y, &m, &d) >= 1 && y > 999) return ymd(y, m, d);
    if (std::sscanf(s.c_str(), "%d.%d.%d", &d, &m, &y) == 3 && y > 999) return ymd(y, m, d);
    // Sun, 27 Dec 2026 07:14:00 GMT
    const char* from = s.find(", ") == std::string::npos ? s.c_str() : s.c_str() + s.find(", ") + 2;
    const int n = std::sscanf(from, "%d %15s %d %d:%d:%d %15s", &d, month, &y, &h, &mi, &sec, name);
    if (n >= 3 && month_number(month) > 0 && y > 999) {
        const std::string day = ymd(y, month_number(month), d);
        if (n < 5) return day;
        char out[48];
        const std::string zone = name;
        if (zone.size() == 5 && (zone[0] == '+' || zone[0] == '-')) {
            std::snprintf(out, sizeof out, "%sT%02d:%02d:%02d%c%s:%s", day.c_str(), h, mi, sec, zone[0],
                          zone.substr(1, 2).c_str(), zone.substr(3).c_str());
            return shifted_date(out);
        }
        std::snprintf(out, sizeof out, "%sT%02d:%02d:%02dZ", day.c_str(), h, mi, sec);
        return out;
    }
    if (std::sscanf(s.c_str(), "%15s %d, %d", month, &d, &y) == 3 && y > 999) return ymd(y, month_number(month), d);
    return "";
}

// spec: name=expression;... with items, the columns, next (where the following page starts), more (things to read
// one by one) and drop=path=value (items left out).
Posts mapped_rows(const std::string& content, const std::string& in, const std::string& out, const std::string& platform,
                  const std::string& spec, bool append) {
    std::map<std::string, std::string> at;
    for (const std::string& part : split(spec, ';')) {
        const std::size_t eq = part.find('=');
        if (eq != std::string::npos) at[trim(part.substr(0, eq))] = part.substr(eq + 1);
    }
    const std::string start = trim(content.substr(0, 200));
    const bool xml = !start.empty() && (start.front() == '<' || start.rfind("\xEF\xBB\xBF<", 0) == 0);
    Json root;
    if (xml) {
        root = xml_json(content, in);
    } else {
        root = Json::parse(content, nullptr, false);
        if (root.is_discarded()) throw std::runtime_error("the answer is not what this source sends (neither JSON nor XML)");
        if (root.is_object() && root.contains("error") && root["error"].is_string())
            throw std::runtime_error("the server answered: " + root["error"].get<std::string>());
    }
    Paths paths;
    Rows rows(out, platform, append);
    std::vector<const Json*> items;
    for (const std::string& where : split(at["items"], '|')) {
        items = where == "." ? (root.is_array() ? paths.find(root, "*") : std::vector<const Json*>{&root}) : paths.find(root, where);
        if (where == "." && root.is_array()) {
            items.clear();
            for (const Json& e : root) items.push_back(&e);
        }
        if (!items.empty()) break;
    }
    std::string drop_path, drop_value;
    if (!at["drop"].empty()) {
        const std::size_t eq = at["drop"].rfind('=');
        drop_path = at["drop"].substr(0, eq);
        drop_value = at["drop"].substr(eq + 1);
    }
    std::size_t n = 0;
    for (const Json* item : items) {
        ++n;
        if (!drop_path.empty() && value_of(paths, *item, drop_path, " ") == drop_value) continue;
        const auto one = [&](const char* name, const std::string& within = "; ", const std::string& between = " ") {
            return field(paths, *item, at[name], within, between);
        };
        Post p;
        p.id = one("id");
        p.author = one("author");
        p.name = one("name");
        p.date = any_date(field(paths, *item, at["date"], "; ", " "));
        p.text = one("text", "\n", "\n\n");
        p.replyto = one("replyto");
        p.url = one("url");
        p.likes = one("likes");
        p.reposts = one("reposts");
        p.replies = one("replies");
        for (std::string* number : {&p.likes, &p.reposts, &p.replies})
            if (number->find_first_not_of("-0123456789.") != std::string::npos) number->clear();
        p.language = one("language");
        p.rating = one("rating");
        if (p.rating.find_first_not_of("-0123456789.") != std::string::npos) p.rating.clear();
        p.party = one("party");
        p.title = one("title");
        if (p.id.empty()) p.id = p.url;
        if (p.id.empty() && !(p.text.empty() && p.title.empty()))
            p.id = p.date + "-" + std::to_string(n) + "-" + std::to_string(std::hash<std::string>{}(p.text + p.title) % 100000000);
        rows.add(p);
    }
    rows.close();
    Posts result;
    result.rows = rows.count;
    if (!at["next"].empty()) result.next = field(paths, root, at["next"], "; ", " ");
    if (!at["more"].empty()) result.more = value_of(paths, root, at["more"], "\n");
    return result;
}

}  // namespace tx
