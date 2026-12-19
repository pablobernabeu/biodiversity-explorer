// Moves the map. It moves only when the user asks for it, or could not otherwise
// see the result of what they just did.

const NARROW = '(max-width: 900px)'; // matches app/styles/main.scss
const GAP = 12;
const MARGIN = 18; // between the panels and the edge, as in main.scss
const CARD_WIDTH = 320; // the species card, on wide screens
const WORLD_ZOOM = 2;
const NAMES_MIDDLE = [5, 32]; // the country names lie evenly around this place,
const NAMES_WIDTH = 930; // and need this many pixels
const NAME_HALF = 14; // half the height of a name
const NAME_REACH = { left: 0, centre: 60, right: 140 }; // pixels to the right of its place
const SPECIES_ZOOM = 8; // close enough for one record, and the basemap has tiles
const SECONDS = 0.8;
const QUIET = 500; // milliseconds: a double click ends within them

let map = null;
let countries = {};
let heading = null; // repeats the move under way, until it ends
let moveToSpecies = null; // waits for the species card
let ignored = null; // a species that comes back without the map moving to it
let settled = false;
let quietUntil = 0;
let quietTimer = null;

const matches = (query) => window.matchMedia(query).matches;
export const isNarrow = () => matches(NARROW);

// Jump while the page opens, and always for people who prefer reduced motion.
const animated = () => settled && !matches('(prefers-reduced-motion: reduce)');

// After a change that a click has made, the map takes no other click for a moment.
// The second click of a double click would otherwise stop the map on its way, zoom
// in, or fall on whatever has come under the pointer.
export function quieten() {
  if (!map) return;
  quietUntil = Date.now() + QUIET;
  map.doubleClickZoom.disable();
  clearTimeout(quietTimer);
  quietTimer = setTimeout(() => map.doubleClickZoom.enable(), QUIET);
}
export const isQuiet = () => Date.now() < quietUntil;

// The pixels that the panels cover on each side of the map. The places come from
// the layout, so they hold even while a panel slides in or out. The species card
// lies across the map on phones. On wide screens it is above the legend, and wider.
function covered(withCard = document.querySelector('.focus-card') !== null) {
  const narrow = isNarrow();
  const open = !document.body.classList.contains('controls-hidden');
  const sidebar = document.querySelector('.sidebar');
  const legend = document.querySelector('.legend');
  const card = document.querySelector('.focus-card');

  const left = open && !narrow ? sidebar.offsetLeft + sidebar.offsetWidth + GAP : GAP;
  let top = document.querySelector('.country-bar').getBoundingClientRect().bottom + GAP;
  let right = GAP;
  if (narrow) {
    if (withCard && card) top += card.offsetHeight;
  } else {
    right += MARGIN + (withCard ? CARD_WIDTH : legend.offsetWidth);
  }
  // A very small window still keeps some map to show things on.
  return {
    left, top: Math.min(top, window.innerHeight * 0.6), right, bottom: GAP,
  };
}

// The middle of what the panels leave free.
function freeCentre({
  left, top, right, bottom,
}) {
  const { x, y } = map.getSize();
  return window.L.point((left + x - right) / 2, (top + y - bottom) / 2);
}

// Popups open clear of the panels too. Every popup inherits these options. On
// phones they also stay below the map's own buttons, which would otherwise hide
// a popup's close button. The species card steps aside while a popup is open,
// and the buttons then sit just below the bar, so their place is measured from
// there.
export function reservePopupSpace() {
  if (!map) return;
  const edges = covered(false);
  let { top } = edges;
  if (isNarrow()) {
    const bar = document.querySelector('.country-bar').getBoundingClientRect().bottom;
    map.getContainer().querySelectorAll('.leaflet-top').forEach((corner) => {
      const from = corner.getBoundingClientRect().top;
      corner.querySelectorAll('.leaflet-control').forEach((control) => {
        top = Math.max(top, bar + control.getBoundingClientRect().bottom - from + GAP);
      });
    });
  }
  // On wide screens the species card and the legend take the right-hand column,
  // and would cover a popup's close button and its step to the next record.
  const right = isNarrow() ? GAP : covered().right;
  const { options } = window.L.Popup.prototype;
  options.autoPanPaddingTopLeft = window.L.point(edges.left, top);
  options.autoPanPaddingBottomRight = window.L.point(right, GAP);
}

