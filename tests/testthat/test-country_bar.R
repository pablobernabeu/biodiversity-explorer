box::use(
  shiny[reactive, reactiveVal, testServer],
  testthat[expect_equal, expect_false, expect_match, expect_true, test_that],
)

box::use(
  app/view/country_bar[country_bar_server, describe_shown, extent, start_script],
  tests/testthat/fixtures/mock_data[mock_data],
)

test_that("extent gives south, west, north and east", {
  expect_equal(extent(mock_data()[country == "Madagascar"]), c(-22.5, 45.4, -18.0, 49.0))
})

test_that("describe_shown names the countries and their counts", {
  data <- mock_data()
  expect_equal(describe_shown(data[country == "Brazil"], "Brazil"),
               "Showing Brazil: 3 observations of 3 species.")
  expect_equal(describe_shown(data, c("Brazil", "Madagascar")),
               "Showing Brazil (3 observations) and Madagascar (3 observations).")
})

test_that("start_script describes every country in the data", {
  data <- mock_data()
  data$country[1:3] <- "United States"
  script <- as.character(start_script(data))
  expect_match(script, "App.start(", fixed = TRUE)
  expect_match(script, "\"phrase\":\"the United States\"", fixed = TRUE)
  # The mainland, not the extent of the records.
  expect_match(script, "\"bounds\":[24.5,-125,49.5,-66.5]", fixed = TRUE)
  expect_match(script, "\"name\":\"Brazil\"", fixed = TRUE)
})

test_that("country_bar_server says when the filters or the country leave nothing", {
  selection <- reactiveVal(mock_data()[country == "Brazil"])
  lost <- reactiveVal(NULL)
  cleared <- 0
  testServer(
    country_bar_server,
    args = list(filtered = selection, countries = reactive("Brazil"),
                lost_focus = lost, clear_filters = function() cleared <<- cleared + 1),
    {
      session$elapse(400)
      html <- as.character(output$status$html)
      expect_match(html, "visually-hidden")
      expect_false(grepl("No records", html))

      selection(mock_data()[0])
      lost("Indri (Indri indri)")
      session$flushReact()
      # The reason waits for the new records, so it is never given for the old.
      expect_false(grepl("Indri", as.character(output$status$html)))
      session$elapse(400)
      html <- as.character(output$status$html)
      expect_match(html, "No records in Brazil match your filters.")
      expect_match(html, "Indri (Indri indri) has no records in Brazil", fixed = TRUE)

      session$setInputs(clear = 1)
      expect_true(cleared == 1)
      session$setInputs(dismiss = 1)
      session$elapse(400)
      expect_false(grepl("Indri", as.character(output$status$html)))
    }
  )
})

test_that("country_bar_server names a country left empty beside another", {
  testServer(
    country_bar_server,
    args = list(filtered = reactive(mock_data()[country == "Brazil"]),
                countries = reactive(c("Brazil", "Madagascar")),
                lost_focus = reactiveVal(NULL), clear_filters = function() NULL),
    {
      session$elapse(400)
      html <- as.character(output$status$html)
      expect_match(html, "Showing Brazil (3 observations)", fixed = TRUE)
      expect_match(html, "No records in Madagascar match your filters.", fixed = TRUE)
    }
  )
})
