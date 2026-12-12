box::use(
  shiny[testServer],
  testthat[expect_equal, test_that],
)

box::use(
  app/view/filters[filters_server],
  tests/testthat/fixtures/mock_data[mock_data],
)

test_that("filters_server exposes the active selections as reactives", {
  testServer(filters_server, args = list(data = mock_data()), {
    session$setInputs(
      country = "Brazil",
      groups = character(0),
      status = character(0),
      species = ""
    )
    expect_equal(session$returned$country(), "Brazil")
    expect_equal(session$returned$species(), "")

    session$setInputs(species = "Toco Toucan (Ramphastos toco)")
    expect_equal(session$returned$species(), "Toco Toucan (Ramphastos toco)")

    session$setInputs(groups = "Birds")
    expect_equal(session$returned$groups(), "Birds")

    session$setInputs(years = c(2018L, 2020L))
    expect_equal(session$returned$years(), c(2018L, 2020L))
  })
})
