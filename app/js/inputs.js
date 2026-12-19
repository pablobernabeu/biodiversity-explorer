// The Shiny inputs that hold the choice of countries: the 'Country' list, and a
// hidden list for any other countries kept on the map (see app/view/filters.R).
// Only this file reads or writes them. It also reads the 'Focus on a species'
// list, and steps through it for the species card.

const SEPARATOR = ',';
const ids = {};
let max = 1;
let writing = false;
let nonce = 0;

const element = (key) => document.getElementById(ids[key]);

// Called while the page loads, before Shiny reads the lists, so that a shared
// link (?country=Madagascar,Peru) opens on its own countries. Names that are not
// in the list are ignored, and without any valid name the default stays.
export function setUpCountries(options) {
  Object.assign(ids, options);
  max = options.max;
  const known = Array.from(element('country').options, (option) => option.value);
  const wanted = (new URLSearchParams(window.location.search).get('country') || '')
    .split(SEPARATOR)
    .filter((name, i, all) => known.includes(name) && all.indexOf(name) === i)
    .slice(0, max);
  const [lead = element('country').value, ...others] = wanted;
  element('country').value = lead;
  Array.from(element('also').options).forEach((option) => {
    option.selected = others.includes(option.value); // eslint-disable-line no-param-reassign
  });
}

export const maxCountries = () => max;

// The country the list shows, and every country on the map in alphabetical order.
export const leadCountry = () => element('country').value;
export const readCountries = () => (
  [leadCountry(), ...Array.from(element('also').selectedOptions, (option) => option.value)].sort()
);

export const focusedSpecies = () => element('species').value;

// The species before (-1) or after (1) the focused one, in the order of the list.
// The list changes at once when a species is picked, so quick steps go on from
// one another before the server has answered.
export function neighbourSpecies(direction) {
  const { selectize } = element('species');
  const names = Object.values(selectize.options)
    .sort((a, b) => a.$order - b.$order)
    .map((option) => option.value)
    .filter((name) => name !== ''); // 'All species'
  const at = names.indexOf(selectize.getValue());
  return at < 0 ? undefined : names[at + direction];
}

export function writeSpecies(name) {
  element('species').selectize.setValue(name);
}

// Set both lists in one step, so that Shiny sends them together. `species` asks
// the server to bring back a focus that an earlier change of country ended.
export function writeCountries(names, lead, species) {
  writing = true;
  Array.from(element('also').options).forEach((option) => {
    // eslint-disable-next-line no-param-reassign
    option.selected = option.value !== lead && names.includes(option.value);
  });
  $(element('also')).trigger('change');
  if (leadCountry() !== lead) element('country').selectize.setValue(lead);
  if (species) {
    nonce += 1;
    Shiny.setInputValue(ids.refocus, { species, nonce });
  }
  writing = false;
}

// Call `action` with the country that the user picks from the list. Changes made
// by writeCountries(), and events that leave the country as it was, do not count.
export function onListPick(action) {
  const list = element('country');
  let last = leadCountry();
  $(list).on('change', () => {
    const name = leadCountry();
    const picked = !writing && name && name !== last;
    if (name) last = name;
    if (picked) action(name);
  });

  // The list says nothing when the user picks the country that it already holds,
  // though others may be on the map beside it. Shiny has built the list by the
  // time anyone can reach it.
  list.parentElement.addEventListener('focusin', () => {
    const { selectize } = list;
    const select = selectize.onOptionSelect;
    selectize.onOptionSelect = function onOptionSelect(event) {
      const before = leadCountry();
      const option = event.currentTarget;
      const name = option && $(option).attr('data-value');
      select.call(this, event);
      if (name === before && leadCountry() === before) action(name);
    };
  }, { once: true });
}

// Call `action` when the user picks a species or clears it. The server changes the
// list too, but then the keyboard focus is elsewhere.
export function onSpeciesPick(action) {
  const list = element('species');
  $(list).on('change', () => {
    if (list.parentElement.contains(document.activeElement)) action();
  });
}
