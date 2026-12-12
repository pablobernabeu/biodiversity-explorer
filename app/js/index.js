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
