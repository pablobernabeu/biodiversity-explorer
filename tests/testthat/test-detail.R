box::use(
  shiny[reactive, testServer],
  testthat[expect_false, expect_match, expect_null, test_that],
)

box::use(
  app/view/detail[detail_server],
  tests/testthat/fixtures/mock_data[mock_data],
)

test_that("detail_server shows a card for the focused species", {
  testServer(
    detail_server,
    args = list(
      data = mock_data(),
      focused = reactive("Indri (Indri indri)"),
      selected_country = reactive("Madagascar")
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
        focused = reactive("Saffron Finch (Sicalis flaveola)"),
        selected_country = reactive("Brazil")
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
      focused = reactive("Indri (Indri indri)"),
      selected_country = reactive("Madagascar")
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
      focused = reactive(""),
      selected_country = reactive("Madagascar")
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
      focused = reactive("Indri (Indri indri)"),
      selected_country = reactive("Brazil")
    ),
    {
      expect_null(output$card)
    }
  )
})
