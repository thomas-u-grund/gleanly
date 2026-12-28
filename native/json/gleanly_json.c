/*
 * Copyright (C) 2026 Thomas Grund. GPL-3 or later; see COPYING.exception.
 */
/*
 * gleanly_json -- reads one saved response of the Bluesky or the Mastodon API (JSON) and writes one row per post into 23 string
 * variables of the data in memory:
 *   1 post_id  2 account  3 created  4 reply_to_post  5 reply_to_account  6 repost_of_post  7 repost_of_account
 *   8 quote_of_post  9 quote_of_account  10 mentions  11 hashtags  12 urls  13 text  14 lang  15 account_id  16 reply_to_account_id
 *   17 n_replies  18 n_reposts  19 n_likes  20 n_quotes  21 post_url  22 display_name  23 title
 * (title: the headline of a story, post or issue, the page of a Wikipedia revision; empty where there is none).
 * (mentions, hashtags and urls hold several values separated by blanks; account_id is the DID of Bluesky or the id of Mastodon).
 * For a list of accounts (mode 3) a row is an account: 2 account (acct), 3 created, 13 text (the bio), 15 account_id, 17 followers,
 * 18 following, 19 posts, 21 profile address, 22 display_name.
 * Call: plugin call gleanly_json <23 variables>, "<mode> <file>"
 *   mode 1 Bluesky: a feed (getAuthorFeed, ...: object with "feed"), a thread (getPostThread: object with "thread"), or reposts
 *   mode 2 Mastodon: an array of statuses (timelines)
 *   mode 3 Mastodon: an array of accounts (followers, following) or one account (lookup)
 *   mode 4 Hacker News (Algolia): search hits ("hits") or the item tree of one story ("children")
 *   mode 5 Lemmy (API v3): "posts", "comments", one "post_view"
 *   mode 6 Wikipedia: revisions of pages, or the contributions of a user
 *   mode 7 YouTube: commentThreads of a video
 *   mode 8 GitHub (REST v3): a list of issues and pull requests, or a list of issue comments (paging: Link header, no cursor)
 *   mode 9 Stack Exchange (API 2.3): "items" with questions or answers (cursor "next" if has_more)
 *   mode 99: writes the protocol number into scalar _gl_protocol
 * Results: scalar _gl_n (rows written), _gl_total (posts found; may exceed the rows if the variables are too short), macro _gl_cursor
 * (Bluesky: the cursor of the next page; Mastodon: the id of the last status, to be used as max_id).
 * The JSON is parsed once into tokens (like jsmn); strings are unescaped and cut at the width of the variable (UTF-8 safe).
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include <ctype.h>
#include "stplugin.h"

#define GL_PROTOCOL 2
#define NF 23
/* the longest text of a post that is kept; Stata variables beyond 2045 bytes are strL, filled by the ado file */
#define TXT 262144
static const int WIDTH[NF] = {244, 244, 244, 244, 244, 244, 244, 244, 244, 2045, 2045, 2045, TXT - 1, 244, 244, 244, 244, 244, 244, 244, 244, 244, 2045};

typedef struct { int type, start, end, size, next; } tok_t;   /* type: 0 object, 1 array, 2 string, 3 other */
static tok_t *T = NULL; static int NT = 0, CAP = 0;
static const char *J = NULL; static int JL = 0, JP = 0;

static int newtok(int type, int start) {
	if (NT >= CAP) { int c = CAP ? CAP * 2 : 4096; tok_t *n = (tok_t *)realloc(T, (size_t)c * sizeof(tok_t)); if (!n) return -1; T = n; CAP = c; }
	T[NT].type = type; T[NT].start = start; T[NT].end = start; T[NT].size = 0; T[NT].next = NT + 1;
	return NT++;
}
static void skipws(void) { while (JP < JL && (J[JP] == ' ' || J[JP] == '\t' || J[JP] == '\n' || J[JP] == '\r')) JP++; }
static int parse_val(int depth) {
	int t, i;
	if (depth > 400) return -1;
	skipws();
	if (JP >= JL) return -1;
	if (J[JP] == '{' || J[JP] == '[') {
		int obj = J[JP] == '{';
		t = newtok(obj ? 0 : 1, JP); if (t < 0) return -1;
		JP++;
		for (;;) {
			skipws();
			if (JP >= JL) return -1;
			if (J[JP] == (obj ? '}' : ']')) { JP++; break; }
			if (obj) {
				if (J[JP] != '"') return -1;
				i = parse_val(depth + 1); if (i < 0) return -1;
				skipws();
				if (JP >= JL || J[JP] != ':') return -1;
				JP++;
			}
			i = parse_val(depth + 1); if (i < 0) return -1;
			T[t].size++;
			skipws();
			if (JP < JL && J[JP] == ',') JP++;
		}
		T[t].end = JP; T[t].next = NT;
		return t;
	}
	if (J[JP] == '"') {
		int s = ++JP;
		while (JP < JL && J[JP] != '"') { if (J[JP] == '\\') JP++; JP++; }
		if (JP >= JL) return -1;
		t = newtok(2, s); if (t < 0) return -1;
		T[t].end = JP; JP++;
		return t;
	}
	{
		int s = JP;
		while (JP < JL && J[JP] != ',' && J[JP] != '}' && J[JP] != ']' && J[JP] != ' ' && J[JP] != '\n' && J[JP] != '\r' && J[JP] != '\t') JP++;
		if (JP == s) return -1;
		t = newtok(3, s); if (t < 0) return -1;
		T[t].end = JP;
		return t;
	}
}

/* value token of key in object o (-1 if none) */
static int jget(int o, const char *key) {
	int j, k, kl = (int)strlen(key);
	if (o < 0 || T[o].type != 0) return -1;
	j = o + 1;
	for (k = 0; k < T[o].size; k++) {
		int v = j + 1;
		if (T[j].end - T[j].start == kl && strncmp(J + T[j].start, key, (size_t)kl) == 0) return v;
		j = T[v].next;
	}
	return -1;
}
static int jpath(int o, ...) {
	va_list ap; const char *k;
	va_start(ap, o);
	while (o >= 0 && (k = va_arg(ap, const char *)) != NULL) o = jget(o, k);
	va_end(ap);
	return o;
}
static int jnull(int t) { return t < 0 || (T[t].type == 3 && T[t].end - T[t].start == 4 && strncmp(J + T[t].start, "null", 4) == 0); }
static int jelem(int a, int idx) {   /* idx-th element of array a */
	int j, k;
	if (a < 0 || T[a].type != 1 || idx >= T[a].size) return -1;
	j = a + 1;
	for (k = 0; k < idx; k++) j = T[j].next;
	return j;
}

