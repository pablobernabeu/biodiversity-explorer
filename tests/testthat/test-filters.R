box::use(
  shiny[MockShinySession, observeEvent, testServer],
  testthat[expect_equal, expect_null, test_that],
)

box::use(
  app/view/filters[filters_server, filters_ui],
  tests/testthat/fixtures/mock_data[mock_data],
)

# A session that keeps what the server last asked each list in the browser to
# select. shiny's own mock session drops those messages.
recording_session <- function() {
  session <- MockShinySession$new()
  session$userData$selected <- list()
  unlockBinding("sendInputMessage", session)
  session$sendInputMessage <- function(input_id, message) {
    session$userData$selected[[sub("^.*-", "", input_id)]] <- message$value
  }
  session
}

test_that("filters_server exposes the active selections as reactives", {
  testServer(filters_server, args = list(data = mock_data()), {
    session$setInputs(
      country = "Brazil",
      groups = character(0),
      status = character(0),
      species = ""
    )
    expect_equal(session$returned$countries(), "Brazil")
    expect_equal(session$returned$species(), "")

    session$setInputs(species = "Toco Toucan (Ramphastos toco)")
    expect_equal(session$returned$species(), "Toco Toucan (Ramphastos toco)")

    session$setInputs(groups = "Birds")
    expect_equal(session$returned$groups(), "Birds")

    session$setInputs(years = c(2018L, 2020L))
    expect_equal(session$returned$years(), c(2018L, 2020L))
  })
})

test_that("filters_server combines the two country inputs", {
  data <- mock_data()
  data$country[5:6] <- c("Peru", "India")
  testServer(filters_server, args = list(data = data), {
    shown <- function(country, also) {
      session$setInputs(country = country, also = also)
      session$returned$countries()
    }
    expect_equal(shown("Madagascar", NULL), "Madagascar")
    expect_equal(shown("Peru", "Brazil"), c("Brazil", "Peru"))          # sorted
    expect_equal(shown("Peru", c("Peru", "Atlantis")), "Peru")          # known, once
    # Never more than three, and always the country in the list.
    expect_equal(shown("Peru", c("Brazil", "India", "Madagascar")),
                 c("Brazil", "India", "Peru"))
  })
})

test_that("a filter outlives a change of country, even where it matches nothing", {
  testServer(filters_server, args = list(data = mock_data()), {
    session$setInputs(country = "Brazil", groups = "Birds", status = "Vulnerable", species = "")
    session$userData$selected <- list()
    session$setInputs(country = "Madagascar")
    expect_equal(session$userData$selected$groups, "Birds")
    expect_equal(session$userData$selected$status, "Vulnerable")
  }, session = recording_session())
})

test_that("a focus ends, with a reason, when the new country lacks the species", {
  testServer(filters_server, args = list(data = mock_data()), {
    session$setInputs(country = "Madagascar", species = "Indri (Indri indri)")
    expect_equal(session$returned$species(), "Indri (Indri indri)")
    expect_null(session$returned$lost_focus())

    session$setInputs(country = "Brazil")
    # The browser still holds the old species, but it no longer counts.
    expect_equal(session$returned$species(), "")
    expect_equal(session$returned$lost_focus(), "Indri (Indri indri)")

    # Keeping Madagascar beside Brazil makes the focus valid again.
    session$setInputs(also = "Madagascar")
    expect_equal(session$returned$species(), "Indri (Indri indri)")
    expect_null(session$returned$lost_focus())
  })
})

test_that("a focus ends only once, although the browser confirms it later", {
  testServer(filters_server, args = list(data = mock_data()), {
    changes <- 0
    observeEvent(session$returned$species(), changes <<- changes + 1)
    session$setInputs(country = "Madagascar", species = "Indri (Indri indri)")
    before <- changes
    session$setInputs(country = "Brazil")
    expect_equal(changes, before + 1)
    session$setInputs(species = "")  # the browser empties its list
    expect_equal(changes, before + 1)
  })
})

test_that("'Back' restores a lost focus, and nothing that the user clears later", {
  indri <- "Indri (Indri indri)"
  testServer(filters_server, args = list(data = mock_data()), {
    selected <- function() session$userData$selected$species
    session$setInputs(country = "Madagascar", also = "Brazil", species = indri)

    # Lost with the country, and brought back with it.
    session$setInputs(country = "Brazil", also = character(0))
    expect_equal(selected(), "")
    session$setInputs(species = "")
    session$setInputs(country = "Madagascar", refocus = list(species = indri, nonce = 1))
    expect_equal(selected(), indri)
    session$setInputs(species = indri)

    # Never lost, then cleared by the user. A filter must not bring it back.
    session$setInputs(also = "Brazil", refocus = list(species = indri, nonce = 2))
    session$setInputs(species = "")
    session$setInputs(groups = "Mammals")
    expect_equal(selected(), "")

    # Ruled out by a filter when 'Back' asks for it. Nor does it come back later.
    session$setInputs(groups = "Birds")
    session$setInputs(also = character(0), refocus = list(species = indri, nonce = 3))
    session$setInputs(groups = character(0))
    expect_equal(selected(), "")
  }, session = recording_session())
})

test_that("filters_ui hands the browser the ids of its inputs", {
  html <- as.character(filters_ui("f", mock_data()))
  expect_equal(lengths(regmatches(html, gregexpr("App.setUpCountries\\(", html))), 1L)
  expect_equal(grepl("also: 'f-also'", html, fixed = TRUE), TRUE)
})
