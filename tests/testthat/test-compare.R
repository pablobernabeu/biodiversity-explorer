box::use(
  shiny[reactive, testServer],
  testthat[expect_false, test_that],
)

box::use(
  app/view/compare[compare_server],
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