/* unescaped copy of a string or number token, at most cap-1 bytes (not cut inside a UTF-8 character) */
static int hexv(const char *p, int n) {
	int v = 0, i;
	for (i = 0; i < n; i++) { char c = p[i]; v <<= 4; if (c >= '0' && c <= '9') v |= c - '0'; else if (c >= 'a' && c <= 'f') v |= c - 'a' + 10; else if (c >= 'A' && c <= 'F') v |= c - 'A' + 10; else return -1; }
	return v;
}
static int put_utf8(char *o, int cap, int n, int cp) {
	if (cp < 0x80) { if (n + 1 >= cap) return -1; o[n++] = (char)cp; }
	else if (cp < 0x800) { if (n + 2 >= cap) return -1; o[n++] = (char)(0xC0 | (cp >> 6)); o[n++] = (char)(0x80 | (cp & 0x3F)); }
	else if (cp < 0x10000) { if (n + 3 >= cap) return -1; o[n++] = (char)(0xE0 | (cp >> 12)); o[n++] = (char)(0x80 | ((cp >> 6) & 0x3F)); o[n++] = (char)(0x80 | (cp & 0x3F)); }
	else { if (n + 4 >= cap) return -1; o[n++] = (char)(0xF0 | (cp >> 18)); o[n++] = (char)(0x80 | ((cp >> 12) & 0x3F)); o[n++] = (char)(0x80 | ((cp >> 6) & 0x3F)); o[n++] = (char)(0x80 | (cp & 0x3F)); }
	return n;
}
static int jstr(int t, char *out, int cap) {
	int n = 0, p;
	out[0] = 0;
	if (jnull(t) || T[t].type == 0 || T[t].type == 1) return 0;
	for (p = T[t].start; p < T[t].end;) {
		int c = (unsigned char)J[p], cp = -1, r;
		if (c == '\\' && T[t].type == 2) {
			char e = J[p + 1];
			p += 2;
			if (e == 'n') cp = '\n'; else if (e == 't') cp = '\t'; else if (e == 'r') cp = '\r'; else if (e == 'b') cp = 8; else if (e == 'f') cp = 12;
			else if (e == 'u') {
				cp = hexv(J + p, 4); p += 4;
				if (cp >= 0xD800 && cp < 0xDC00 && J[p] == '\\' && J[p + 1] == 'u') { int lo = hexv(J + p + 2, 4); if (lo >= 0xDC00 && lo < 0xE000) { cp = 0x10000 + ((cp - 0xD800) << 10) + (lo - 0xDC00); p += 6; } }
				if (cp < 0) cp = '?';
			}
			else cp = (unsigned char)e;
			r = put_utf8(out, cap, n, cp);
			if (r < 0) break;
			n = r;
		}
		else {
			/* copy one UTF-8 character as it is */
			int len = c < 0x80 ? 1 : c < 0xE0 ? 2 : c < 0xF0 ? 3 : 4;
			if (p + len > T[t].end) len = T[t].end - p;
			if (n + len >= cap) break;
			memcpy(out + n, J + p, (size_t)len); n += len; p += len;
		}
	}
	out[n] = 0;
	return n;
}

/* ---------------------------------------------------------------- rows */
static char *F[NF];
static ST_int ROW = 0, NOBS = 0, TOTAL = 0;
static FILE *LONG = NULL;   /* texts too long for str2045: "row bytes\n" and the text */
static void row_clear(void) { int i; for (i = 0; i < NF; i++) F[i][0] = 0; }
static void setf(int i, int tok) { jstr(tok, F[i - 1], WIDTH[i - 1] + 1); }
static void setc(int i, const char *s) { strncpy(F[i - 1], s, (size_t)WIDTH[i - 1]); F[i - 1][WIDTH[i - 1]] = 0; }
static void addw(int i, const char *s) {   /* append a value to a blank separated list, once */
	char *f = F[i - 1];
	size_t l = strlen(f), sl = strlen(s);
	char *p = f;
	if (!sl) return;
	while ((p = strstr(p, s)) != NULL) { if ((p == f || p[-1] == ' ') && (p[sl] == 0 || p[sl] == ' ')) return; p++; }
	if (l + sl + 2 > (size_t)WIDTH[i - 1]) return;
	if (l) f[l++] = ' ';
	memcpy(f + l, s, sl + 1);
}
static void emit(void) {
	int i;
	TOTAL++;
	if (ROW >= NOBS) return;
	ROW++;
	for (i = 0; i < NF; i++) SF_sstore((ST_int)(i + 1), ROW, F[i]);
	if (LONG && strlen(F[12]) > 2045) fprintf(LONG, "%d %d\n%s\n", (int)ROW, (int)strlen(F[12]), F[12]);
}

