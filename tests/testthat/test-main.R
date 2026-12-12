box::use(
  shiny[testServer],
  testthat[expect_true, test_that],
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
