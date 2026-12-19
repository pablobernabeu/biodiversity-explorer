// Fills a record's popup once it is opened. Until then it holds a placeholder
// with the record's number (see popup_placeholder() in app/view/map.R).
//
// A popup also steps to the records around it. The order starts from the dot
// that the user opened and goes outwards, nearest first, through dots of the same
// kind: the focused species' own dots, or all the others. Records from the same
// place come first, which a click alone cannot reach, because their dots lie on
// top of one another.

import { bring } from './camera';
import { closeWelcome } from './panels';

const PLACEHOLDER = /^<p data-record=(\d+)>/;
const FOCUS_DOT = 'bio-focus-dot'; // the focused species' dots (app/view/map.R)
const DIRECTIONS = { prev: -1, next: 1 };
const RETURN = 500; // milliseconds: as long as the map ignores a double click

const requested = {};
let map = null;
let panning = false;
let open = null; // the popup on the map
let order = []; // the dots to step through, nearest first
let stepping = 0; // the direction of the step under way

const isFocusDot = (dot) => (dot.options.className || '').split(' ').includes(FOCUS_DOT);
// The dot that a popup belongs to. Leaflet keeps it, but offers no method for it.
const dotOf = (popup) => popup._source; // eslint-disable-line no-underscore-dangle

// The dots of the same kind as `first`, nearest to it first. Dots at the same
// distance keep the order in which they were drawn, and `first` leads its place.
function nearestFirst(first) {
  const focus = isFocusDot(first);
  const origin = first.getLatLng();
  const dots = [];
  map.eachLayer((layer) => {
    if (layer instanceof window.L.CircleMarker && layer.getPopup() && isFocusDot(layer) === focus) {
      const distance = layer === first ? -1 : origin.distanceTo(layer.getLatLng());
      dots.push({ layer, distance, drawn: window.L.stamp(layer) });
    }
  });
  dots.sort((a, b) => a.distance - b.distance || a.drawn - b.drawn);
  return dots.map(({ layer }) => layer);
}

// The buttons at the foot of a popup. Its foot stays on the record's dot, so they
// keep their place from one record to the next. The style sheet keeps room for
// them, and Leaflet makes no room for something added once the popup is open.
function pagerOf(popup) {
  const wrapper = popup.getElement().querySelector('.leaflet-popup-content-wrapper');
  let pager = wrapper.querySelector('.record-pager');
  if (!pager) {
    pager = document.createElement('div');
    pager.className = 'record-pager';
    pager.setAttribute('role', 'group');
    pager.setAttribute('aria-label', 'Records nearest the one first opened');
    pager.innerHTML = `
      <button type="button" class="record-pager__step" data-step="prev" aria-label="Previous record">
        <i class="fas fa-chevron-left" aria-hidden="true"></i></button>
      <span class="record-pager__count"></span>
      <button type="button" class="record-pager__step" data-step="next" aria-label="Next record">
        <i class="fas fa-chevron-right" aria-hidden="true"></i></button>`;
    wrapper.append(pager);
  }
  return pager;
}

function showPager(popup) {
  const pager = pagerOf(popup);
  const at = order.indexOf(dotOf(popup));
  pager.hidden = at < 0;
  if (at < 0) return;
  pager.querySelector('.record-pager__count').textContent = (
    `${at + 1} of ${order.length.toLocaleString('en-GB')}, nearest first`);
  pager.querySelector('[data-step="prev"]').disabled = at === 0;
  pager.querySelector('[data-step="next"]').disabled = at === order.length - 1;
}

// Whether the whole popup lies where Leaflet would place it, clear of the panels.
function isWhole(popup) {
  const box = popup.getElement().getBoundingClientRect();
  const frame = map.getContainer().getBoundingClientRect();
  const { options } = popup;
  const topLeft = window.L.point(options.autoPanPaddingTopLeft || options.autoPanPadding);
  const bottomRight = window.L.point(options.autoPanPaddingBottomRight || options.autoPanPadding);
  return box.left >= frame.left + topLeft.x - 1 && box.top >= frame.top + topLeft.y - 1
    && box.right <= frame.right - bottomRight.x + 1
    && box.bottom <= frame.bottom - bottomRight.y + 1;
}

export const isRecordOpen = () => open !== null;

// On phones the species card steps aside while a record's popup is open, as the
// popup needs the whole map (see main.scss). The card comes back where the
// popup's close button was, so for a moment it takes no presses, and the second
// tap of a double tap cannot land on it.
let returning = null;
function markOpen(isOpen) {
  const { classList } = document.body;
  classList.toggle('record-open', isOpen);
  classList.toggle('card-returning', !isOpen);
  clearTimeout(returning);
  if (!isOpen) returning = setTimeout(() => classList.remove('card-returning'), RETURN);
}

// Open the popup of the record before (-1) or after (1) this one. While the
// popup can be seen whole, the next one opens in its place and the map moves
// under it. The answer is whether there is such a record.
export function stepRecord(direction) {
  if (!open) return false;
  const popup = open;
  const dot = order[order.indexOf(dotOf(popup)) + direction];
  if (!dot || !map.hasLayer(dot)) return false;
  const element = popup.getElement();
  const hadFocus = element.contains(document.activeElement);
  const still = isWhole(popup);
  const point = map.latLngToContainerPoint(popup.getLatLng());
  // Leaflet fades a closed popup out, and the map would carry it across the
  // screen as it fades. It goes at once instead.
  element.style.visibility = 'hidden';
  stepping = direction;
  map.closePopup(popup);
  if (still) bring(dot.getLatLng(), point);
  const next = dot.getPopup();
  // In its place it fits, and filling it must not move it from under the finger.
  if (still) next.options.autoPan = false;
  dot.openPopup();
  stepping = 0;

  const card = next.getElement();
  card.classList.remove('leaflet-popup--from-next', 'leaflet-popup--from-prev');
  void card.offsetWidth; // eslint-disable-line no-void -- restarts the animation
  card.classList.add(direction > 0 ? 'leaflet-popup--from-next' : 'leaflet-popup--from-prev');
  if (hadFocus) {
    const steps = card.querySelectorAll('.record-pager__step:not(:disabled)');
    const same = card.querySelector(`.record-pager__step[data-step="${direction > 0 ? 'next' : 'prev'}"]`);
    (same.disabled ? steps[0] : same)?.focus({ preventScroll: true });
  }
  return true;
}

export function attachPopups(leafletMap) {
  map = leafletMap;
  map.on('autopanstart', () => { panning = true; });
  map.on('moveend', () => { panning = false; });
  map.on('popupopen', ({ popup }) => {
    open = popup;
    markOpen(true);
    closeWelcome();
    // A popup that the user opens starts a new order.
    if (!stepping) order = nearestFirst(dotOf(popup));
    showPager(popup);
    const [, id] = PLACEHOLDER.exec(popup.getContent()) || [];
    if (!id) return; // already filled
    requested[id] = popup;
    Shiny.setInputValue(`${map.id}_record`, id, { priority: 'event' });
  });
  map.on('popupclose', ({ popup }) => {
    if (open === popup) {
      open = null;
      markOpen(false);
    }
    delete popup.options.autoPan; // eslint-disable-line no-param-reassign
  });

  // A popup takes no clicks from the map (Leaflet stops them), so its buttons are
  // heard on the page.
  document.addEventListener('click', (event) => {
    const button = event.target.closest('.record-pager__step');
    if (button) stepRecord(DIRECTIONS[button.dataset.step]);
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