/* ---------------------------------------------------------------- Bluesky */
static char TMP[2200];
static void bsky_post(int post, int reason, int replyobj, const char *parent_handle, const char *parent_did) {
	int rec = jget(post, "record"), v, k, nf, features, emb, view;
	char buf[2200];
	if (post < 0 || rec < 0) return;
	row_clear();
	if (reason >= 0) {
		/* a repost: the row is the repost, by the account in reason.by, of this post */
		int by = jget(reason, "by");
		v = jget(reason, "uri");
		if (!jnull(v)) setf(1, v);
		else { jstr(jpath(by, "did", NULL), TMP, 200); jstr(jget(post, "uri"), buf, 200); snprintf(F[0], WIDTH[0] + 1, "repost:%s:%s", TMP, buf); }
		setf(2, jget(by, "handle")); setf(15, jget(by, "did"));
		setf(3, jget(reason, "indexedAt"));
		setf(6, jget(post, "uri")); setf(7, jpath(post, "author", "handle", NULL));
		emit();
		return;
	}
	setf(1, jget(post, "uri")); setf(2, jpath(post, "author", "handle", NULL)); setf(15, jpath(post, "author", "did", NULL));
	setf(3, jget(rec, "createdAt")); setf(13, jget(rec, "text"));
	setf(14, jelem(jget(rec, "langs"), 0));
	setf(17, jget(post, "replyCount")); setf(18, jget(post, "repostCount")); setf(19, jget(post, "likeCount")); setf(20, jget(post, "quoteCount"));
	setf(22, jpath(post, "author", "displayName", NULL));
	{ char u[300], h[300]; const char *rk; jstr(jget(post, "uri"), u, 300); jstr(jpath(post, "author", "handle", NULL), h, 300);
	  rk = strrchr(u, '/'); if (rk && h[0]) snprintf(F[20], WIDTH[20] + 1, "https://bsky.app/profile/%s/post/%s", h, rk + 1); }
	/* reply */
	v = jpath(rec, "reply", "parent", "uri", NULL);
	if (!jnull(v)) {
		setf(4, v);
		if (parent_handle && parent_handle[0]) { setc(5, parent_handle); setc(16, parent_did ? parent_did : ""); }
		else if (replyobj >= 0) { setf(5, jpath(replyobj, "parent", "author", "handle", NULL)); setf(16, jpath(replyobj, "parent", "author", "did", NULL)); }
	}
	/* facets: mentions (DID), links, tags */
	nf = jget(rec, "facets");
	if (nf >= 0 && T[nf].type == 1) for (k = 0; k < T[nf].size; k++) {
		int fc = jelem(nf, k), fe = jget(fc, "features"), m;
		if (fe < 0 || T[fe].type != 1) continue;
		for (m = 0; m < T[fe].size; m++) {
			int ft = jelem(fe, m), ty = jget(ft, "$type");
			int tl = ty >= 0 ? T[ty].end - T[ty].start : 0;
			if (tl >= 8 && strncmp(J + T[ty].end - 8, "#mention", 8) == 0) { jstr(jget(ft, "did"), buf, 300); addw(10, buf); }
			else if (tl >= 5 && strncmp(J + T[ty].end - 5, "#link", 5) == 0) { jstr(jget(ft, "uri"), buf, 2000); addw(12, buf); }
			else if (tl >= 4 && strncmp(J + T[ty].end - 4, "#tag", 4) == 0) { jstr(jget(ft, "tag"), buf, 300); snprintf(TMP, sizeof TMP, "#%s", buf); addw(11, TMP); }
		}
	}
	/* a quote (record embed) and a link card (external embed) */
	emb = jget(rec, "embed"); view = jget(post, "embed");
	if (emb >= 0) {
		int ty = jget(emb, "$type"), q = -1, qv = -1;
		jstr(ty, buf, 100);
		if (strcmp(buf, "app.bsky.embed.record") == 0) { q = jpath(emb, "record", "uri", NULL); qv = jpath(view, "record", "author", NULL); }
		else if (strcmp(buf, "app.bsky.embed.recordWithMedia") == 0) { q = jpath(emb, "record", "record", "uri", NULL); qv = jpath(view, "record", "record", "author", NULL); }
		if (!jnull(q)) { setf(8, q); if (qv >= 0) setf(9, jget(qv, "handle")); }
	}
	v = jpath(view, "external", "uri", NULL);
	if (jnull(v)) v = jpath(view, "media", "external", "uri", NULL);
	if (!jnull(v)) { jstr(v, buf, 2000); addw(12, buf); }
	(void)features;
	emit();
}
/* mode 0: the post the thread is about (its parent and its replies follow); 1: a reply (only its own replies follow, its parent is
   known); 2: an ancestor (only its own parent follows) */
static void bsky_thread(int node, int parent_post, int mode) {
	int post, k, rs, par;
	char h[300], d[300];
	if (node < 0 || T[node].type != 0) return;
	post = jget(node, "post");
	if (post < 0) return;          /* a blocked or deleted post */
	h[0] = d[0] = 0;
	par = jget(node, "parent");
	if (mode == 1) { if (parent_post >= 0) { jstr(jpath(parent_post, "author", "handle", NULL), h, 300); jstr(jpath(parent_post, "author", "did", NULL), d, 300); } }
	else { int pp = jpath(par, "post", NULL); if (pp >= 0) { jstr(jpath(pp, "author", "handle", NULL), h, 300); jstr(jpath(pp, "author", "did", NULL), d, 300); } }
	bsky_post(post, -1, -1, h, d);
	if (mode != 2) {
		rs = jget(node, "replies");
		if (rs >= 0 && T[rs].type == 1) for (k = 0; k < T[rs].size; k++) bsky_thread(jelem(rs, k), post, 1);
	}
	if (mode != 1 && par >= 0) bsky_thread(par, -1, 2);
}
/* a Bluesky profile (followers, follows, reposted-by, search results, one profile): a row for an account, like masto_account */
static void bsky_profile(int p, int tiecreated) {
	char h[300];
	int v;
	if (p < 0 || T[p].type != 0) return;
	row_clear();
	setf(2, jget(p, "handle")); setf(15, jget(p, "did")); setf(22, jget(p, "displayName")); setf(13, jget(p, "description"));
	v = tiecreated >= 0 ? tiecreated : jget(p, "createdAt");
	if (jnull(v)) v = jget(p, "indexedAt");
	setf(3, v);
	setf(17, jget(p, "followersCount")); setf(18, jget(p, "followsCount")); setf(19, jget(p, "postsCount"));
	jstr(jget(p, "handle"), h, 300);
	if (h[0]) snprintf(F[20], WIDTH[20] + 1, "https://bsky.app/profile/%s", h);
	emit();
}
static int run_bsky(int root) {
	int feed = jget(root, "feed"), th = jget(root, "thread"), cur = jget(root, "cursor"), k;
	char buf[400];
	if (feed >= 0 && T[feed].type == 1) {
		for (k = 0; k < T[feed].size; k++) {
			int it = jelem(feed, k), post = jget(it, "post"), rs = jget(it, "reason"), rt = -1;
			if (rs >= 0) { int ty = jget(rs, "$type"); if (ty >= 0 && T[ty].end - T[ty].start >= 12 && strncmp(J + T[ty].end - 12, "reasonRepost", 12) == 0) rt = rs; }
			bsky_post(post, rt, jget(it, "reply"), NULL, NULL);
		}
	}
	else if (jget(root, "posts") >= 0) {      /* searchPosts: a list of post views */
		int ps = jget(root, "posts");
		if (T[ps].type == 1) for (k = 0; k < T[ps].size; k++) bsky_post(jelem(ps, k), -1, -1, NULL, NULL);
	}
	else if (jget(root, "followers") >= 0 || jget(root, "follows") >= 0 || jget(root, "repostedBy") >= 0 || jget(root, "actors") >= 0) {
		static const char *keys[4] = {"followers", "follows", "repostedBy", "actors"};
		int w;
		for (w = 0; w < 4; w++) {
			int ar = jget(root, keys[w]);
			if (ar >= 0 && T[ar].type == 1) for (k = 0; k < T[ar].size; k++) bsky_profile(jelem(ar, k), -1);
		}
	}
	else if (jget(root, "items") >= 0) {        /* getList: the members of a list or starter pack */
		int ar = jget(root, "items");
		if (T[ar].type == 1) for (k = 0; k < T[ar].size; k++) bsky_profile(jget(jelem(ar, k), "subject"), -1);
	}
	else if (jget(root, "likes") >= 0) {        /* getLikes: who liked, and when */
		int ar = jget(root, "likes");
		if (T[ar].type == 1) for (k = 0; k < T[ar].size; k++) { int it = jelem(ar, k); bsky_profile(jget(it, "actor"), jget(it, "createdAt")); }
	}
	else if (th >= 0) bsky_thread(th, -1, 0);
	else if (jget(root, "did") >= 0 && jget(root, "handle") >= 0) bsky_profile(root, -1);   /* getProfile */
	else return 1;
	jstr(cur, buf, 400);
	SF_macro_save("_gl_cursor", buf);
	return 0;
}

