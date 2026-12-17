// Makes the countries on the map respond to clicks: their names, which are
// buttons, and their land. A click that closes something, or stops the map while
// it moves, does only that.

import { setPassingNote } from './bar';
import {
  goTo, isLarge, isQuiet, quieten,
} from './camera';
import * as selection from './selection';

const SLIP = 10; // pixels a finger may slip during a tap
const CLOSE_ZOOM = 4; // from here, the name of a country shown would cover its dots
const OPEN_THINGS = '.leaflet-control-layers-expanded, .selectize-input.dropdown-active';

let map = null;
let shapes = {};
let busy = false; // whether the latest press closes something or stops the map
let hinted = false; // the hint is given once a visit

// Whether a point is inside a country: it is when a line from it crosses the
// country's outline an odd number of times. Rings are [lng, lat, lng, lat, ...].
export function contains(rings, lng, lat) {
  let inside = false;
  rings.forEach((ring) => {
    for (let i = 0, j = ring.length - 2; i < ring.length; j = i, i += 2) {
      const crosses = (ring[i + 1] > lat) !== (ring[j + 1] > lat);
      if (crosses && lng < ((ring[j] - ring[i]) * (lat - ring[i + 1]))
        / (ring[j + 1] - ring[i + 1]) + ring[i]) inside = !inside;
    }
  });
  return inside;
}

// The sample country at a place on the map, also on a second copy of the world.
function countryAt(latlng) {
  const { lat, lng } = latlng.wrap();
  return Object.keys(shapes).find((name) => contains(shapes[name], lng, lat));
}

// Note what is open before a press closes it, and stop a moving map.
function watchPresses() {
  let popupOpen = false;
  let moving = false;
  map.on('popupopen', () => { popupOpen = true; });
  map.on('popupclose', () => { popupOpen = false; });
  map.on('movestart', () => { moving = true; });
  map.on('moveend', () => { moving = false; });

  map.getContainer().addEventListener('pointerdown', () => {
    busy = popupOpen || moving || document.querySelector(OPEN_THINGS) !== null;
    if (moving && !isQuiet()) map.stop();
  }, true);
  map.on('click', () => { if (busy) quieten(); });
  selection.onChange(quieten);
}

function chooseOnMap(name) {
  map.closePopup();
  selection.choose(name);
}

function listenToLand() {
  map.on('click', ({ latlng }) => {
    if (busy || isQuiet()) return;
    const name = countryAt(latlng);
    if (name && !selection.shownCountries().includes(name)) chooseOnMap(name);
    if (!name && !hinted) {
      hinted = true;
      setPassingNote('Nothing to show there. Click a named country to see its records.');
    }
  });
}

// The buttons that carry the countries' names. They are not Tab stops, because
// 17 stops would come before the controls, which do the same.
function drawNames(countries) {
  const buttons = {};
  Object.values(countries).forEach(({
    name, phrase, lat, lng, side, dy,
  }) => {
    const html = `<button type="button" tabindex="-1" style="--dy: ${dy}px"
      class="country-name country-name--${side}">${name}</button>`;
    const marker = window.L.marker([lat, lng], {
      icon: window.L.divIcon({ className: 'country-name-icon', iconSize: [0, 0], html }),
      interactive: false,
      keyboard: false,
    }).addTo(map);
    const button = marker.getElement().querySelector('button');
    let start = null;
    button.addEventListener('pointerdown', (event) => { start = [event.clientX, event.clientY]; });
    button.addEventListener('dblclick', (event) => event.stopPropagation());
    button.addEventListener('click', (event) => {
      // A keyboard or a screen reader clicks without a pointer (detail 0).
      const pressed = event.detail > 0;
      // The map closes what is open, so it needs this click.
      if (pressed && busy) return;
      event.stopPropagation();
      // A drag that starts on a name ends with a click on it.
      const slipped = pressed && start
        && Math.hypot(event.clientX - start[0], event.clientY - start[1]) > SLIP;
      if (slipped || isQuiet()) return;
      if (selection.shownCountries().includes(name)) {
        quieten();
        goTo([name]);
      } else {
        chooseOnMap(name);
      }
    });
    buttons[name] = { button, phrase };
  });

  const update = () => {
    const shown = selection.shownCountries();
    const close = map.getZoom() >= CLOSE_ZOOM;
    Object.entries(buttons).forEach(([name, { button, phrase }]) => {
      const isShown = shown.includes(name);
      button.classList.toggle('country-name--shown', isShown);
      // eslint-disable-next-line no-param-reassign
      button.hidden = isShown && (close || isLarge(name));
      button.setAttribute('aria-label', isShown ? `Go to ${phrase}, shown on the map` : `Show ${phrase}`);
    });
  };
  update();
  selection.onChange(update);
  map.on('zoomend', update);
  return buttons;
}

// With a mouse, the land says what a click on it would do.
function previewOnHover(buttons) {
  if (!window.matchMedia('(hover: hover)').matches) return;
  const tip = window.L.tooltip({ direction: 'top', offset: [0, -10], className: 'country-tip' });
  const container = map.getContainer();
  let current;
  const preview = (name, latlng) => {
    if (name !== current) {
      if (current) buttons[current].button.classList.remove('country-name--hover');
      if (name) {
        buttons[name].button.classList.add('country-name--hover');
        tip.setContent(`Show ${buttons[name].phrase}`);
      }
      container.classList.toggle('over-country', Boolean(name));
      current = name;
    }
    if (name) tip.setLatLng(latlng).addTo(map);
    else tip.remove();
  };
  map.on('mousemove', ({ latlng, originalEvent }) => {
    // Dots and names answer for themselves, and a drag chooses nothing.
    const free = originalEvent.buttons === 0
      && !originalEvent.target.closest('.leaflet-interactive, .country-name');
    const name = free ? countryAt(latlng) : undefined;
    preview(selection.shownCountries().includes(name) ? undefined : name, latlng);
  });
  map.on('mouseout movestart', () => preview());
  selection.onChange(() => preview());
}

// `shapesUrl` gives the outlines, which are never drawn. If they fail to load,
// the names still work.
export function attachLand(leafletMap, countries, shapesUrl) {
  map = leafletMap;
  watchPresses();
  const buttons = drawNames(countries);
  fetch(shapesUrl).then((response) => response.json()).then((data) => {
    shapes = data;
    listenToLand();
    previewOnHover(buttons);
  }).catch((error) => console.warn('Country outlines unavailable:', error));
}
