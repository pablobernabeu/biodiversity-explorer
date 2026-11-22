box::use(
  shiny[reactive, testServer],
  testthat[test_that, expect_match],
)
box::use(
  app/view/summary[summary_server],
)

test_that("summary_server renders value boxes for a selection", {
  testServer(summary_server, args = list(filtered = reactive(mock_data())), {
    html <- as.character(output$stats$html)
    expect_match(html, "Observations")
    expect_match(html, "Threatened")
    expect_match(html, "2016") # earliest year in the fixture
  })
})

test_that("summary_server shows an empty-state note when nothing matches", {
  testServer(summary_server, args = list(filtered = reactive(mock_data()[0])), {
    expect_match(as.character(output$stats$html), "No observations match")
  })
})