/* ---------------------------------------------------------------- Mastodon */
static void host_of(const char *url, char *h, int cap) {
	const char *p = strstr(url, "://"); int n = 0;
	h[0] = 0;
	if (!p) return;
	p += 3;
	while (*p && *p != '/' && *p != ':' && n < cap - 1) h[n++] = *p++;
	h[n] = 0;
}
static void canon(int acc, char *out, int cap) {   /* acct, with the host of its page if it is a local name */
	char a[300], u[500], h[300];
	jstr(jget(acc, "acct"), a, 300);
	if (!strchr(a, '@')) {
		jstr(jget(acc, "url"), u, 500); host_of(u, h, 300);
		if (h[0] && strlen(a) + strlen(h) + 2 < (size_t)cap) { snprintf(out, (size_t)cap, "%s@%s", a, h); return; }
	}
	snprintf(out, (size_t)cap, "%s", a);
}
static void strip_html(int t, char *out, int cap) {   /* the text of an HTML string; also lists the links that are not mentions or tags */
	static char raw[TXT];
	int n = 0, p = 0, intag = 0;
	jstr(t, raw, (int)sizeof raw);
	while (raw[p] && n < cap - 1) {
		char c = raw[p];
		if (!intag && c == '<') {
			int e = p; char tag[1500]; int tl = 0;
			while (raw[e] && raw[e] != '>') { if (tl < 1499) tag[tl++] = raw[e]; e++; }
			tag[tl] = 0;
			if ((strncmp(tag, "<br", 3) == 0 || strncmp(tag, "</p", 3) == 0) && n < cap - 1) out[n++] = ' ';
			if (strncmp(tag, "<a ", 3) == 0 && !strstr(tag, "mention") && !strstr(tag, "hashtag")) {
				char *h = strstr(tag, "href=\"");
				if (h) { char u[1200]; int ul = 0; h += 6; while (*h && *h != '"' && ul < 1199) u[ul++] = *h++; u[ul] = 0; addw(12, u); }
			}
			p = raw[e] ? e + 1 : e;
			continue;
		}
		if (c == '&') {
			if (strncmp(raw + p, "&amp;", 5) == 0) { out[n++] = '&'; p += 5; continue; }
			if (strncmp(raw + p, "&lt;", 4) == 0) { out[n++] = '<'; p += 4; continue; }
			if (strncmp(raw + p, "&gt;", 4) == 0) { out[n++] = '>'; p += 4; continue; }
			if (strncmp(raw + p, "&quot;", 6) == 0) { out[n++] = '"'; p += 6; continue; }
			if (strncmp(raw + p, "&#39;", 5) == 0) { out[n++] = '\''; p += 5; continue; }
			if (strncmp(raw + p, "&apos;", 6) == 0) { out[n++] = '\''; p += 6; continue; }
			if (raw[p + 1] == '#') {   /* numeric entity &#NNN; or &#xHH; */
				int q = p + 2, hex = 0, cp = 0, nd = 0, r;
				if (raw[q] == 'x' || raw[q] == 'X') { hex = 1; q++; }
				while (nd < 8) {
					int d = raw[q] >= '0' && raw[q] <= '9' ? raw[q] - '0' : hex && raw[q] >= 'a' && raw[q] <= 'f' ? raw[q] - 'a' + 10 : hex && raw[q] >= 'A' && raw[q] <= 'F' ? raw[q] - 'A' + 10 : -1;
					if (d < 0) break;
					cp = cp * (hex ? 16 : 10) + d; q++; nd++;
				}
				if (nd > 0 && nd < 8 && raw[q] == ';' && cp > 0 && cp < 0x110000 && (r = put_utf8(out, cap, n, cp)) >= 0) { n = r; p = q + 1; continue; }
			}
		}
		out[n++] = c; p++;
	}
	out[n] = 0;
	while (n > 0 && (out[n - 1] == ' ' || out[n - 1] == '\n')) out[--n] = 0;
	{ int s = 0; while (out[s] == ' ') s++; if (s) { memmove(out, out + s, (size_t)(n - s + 1)); n -= s; } }
	/* do not end inside a UTF-8 character */
	{ int b = n; while (b > 0 && ((unsigned char)out[b - 1] & 0xC0) == 0x80) b--;   /* b-1: the lead byte of the last character */
	  if (b > 0 && (unsigned char)out[b - 1] >= 0xC0) { int c = (unsigned char)out[b - 1], need = c < 0xE0 ? 2 : c < 0xF0 ? 3 : 4; if (n - (b - 1) < need) n = b - 1; } }
	out[n] = 0;
}
static void masto_status(int s) {
	int rb = jget(s, "reblog"), v, k, ar;
	static char buf[TXT];
	char c[300];
	row_clear();
	setf(1, jget(s, "id")); setf(3, jget(s, "created_at"));
	canon(jget(s, "account"), c, 300); setc(2, c);
	setf(15, jpath(s, "account", "id", NULL));
	if (!jnull(rb)) {
		setf(6, jget(rb, "id")); canon(jget(rb, "account"), c, 300); setc(7, c);
		emit();
		return;
	}
	setf(14, jget(s, "language"));
	setf(17, jget(s, "replies_count")); setf(18, jget(s, "reblogs_count")); setf(19, jget(s, "favourites_count")); setf(20, jget(s, "quotes_count"));
	setf(21, jget(s, "url")); setf(22, jpath(s, "account", "display_name", NULL));
	v = jget(s, "in_reply_to_id");
	if (!jnull(v)) { setf(4, v); setf(16, jget(s, "in_reply_to_account_id")); }
	/* a quote (Mastodon 4.5 and later) */
	v = jpath(s, "quote", "quoted_status", NULL);
	if (!jnull(v)) { setf(8, jget(v, "id")); canon(jget(v, "account"), c, 300); setc(9, c); }
	ar = jget(s, "mentions");
	if (ar >= 0 && T[ar].type == 1) for (k = 0; k < T[ar].size; k++) {
		int m = jelem(ar, k), n = 0; char a[300], u[500], h[300];
		jstr(jget(m, "acct"), a, 300);
		if (!strchr(a, '@')) { jstr(jget(m, "url"), u, 500); host_of(u, h, 300); if (h[0]) { snprintf(buf, sizeof buf, "%s@%s", a, h); addw(10, buf); n = 1; } }
		if (!n) addw(10, a);
	}
	ar = jget(s, "tags");
	if (ar >= 0 && T[ar].type == 1) for (k = 0; k < T[ar].size; k++) { jstr(jget(jelem(ar, k), "name"), c, 300); snprintf(buf, sizeof buf, "#%s", c); addw(11, buf); }
	strip_html(jget(s, "content"), buf, TXT - 1);     /* also collects the links of the text */
	setc(13, buf);
	v = jpath(s, "card", "url", NULL);
	if (!jnull(v)) { jstr(v, buf, 2000); addw(12, buf); }
	emit();
}
static void masto_account(int a) {
	static char buf[TXT];
	char c[300];
	row_clear();
	setf(15, jget(a, "id")); canon(a, c, 300); setc(2, c);
	setf(3, jget(a, "created_at")); setf(22, jget(a, "display_name")); setf(21, jget(a, "url"));
	setf(17, jget(a, "followers_count")); setf(18, jget(a, "following_count")); setf(19, jget(a, "statuses_count"));
	strip_html(jget(a, "note"), buf, TXT - 1); setc(13, buf);
	emit();
}
static int run_accounts(int root) {
	int k;
	if (T[root].type == 1) {
		for (k = 0; k < T[root].size; k++) masto_account(jelem(root, k));
		return 0;
	}
	if (T[root].type == 0 && jget(root, "acct") >= 0 && jget(root, "id") >= 0) { masto_account(root); return 0; }
	return 1;
}
static int run_masto(int root) {
	int k, last = -1, ar, w;
	char buf[300];
	if (T[root].type == 1) {
		for (k = 0; k < T[root].size; k++) { int s = jelem(root, k); masto_status(s); last = s; }
		jstr(jget(last, "id"), buf, 300);
		SF_macro_save("_gl_cursor", buf);
		return 0;
	}
	if (T[root].type != 0) return 1;
	/* the context of a status: ancestors and descendants */
	if (jget(root, "ancestors") >= 0 || jget(root, "descendants") >= 0) {
		for (w = 0; w < 2; w++) {
			ar = jget(root, w == 0 ? "ancestors" : "descendants");
			if (ar >= 0 && T[ar].type == 1) for (k = 0; k < T[ar].size; k++) masto_status(jelem(ar, k));
		}
		return 0;
	}
	/* one status */
	if (jget(root, "id") >= 0 && jget(root, "account") >= 0) { masto_status(root); return 0; }
	return 1;
}


