# 1.0.1: parties in Hansard, a limit that is said, dates sent with the request, no title passed off as an abstract
speech <- function(id, member, label, day = "2026-12-17") paste0('{"ContributionExtId":"', id, '","MemberName":"M', member,
  '","MemberId":', member, ',"AttributedTo":"', label, '","ContributionTextFull":"Homes","SittingDate":"', day, 'T00:00:00","House":"Commons"}')

test_that("Hansard parties are carried from labels and looked up by day", {
  page <- paste0('{"TotalResultCount":3,"Results":[', paste(speech("a", 1, "M1 (Leeds) (Lab)"), speech("b", 1, "M1"),
                 speech("c", 2, "The Minister (M2)", "2020-01-05"), sep = ","), ']}')
  history <- '[{"value":{"id":2,"partyHistory":[{"startDate":"2015-01-01T00:00:00","party":{"abbreviation":"Con"}},{"startDate":"2023-01-01T00:00:00","party":{"abbreviation":"LD"}}]}}]'
  made_mock(hansard_1.json = page, hansard_2.json = history)
  d <- get_text("hansard", search = "homes")
  expect_equal(d$party[match(c("a", "b", "c"), d$id)], c("Lab", "Lab", "Con"))
})

test_that("a result cut at limit is said and marked", {
  made_mock(hansard_1.json = paste0('{"TotalResultCount":2,"Results":[', speech("a", 1, "M1 (Lab)"), ",", speech("b", 1, "M1 (Lab)"), ']}'))
  expect_message(d <- gleanly("hansard", search = "homes", limit = 1, pause = 0), "stopped at limit = 1")
  expect_equal(attr(d, "gleanly")$state, "limit")
})

test_that("OpenAlex: dates and title-and-abstract go with the request; no abstract means empty text", {
  work <- '{"meta":{},"results":[{"id":"W1","title":"Only a title","publication_date":"2024-05-01","abstract_inverted_index":null}]}'
  made_mock(openalex_1.json = work, openalex_2.json = '{"meta":{},"results":[]}')
  d <- get_text("openalex", search = "text as data", since = "2024-01-01", until = "2024-12-31", titleabstract = TRUE)
  expect_equal(d$text, "")
  expect_equal(d$title, "Only a title")
  expect_match(asked(1), "filter=title_and_abstract.search:text%20as%20data,from_publication_date:2024-01-01,to_publication_date:2024-12-31", fixed = TRUE)
  expect_error(gleanly("hansard", search = "x", titleabstract = TRUE), "goes with openalex")
})

test_that("a finished collection is carried on with a higher limit", {
  made_mock(hansard_1.json = paste0('{"TotalResultCount":2,"Results":[', speech("a", 1, "M1 (Lab)"), ",", speech("b", 1, "M1 (Lab)"), ']}'))
  dir <- tempfile("job")
  a <- get_text("hansard", search = "homes", saving = dir, limit = 1)
  b <- get_text("hansard", search = "homes", saving = dir, limit = 5, resume = TRUE)
  expect_equal(c(nrow(a), nrow(b)), c(1L, 2L))
})
