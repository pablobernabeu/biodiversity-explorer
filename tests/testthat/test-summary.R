box::use(
  shiny[reactive, testServer],
  testthat[expect_false, expect_match, test_that],
)

box::use(
  app/view/summary[summary_server],
  tests/testthat/fixtures/mock_data[mock_data],
)

test_that("summary_server renders value boxes for a selection", {
  testServer(summary_server, args = list(
    filtered = reactive(mock_data()), countries = reactive("Madagascar")
  ), {
    html <- as.character(output$stats$html)
    expect_match(html, "Observations")
    expect_match(html, "Threatened")
    expect_match(html, "2016") # earliest year in the fixture
  })
})

test_that("summary_server shows an empty-state note when nothing matches", {
  testServer(summary_server, args = list(
    filtered = reactive(mock_data()[0]), countries = reactive("Madagascar")
  ), {
    expect_match(as.character(output$stats$html), "No observations match")
  })
})

test_that("summary_server gives one row per country, zeros included, and no total", {
  testServer(summary_server, args = list(
    filtered = reactive(mock_data()), countries = reactive(c("Brazil", "Madagascar", "Peru"))
  ), {
    html <- gsub("\\s+", "", as.character(output$stats$html))
    expect_match(html, "Brazil</th><td>3</td><td>3</td><td>0</td>")
    expect_match(html, "Madagascar</th><td>3</td><td>3</td><td>2</td>")
    expect_match(html, "Peru</th><td>0</td><td>0</td><td>0</td>")
    expect_false(grepl("<td>6</td>", html))
  })
})