/* ---------------------------------------------------------------- Hacker News (Algolia) */
static void hn_row(int it, const char *parent_acct) {
	static char buf[TXT];
	char id[60], a[300];
	int v, tx;
	if (it < 0 || T[it].type != 0) return;
	jstr(jget(it, "author"), a, 300);
	if (!a[0]) return;                                   /* a deleted item */
	row_clear();
	v = jget(it, "objectID"); if (v < 0) v = jget(it, "id");
	jstr(v, id, 60);
	setc(1, id); setc(2, a); setf(3, jget(it, "created_at"));
	v = jget(it, "parent_id"); if (!jnull(v)) setf(4, v);
	if (parent_acct && parent_acct[0]) setc(5, parent_acct);
	/* a comment has comment_text or text (HTML), a story has a title, perhaps a text */
	tx = jget(it, "comment_text"); if (jnull(tx)) tx = jget(it, "text");
	/* a search calls the text of a story story_text */
	if (jnull(tx) && jnull(jget(it, "parent_id"))) tx = jget(it, "story_text");
	buf[0] = 0;
	{ int ti = jget(it, "title"); if (!jnull(ti)) { jstr(ti, buf, 600); setc(23, buf); } else { int st = jget(it, "story_title"); if (!jnull(st)) setf(23, st); } }
	if (!jnull(tx)) { static char b2[TXT]; b2[0] = 0; strip_html(tx, b2, TXT - 4096); if (buf[0] && b2[0]) { size_t l = strlen(buf); snprintf(buf + l, sizeof buf - l, " %s", b2); } else if (b2[0]) snprintf(buf, sizeof buf, "%s", b2); }
	setc(13, buf);
	v = jget(it, "url"); if (!jnull(v)) { jstr(v, buf, 2000); addw(12, buf); }
	setf(17, jget(it, "num_comments")); setf(19, jget(it, "points"));
	snprintf(F[20], WIDTH[20] + 1, "https://news.ycombinator.com/item?id=%s", id);
	emit();
}
static void hn_tree(int node, const char *parent_acct) {
	int ch, k;
	char a[300];
	if (node < 0 || T[node].type != 0) return;
	hn_row(node, parent_acct);
	jstr(jget(node, "author"), a, 300);
	ch = jget(node, "children");
	if (ch >= 0 && T[ch].type == 1) for (k = 0; k < T[ch].size; k++) hn_tree(jelem(ch, k), a);
}
static int run_hn(int root) {
	char buf[40];
	int hits = jget(root, "hits"), k;
	if (hits >= 0 && T[hits].type == 1) {
		int pg = jget(root, "page"), np = jget(root, "nbPages");
		for (k = 0; k < T[hits].size; k++) hn_row(jelem(hits, k), NULL);
		if (pg >= 0 && np >= 0) {
			char a[40], b[40]; int pi, ni;
			jstr(pg, a, 40); jstr(np, b, 40); pi = atoi(a); ni = atoi(b);
			if (pi + 1 < ni) { snprintf(buf, sizeof buf, "%d", pi + 1); SF_macro_save("_gl_cursor", buf); }
		}
		return 0;
	}
	if (jget(root, "children") >= 0 && (jget(root, "id") >= 0 || jget(root, "objectID") >= 0)) { hn_tree(root, NULL); return 0; }
	return 1;
}

