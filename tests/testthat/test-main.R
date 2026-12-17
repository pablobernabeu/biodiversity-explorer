box::use(
  shiny[testServer],
  testthat[expect_equal, expect_setequal, expect_true, test_that],
)

box::use(
  app/main[server],
)

test_that("main server wires the modules together without error", {
  testServer(server, {
    # Drive the nested filter module's inputs (namespaced as "filters-*") and
    # open the timeline, exercising the full reactive graph end to end.
    session$setInputs(
      `filters-country` = "Madagascar",
      `filters-groups` = character(0),
      `filters-status` = character(0),
      `filters-species` = "",
      view_timeline = 1
    )
    expect_true(is.function(session$ns))
  })
})

test_that("the link and the export carry every country shown", {
  testServer(server, {
    session$setInputs(
      `filters-country` = "Peru",
      `filters-also` = "Madagascar",
      `filters-species` = ""
    )
    expect_setequal(unique(session$env$filtered()$country), c("Madagascar", "Peru"))

    file <- output$download_data
    expect_equal(basename(file), "biodiversity-explorer_madagascar_peru.csv")
    lines <- readLines(file)
    expect_true(any(grepl("# Selection: country=Madagascar|Peru;", lines, fixed = TRUE)))

    expect_equal(session$env$view_query(), "?country=Madagascar%2CPeru")
    session$setInputs(`filters-also` = character(0), `filters-groups` = "Birds")
    expect_equal(session$env$view_query(), "?country=Peru&groups=Birds")
    expect_equal(basename(output$download_data), "biodiversity-explorer_peru.csv")
  })
})
