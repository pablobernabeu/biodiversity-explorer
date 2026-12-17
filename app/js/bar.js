// Draws the buttons of the country bar above the map (see
// app/view/country_bar.R). They are ordinary buttons, so everything that the map
// offers can also be done with a keyboard or a screen reader.

import { maxCountries } from './inputs';
import { goTo, quieten, showWorld } from './camera';
import * as selection from './selection';

const NUMBERS = { 2: 'Two', 3: 'Three', 4: 'Four' };

let details = {};
let passing = false; // whether the note goes at the next click

const find = (selector) => document.querySelector(selector);

// 'Brazil, Madagascar and the Philippines'
function inWords(names) {
  const phrases = names.map((name) => details[name].phrase);
  if (phrases.length < 2) return phrases.join('');
  return `${phrases.slice(0, -1).join(', ')} and ${phrases[phrases.length - 1]}`;
}

// A line under the buttons, for what they cannot say.
function setNote(text) {
  const note = find('.country-bar__note');
  note.textContent = text;
  note.classList.toggle('glass', text !== '');
  note.classList.remove('country-bar__note--passing');
  passing = false;
}

// A note that goes at the next click anywhere. It floats over the map, so that
// nothing moves from under the pointer when it goes.
export function setPassingNote(text) {
  setNote(text);
  find('.country-bar__note').classList.add('country-bar__note--passing');
  passing = true;
}

// For when the button that held the keyboard focus goes away.
export const focusBar = () => find('.country-bar__buttons button').focus({ preventScroll: true });

function button(key, text, className, action, label) {
  const element = document.createElement('button');
  element.type = 'button';
  element.dataset.key = key;
  element.className = className;
  element.textContent = text;
  if (label) element.setAttribute('aria-label', label);
  // The second click of a double click may fall on a button that has just come
  // under the pointer.
  element.addEventListener('click', (event) => { if (event.detail < 2) action(); });
  return element;
}

function countryChip(name, removable) {
  const chip = document.createElement('div');
  chip.className = 'country-chip';
  const { phrase } = details[name];
  chip.append(button(`go-${name}`, name, 'country-chip__name', () => goTo([name]), `Go to ${phrase}`));
  if (removable) {
    chip.append(button(`remove-${name}`, '×', 'country-chip__remove', () => selection.remove(name), `Remove ${phrase} from the map`));
  }
  return chip;
}

// The new chips may then be the only sign that 'Keep' has worked, so the note says why.
function keepTogether() {
  const allFit = selection.keep();
  if (!allFit) setPassingNote('Too far apart to show together here. Press a name to go there.');
}

function draw() {
  const shown = selection.shownCountries();
  const { names: keep, full } = selection.keepable();
  const back = selection.previousCountries();

  const buttons = shown.map((name) => countryChip(name, shown.length > 1));
  if (keep.length) {
    buttons.push(button('keep', `Keep ${inWords(keep)} too`, 'bar-button bar-button--main', keepTogether));
  }
  if (back.length) {
    const text = `Back to ${inWords(back)}`;
    const element = button('back', 'Back', 'bar-button', selection.back, text);
    const where = document.createElement('span');
    where.className = 'bar-button__where'; // phones have no room for it
    where.textContent = text.slice('Back'.length);
    element.append(where);
    buttons.push(element);
  }
  const world = button('world', 'World map', 'bar-button', () => showWorld(shown, selection.leadCountry()));
  world.title = `Zoom out to see all ${Object.keys(details).length} countries`;
  buttons.push(world);

  // A button that has just been pressed may be gone. Keyboard users then go on
  // from the first country.
  const bar = find('.country-bar__buttons');
  const focused = bar.contains(document.activeElement) ? document.activeElement.dataset.key : null;
  bar.replaceChildren(...buttons);
  if (focused) {
    const same = buttons.find((element) => element.dataset.key === focused);
    (same || bar.querySelector('button')).focus();
  }

  setNote(full ? `${NUMBERS[maxCountries()] || maxCountries()} countries is the most at once.` : '');
  // A short window has room only for the first of these.
  const hint = find('.country-hint');
  const several = shown.length > 1;
  hint.textContent = several
    ? `On the map: ${inWords(shown)}.`
    : 'You can also click a country on the map.';
  hint.classList.toggle('hint--optional', !several);
}

export function startBar(countries) {
  details = countries;
  draw();
  selection.onChange(draw);
  document.addEventListener('click', () => { if (passing) setNote(''); }, true);

  // A button in a message has the server put things right. The message has then
  // done its work, so it goes without waiting for the answer.
  find('.country-bar__status').addEventListener('click', (event) => {
    if (!event.target.closest('button')) return;
    const message = event.target.closest('.country-bar__message');
    message.hidden = true;
    quieten();
    focusBar();
  });
}
