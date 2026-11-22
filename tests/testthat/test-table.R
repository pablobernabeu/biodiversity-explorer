box::use(
  shiny[reactive, testServer],
  testthat[test_that, expect_false],
)
box::use(
  app/view/table[table_server],
)

test_that("table_server renders the observations table, summary and pager", {
  testServer(table_server, args = list(filtered = reactive(mock_data())), {
    session$setInputs(sort_col = "year", sort_desc = TRUE)
    expect_false(is.null(output$table))
    expect_false(is.null(output$summary))
    expect_false(is.null(output$page_info))
  })
})

test_that("table_server copes with an empty selection", {
  testServer(table_server, args = list(filtered = reactive(mock_data()[0])), {
    expect_false(is.null(output$summary))
  })
})
