// Which countries are on the map. Choosing a country, on the map or in the list,
// shows that country alone. The bar then offers to keep the previous countries
// as well, or to go back to them. Nothing here depends on where a choice came
// from, so the map and the list always behave alike.

import * as camera from './camera';
import * as inputs from './inputs';

const HISTORY_LIMIT = 20;

let shown = [];
let lead = '';
let history = [];
let replaced = null; // what the latest choice replaced, while it can be kept
const listeners = [];

const union = (a, b) => Array.from(new Set([...a, ...b])).sort();

export const shownCountries = () => shown;
// The country in the list, which is also the one framed if not all of them fit.
export const leadCountry = () => lead;
export const onChange = (listener) => { listeners.push(listener); };

// The countries that 'Keep' would bring back, and whether there is room for them.
export function keepable() {
  if (!replaced) return { names: [], full: false };
  const together = union(replaced.shown, shown);
  const full = together.length > inputs.maxCountries();
  const adds = together.length > Math.max(shown.length, replaced.shown.length);
  return {
    names: adds && !full ? replaced.shown : [],
    full: full && inputs.maxCountries() > 1,
  };
}

// The countries that 'Back' would return to.
export const previousCountries = () => (history.length ? history[history.length - 1].shown : []);

function remember() {
  const state = {
    shown, lead, species: inputs.focusedSpecies(), restoreView: camera.currentView(),
  };
  history = [...history, state].slice(-HISTORY_LIMIT);
  return state;
}

function apply(names, newLead, species) {
  shown = [...names].sort();
  lead = newLead;
  if (species) camera.ignoreFocusOn(species);
  inputs.writeCountries(shown, lead, species);
  listeners.forEach((listener) => listener());
}

// Show one country alone.
export function choose(name) {
  if (shown.length > 1 || shown[0] !== name) {
    replaced = remember();
    apply([name], name);
  }
  camera.showChosen(name);
}

// Bring back the countries that the latest choice replaced, beside the new one,
// with the species whose focus that choice ended. The answer is whether the map
// can show them all at once.
export function keep() {
  const { names } = keepable();
  if (!names.length) return true;
  const { species } = replaced;
  remember();
  replaced = null;
  // If the list still holds a species, the server has not ended its focus yet.
  if (species) camera.ignoreFocusOn(species);
  apply(union(names, shown), lead, inputs.focusedSpecies() ? '' : species);
  return camera.showTogether(shown, lead);
}

// Take one country off the map. The last one stays.
export function remove(name) {
  if (shown.length < 2) return;
  remember();
  replaced = null;
  const names = shown.filter((other) => other !== name);
  apply(names, names.includes(lead) ? lead : names[0]);
  camera.showRemaining(shown, lead);
}

// Undo the latest change of country.
export function back() {
  if (!history.length) return;
  const state = history[history.length - 1];
  history = history.slice(0, -1);
  replaced = null;
  apply(state.shown, state.lead, state.species);
  if (state.restoreView) state.restoreView();
}

// The user has picked a species or cleared it. The map may move to it again, and
// 'Keep' no longer brings back the one before.
function onSpeciesPicked() {
  camera.ignoreFocusOn(null);
  if (replaced) replaced = { ...replaced, species: '' };
}

// Focus the species before (-1) or after (1) the focused one in the list, as if
// the user had picked it there. The answer is whether there is one.
export function pickNeighbour(direction) {
  const name = inputs.neighbourSpecies(direction);
  if (!name) return false;
  inputs.writeSpecies(name);
  onSpeciesPicked();
  return true;
}

export function startSelection() {
  shown = inputs.readCountries();
  lead = inputs.leadCountry();
  inputs.onListPick(choose);
  inputs.onSpeciesPick(onSpeciesPicked);
}
