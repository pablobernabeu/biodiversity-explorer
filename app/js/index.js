// Client-side entry point, bundled by Rhino into app/static/js/app.min.js.
//
// The app is driven almost entirely from R (Shiny + Leaflet), so this file only
// adds small progressive enhancements that are awkward to express server-side.

// When a Bootstrap modal finishes opening, fire a resize so any Shiny
// plotOutput inside it re-measures against the now-final modal width. Without
// this, a plot first drawn while the modal was still sizing can render wider
// than the modal body and clip at its right edge (e.g. the comparison chart).
document.addEventListener('shown.bs.modal', () => {
  window.dispatchEvent(new Event('resize'));
});

// A photo of a dead animal sits under a screen (see app/view/photo.R) until the
// user clicks to see it, and only then does the image load. Popups and cards
// come and go, so one listener on the document serves them all. Focus moves to
// the photo, because the button that held it is gone.
document.addEventListener('click', (event) => {
  const button = event.target.closest('.photo-screen__button');
  if (!button) return;
  const link = button.parentElement.querySelector('a');
  const image = link.querySelector('img');
  image.src = image.dataset.src;
  link.hidden = false;
  button.remove();
  link.focus({ preventScroll: true });
});