// Every move goes through here. 'Back' can then return to where the map was going
// when a choice interrupted it, and not to a point on the way. An open popup closes,
// because Leaflet would pan to it once it is filled, and so cut the move short.
function move(action) {
  map.closePopup();
  action();
  heading = animated() ? () => move(action) : null;
}

const moveTo = (bounds, { withCard, maxZoom = 18 } = {}) => move(() => {
  const edges = covered(withCard);
  const options = {
    paddingTopLeft: [edges.left, edges.top],
    paddingBottomRight: [edges.right, edges.bottom],
    maxZoom,
    duration: SECONDS,
  };
  if (animated()) map.flyToBounds(bounds, options);
  else map.fitBounds(bounds, { ...options, animate: false });
});

// Bring a place to a point on the map at once. A step from one record's popup to
// the next keeps the card where it was and moves the map under it, so that its
// buttons stay under the finger. The move is instant, so no popup can cut it
// short and 'Back' has no flight to finish: it needs nothing from move().
export function bring(place, point) {
  if (!map) return;
  heading = null;
  map.panBy(map.latLngToContainerPoint(place).subtract(point), { animate: false });
}

const moveToView = (centre, zoom) => move(() => {
  if (animated()) map.flyTo(centre, zoom, { duration: SECONDS });
  else map.setView(centre, zoom, { animate: false });
});

const boundsOf = (names) => names.reduce((all, name) => {
  const [south, west, north, east] = countries[name].bounds;
  return all.extend([[south, west], [north, east]]);
}, window.L.latLngBounds([]));

// How much of a country lies in the free part of the map (0 to 1), and how much
// of that part it fills along its longer side. `toPoint` gives the pixel of a
// place, for a view other than the present one.
function visibility(name, toPoint = (place) => map.latLngToContainerPoint(place)) {
  const bounds = boundsOf([name]);
  const edges = covered();
  const size = map.getSize();
  const free = {
    left: edges.left, top: edges.top, right: size.x - edges.right, bottom: size.y - edges.bottom,
  };
  const a = toPoint(bounds.getNorthWest());
  const b = toPoint(bounds.getSouthEast());
  const overlap = (from, to, low, high) => Math.max(0, Math.min(to, high) - Math.max(from, low));
  const [width, height] = [b.x - a.x, b.y - a.y];
  return {
    share: (overlap(a.x, b.x, free.left, free.right) / width)
      * (overlap(a.y, b.y, free.top, free.bottom) / height),
    fill: Math.max(width / (free.right - free.left), height / (free.bottom - free.top)),
  };
}

// Whether a country fills so much of the map that its name would cover its dots.
export const isLarge = (name) => visibility(name).fill >= 0.4;

// Whether the map, zoomed out as far as it goes, can show half of each country.
function canHold(names) {
  const zoom = map.getMinZoom();
  const bounds = boundsOf(names);
  const middle = map.project(bounds.getNorthWest(), zoom)
    .add(map.project(bounds.getSouthEast(), zoom)).divideBy(2);
  const centre = freeCentre(covered());
  return names.every((name) => visibility(
    name,
    (place) => map.project(place, zoom).subtract(middle).add(centre),
  ).share >= 0.5);
}

// The countries to frame: all of them, or as many as fit beside `lead`. A phone
// cannot show two sides of the world at once, and halfway between them it might
// show neither.
function frameable(names, lead) {
  const pairs = names.filter((name) => name !== lead).map((name) => [lead, name]);
  return [names, ...pairs].find(canHold) || [lead];
}

// Go to a country, or to several.
export function goTo(names, lead = names[0]) {
  if (map) moveTo(boundsOf(frameable(names, lead)));
}

// Show a country that has just been chosen. The map stays still when at least
// half of the country is in view and it is large enough to look at.
export function showChosen(name) {
  if (!map) return;
  const { share, fill } = visibility(name);
  if (share < 0.5 || fill < 0.4) goTo([name]);
}

