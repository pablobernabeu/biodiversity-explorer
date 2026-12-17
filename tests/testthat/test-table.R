box::use(
  shiny[reactive, testServer],
  testthat[expect_false, expect_match, expect_true, test_that],
)

box::use(
  app/view/table[table_server, table_ui],
  tests/testthat/fixtures/mock_data[mock_data],
)

test_that("table_server renders the observations table, summary and pager", {
  testServer(table_server, args = list(
    filtered = reactive(mock_data()), countries = reactive("Madagascar")
  ), {
    session$setInputs(sort_col = "year", sort_desc = TRUE)
    expect_false(is.null(output$table))
    expect_false(is.null(output$summary))
    expect_false(is.null(output$page_info))
  })
})

test_that("table_server copes with an empty selection", {
  testServer(table_server, args = list(
    filtered = reactive(mock_data()[0]), countries = reactive("Madagascar")
  ), {
    expect_false(is.null(output$summary))
  })
})

test_that("the table names the country of each record only when there are several", {
  render <- function(shown) {
    html <- NULL
    testServer(table_server, args = list(
      filtered = reactive(mock_data()), countries = reactive(shown)
    ), {
      html <<- as.character(output$table$html)
    })
    html
  }
  header <- "<th scope=\"col\">Country</th>"
  expect_false(grepl(header, render("Madagascar"), fixed = TRUE))
  several <- render(c("Brazil", "Madagascar"))
  expect_match(several, header, fixed = TRUE)
  expect_match(several, "<td>Madagascar</td>", fixed = TRUE)
  expect_match(several, "Observations in Brazil and Madagascar")

  # The same goes for the choice of sorting by country.
  sorts_by_country <- function(shown) {
    grepl("value=\"country\"", as.character(table_ui("t", shown)), fixed = TRUE)
  }
  expect_false(sorts_by_country("Madagascar"))
  expect_true(sorts_by_country(c("Brazil", "Madagascar")))
})
