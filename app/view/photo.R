# photo.R
#
# The linked photo shared by the map popups and the species card. A photo that
# shows a dead animal is covered by a screen, and loads only when the user
# clicks to see it. A box under it shows every such photo at once, until it is
# cleared (both are handled in app/js/photos.js).

box::use(
  htmltools[htmlEscape],
)

# A URL safe to use in an HTML attribute. The links come from GBIF and
# iNaturalist contributors, so anything other than a web address is dropped, and
# the image then shows as unavailable.
#' @export
safe_url <- function(url) {
  web <- grepl("^https?://", url, ignore.case = TRUE)
  ifelse(web, htmlEscape(url, attribute = TRUE), "")
}

# Whether there is a photo to show. A few species have none that is openly
# licensed and that its server lets other websites display.
#' @export
has_photo <- function(url) !is.na(url) & nzchar(url)

# HTML for photos (vectorised), empty where there is none. `card` is the class of
# the enclosing popup or card, which takes the class "img-broken" when a photo no
# longer loads.
#' @export
photo_html <- function(url, alt, shows_dead, card, link_class, img_class) {
  present <- has_photo(url)
  url <- safe_url(url)
  covered <- shows_dead %in% TRUE
  link <- sprintf(
    paste0(
      "<a class='%s' href='%s' target='_blank' rel='noopener'%s>",
      "<img class='%s' %s='%s' alt='%s' loading='lazy' ",
      "onerror=\"this.onerror=null;",
      "this.closest('.%s').classList.add('img-broken')\"/></a>"
    ),
    link_class, url, ifelse(covered, " hidden", ""),
    img_class, ifelse(covered, "data-src", "src"), url,
    htmlEscape(alt, attribute = TRUE), card
  )
  screen <- paste0(
    "<div class='photo-screen'>",
    "<button type='button' class='photo-screen__button'>",
    "<span class='photo-screen__notice'>This photo shows a dead animal.</span>",
    "<span class='photo-screen__action'>Click if you wish to see it</span>",
    "</button>", link,
    "<label class='photo-screen__all'>",
    "<input type='checkbox' class='photo-screen__allow'> ",
    "Show all photos of dead animals</label>",
    "</div>"
  )
  ifelse(present, ifelse(covered, screen, link), "")
}