// Show countries side by side, moving only if one of them is mostly out of view.
// The answer is whether they all fit.
export function showTogether(names, lead) {
  if (!map) return true;
  const framed = frameable(names, lead);
  if (framed.some((name) => visibility(name).share < 0.5)) goTo(names, lead);
  return framed.length === names.length;
}

// Go to the countries that remain if none of them can be seen.
export function showRemaining(names, lead) {
  if (map && names.every((name) => visibility(name).share === 0)) goTo(names, lead);
}

// Every country name in view, or on a small screen as many as fit around the
// countries shown.
export function showWorld(shown, lead) {
  if (!map) return;
  const width = map.getSize().x;
  let edges = { ...covered(), right: GAP };
  const beside = covered(true);
  const card = document.querySelector('.focus-card');
  if (card && width - beside.left - beside.right >= NAMES_WIDTH) edges = beside;

  const all = boundsOf(Object.keys(countries));
  const padding = window.L.point(edges.left + edges.right, edges.top + edges.bottom);
  const zoom = Math.max(WORLD_ZOOM, map.getBoundsZoom(all, false, padding));
  const centre = freeCentre(edges);
  let middle;
  if (width - padding.x >= 700) {
    middle = map.project(NAMES_MIDDLE, zoom);
    // Move up, as far as the bar allows, if the legend would hide a name.
    const legend = document.querySelector('.legend').getBoundingClientRect();
    const spots = Object.values(countries).map(({
      lat, lng, side, dy,
    }) => (
      map.project([lat, lng], zoom).subtract(middle).add(centre).add([NAME_REACH[side], dy])));
    const top = Math.min(...spots.map(({ y }) => y)) - NAME_HALF;
    const bottom = Math.max(...spots.filter(({ x }) => x > legend.left).map(({ y }) => y))
      + NAME_HALF + GAP;
    centre.y -= Math.max(0, Math.min(bottom - legend.top, top - edges.top));
  } else {
    middle = map.project(boundsOf(frameable(shown, lead)).getCenter(), zoom);
  }
  const offset = centre.subtract(map.getSize().divideBy(2));
  moveToView(map.unproject(middle.subtract(offset), zoom), zoom);
}

// A view is a function that returns to it.
export function currentView() {
  if (!map || heading) return heading;
  const [centre, zoom] = [map.getCenter(), map.getZoom()];
  return () => moveToView(centre, zoom);
}

// 'Back' and 'Keep' bring a species back with a view of their own, so the map
// need not also move to the species. The server may name it more than once, so
// this holds until the user picks a species.
export const ignoreFocusOn = (species) => { ignored = species; };

// The server names a newly focused species before it sends the species card, and
// at the start perhaps before the map exists.
function showSpecies({ species, bounds }) {
  const [south, west, north, east] = bounds;
  moveToSpecies = species === ignored ? null : () => moveTo([[south, west], [north, east]], {
    withCard: true, maxZoom: SPECIES_ZOOM,
  });
}

// Move to the species once its card is on the page, because on a phone the
// card's height decides how much of the map is left.
function followCard() {
  const output = document.querySelector('#app-detail-card');
  const follow = () => {
    if (!moveToSpecies || !output.querySelector('.focus-card')) return;
    moveToSpecies();
    moveToSpecies = null;
  };
  new MutationObserver(follow).observe(output, { childList: true, subtree: true });
  follow();
}

export function attachCamera(leafletMap, details, shown, lead) {
  map = leafletMap;
  countries = details;
  map.on('dragstart', () => { heading = null; });
  map.on('moveend', () => {
    const zoom = map.getZoom();
    const whole = Number.isInteger(zoom);
    // Something else has ended, such as a zoom with the wheel, and the map flies on.
    if (heading && !whole) return;
    heading = null;
    // A drag that interrupts a flight leaves the zoom between two levels, where
    // the basemap is blurred.
    if (!whole) map.setZoom(Math.round(zoom));
  });
  reservePopupSpace();
  goTo(shown, lead);
  followCard();
  ['pointerdown', 'keydown'].forEach((type) => {
    document.addEventListener(type, () => { settled = true; }, { capture: true, once: true });
  });
}

export const listenForSpecies = () => Shiny.addCustomMessageHandler('species-focused', showSpecies);
