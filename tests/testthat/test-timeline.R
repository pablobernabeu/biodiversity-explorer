box::use(
  shiny[reactive, testServer],
  testthat[expect_equal, expect_false, expect_match, test_that],
)

box::use(
  app/view/timeline[timeline_server, yearly_counts],
  tests/testthat/fixtures/mock_data[mock_data],
)

test_that("timeline_server renders a plot for a focused species", {
  testServer(
    timeline_server,
    args = list(
      filtered = reactive(mock_data()),
      focused = reactive("Indri (Indri indri)"),
      countries = reactive("Madagascar")
    ),
    {
      expect_false(is.null(output$timeline))
    }
  )
})

test_that("timeline_server renders a plot for the whole selection", {
  testServer(
    timeline_server,
    args = list(
      filtered = reactive(mock_data()),
      focused = reactive(""),
      countries = reactive(c("Brazil", "Madagascar"))
    ),
    {
      expect_false(is.null(output$timeline))
    }
  )
})

test_that("the timeline's text alternative describes each country", {
  testServer(
    timeline_server,
    args = list(
      filtered = reactive(mock_data()),
      focused = reactive(""),
      countries = reactive(c("Brazil", "Madagascar", "Peru"))
    ),
    {
      alt <- output$timeline$alt
      expect_match(alt, "in Brazil, Madagascar and Peru from 2016 to 2021")
      expect_match(alt, "Brazil: peak of 1 in 2017|Brazil: peak of 1 in 2020")
      expect_match(alt, "Peru: none.", fixed = TRUE)
    }
  )
})

test_that("yearly_counts fills every year of every country", {
  counts <- yearly_counts(mock_data(), c("Brazil", "Madagascar", "Peru"))
  expect_equal(nrow(counts), 3 * 6)
  expect_equal(sum(counts$observations), 6)
  expect_equal(counts[country == "Peru", sum(observations)], 0)
})
