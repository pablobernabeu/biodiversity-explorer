// The panels around the map: opening and closing them, and the welcome card.

import { focusBar } from './bar';
import {
  isNarrow, quieten, reservePopupSpace, showWorld,
} from './camera';
import { leadCountry, onChange, shownCountries } from './selection';

const WELCOMED = 'bioxWelcomeDismissed';

const find = (selector) => document.querySelector(selector);

// The bottom of a panel in the overlay, from the layout, so that a panel that is
// still sliding in counts where it will stop.
function bottomOf(panel) {
  const overlay = panel.offsetParent;
  return overlay.getBoundingClientRect().top + overlay.clientTop - overlay.scrollTop
    + panel.offsetTop + panel.offsetHeight;
}

// The map's own buttons sit below the country bar on phones, and below the
// species card while it shows (see main.scss).
function placeButtons() {
  const root = document.documentElement.style;
  root.setProperty('--bar-bottom', `${find('.country-bar').getBoundingClientRect().bottom}px`);
  const card = find('#app-detail-card .focus-card');
  // A card that has stepped aside for a record's popup has no parent to lay it out.
  if (card && card.offsetParent) root.setProperty('--card-bottom', `${bottomOf(card)}px`);
  else root.removeProperty('--card-bottom');
  reservePopupSpace();
}

function openControls(open) {
  document.body.classList.toggle('controls-hidden', !open);
  find('.sidebar-toggle').setAttribute('aria-expanded', String(open));
  // On a phone the species card moves with the controls, and keeps its size.
  placeButtons();
  // The panel may have had no size until now, so let Shiny measure it again.
  window.dispatchEvent(new Event('resize'));
}

// The welcome card goes once the visitor starts exploring: with a change of
// country, a record's popup (popups.js), or on a phone, the controls or the key.
export function closeWelcome() {
  const card = find('#welcome-card');
  if (card.hidden) return;
  if (card.contains(document.activeElement)) focusBar();
  card.hidden = true;
  quieten();
  // Private browsing may refuse storage, and the card then shows again.
  try { localStorage.setItem(WELCOMED, '1'); } catch (error) { /* not stored */ }
}

function welcomed() {
  try { return localStorage.getItem(WELCOMED) !== null; } catch (error) { return false; }
}

function followPanels() {
  const sizes = new ResizeObserver(placeButtons);
  sizes.observe(find('.country-bar'));
  // Shiny replaces the card with each species.
  const output = find('#app-detail-card');
  let card = null;
  const watchCard = () => {
    const next = output.querySelector('.focus-card');
    if (next === card) return;
    if (card) sizes.unobserve(card);
    if (next) sizes.observe(next);
    else placeButtons();
    card = next;
  };
  new MutationObserver(watchCard).observe(output, { childList: true, subtree: true });
  watchCard();
}

// Content on Connect Cloud's Free plan carries the host's badge in the
// bottom-right corner, over the colour key, until a visitor dismisses it. The
// badge's parts are closed to the page, so the page finds its edges by asking
// which element lies under a few points, and lifts the key clear of it.
const BADGE = 'posit-connect-cloud-badge';
const STEP = 2;

function badgeEdges() {
  const badge = find(BADGE);
  if (!badge) return null;
  const at = (x, y) => document.elementFromPoint(x, y) === badge;
  const x = window.innerWidth - 40;
  const y = window.innerHeight - 30;
  if (!at(x, y)) return null;
  let top = y;
  while (top > STEP && at(x, top - STEP)) top -= STEP;
  let left = x;
  while (left > STEP && at(left - STEP, y)) left -= STEP;
  return { top, left };
}

function clearBadge() {
  const legend = find('.legend');
  legend.style.removeProperty('--badge-lift');
  const badge = badgeEdges();
  if (!badge) return;
  const box = legend.getBoundingClientRect();
  const lift = box.bottom - badge.top + 8;
  if (box.right > badge.left && lift > 0) {
    legend.style.setProperty('--badge-lift', `${Math.ceil(lift)}px`);
  }
}

function followBadge() {
  // The badge draws itself, and slides away when dismissed, a moment after
  // each change, so look again a little later too.
  const soon = () => [0, 300, 1200].forEach((wait) => setTimeout(clearBadge, wait));
  let badge = null;
  const watch = () => {
    const next = find(BADGE);
    if (next !== badge && next) next.addEventListener('click', soon);
    badge = next;
    soon();
  };
  new MutationObserver(watch).observe(document.body, { childList: true });
  new ResizeObserver(clearBadge).observe(find('.legend'));
  window.addEventListener('resize', clearBadge);
  watch();
}

// On phones the colour key folds under a button. Once open, it closes with its
// own close button, with Escape, or with a press anywhere else. A press on the
// map then only closes it, as a press that closes a popup does (see land.js),
// so that it cannot also switch the country.
function setUpLegend() {
  const legend = find('.legend');
  const toggle = find('.legend__toggle');
  const isOpen = () => legend.classList.contains('legend--open')
    && getComputedStyle(toggle).display !== 'none';
  const show = (open) => {
    legend.classList.toggle('legend--open', open);
    toggle.setAttribute('aria-expanded', String(open));
    if (open && isNarrow()) closeWelcome();
  };
  const close = () => {
    const inside = legend.contains(document.activeElement);
    show(false);
    if (inside) toggle.focus();
  };
  toggle.addEventListener('click', () => show(!legend.classList.contains('legend--open')));
  find('.legend__close').addEventListener('click', close);
  document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && isOpen()) close();
  });
  document.addEventListener('click', (event) => {
    if (!isOpen() || legend.contains(event.target)) return;
    show(false);
    const onMap = event.target.closest('.leaflet-container')
      && !event.target.closest('.leaflet-control, .leaflet-popup');
    if (onMap) {
      event.stopPropagation();
      event.preventDefault();
    }
  }, true);
}

export function setUpPanels() {
  // The controls would cover the whole map on a phone.
  if (isNarrow()) openControls(false);
  find('.sidebar-toggle').addEventListener('click', () => {
    const open = document.body.classList.contains('controls-hidden');
    openControls(open);
    // On a phone the welcome card would lie over the controls, and says what
    // they do.
    if (open && isNarrow()) closeWelcome();
  });
  find('.skip-link').addEventListener('click', () => openControls(true));
  setUpLegend();

  find('#welcome-card').hidden = welcomed();
  find('.welcome-card__dismiss').addEventListener('click', closeWelcome);
  find('.welcome-card__world').addEventListener('click', () => {
    closeWelcome();
    showWorld(shownCountries(), leadCountry());
  });
  onChange(closeWelcome);
  followPanels();
  followBadge();
}
