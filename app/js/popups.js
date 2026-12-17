// Fills a record's popup once it is opened. Until then it holds a placeholder
// with the record's number (see popup_placeholder() in app/view/map.R).

const PLACEHOLDER = /^<p data-record=(\d+)>/;

const requested = {};
let map = null;
let panning = false;

export function attachPopups(leafletMap) {
  map = leafletMap;
  map.on('autopanstart', () => { panning = true; });
  map.on('moveend', () => { panning = false; });
  map.on('popupopen', ({ popup }) => {
    const [, id] = PLACEHOLDER.exec(popup.getContent()) || [];
    if (!id) return; // already filled
    requested[id] = popup;
    Shiny.setInputValue(`${map.id}_record`, id, { priority: 'event' });
  });
}

// An answer fills its own popup, so a late one cannot end up in another.
export function listenForRecords() {
  Shiny.addCustomMessageHandler('record-popup', ({ id, html }) => {
    const popup = requested[id];
    delete requested[id];
    if (!popup) return;
    popup.setContent(html);
    // Leaflet does not make room for new contents while the map is moving.
    if (panning) map.once('moveend', () => popup.update());
  });
}