/* ---------------------------------------------------------------- Lemmy (API v3) */
static void lemmy_name(int creator, char *out, int cap) {   /* name@host of the actor address */
	char n[300], u[500], h[300];
	jstr(jget(creator, "name"), n, 300);
	jstr(jget(creator, "actor_id"), u, 500); host_of(u, h, 300);
	if (h[0]) snprintf(out, (size_t)cap, "%s@%s", n, h); else snprintf(out, (size_t)cap, "%s", n);
}
static void lemmy_tags(int community) {
	char n[300], b[310];
	jstr(jget(community, "name"), n, 300);
	if (n[0]) { snprintf(b, sizeof b, "#%s", n); addw(11, b); }
}
static void lemmy_post(int pv) {
	int po = jget(pv, "post"), cr = jget(pv, "creator"), v;
	static char buf[TXT];
	char c[300], id[60];
	if (po < 0) return;
	row_clear();
	jstr(jget(po, "id"), id, 60); snprintf(buf, sizeof buf, "p%s", id); setc(1, buf);
	lemmy_name(cr, c, 300); setc(2, c);
	setf(3, jget(po, "published")); setf(15, jget(po, "creator_id")); setf(22, jget(cr, "display_name"));
	buf[0] = 0; jstr(jget(po, "name"), buf, 600); setc(23, buf);
	v = jget(po, "body");
	if (!jnull(v)) { static char b2[TXT]; jstr(v, b2, TXT - 4096); if (buf[0] && b2[0]) { size_t l = strlen(buf); snprintf(buf + l, sizeof buf - l, " %s", b2); } }
	setc(13, buf);
	v = jget(po, "url"); if (!jnull(v)) { jstr(v, buf, 2000); addw(12, buf); }
	lemmy_tags(jget(pv, "community"));
	setf(17, jpath(pv, "counts", "comments", NULL)); setf(19, jpath(pv, "counts", "score", NULL));
	setf(21, jget(po, "ap_id"));
	emit();
}
static void lemmy_comment(int cv) {
	int co = jget(cv, "comment"), cr = jget(cv, "creator"), v;
	static char buf[TXT];
	char c[300], id[60], path[300], par[60];
	if (co < 0) return;
	row_clear();
	jstr(jget(co, "id"), id, 60); snprintf(buf, sizeof buf, "c%s", id); setc(1, buf);
	lemmy_name(cr, c, 300); setc(2, c);
	setf(3, jget(co, "published")); setf(15, jget(co, "creator_id")); setf(22, jget(cr, "display_name"));
	jstr(jget(co, "content"), buf, TXT - 1); setc(13, buf);
	/* path 0.a.b.id: the parent is the element before the last; 0 means the post itself */
	jstr(jget(co, "path"), path, 300); par[0] = 0;
	{ char *last = strrchr(path, '.'); if (last) { *last = 0; { char *pp = strrchr(path, '.'); snprintf(par, sizeof par, "%s", pp ? pp + 1 : path); } } }
	if (par[0] && strcmp(par, "0") != 0) { snprintf(buf, sizeof buf, "c%s", par); setc(4, buf); }
	else { jstr(jget(co, "post_id"), id, 60); snprintf(buf, sizeof buf, "p%s", id); setc(4, buf); }
	lemmy_tags(jget(cv, "community"));
	setf(17, jpath(cv, "counts", "child_count", NULL)); setf(19, jpath(cv, "counts", "score", NULL));
	setf(21, jget(co, "ap_id"));
	v = jget(cv, "post"); (void)v;
	emit();
}
static int run_lemmy(int root) {
	int k, ar, got = 0, pv;
	char buf[100];
	ar = jget(root, "posts");
	if (ar >= 0 && T[ar].type == 1) { got = 1; for (k = 0; k < T[ar].size; k++) lemmy_post(jelem(ar, k)); }
	ar = jget(root, "comments");
	if (ar >= 0 && T[ar].type == 1) { got = 1; for (k = 0; k < T[ar].size; k++) lemmy_comment(jelem(ar, k)); }
	pv = jget(root, "post_view");
	if (pv >= 0) { got = 1; lemmy_post(pv); }
	if (!got) return 1;
	jstr(jget(root, "next_page"), buf, 100);
	SF_macro_save("_gl_cursor", buf);
	return 0;
}

/* ---------------------------------------------------------------- Wikipedia (revisions, user contributions) */
static void wiki_rev(int r, const char *title) {
	char buf[400], t[300];
	int v;
	if (r < 0 || T[r].type != 0) return;
	row_clear();
	setf(1, jget(r, "revid")); setf(2, jget(r, "user")); setf(3, jget(r, "timestamp")); setf(13, jget(r, "comment"));
	setf(15, jget(r, "userid"));
	v = jget(r, "parentid");
	if (!jnull(v)) { char pv[40]; jstr(v, pv, 40); if (strcmp(pv, "0") != 0) setc(4, pv); }
	setc(23, title);
	snprintf(t, sizeof t, "%s", title);
	{ char *q; for (q = t; *q; q++) if (*q == ' ') *q = '_'; }
	snprintf(buf, sizeof buf, "#%s", t); addw(11, buf);
	emit();
}
static int run_wiki(int root) {
	int q = jget(root, "query"), pages, uc, k, m, got = 0;
	char buf[400];
	if (q < 0) return 1;
	pages = jget(q, "pages");
	if (pages >= 0 && T[pages].type == 1) {
		got = 1;
		for (k = 0; k < T[pages].size; k++) {
			int pg = jelem(pages, k), rv = jget(pg, "revisions"); char title[300];
			jstr(jget(pg, "title"), title, 300);
			if (rv >= 0 && T[rv].type == 1) for (m = 0; m < T[rv].size; m++) wiki_rev(jelem(rv, m), title);
		}
	}
	uc = jget(q, "usercontribs");
	if (uc >= 0 && T[uc].type == 1) {
		got = 1;
		for (k = 0; k < T[uc].size; k++) { int it = jelem(uc, k); char title[300]; jstr(jget(it, "title"), title, 300); wiki_rev(it, title); }
	}
	if (!got) return 1;
	buf[0] = 0;
	{ int c = jget(root, "continue"); if (c >= 0) { int v = jget(c, "rvcontinue"); if (jnull(v)) v = jget(c, "uccontinue"); jstr(v, buf, 400); } }
	SF_macro_save("_gl_cursor", buf);
	return 0;
}

/* ---------------------------------------------------------------- YouTube (commentThreads) */
static void yt_comment(int c, int replytok) {
	static char buf[TXT];
	int sn = jget(c, "snippet");
	if (sn < 0) return;
	row_clear();
	setf(1, jget(c, "id")); setf(2, jget(sn, "authorDisplayName")); setf(3, jget(sn, "publishedAt"));
	setf(15, jpath(sn, "authorChannelId", "value", NULL));
	{ int tx = jget(sn, "textOriginal"); if (jnull(tx)) tx = jget(sn, "textDisplay"); strip_html(tx, buf, TXT - 1); setc(13, buf); }
	{ int pid = jget(sn, "parentId"); if (!jnull(pid)) setf(4, pid); }
	setf(19, jget(sn, "likeCount")); setf(17, replytok);
	/* @name at the start of a reply, or anywhere: a mention */
	{ const char *p = F[12]; while ((p = strchr(p, '@')) != NULL) { char nm[200]; int n = 0; nm[n++] = *p++; while (*p && *p != ' ' && *p != ',' && *p != ':' && *p != '\n' && n < 190) nm[n++] = *p++; nm[n] = 0; if (n > 1) addw(10, nm); } }
	emit();
}
static int run_yt(int root) {
	int items = jget(root, "items"), k, m;
	char buf[300];
	if (items < 0 || T[items].type != 1) return 1;
	for (k = 0; k < T[items].size; k++) {
		int it = jelem(items, k), top = jpath(it, "snippet", "topLevelComment", NULL), rp = jpath(it, "replies", "comments", NULL);
		int cnt = jpath(it, "snippet", "totalReplyCount", NULL);
		if (top >= 0) yt_comment(top, cnt);
		if (rp >= 0 && T[rp].type == 1) for (m = 0; m < T[rp].size; m++) yt_comment(jelem(rp, m), -1);
	}
	jstr(jget(root, "nextPageToken"), buf, 300);
	SF_macro_save("_gl_cursor", buf);
	return 0;
}

