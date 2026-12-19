// Steps from the species card to the species before or after it in the 'Focus on
// a species' list (see species_pager() in app/view/detail.R). A step is a pick in
// that list, and the server then sends the new card in place of the old one.

import { pickNeighbour } from './selection';

const WAIT = 4000; // milliseconds to wait for the new card before giving up on it
const DIRECTIONS = { prev: -1, next: 1 };

let arriving = null; // the step that the next card answers

const currentCard = () => document.querySelector('#app-detail-card .focus-card');

// The answer is whether there was a species to step to.
export function stepSpecies(direction) {
  const card = currentCard();
  if (!card || !pickNeighbour(direction)) return false;
  const active = document.activeElement;
  arriving = {
    direction,
    // Where the keyboard focus was, to put it in the same place on the new card.
    focus: card.contains(active) && (active.dataset.step || 'card'),
    until: Date.now() + WAIT,
  };
  card.classList.add('focus-card--leaving');
  setTimeout(() => card.classList.remove('focus-card--leaving'), WAIT);
  return true;
}

// The new card comes in from the side that the step went to.
function arrive(card) {
  const step = arriving;
  arriving = null;
  if (!step || Date.now() > step.until) return;
  card.classList.add(step.direction > 0 ? 'focus-card--from-next' : 'focus-card--from-prev');
  if (!step.focus) return;
  const button = (name) => card.querySelector(`.card-pager__step[data-step="${name}"]:not(:disabled)`);
  const target = step.focus === 'card'
    ? card
    : button(step.focus) || button(step.focus === 'next' ? 'prev' : 'next') || card;
  target.focus({ preventScroll: true });
}

export function startCard() {
  const output = document.querySelector('#app-detail-card');
  let last = currentCard();
  new MutationObserver(() => {
    const card = currentCard();
    if (card && card !== last) arrive(card);
    if (!card) arriving = null;
    last = card;
  }).observe(output, { childList: true, subtree: true });

  output.addEventListener('click', (event) => {
    const button = event.target.closest('.card-pager__step');
    if (button) stepSpecies(DIRECTIONS[button.dataset.step]);
  });
}
