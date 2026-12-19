// Photos of dead animals. Each sits under a screen (see app/view/photo.R) until
// the user clicks to see it, and only then does the image load. A box under each
// one shows them all: those on the page, and those in every popup and card that
// opens later, until the box is cleared, which covers them all again. The
// browser keeps the choice for later visits.

const SHOWN = 'bioxDeadPhotosShown';

let showAll = false;
let watcher = null;

const partsOf = (screen) => ({
  link: screen.querySelector('a'),
  button: screen.querySelector('.photo-screen__button'),
  box: screen.querySelector('.photo-screen__allow'),
});

function show(screen) {
  const { link, button, box } = partsOf(screen);
  const image = link.querySelector('img');
  if (!image.hasAttribute('src')) image.src = image.dataset.src;
  link.hidden = false;
  button.hidden = true;
  box.checked = showAll;
}

function cover(screen) {
  const { link, button, box } = partsOf(screen);
  link.hidden = true;
  button.hidden = false;
  box.checked = false;
}

function screensIn(node) {
  if (node.nodeType !== Node.ELEMENT_NODE) return [];
  return node.matches('.photo-screen') ? [node] : node.querySelectorAll('.photo-screen');
}

function showIn(node) {
  screensIn(node).forEach(show);
}

// Popups and cards come and go. While every photo is shown, each new one is
// uncovered as it arrives, before the browser draws it.
function watch() {
  if (showAll && !watcher) {
    watcher = new MutationObserver((changes) => changes.forEach(
      ({ addedNodes }) => addedNodes.forEach(showIn),
    ));
    watcher.observe(document.body, { childList: true, subtree: true });
  } else if (!showAll && watcher) {
    watcher.disconnect();
    watcher = null;
  }
}

function choose(all) {
  showAll = all;
  // Private browsing may refuse storage, and the choice then lasts for this visit.
  try {
    if (all) localStorage.setItem(SHOWN, '1');
    else localStorage.removeItem(SHOWN);
  } catch (error) { /* not stored */ }
  screensIn(document.body).forEach(all ? show : cover);
  watch();
}

export function startPhotos() {
  try { showAll = localStorage.getItem(SHOWN) !== null; } catch (error) { showAll = false; }
  if (showAll) showIn(document.body);
  watch();
  // One listener on the document serves every popup and card. Focus moves to
  // the photo, because the button that held it is gone.
  document.addEventListener('click', (event) => {
    const button = event.target.closest('.photo-screen__button');
    if (!button) return;
    const screen = button.closest('.photo-screen');
    show(screen);
    screen.querySelector('a').focus({ preventScroll: true });
  });
  document.addEventListener('change', (event) => {
    if (event.target.matches('.photo-screen__allow')) choose(event.target.checked);
  });
}
