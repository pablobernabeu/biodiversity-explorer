// Client-side entry point, bundled by Rhino into app/static/js/app.min.js.
//
// Most of the app is driven from R (Shiny + Leaflet). The browser looks after what
// only it can know or do at once: the choice of countries on the map, where the
// map moves, the panels around it, and the steps from one card to the next. R
// calls the functions exported here as App.<name>(), from the scripts that
// app/main.R and app/view/ place in the page.

import { startBar } from './bar';
import { attachCamera, listenForSpecies } from './camera';
import { startCard } from './card';
import { attachLand } from './land';
import { setUpPanels } from './panels';
import { attachPopups, listenForRecords } from './popups';
import { leadCountry, shownCountries, startSelection } from './selection';
import { startSteps } from './steps';

export { setUpCountries } from './inputs';

let countries = {};
let shapesUrl = '';

// Called at the end of the page. `config` comes from app/view/country_bar.R.
export function start(config) {
  countries = Object.fromEntries(config.countries.map((country) => [country.name, country]));
  shapesUrl = config.shapes;
  startSelection();
  startBar(countries);
  setUpPanels();
  listenForSpecies();
  listenForRecords();
  startCard();
  startSteps();
}

// Called by the map widget as soon as it is on the page.
export function attachMap(map) {
  attachCamera(map, countries, shownCountries(), leadCountry());
  attachPopups(map);
  attachLand(map, countries, shapesUrl);
}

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