/* ---------------------------------------------------------------- GitHub (REST v3: issues, pull requests, issue comments) */
/* "owner/repo" from an API address (.../repos/owner/repo/...) or a page address (https://github.com/owner/repo/...) */
static void gh_repo(const char *url, char *out, int cap) {
	const char *p = strstr(url, "/repos/"), *e; int slashes = 0, n = 0;
	out[0] = 0;
	if (p) p += 7;
	else { p = strstr(url, "://"); if (!p) return; p += 3; while (*p && *p != '/') p++; if (*p == '/') p++; }
	for (e = p; *e && n < cap - 1; e++) { if (*e == '/') { if (++slashes == 2) break; } out[n++] = *e; }
	out[n] = 0;
}
static void gh_mentions(const char *txt) {   /* @login (not inside an e-mail address) */
	const char *p = txt;
	while ((p = strchr(p, '@')) != NULL) {
		char nm[100]; int n = 0;
		if (p > txt && (isalnum((unsigned char)p[-1]) || p[-1] == '_' || p[-1] == '.')) { p++; continue; }
		nm[n++] = '@'; p++;
		while ((isalnum((unsigned char)*p) || *p == '-') && n < 60) nm[n++] = *p++;
		while (n > 1 && nm[n - 1] == '-') n--;
		nm[n] = 0;
		if (n > 1) addw(10, nm);
	}
}
static void gh_links(const char *txt) {   /* web addresses in the Markdown of an issue or comment */
	const char *p = txt;
	while ((p = strstr(p, "http")) != NULL) {
		char u[1200]; int n = 0, open = 0;
		if (strncmp(p, "http://", 7) != 0 && strncmp(p, "https://", 8) != 0) { p += 4; continue; }
		while (*p && !isspace((unsigned char)*p) && !strchr("<>\"'`]", *p) && n < 1199) {
			if (*p == '(') open++;
			else if (*p == ')') { if (!open) break; open--; }
			u[n++] = *p++;
		}
		while (n > 0 && strchr(".,;:!?*_", u[n - 1])) n--;
		u[n] = 0;
		if (n > 8) addw(12, u);
	}
}
static void gh_item(int it) {
	static char buf[TXT], b2[TXT];
	char repo[300], u[600], num[40], id[40];
	int v, k, ar, iu = jget(it, "issue_url"), us = jget(it, "user");
	if (it < 0 || T[it].type != 0) return;
	row_clear();
	v = jget(us, "login"); if (jnull(v)) setc(2, "ghost"); else setf(2, v);
	setf(3, jget(it, "created_at")); setf(15, jpath(it, "user", "id", NULL));
	setf(19, jpath(it, "reactions", "total_count", NULL)); setf(21, jget(it, "html_url"));
	buf[0] = 0; b2[0] = 0;
	if (!jnull(iu)) {          /* a comment */
		char *h;
		jstr(iu, u, 600); jstr(jget(it, "id"), id, 40);
		gh_repo(u, repo, 300);
		h = strrchr(u, '/'); snprintf(num, sizeof num, "%s", h ? h + 1 : "");
		snprintf(buf, sizeof buf, "%s#%s-c%s", repo, num, id); setc(1, buf);
		snprintf(buf, sizeof buf, "%s#%s", repo, num); setc(4, buf);
		jstr(jget(it, "body"), buf, TXT - 1);
	}
	else {                     /* an issue or a pull request */
		v = jget(it, "repository_url");
		if (!jnull(v)) jstr(v, u, 600); else jstr(jget(it, "html_url"), u, 600);
		gh_repo(u, repo, 300); jstr(jget(it, "number"), num, 40);
		snprintf(buf, sizeof buf, "%s#%s", repo, num); setc(1, buf);
		setf(17, jget(it, "comments"));
		jstr(jget(it, "title"), buf, 600); setc(23, buf); jstr(jget(it, "body"), b2, TXT - 4096);
		if (buf[0] && b2[0]) { size_t l = strlen(buf); snprintf(buf + l, sizeof buf - l, " %s", b2); } else if (b2[0]) snprintf(buf, sizeof buf, "%s", b2);
		ar = jget(it, "labels");
		if (ar >= 0 && T[ar].type == 1) for (k = 0; k < T[ar].size; k++) {
			int lb = jelem(ar, k); char nm[300], h[320], *q;
			jstr(T[lb].type == 0 ? jget(lb, "name") : lb, nm, 300);
			for (q = nm; *q; q++) if (*q == ' ') *q = '_';
			if (nm[0]) { snprintf(h, sizeof h, "#%s", nm); addw(11, h); }
		}
	}
	setc(13, buf);
	gh_mentions(F[12]);
	gh_links(F[12]);
	emit();
}
static int gh_known(int it) { return it >= 0 && T[it].type == 0 && (jget(it, "issue_url") >= 0 || (jget(it, "number") >= 0 && jget(it, "user") >= 0)); }
static int run_github(int root) {
	int k, known = 0;
	if (T[root].type == 0) { if (!gh_known(root)) return 1; gh_item(root); return 0; }
	if (T[root].type != 1) return 1;
	for (k = 0; k < T[root].size; k++) if (gh_known(jelem(root, k))) known++;
	if (T[root].size > 0 && !known) return 1;
	for (k = 0; k < T[root].size; k++) { int it = jelem(root, k); if (gh_known(it)) gh_item(it); }
	return 0;     /* the next page is in the Link header: no cursor */
}

