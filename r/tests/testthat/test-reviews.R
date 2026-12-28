# as stata/tests/stata/test_sources.do
stamp <- function(x) format(x, "%Y-%m-%d %H:%M:%S", tz = "UTC")

test_that("reviews are read", {
  made_mock(steam_1.json = "{\"response\":{\"reviews\":[{\"recommendationid\":\"5\",\"author\":{\"steamid\":\"99\"},\"language\":\"english\",\"review\":\"good\",\"timestamp_created\":86400,\"voted_up\":true,\"votes_up\":3}],\"cursor\":\"AoJ+x==\"}}",
            steam_2.json = "{\"response\":{\"reviews\":[],\"cursor\":\"AoJ+x==\"}}")
  d <- get_text("steam", product = "https://store.steampowered.com/app/413150/Stardew_Valley/")
  expect_equal(nrow(d), 1); expect_equal(d$rating, 1); expect_equal(d$likes, 3); expect_equal(stamp(d$date), "1970-01-02 00:00:00")
  expect_match(asked(2), "AoJ%2Bx%3D%3D", fixed = TRUE)

  made_mock(appstore_1.json = "{\"feed\":{\"entry\":{\"author\":{\"name\":{\"label\":\"kim\"},\"uri\":{\"label\":\"u\"}},\"updated\":{\"label\":\"2026-03-01T20:30:00-07:00\"},\"im:rating\":{\"label\":\"4\"},\"id\":{\"label\":\"8\"},\"title\":{\"label\":\"Fine\"},\"content\":{\"label\":\"Works\"},\"im:voteSum\":{\"label\":\"0\"}}}}",
            appstore_2.json = "{\"feed\":{}}")
  d <- get_text("appstore", product = "https://apps.apple.com/de/app/x/id310633997")
  expect_equal(d$rating, 4); expect_equal(d$title, "Fine"); expect_equal(stamp(d$date), "2026-03-02 03:30:00")
  expect_match(asked(1), "/de/rss/", fixed = TRUE)

  made_mock(tmdb_1.json = "{\"results\":[{\"id\":603,\"title\":\"The Film\"}]}",
            tmdb_2.json = "{\"page\":1,\"total_pages\":1,\"results\":[{\"id\":\"r1\",\"author\":\"lee\",\"author_details\":{\"rating\":7.5},\"content\":\"Long review\",\"created_at\":\"2026-01-02T00:00:00.000Z\",\"url\":\"u\"}]}")
  d <- get_text("tmdb", movie = "the film")
  expect_equal(d$rating, 7.5); expect_equal(d$title, "The Film")
})

