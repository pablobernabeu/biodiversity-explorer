box::use(
  shiny[reactive, testServer],
  testthat[expect_equal, expect_false, expect_true, test_that],
)

box::use(
  app/view/compare[compare_server, legend_columns, wrap_to_width],
  tests/testthat/fixtures/mock_data[mock_data],
)

test_that("compare_server renders the cross-country comparison", {
  testServer(compare_server, args = list(data = reactive(mock_data())), {
    expect_false(is.null(output$plot))
  })
})

test_that("compare_server copes with a single-country selection", {
  testServer(
    compare_server,
    args = list(data = reactive(mock_data()[country == "Brazil"])),
    {
      expect_false(is.null(output$plot))
    }
  )
})

test_that("compare_server narrows to the picked countries", {
  testServer(compare_server, args = list(data = reactive(mock_data())), {
    session$setInputs(countries = "Madagascar")
    expect_false(is.null(output$plot))
  })
})

test_that("legend_columns wraps the status legend to fit the plot width", {
  # Plot widths in the xl modal at >= 1200, 992-1199 and 576-991 px viewports.
  expect_equal(legend_columns(1106), 5L)
  expect_equal(legend_columns(766), 4L)
  expect_equal(legend_columns(466), 2L)
  expect_equal(legend_columns(300), 1L)
  expect_equal(legend_columns(NULL), 5L)
})

test_that("wrap_to_width breaks long titles to fit narrow plots", {
  title <- "Conservation status of sampled species, by country"
  wrapped <- wrap_to_width(title, 440, 11)
  lines <- strsplit(wrapped, "\n", fixed = TRUE)[[1]]
  expect_equal(length(lines), 2L)
  expect_true(all(nchar(lines) <= 40))
  expect_equal(paste(lines, collapse = " "), title)
  expect_equal(wrap_to_width(title, 1080, 11), title)
  expect_equal(wrap_to_width(title, NULL, 11), title)
  expect_equal(wrap_to_width("first line\nsecond line", 1080, 5.5), "first line\nsecond line")
})
