// Readers for the formats a path description cannot handle: the protocols of the Austrian, Norwegian and Finnish
// parliaments, pages of the Congressional Record, Wikipedia talk pages, transcripts, and lists of company filings.
#include <algorithm>
#include <cctype>
#include <cstdio>
#include <cstdlib>
#include <regex>
#include <stdexcept>
#include <vector>

#include "posts.hpp"
#include "tx/xml.hpp"

namespace tx {
namespace {

std::string trim(const std::string& s) {
    const std::size_t from = s.find_first_not_of(" \t\r\n");
    return from == std::string::npos ? "" : s.substr(from, s.find_last_not_of(" \t\r\n") - from + 1);
}

// runs of spaces and line ends as one space
std::string squeeze(const std::string& s) {
    std::string out;
    for (char c : s) {
        const bool space = c == ' ' || c == '\n' || c == '\r' || c == '\t';
        if (!space) out += c;
        else if (!out.empty() && out.back() != ' ') out += ' ';
    }
    return trim(out);
}

void replace_all(std::string& s, const std::string& what, const std::string& with) {
    for (std::size_t i = s.find(what); i != std::string::npos; i = s.find(what, i + with.size())) s.replace(i, what.size(), with);
}

// removes <name ...> and </name>, keeping what is between
std::string without_tag(const std::string& s, const std::string& name) {
    std::string out;
    for (std::size_t i = 0; i < s.size(); ++i) {
        if (s[i] == '<') {
            std::size_t j = i + 1;
            if (j < s.size() && s[j] == '/') ++j;
            if (s.compare(j, name.size(), name) == 0 && j + name.size() < s.size() &&
                (s[j + name.size()] == '>' || s[j + name.size()] == ' ' || s[j + name.size()] == '/')) {
                const std::size_t close = s.find('>', j);
                if (close != std::string::npos) {
                    i = close;
                    continue;
                }
            }
        }
        out += s[i];
    }
    return out;
}

// the part of a name after the namespace prefix
std::string local(const std::string& name) {
    const std::size_t colon = name.find(':');
    return colon == std::string::npos ? name : name.substr(colon + 1);
}

std::string attribute(const XmlNode& n, const std::string& name) {
    for (const auto& a : n.attributes)
        if (local(a.first) == name) return a.second;
    return "";
}

std::string deep_text(const XmlNode& n) {
    std::string s = n.text;
    for (const XmlNode& c : n.children) s += " " + deep_text(c);
    return s;
}

const XmlNode* first(const XmlNode& n, const std::string& name) {
    if (local(n.name) == name) return &n;
    for (const XmlNode& c : n.children)
        if (const XmlNode* found = first(c, name)) return found;
    return nullptr;
}

void all(const XmlNode& n, const std::string& name, std::vector<const XmlNode*>& out) {
    if (local(n.name) == name) out.push_back(&n);
    for (const XmlNode& c : n.children) all(c, name, out);
}

std::vector<std::string> fields(const std::string& s, char at) {
    std::vector<std::string> out{""};
    for (char c : s)
        if (c == at) out.emplace_back();
        else out.back() += c;
    return out;
}

// ---- Norway: <Hovedinnlegg>, <Replikk>, <Innlegg>; the name heads the first paragraph: "Name (KrF) [10:00:33]:"
void norway(const XmlNode& n, const std::string& id, const std::string& date, const std::string& url, int& turn, Rows& rows) {
    if (n.name != "Hovedinnlegg" && n.name != "Replikk" && n.name != "Innlegg") {
        for (const XmlNode& c : n.children) norway(c, id, date, url, turn, rows);
        return;
    }
    Post p;
    p.id = id + "-" + std::to_string(++turn);
    p.title = n.name;
    for (const XmlNode& a : n.children) {
        for (const XmlNode& c : a.children)
            if (c.name == "Navn" && p.author.empty()) {
                std::string who = squeeze(deep_text(c));
                const std::size_t time = who.find('[');
                if (time != std::string::npos) who = who.substr(0, time);
                who = trim(who);
                while (!who.empty() && who.back() == ':') who.pop_back();
                who = trim(who);
                const std::size_t open = who.find_last_of('(');
                if (open != std::string::npos && who.back() == ')') {
                    p.party = who.substr(open + 1, who.size() - open - 2);
                    who = trim(who.substr(0, open));
                }
                p.author = who;
            }
        const std::string words = squeeze(a.children.empty() ? a.text : a.text);
        if (!words.empty()) p.text += (p.text.empty() ? "" : "\n") + words;
    }
    p.date = date;
    p.url = url;
    p.language = "no";
    if (!p.text.empty()) rows.add(p);
}

// ---- Finland: <PuheenvuoroToimenpide> with the speaker and the paragraphs of the speech
void finland(const XmlNode& root, const std::string& sitting, Rows& rows) {
    std::vector<const XmlNode*> speeches;
    all(root, "PuheenvuoroToimenpide", speeches);
    int turn = 0;
    for (const XmlNode* s : speeches) {
        Post p;
        p.id = sitting + "-" + std::to_string(++turn);
        const XmlNode* who = first(*s, "Henkilo");
        if (who) {
            const XmlNode* given = first(*who, "EtuNimi");
            const XmlNode* family = first(*who, "SukuNimi");
            const XmlNode* party = first(*who, "LisatietoTeksti");
            p.author = squeeze((given ? given->text : "") + " " + (family ? family->text : ""));
            if (party) p.party = squeeze(party->text);
        }
        std::vector<const XmlNode*> paragraphs;
        all(*s, "KappaleKooste", paragraphs);
        for (const XmlNode* k : paragraphs) {
            const std::string words = squeeze(deep_text(*k));
            if (!words.empty()) p.text += (p.text.empty() ? "" : "\n") + words;
        }
        std::string date = attribute(*s, "puheenvuoroAloitusHetki");
        if (date.empty())
            if (const XmlNode* part = first(*s, "PuheenvuoroOsa")) date = attribute(*part, "puheenvuoroAloitusHetki");
        p.date = any_date(date);
        p.title = sitting;
        p.language = "fi";
        if (!p.text.empty()) rows.add(p);
    }
}

// ---- Austria: the list of sittings is rows of cells; one of them links the protocol as a web page
void austria_list(const std::string& content, const std::string& house, Posts& result) {
    const Json j = Json::parse(content, nullptr, false);
    if (!j.is_object() || !j.contains("rows")) throw std::runtime_error("the list of sittings is not what was expected");
    const std::string kind = std::string(house == "BR" ? "BR" : "NR") + "SITZ";
    const std::regex page("^/gegenstand/[A-Za-z0-9\\-]+/" + kind + "/([0-9]+)$");
    const std::regex whole("/dokument/[A-Za-z0-9\\-]+/" + kind + "/[0-9]+/fnameorig_[0-9]+\\.html");
    static const std::regex day("([0-9]{2})\\.([0-9]{2})\\.([0-9]{4})");
    struct Sitting {
        std::string date, address, protocol;
        long number;
    };
    std::vector<Sitting> found;
    for (const Json& row : j["rows"]) {
        Sitting s{"", "", "", 0};
        for (const Json& cell : row) {
            if (!cell.is_string()) continue;
            const std::string c = cell.get<std::string>();
            std::smatch m;
            if (s.date.empty() && std::regex_match(c, m, day)) s.date = m[3].str() + "-" + m[2].str() + "-" + m[1].str();
            if (s.address.empty() && std::regex_match(c, m, page)) s.address = c, s.number = std::atol(m[1].str().c_str());
            if (s.protocol.empty() && std::regex_search(c, m, whole)) s.protocol = "https://www.parlament.gv.at" + m[0].str();
        }
        if (!s.date.empty() && !s.address.empty()) found.push_back(s);
    }
    std::sort(found.begin(), found.end(), [](const Sitting& a, const Sitting& b) {
        return a.date != b.date ? a.date > b.date : a.number > b.number;
    });
    for (const Sitting& s : found)
        result.more += s.date + "|https://www.parlament.gv.at" + s.address + "?selectedStage=111&json=TRUE|" + s.protocol + "\n";
    result.rows = found.size();
}

// The page of a recent sitting links one document for each speech.
void austria_speeches(const std::string& content, Posts& result) {
    static const std::regex link("/dokument/[A-Za-z0-9\\-]+/(?:NR|BR)SITZ/[0-9]+/A_-_[0-9_]+\\.html");
    std::vector<std::string> seen;
    for (auto i = std::sregex_iterator(content.begin(), content.end(), link); i != std::sregex_iterator(); ++i)
        if (std::find(seen.begin(), seen.end(), i->str()) == seen.end()) seen.push_back(i->str());
    for (const std::string& s : seen) result.more += "https://www.parlament.gv.at" + s + "\n";
    result.rows = seen.size();
}

// A speech starts with a paragraph that opens with the speaker's name, linked to the page of the person, and a
// colon; the paragraphs of no particular style that follow belong to it.
void austria(const std::string& html, const std::string& date, const std::string& url, Rows& rows) {
    Post p;
    int turn = 0;
    bool speaking = false;
    const auto finish = [&] {
        if (speaking && !p.text.empty()) rows.add(p);
        speaking = false;
    };
    for (std::size_t from = html.find("<p"); from != std::string::npos; from = html.find("<p", from + 2)) {
        if (from + 2 >= html.size() || (html[from + 2] != '>' && html[from + 2] != ' ' && html[from + 2] != '\n')) continue;
        const std::size_t open = html.find('>', from), end = html.find("</p>", from);
        if (open == std::string::npos || end == std::string::npos || open > end) continue;
        const std::string tag = html.substr(from, open - from), inner = html.substr(open + 1, end - open - 1);
        const bool styled = tag.find("class=") != std::string::npos && tag.find("MsoNormal") == std::string::npos;
        std::string words = inner;
        // italics are what was called out or done in the chamber, not said by the speaker
        for (std::size_t a = words.find("<i>"); a != std::string::npos; a = words.find("<i>", a)) {
            const std::size_t b = words.find("</i>", a);
            if (b == std::string::npos) break;
            words.erase(a, b + 4 - a);
        }
        for (const char* shy : {"<span class=\"shy\">\xC2\xAD</span>", "\xC2\xAD"}) replace_all(words, shy, "");
        words = squeeze(plain_text("<p>" + words + "</p>"));
        replace_all(words, "\xC2\xA0", " ");
        const std::size_t person = inner.find("/person/"), colon = words.find(':');
        if (!styled && person != std::string::npos && person < 300 && colon != std::string::npos && colon < 160) {
            finish();
            std::string who = words.substr(0, colon);
            const std::size_t bracket = who.find('(');
            std::string party;
            if (bracket != std::string::npos) {
                party = who.substr(bracket + 1, who.find_first_of(",)", bracket) - bracket - 1);
                who = who.substr(0, bracket);
            }
            who = trim(who);
            for (const char* member : {"Abgeordneter ", "Abgeordnete "})
                if (who.rfind(member, 0) == 0) who = who.substr(std::string(member).size());
            const bool chair = who.rfind("Pr\xC3\xA4sident", 0) == 0 || who.rfind("Vizepr\xC3\xA4sident", 0) == 0 ||
                               who.rfind("Vorsitzende", 0) == 0 || who.rfind("Obmann", 0) == 0;
            if (chair) continue;
            p = Post();
            p.id = date + "-" + url.substr(url.find_last_of('_') + 1, 12) + "-" + std::to_string(++turn);
            p.author = who;
            p.party = party;
            p.date = date;
            p.url = url;
            p.language = "de";
            p.text = trim(words.substr(colon + 1));
            speaking = true;
        } else if (styled) {
            finish();
        } else if (speaking && !words.empty()) {
            p.text += (p.text.empty() ? "" : "\n") + words;
        }
    }
    finish();
}

// ---- a Wikipedia talk page: a comment ends with the signature and time; colons before it show what it answers

// German and French times, rewritten as "14:34, 7 May 2005 (+0100)" so that one pattern reads them all
std::string english_stamps(const std::string& line) {
    static const std::regex german(
        "([0-9]{1,2}:[0-9]{2}), ([0-9]{1,2})\\. (Jan\\.|Feb\\.|M\xC3\xA4r\\.|M\xC3\xA4rz|Apr\\.|Mai|Juni|Juli|Aug\\.|Sep\\.|Okt\\.|Nov\\.|Dez\\.) "
        "([0-9]{4}) \\((CEST|CET|MESZ|MEZ|UTC)\\)");
    static const std::regex french(
        "([0-9]{1,2})(?:er)? (janvier|f\xC3\xA9vrier|mars|avril|mai|juin|juillet|ao\xC3\xBBt|septembre|octobre|novembre|d\xC3\xA9""cembre) "
        "([0-9]{4}) \xC3\xA0 ([0-9]{1,2}:[0-9]{2}) \\((CEST|CET|UTC)\\)");
    static const std::vector<std::pair<std::string, std::string>> months = {
        {"Jan", "January"}, {"Feb", "February"}, {"M\xC3\xA4r", "March"}, {"Apr", "April"}, {"Mai", "May"}, {"Juni", "June"},
        {"Juli", "July"}, {"Aug", "August"}, {"Sep", "September"}, {"Okt", "October"}, {"Nov", "November"}, {"Dez", "December"},
        {"jan", "January"}, {"f\xC3\xA9v", "February"}, {"mars", "March"}, {"avr", "April"}, {"mai", "May"}, {"juin", "June"},
        {"juil", "July"}, {"ao\xC3\xBB", "August"}, {"sep", "September"}, {"oct", "October"}, {"nov", "November"}, {"d\xC3\xA9""c", "December"}};
    const auto month = [&](const std::string& name) {
        for (const auto& m : months)
            if (name.compare(0, m.first.size(), m.first) == 0) return m.second;
        return name;
    };
    const auto zone = [](const std::string& z) {
        return std::string(z == "UTC" ? "UTC" : z == "CEST" || z == "MESZ" ? "+0200" : "+0100");
    };
    std::string out = line;
    std::smatch m;
    while (std::regex_search(out, m, german))
        out = m.prefix().str() + m[1].str() + ", " + m[2].str() + " " + month(m[3].str()) + " " + m[4].str() + " (" + zone(m[5].str()) + ")" + m.suffix().str();
    while (std::regex_search(out, m, french))
        out = m.prefix().str() + m[4].str() + ", " + m[1].str() + " " + month(m[2].str()) + " " + m[3].str() + " (" + zone(m[5].str()) + ")" + m.suffix().str();
    return out;
}

void talk(const std::string& wiki, const std::string& page, const std::string& url, Rows& rows) {
    // 14:34, 7 May 2005 (UTC), and the older form 14:34, May 7, 2005 (UTC)
    static const std::regex stamp(
        "([0-9]{1,2}):([0-9]{2}), (?:([0-9]{1,2}) ([A-Z][a-z]+),? ([0-9]{4})|([A-Z][a-z]+) ([0-9]{1,2}), ([0-9]{4})) \\((UTC|\\+0[12]00)\\)");
    // a note that a comment was not signed: it ends that comment
    static const std::regex unsigned_note("\\{\\{\\s*[Uu]nsigned(?:IP)?[0-9]?\\s*\\||class=\"autosigned\"|[Uu]nsigned\\]\\][^\n]{0,40}(?:comment|added)");
    static const std::regex unsigned_template("\\{\\{\\s*[Uu]nsigned(?:IP)?[0-9]?\\s*\\|\\s*(?:user=)?([^|{}]*)");
    static const std::regex day("([0-9]{1,2}) ([A-Z][a-z]+) ([0-9]{4})");
    // a signature without a time, at the very end of a line
    static const std::regex untimed(
        "(?:--|\xE2\x80\x94|&mdash;|~)\\s*(?:<[^>]*>\\s*)*\\[\\[\\s*(?:[Uu]ser|Benutzer(?:in)?|[Uu]tilisateur(?:rice)?):[^\\]]*\\]\\](?:\\s*\\(\\s*\\[\\[[^\\]]*\\]\\]\\s*\\))?\\s*(?:<[^>]*>\\s*)*$");
    static const std::regex user("\\[\\[\\s*(?:[Uu]ser(?: talk)?:|Benutzer(?:in)?(?:[ _]Diskussion)?:|BD:|(?:[Dd]iscussion[ _])?[Uu]tilisateur(?:rice)?:|(?:Special|Spezial|Sp\xC3\xA9""cial):(?:Contrib(?:ution)?s|Beitr\xC3\xA4ge)/)\\s*([^|\\]#/]+)");
    static const std::regex links("\\[\\[(?:[^|\\]]*\\|)?([^\\]]*)\\]\\]");
    static const std::regex templates("\\{\\{[^{}]*\\}\\}");
    static const std::regex own("\\[\\[\\s*(?:[Uu]ser:|Benutzer(?:in)?:|[Uu]tilisateur(?:rice)?:|(?:Special|Spezial|Sp\xC3\xA9""cial):(?:Contrib(?:ution)?s|Beitr\xC3\xA4ge)/)");
    static const std::regex note_words("(?:The )?[Pp]receding (?:\\[\\[[^\\]]*\\]\\]|unsigned)|\\{\\{\\s*[Uu]nsigned");
    // dashes and opening tags left in front of a signature
    static const std::regex trailing("(?:\\s|--|\\xE2\\x80\\x94|&mdash;|&amp;mdash;| -|<(?:span|small)[^>]*>)+$");
    std::string heading, block;
    int turn = 0, braces = 0;
    bool started = false;
    std::vector<std::pair<std::size_t, std::string>> open;  // depth, id
    // one comment out of the lines gathered; block is emptied
    const auto emit = [&](std::string& text, const std::string& author, const std::string& date, std::size_t depth) {
        Post p;
        p.id = page + "-" + std::to_string(++turn);
        p.author = author;
        p.date = date;
        while (!open.empty() && open.back().first >= depth) open.pop_back();
        if (!open.empty()) p.replyto = open.back().second;
        open.emplace_back(depth, p.id);
        std::string words;
        for (const std::string& part : fields(text, '\n')) {
            std::string s = part.substr(std::min(part.find_first_not_of(":*# "), part.size()));
            std::smatch m, c;
            const bool timed = std::regex_search(s, m, stamp);
            if (timed || std::regex_search(s, unsigned_note) || std::regex_search(s, untimed)) {
                // the signature, or the note about its absence, and what follows are not the comment's words
                std::size_t from = timed ? static_cast<std::size_t>(m.position(0)) : s.size();
                const std::string before = s.substr(0, from);
                // the signature begins at the last link to the writer's page, a note about a missing one at its words
                std::size_t signature = std::string::npos;
                for (std::sregex_iterator i(before.begin(), before.end(), own), end; i != end; ++i)
                    signature = static_cast<std::size_t>(i->position(0));
                from = std::min(from, signature);
                if (std::regex_search(before, c, note_words)) from = std::min(from, static_cast<std::size_t>(c.position(0)));
                s = s.substr(0, from);
            }
            if (!trim(s).empty()) words += (words.empty() ? "" : "\n") + trim(s);
        }
        for (int i = 0; i < 3; ++i) words = std::regex_replace(words, templates, "");
        words = std::regex_replace(words, links, "$1");
        replace_all(words, "'''", "");
        replace_all(words, "''", "");
        words = std::regex_replace(words, trailing, "");
        p.text = plain_text(words);
        p.title = heading;
        p.url = url;
        text.clear();
        if (!p.text.empty()) rows.add(p);
    };
    for (const std::string& original : fields(wiki, '\n')) {
        const std::string line = english_stamps(original);
        const std::string t = trim(line);
        if (t.size() > 4 && t.compare(0, 2, "==") == 0 && t.compare(t.size() - 2, 2, "==") == 0) {
            const std::size_t a = t.find_first_not_of('='), b = t.find_last_not_of('=');
            heading = a == std::string::npos ? "" : trim(t.substr(a, b - a + 1));
            block.clear();
            open.clear();
            started = true;
            continue;
        }
        if (!started) continue;
        for (std::size_t i = 0; i + 1 < t.size(); ++i) {
            if (t.compare(i, 2, "{{") == 0) ++braces, ++i;
            else if (t.compare(i, 2, "}}") == 0 && braces) --braces, ++i;
        }
        std::smatch when;
        const bool timed = !braces && std::regex_search(line, when, stamp);
        const bool noted = !braces && !timed && std::regex_search(line, unsigned_note);
        const bool bare = !braces && !timed && !noted && std::regex_search(line, untimed);
        const std::size_t depth = line.find_first_not_of(":*#");
        const std::size_t level = depth == std::string::npos ? 0 : depth;
        // a signed reply indented deeper than the text before it: that text is a comment nobody signed
        if ((timed || noted || bare) && !trim(block).empty()) {
            const std::size_t first_line = block.find_first_not_of(" \t\r\n");
            const auto colons = [](const std::string& s, std::size_t from) {
                std::size_t n = 0;
                while (from + n < s.size() && s[from + n] == ':') ++n;
                return n;
            };
            if (colons(t, 0) > colons(block, first_line)) emit(block, "", "", 0);
        }
        block += line + "\n";
        if (!timed && !noted && !bare) continue;
        std::string author, date;
        std::smatch who;
        // the signature is the last link to a user on the line that ends the comment
        std::string rest = line;
        if (timed) rest = line.substr(0, static_cast<std::size_t>(when.position(0)));
        while (std::regex_search(rest, who, user)) {
            author = trim(who[1].str());
            rest = who.suffix();
        }
        if (author.empty() && std::regex_search(line, who, unsigned_template)) author = trim(who[1].str());
        if (timed) {
            const std::string d = when[3].matched ? when[3].str() + " " + when[4].str() + " " + when[5].str()
                                                  : when[7].str() + " " + when[6].str() + " " + when[8].str();
            const std::string zone = when[9].str() == "UTC" ? "GMT" : when[9].str();
            date = any_date(d + " " + when[1].str() + ":" + when[2].str() + ":00 " + zone);
        } else if (noted) {
            std::smatch m;
            if (std::regex_search(line, m, day)) date = any_date(m[0].str() + " 00:00:00 GMT");
        }
        emit(block, author, date, level);
    }
}

// ---- a transcript: WebVTT or SubRip cues, plain text, or HTML. One row per turn when speakers are marked.
void transcript(const std::string& content, const std::vector<std::string>& about, Rows& rows) {
    Post p;
    int turn = 0;
    const auto begin = [&](const std::string& speaker) {
        p = Post();
        p.id = about[0] + "-" + std::to_string(++turn);
        p.author = speaker;
        p.date = about[1];
        p.title = about[2];
        p.url = about[3];
    };
    const bool cues = content.find("-->") != std::string::npos;
    begin("");
    if (!cues) {
        p.text = plain_text(content);
        rows.add(p);
        return;
    }
    bool inside = false;
    for (std::string line : fields(content, '\n')) {
        line = trim(line);
        if (line.find("-->") != std::string::npos) {
            inside = true;
            continue;
        }
        if (line.empty()) {
            inside = false;
            continue;
        }
        if (!inside) continue;
        std::string speaker = p.author;
        if (line.rfind("<v", 0) == 0) {
            const std::size_t close = line.find('>');
            if (close != std::string::npos && close > 3) speaker = trim(line.substr(3, close - 3));
        }
        const std::string words = squeeze(plain_text(without_tag(without_tag(line, "v"), "c")));
        if (speaker != p.author && !p.text.empty()) {
            rows.add(p);
            begin(speaker);
        }
        p.author = speaker;
        if (!words.empty()) p.text += (p.text.empty() ? "" : " ") + words;
    }
    if (!p.text.empty()) rows.add(p);
}

// ---- the recent filings of a company: columns side by side
void sec_list(const std::string& content, const std::string& form, Posts& result) {
    const Json j = Json::parse(content, nullptr, false);
    if (!j.is_object() || !j.contains("filings")) throw std::runtime_error("the SEC has no filings under this number");
    const Json& r = j["filings"]["recent"];
    const std::string cik = j.value("cik", ""), company = j.value("name", "");
    const std::string number = std::to_string(std::atoll(cik.c_str()));
    for (std::size_t i = 0; i < r["form"].size(); ++i) {
        const std::string f = r["form"][i].get<std::string>();
        if (!form.empty() && f != form) continue;
        std::string folder = r["accessionNumber"][i].get<std::string>();
        const std::string accession = folder;
        replace_all(folder, "-", "");
        // id, author, date, title, address
        result.more += accession + "|" + company + "|" + r["filingDate"][i].get<std::string>() + "|" + f +
                       "|https://www.sec.gov/Archives/edgar/data/" + number + "/" + folder + "/" +
                       r["primaryDocument"][i].get<std::string>() + "\n";
        ++result.rows;
    }
}

// ---- one web page as one row: extra is id|author|date|title|address
void page(const std::string& html, const std::vector<std::string>& about, Rows& rows) {
    std::string body = html;
    const std::size_t head = body.find("</head>");
    if (head != std::string::npos) body = body.substr(head + 7);
    for (const char* hidden : {"ix:header", "script", "style"}) {
        const std::string open = std::string("<") + hidden, close = std::string("</") + hidden + ">";
        for (std::size_t a = body.find(open); a != std::string::npos; a = body.find(open, a)) {
            const std::size_t b = body.find(close, a);
            if (b == std::string::npos) break;
            body.erase(a, b + close.size() - a);
        }
    }
    Post p;
    p.id = about[0];
    p.author = about[1];
    p.date = about[2];
    p.title = about[3];
    p.url = about[4];
    p.text = plain_text(body);
    // the Congressional Record heads each item with a few bracketed lines and then its title in capitals
    const std::size_t gpo = p.text.find("www.gpo.gov");
    const std::size_t end = gpo == std::string::npos ? std::string::npos : p.text.find(']', gpo);
    if (end != std::string::npos) {
        p.text = trim(p.text.substr(end + 1));
        p.title += ": " + squeeze(p.text.substr(0, p.text.find('\n')));
    }
    p.text = trim(p.text);
    if (!p.text.empty()) rows.add(p);
}

}  // namespace

Posts record_rows(const std::string& kind, const std::string& content, const std::string& in, const std::string& out,
                  const std::string& extra, bool append) {
    Posts result;
    if (kind == "austria.list") {
        austria_list(content, extra, result);
        return result;
    }
    if (kind == "austria.speeches") {
        austria_speeches(content, result);
        return result;
    }
    if (kind == "sec.list") {
        sec_list(content, extra, result);
        return result;
    }
    std::vector<std::string> about = fields(extra, '|');
    about.resize(5);
    Rows rows(out, kind.substr(0, kind.find('.')), append);
    if (kind == "austria.protocol") {
        austria(content, about[0], about[1], rows);
    } else if (kind == "wikipedia.talk") {
        talk(content, about[0], about[1], rows);
    } else if (kind == "podcast.transcript") {
        transcript(content, about, rows);
    } else if (kind.size() > 5 && kind.compare(kind.size() - 5, 5, ".page") == 0) {
        page(content, about, rows);
    } else if (kind == "finland.protocol") {
        // the answer holds one XML document per version of the record: take the one with the most speeches
        const Json j = Json::parse(content, nullptr, false);
        if (!j.is_object() || !j.contains("rowData")) throw std::runtime_error("the answer holds no record of a sitting");
        std::string best;
        std::size_t most = 0;
        for (const Json& row : j["rowData"]) {
            if (row.size() < 2 || !row[1].is_string()) continue;
            const std::string xml = row[1].get<std::string>();
            std::size_t n = 0;
            for (std::size_t a = xml.find("PuheenvuoroToimenpide "); a != std::string::npos; a = xml.find("PuheenvuoroToimenpide ", a + 1)) ++n;
            if (n > most) most = n, best = xml;
        }
        if (most) finland(parse_xml_document(best, in), about[0], rows);
    } else {
        std::string text = content;
        for (const char* tag : {"Uth", "i", "b"}) text = without_tag(text, tag);
        int turn = 0;
        norway(parse_xml_document(text, in), about[0], about[1], about[2], turn, rows);
    }
    rows.close();
    result.rows = rows.count;
    return result;
}

}  // namespace tx
