// Client-side entry point, bundled by Rhino into app/static/js/app.min.js.
//
// The app is driven almost entirely from R (Shiny + Leaflet), so this file only
// adds small progressive enhancements that are awkward to express server-side.

// Keep Leaflet maps correctly sized when the viewport changes (the map lives
// behind floating panels, so a stale size would misplace markers on resize).
window.addEventListener('resize', function () {
  document.querySelectorAll('.leaflet-container').forEach(function (el) {
    if (el._leaflet_map) {
      el._leaflet_map.invalidateSize();
    }
  });
});

// When a Bootstrap modal finishes opening, fire a resize so any Shiny
// plotOutput inside it re-measures against the now-final modal width. Without
// this, a plot first drawn while the modal was still sizing can render wider
// than the modal body and clip at its right edge (e.g. the comparison chart).
document.addEventListener('shown.bs.modal', function () {
  window.dispatchEvent(new Event('resize'));
});
