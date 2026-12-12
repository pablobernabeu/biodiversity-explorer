box::use(
  shiny[reactive, testServer],
  testthat[expect_match, expect_null, test_that],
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
