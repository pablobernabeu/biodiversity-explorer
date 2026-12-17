// The panels around the map: opening and closing them, and the welcome card.

import { focusBar } from './bar';
import {
  isNarrow, quieten, reservePopupSpace, showWorld,
} from './camera';
import { leadCountry, onChange, shownCountries } from './selection';

const WELCOMED = 'bioxWelcomeDismissed';

const find = (selector) => document.querySelector(selector);

function openControls(open) {
  document.body.classList.toggle('controls-hidden', !open);
  find('.sidebar-toggle').setAttribute('aria-expanded', String(open));
  reservePopupSpace();
  // The panel may have had no size until now, so let Shiny measure it again.
  window.dispatchEvent(new Event('resize'));
}

function closeWelcome() {
  const card = find('#welcome-card');
  if (card.contains(document.activeElement)) focusBar();
  card.hidden = true;
  quieten();
  // Private browsing may refuse storage, and the card then shows again.
  try { localStorage.setItem(WELCOMED, '1'); } catch (error) { /* not stored */ }
}

function welcomed() {
  try { return localStorage.getItem(WELCOMED) !== null; } catch (error) { return false; }
}

// The map's own buttons sit below the country bar on phones.
function followBar() {
  const bar = find('.country-bar');
  new ResizeObserver(() => {
    document.documentElement.style.setProperty('--bar-bottom', `${bar.getBoundingClientRect().bottom}px`);
    reservePopupSpace();
  }).observe(bar);
}

export function setUpPanels() {
  // The controls would cover the whole map on a phone.
  if (isNarrow()) openControls(false);
  find('.sidebar-toggle').addEventListener('click', () => {
    openControls(document.body.classList.contains('controls-hidden'));
  });
  find('.skip-link').addEventListener('click', () => openControls(true));

  const legend = find('.legend');
  find('.legend__toggle').addEventListener('click', (event) => {
    const open = legend.classList.toggle('legend--open');
    event.currentTarget.setAttribute('aria-expanded', String(open));
  });

  find('#welcome-card').hidden = welcomed();
  find('.welcome-card__dismiss').addEventListener('click', closeWelcome);
  find('.welcome-card__world').addEventListener('click', () => {
    closeWelcome();
    showWorld(shownCountries(), leadCountry());
  });
  onChange(closeWelcome);
  followBar();
}
