box::use(
  shiny[reactive, testServer],
  testthat[test_that, expect_false],
)
box::use(
  app/view/timeline[timeline_server],
)

test_that("timeline_server renders a plot for a focused species", {
  testServer(
    timeline_server,
    args = list(
      filtered = reactive(mock_data()),
      focused = reactive("Indri (Indri indri)")
    ),
    {
      expect_false(is.null(output$timeline))
    }
  )
})

test_that("timeline_server renders a plot for the whole selection", {
  testServer(
    timeline_server,
    args = list(
      filtered = reactive(mock_data()),
      focused = reactive("")
    ),
    {
      expect_false(is.null(output$timeline))
    }
  )
})
