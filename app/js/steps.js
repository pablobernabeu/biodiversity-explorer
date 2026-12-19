// The arrow keys and a sideways swipe step from a card to its neighbour, as the
// card's own buttons do: from a record's popup to the next nearest record, and
// from the species card to the next species in the list.
//
// The keys act on what has the keyboard focus. A card that has been clicked has
// it, and so does the map, after a click on one of its dots. The left and right
// keys would otherwise move the map while a popup is open. A swipe to the left
// goes to the next card, as on a phone's photo gallery.

import { stepSpecies } from './card';
import { isRecordOpen, stepRecord } from './popups';

const KEYS = { ArrowLeft: -1, ArrowRight: 1 };
const SLIP = 10; // pixels a finger may move before a press turns into a swipe
const SWIPE = 50; // pixels a finger must travel sideways for a step
const CARDS = '.leaflet-popup-content-wrapper, .focus-card';

function onKey(event) {
  const direction = KEYS[event.key];
  if (!direction || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
  const active = document.activeElement || document.body;
  const card = document.querySelector('.focus-card');
  const onMap = active === document.body || active.matches('.leaflet-container')
    || active.closest('.leaflet-popup') !== null;
  if (card && card.contains(active)) {
    stepSpecies(direction);
  } else if (onMap && isRecordOpen()) {
    stepRecord(direction);
  } else {
    return;
  }
  // Leaflet would also move the map.
  event.preventDefault();
  event.stopPropagation();
}

// A swipe ends without a click on what lies under the finger, such as a photo.
function swallowNextClick() {
  const swallow = (event) => {
    event.preventDefault();
    event.stopPropagation();
  };
  document.addEventListener('click', swallow, { capture: true, once: true });
  setTimeout(() => document.removeEventListener('click', swallow, { capture: true }), 400);
}

// The card follows the finger sideways, and steps if it goes far enough. A press
// that moves up or down first is left to scroll the card, and a tap to click.
function followSwipes() {
  let swipe = null;

  document.addEventListener('pointerdown', (event) => {
    if (event.pointerType === 'mouse' || swipe || !event.isPrimary) return;
    const card = event.target.closest(CARDS);
    if (!card) return;
    swipe = {
      id: event.pointerId, x: event.clientX, y: event.clientY, card, dx: 0, sideways: false,
    };
  }, true);

  document.addEventListener('pointermove', (event) => {
    if (!swipe || event.pointerId !== swipe.id) return;
    const dx = event.clientX - swipe.x;
    const dy = event.clientY - swipe.y;
    if (!swipe.sideways) {
      if (Math.abs(dy) > SLIP && Math.abs(dy) >= Math.abs(dx)) swipe = null;
      if (!swipe || Math.abs(dx) <= SLIP) return;
      swipe.sideways = true;
      swipe.card.classList.add('swiping');
    }
    swipe.dx = dx;
    // `translate` leaves alone the animation that brings a card in, which uses
    // `transform`.
    swipe.card.style.translate = `${dx}px 0`;
  }, true);

  const end = (event) => {
    if (!swipe || event.pointerId !== swipe.id) return;
    const { card, dx, sideways } = swipe;
    swipe = null;
    if (!sideways) return;
    swallowNextClick();
    card.classList.remove('swiping');
    card.style.translate = '';
    if (event.type !== 'pointerup' || Math.abs(dx) < SWIPE) return;
    const direction = dx < 0 ? 1 : -1;
    if (card.matches('.focus-card')) stepSpecies(direction);
    else stepRecord(direction);
  };
  document.addEventListener('pointerup', end, true);
  document.addEventListener('pointercancel', end, true);
}

export function startSteps() {
  // Before Leaflet, which listens on the page for the keys that move the map.
  window.addEventListener('keydown', onKey, true);
  followSwipes();
}