test_that("Hansard, Riksdag and Bundestag are read", {
  made_mock(hansard_1.json = "{\"TotalResultCount\":1,\"Results\":[{\"ContributionExtId\":\"E1\",\"MemberName\":\"Ann Lee\",\"AttributedTo\":\"Ann Lee (Leeds) (Lab)\",\"ContributionTextFull\":\"Housing &amp; homes\",\"SittingDate\":\"2026-12-17T00:00:00\",\"DebateSection\":\"Plan\",\"House\":\"Commons\"}]}")
  d <- get_text("hansard", search = "housing", house = "commons")
  expect_equal(d$party, "Lab"); expect_equal(d$text, "Housing & homes"); expect_equal(d$title, "Plan")
  expect_match(asked(1), "searchTerm=housing&queryParameters.house=Commons", fixed = TRUE)

  made_mock(riksdag_1.json = "{\"anforandelista\":{\"anforande\":[{\"anforande_url_xml\":\"https://data.riksdagen.se/anforande/HE0938-132\"}]}}",
            riksdag_2.json = "{\"anforande\":{\"anforande_id\":\"a1\",\"dok_id\":\"HE0938\",\"anforande_nummer\":\"132\",\"talare\":\"N (C)\",\"parti\":\"C\",\"dok_datum\":\"2026-12-21 00:00:00\",\"avsnittsrubrik\":\"Kultur\",\"anforandetext\":\"<p>Fru talman!</p><p>Tack.</p>\"}}")
  d <- get_text("riksdag", latest = TRUE, limit = 1)
  expect_equal(d$party, "C"); expect_equal(d$text, "Fru talman!\n\nTack.")

  made_mock(bundestag_1.json = "<dbtplenarprotokoll sitzung-datum=\"10.07.2026\"><sitzungsverlauf><tagesordnungspunkt top-id=\"Tagesordnungspunkt 1\"><rede id=\"ID1\"><p klasse=\"redner\"><redner id=\"1\"><name><vorname>Eva</vorname><nachname>Roth</nachname><fraktion>SPD</fraktion></name></redner>Eva Roth (SPD):</p><p klasse=\"J\">Das Klima.</p><kommentar>(Beifall)</kommentar><p klasse=\"J\">Danke.</p><name>Präsidentin X:</name><p klasse=\"J\">Zwischenfrage?</p><p klasse=\"redner\"><redner id=\"2\"><name><titel>Dr.</titel><vorname>Jan</vorname><nachname>Koch</nachname><fraktion>AfD</fraktion></name></redner>Dr. Jan Koch (AfD):</p><p klasse=\"J\">Eine Frage.</p></rede></tagesordnungspunkt></sitzungsverlauf></dbtplenarprotokoll>")
  d <- get_text("bundestag", sitting = 90)
  expect_equal(d$author, c("Eva Roth", "Dr. Jan Koch")); expect_equal(d$party[2], "AfD")
  expect_equal(d$text, c("Das Klima.\nDanke.", "Eine Frage.")); expect_equal(d$id[2], "ID1-2")
  expect_equal(d$title[1], "Tagesordnungspunkt 1"); expect_equal(stamp(d$date[1]), "2026-07-10 00:00:00")
  expect_match(asked(1), "/btp/21/21090.xml", fixed = TRUE)
})

test_that("prediction markets are read", {
  made_mock(polymarket_1.json = "[{\"id\":\"77\",\"title\":\"Who wins?\",\"series\":[]}]",
            polymarket_2.json = "[{\"id\":\"1\",\"body\":\"no chance\",\"createdAt\":\"2026-03-01T00:00:00.5Z\",\"profile\":{\"pseudonym\":\"Grey-Owl\"},\"reactionCount\":2}]")
  d <- get_text("polymarket", thread = "https://polymarket.com/event/who-wins")
  expect_equal(d$author, "Grey-Owl"); expect_equal(d$title, "Who wins?"); expect_equal(d$likes, 2)
  expect_match(asked(2), "parent_entity_id=77", fixed = TRUE)
  made_mock(manifold_1.json = "{\"id\":\"m1\",\"question\":\"Will it?\"}",
            manifold_2.json = "[{\"id\":\"c1\",\"userUsername\":\"max\",\"createdTime\":86400000,\"content\":{\"type\":\"doc\",\"content\":[{\"type\":\"paragraph\",\"content\":[{\"type\":\"text\",\"text\":\"Yes \"},{\"type\":\"mention\",\"attrs\":{\"label\":\"bo\"}}]},{\"type\":\"paragraph\",\"content\":[{\"type\":\"text\",\"text\":\"surely\"}]}]}}]")
  d <- get_text("manifold", thread = "https://manifold.markets/sam/will-it")
  expect_equal(d$text, "Yes @bo\nsurely"); expect_equal(d$title, "Will it?")
})

test_that("what does not go together is refused", {
  use_mock(tempdir())
  expect_error(gleanly("imdb", movie = "x"), "not a source")
  expect_error(gleanly("mastodon", hashtag = "x"), "server")
  expect_error(gleanly("hn", search = "x", account = "y"), "exactly one")
  expect_error(gleanly("steam", movie = "x"), "does not offer")
  expect_error(gleanly("canada", latest = TRUE, maxtime = 3), "maxtime")
  made_mock(hackernews_1.json = "<html>busy</html>")
  expect_error(quiet(gleanly("hn", frontpage = TRUE, pause = 0)), "collection failed")
})