/* ---------------------------------------------------------------- Stack Exchange (API 2.3) */
static void se_item(int it) {
	static char buf[TXT], b2[TXT];
	char t[700], id[40], q[40];
	int ow = jget(it, "owner"), v, k, ar, iscom = jget(it, "comment_id") >= 0, isans = !iscom && jget(it, "answer_id") >= 0;
	row_clear();
	jstr(jget(it, iscom ? "comment_id" : isans ? "answer_id" : "question_id"), id, 40);
	snprintf(buf, sizeof buf, "%c%s", iscom ? 'c' : isans ? 'a' : 'q', id); setc(1, buf);
	/* the post a comment is under: the ado file turns p into q or a */
	if (iscom) { jstr(jget(it, "post_id"), q, 40); snprintf(buf, sizeof buf, "p%s", q); setc(4, buf); }
	if (isans) { jstr(jget(it, "question_id"), q, 40); snprintf(buf, sizeof buf, "q%s", q); setc(4, buf); }
	jstr(jget(ow, "user_id"), id, 40);
	t[0] = 0;
	v = jget(ow, "display_name");
	if (!jnull(v)) { strip_html(v, t, 300); }
	if (t[0]) setc(2, t);
	else if (id[0]) { snprintf(buf, sizeof buf, "user%s", id); setc(2, buf); }
	setc(22, t); setc(15, id);
	v = jget(it, "creation_date");
	if (!jnull(v)) {
		char d[40]; long long z, sec, era, doe, yoe, doy, mp, y; int m, dd;
		jstr(v, d, 40); sec = atoll(d);
		z = sec / 86400 + 719468; era = (z >= 0 ? z : z - 146096) / 146097; doe = z - era * 146097;   /* days to civil date, UTC */
		yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365; y = yoe + era * 400; doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
		mp = (5 * doy + 2) / 153; dd = (int)(doy - (153 * mp + 2) / 5 + 1); m = (int)(mp < 10 ? mp + 3 : mp - 9); if (m <= 2) y++;
		sec %= 86400; if (sec < 0) sec += 86400;
		snprintf(buf, sizeof buf, "%04d-%02d-%02dT%02d:%02d:%02dZ", (int)y, m, dd, (int)(sec / 3600), (int)(sec % 3600 / 60), (int)(sec % 60)); setc(3, buf);
	}
	setf(19, jget(it, "score")); setf(21, jget(it, "link"));
	if (!isans && !iscom) {
		setf(17, jget(it, "answer_count"));
		ar = jget(it, "tags");
		if (ar >= 0 && T[ar].type == 1) for (k = 0; k < T[ar].size; k++) { char nm[300], h[320]; jstr(jelem(ar, k), nm, 300); if (nm[0]) { snprintf(h, sizeof h, "#%s", nm); addw(11, h); } }
		strip_html(jget(it, "title"), t, 600);
	}
	else t[0] = 0;
	setc(23, t);
	strip_html(jget(it, "body"), b2, TXT - 4096);     /* also collects the links of the text */
	{ char *q, *w = b2; for (q = b2; *q; q++) { char c = *q == '\n' || *q == '\r' ? ' ' : *q; if (c == ' ' && w > b2 && w[-1] == ' ') continue; *w++ = c; } *w = 0; }
	if (t[0] && b2[0]) snprintf(buf, sizeof buf, "%s %s", t, b2); else snprintf(buf, sizeof buf, "%s", t[0] ? t : b2);
	setc(13, buf);
	emit();
}
static int run_se(int root) {
	int items, k, known = 0;
	char buf[40];
	if (T[root].type != 0) return 1;
	items = jget(root, "items");
	if (items < 0 || T[items].type != 1) return 1;
	for (k = 0; k < T[items].size; k++) { int it = jelem(items, k); if (T[it].type == 0 && (jget(it, "answer_id") >= 0 || jget(it, "question_id") >= 0 || jget(it, "comment_id") >= 0)) known++; }
	if (T[items].size > 0 && !known) return 1;
	if (T[items].size == 0 && jget(root, "has_more") < 0) return 1;
	for (k = 0; k < T[items].size; k++) { int it = jelem(items, k); if (T[it].type == 0 && (jget(it, "answer_id") >= 0 || jget(it, "question_id") >= 0 || jget(it, "comment_id") >= 0)) se_item(it); }
	jstr(jget(root, "has_more"), buf, 40);
	SF_macro_save("_gl_cursor", strcmp(buf, "true") == 0 ? "next" : "");
	return 0;
}

STDLL stata_call(int argc, char *argv[]) {
	int mode, i, root, rc = 0;
	char path[2000];
	FILE *fp; long len; char *data;
	if (argc < 1) return 198;
	if (sscanf(argv[0], "%d", &mode) != 1) return 198;
	if (mode == 99) { SF_scal_save("_gl_protocol", (ST_double)GL_PROTOCOL); return 0; }
	{ const char *q = strchr(argv[0], ' '); if (!q) return 198; while (*q == ' ') q++; strncpy(path, q, sizeof path - 1); path[sizeof path - 1] = 0; }
	fp = fopen(path, "rb");
	if (!fp) { SF_scal_save("_gl_n", -1); return 601; }
	fseek(fp, 0, SEEK_END); len = ftell(fp); fseek(fp, 0, SEEK_SET);
	data = (char *)malloc((size_t)len + 1);
	if (!data) { fclose(fp); return 920; }
	if (fread(data, 1, (size_t)len, fp) != (size_t)len) { fclose(fp); free(data); return 692; }
	fclose(fp);
	data[len] = 0; J = data; JL = (int)len; JP = 0; NT = 0;
	for (i = 0; i < NF; i++) { F[i] = (char *)malloc((size_t)WIDTH[i] + 2); if (!F[i]) return 920; F[i][0] = 0; }
	NOBS = SF_nobs(); ROW = 0; TOTAL = 0;
	SF_macro_save("_gl_cursor", "");
	{ char side[2008]; snprintf(side, sizeof side, "%s.long", path); LONG = fopen(side, "wb"); }
	root = parse_val(0);
	if (root < 0) { rc = 3300; SF_scal_save("_gl_n", -2); }
	else rc = mode == 1 ? run_bsky(root) : mode == 2 ? run_masto(root) : mode == 3 ? run_accounts(root) : mode == 4 ? run_hn(root) : mode == 5 ? run_lemmy(root) : mode == 6 ? run_wiki(root) : mode == 7 ? run_yt(root) : mode == 8 ? run_github(root) : mode == 9 ? run_se(root) : 198;
	if (rc == 1) { SF_scal_save("_gl_n", -3); rc = 0; }   /* a JSON the program does not know (an error message of the API) */
	else if (rc == 0) SF_scal_save("_gl_n", (ST_double)ROW);
	SF_scal_save("_gl_total", (ST_double)TOTAL);
	if (LONG) { fclose(LONG); LONG = NULL; }
	for (i = 0; i < NF; i++) free(F[i]);
	free(data); free(T); T = NULL; CAP = 0; NT = 0;
	return rc;
}
