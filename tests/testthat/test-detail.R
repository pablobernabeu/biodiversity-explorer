box::use(
  shiny[reactive, testServer],
  testthat[expect_equal, expect_false, expect_match, expect_null, test_that],
)

box::use(
  app/view/detail[count_line, detail_server],
  tests/testthat/fixtures/mock_data[mock_data],
)

test_that("detail_server shows a card for the focused species", {
  testServer(
    detail_server,
    args = list(
      data = mock_data(),
      filtered = reactive(mock_data()),
      focused = reactive("Indri (Indri indri)"),
      countries = reactive("Madagascar")
    ),
    {
      html <- as.character(output$card$html)
      expect_match(html, "Indri")
      expect_match(html, "Critically Endangered")
      expect_match(html, "Indriidae") # taxonomy family
      expect_match(html, " src='https://example.org/img/1.jpg'")
      expect_false(grepl("photo-screen", html))
    }
  )
})

test_that("detail_server covers a species photo that shows a dead animal", {
  # SQLite stores the flag as 0 or 1, and gbifexplorer 0.3.1 leaves it so.
  as_stored <- mock_data()
  as_stored$image_shows_dead <- as.integer(as_stored$image_shows_dead)
  for (data in list(mock_data(), as_stored)) {
    testServer(
      detail_server,
      args = list(
        data = data,
        filtered = reactive(data),
        focused = reactive("Saffron Finch (Sicalis flaveola)"),
        countries = reactive("Brazil")
      ),
      {
        html <- as.character(output$card$html)
        expect_match(html, "This photo shows a dead animal")
        expect_match(html, "data-src='https://example.org/img/4.jpg'")
      }
    )
  }
})

test_that("detail_server says when a species has no photo to show", {
  data <- mock_data()
  data$image_url <- NA_character_
  testServer(
    detail_server,
    args = list(
      data = data,
      filtered = reactive(data),
      focused = reactive("Indri (Indri indri)"),
      countries = reactive("Madagascar")
    ),
    {
      html <- as.character(output$card$html)
      expect_false(grepl("<img", html, fixed = TRUE))
      expect_match(html, "No photo available")
    }
  )
})

test_that("detail_server shows nothing when no species is focused", {
  testServer(
    detail_server,
    args = list(
      data = mock_data(),
      filtered = reactive(mock_data()),
      focused = reactive(""),
      countries = reactive("Madagascar")
    ),
    {
      expect_null(output$card)
    }
  )
})

test_that("detail_server shows nothing when the focus is absent in the country", {
  testServer(
    detail_server,
    args = list(
      data = mock_data(),
      filtered = reactive(mock_data()),
      focused = reactive("Indri (Indri indri)"),
      countries = reactive("Brazil")
    ),
    {
      expect_null(output$card)
    }
  )
})

test_that("count_line gives the number of records on the map in each country", {
  data <- mock_data()
  expect_equal(count_line(data, "Brazil"), "3 observations in Brazil")
  expect_equal(count_line(data[1:3], "Brazil"), "1 observation in Brazil")
  expect_equal(count_line(data[1:4], c("Brazil", "Madagascar")),
               "2 observations in Brazil, 2 in Madagascar")
  data$country[1] <- "United States"
  expect_equal(count_line(data, c("Madagascar", "United States")),
               "2 observations in Madagascar, 1 in the United States")
})

test_that("detail_server counts what the map shows, in every country", {
  # One species in both countries. The year filter has removed one of its
  # records.
  data <- mock_data()
  data$display_name[c(2, 3, 4)] <- data$display_name[1]
  data$coordinate_uncertainty <- 50
  data$basis_of_record <- "HUMAN_OBSERVATION"
  testServer(
    detail_server,
    args = list(
      data = data,
      filtered = reactive(data[year > 2018]),
      focused = reactive("Indri (Indri indri)"),
      countries = reactive(c("Brazil", "Madagascar"))
    ),
    {
      html <- as.character(output$card$html)
      expect_match(html, "2 observations in Brazil, 1 in Madagascar")
      # The record type and precision would describe only one of the three.
      expect_false(grepl("Human observation", html))
    }
  )
})
