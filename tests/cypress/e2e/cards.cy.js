// Stepping from a card to its neighbour: from a record's popup to the next
// nearest record, and from the species card to the next species in the list.

const LONG = { timeout: 30000 }
const INDRI = 'Indri (Indri indri)'

const leaflet = () => cy.window(LONG).should((win) => {
  expect(win.HTMLWidgets && win.HTMLWidgets.find('#app-map-map')).to.exist // eslint-disable-line
}).then((win) => win.HTMLWidgets.find('#app-map-map').getMap())

// Wait until the map has held still for a while.
const settle = () => leaflet().then((map) => new Cypress.Promise((resolve) => {
  let last = ''
  let still = 0
  const timer = setInterval(() => {
    const view = `${map.getCenter()} ${map.getZoom()}`
    still = view === last ? still + 1 : 0
    last = view
    if (still >= 10 && Number.isInteger(map.getZoom())) {
      clearInterval(timer)
      resolve()
    }
  }, 100)
}))

const visit = (search = '') => {
  cy.visit(`/${search}`, {
    onBeforeLoad: (win) => win.localStorage.setItem('bioxWelcomeDismissed', '1'),
  })
  cy.get('path.leaflet-interactive', LONG).should('exist')
  settle()
}

// Open the popup of a dot towards the middle of the map, clear of the panels.
const openRecord = () => leaflet().then((map) => {
  const { x, y } = map.getSize()
  let best = null
  map.eachLayer((layer) => {
    if (!layer.getPopup || !layer.getPopup() || !layer.getRadius) return
    const point = map.latLngToContainerPoint(layer.getLatLng())
    const distance = Math.hypot(point.x - x * 0.6, point.y - y * 0.6)
    if (!best || distance < best.distance) best = { layer, distance }
  })
  best.layer.fire('click', { latlng: best.layer.getLatLng() })
  cy.get('.leaflet-popup .bio-popup', LONG)
  settle()
})

const step = (direction) => cy.get(`.leaflet-popup .record-pager__step[data-step="${direction}"]`)

// Whether an element can be pressed where it shows, with nothing lying over it.
const pressable = ($element) => {
  const { left, top, width, height } = $element[0].getBoundingClientRect()
  const there = $element[0].ownerDocument.elementFromPoint(left + width / 2, top + height / 2)
  expect($element[0].contains(there)).to.equal(true)
}

// Where an element is on the screen, rounded to whole pixels.
const placeOf = ($element) => {
  const { left, top } = $element[0].getBoundingClientRect()
  return [Math.round(left), Math.round(top)]
}

// A key, sent to whatever holds the keyboard focus.
const press = (key) => cy.window().then((win) => {
  const target = win.document.activeElement || win.document.body
  target.dispatchEvent(new win.KeyboardEvent('keydown', { key, bubbles: true, cancelable: true }))
})

// A finger that slides sideways across an element.
const swipe = ($element, dx) => cy.window().then((win) => {
  const { left, top, width, height } = $element[0].getBoundingClientRect()
  const [x, y] = [left + width / 2, top + height / 2]
  const target = win.document.elementFromPoint(x, y)
  const send = (type, clientX) => target.dispatchEvent(new win.PointerEvent(type, {
    bubbles: true, cancelable: true, pointerId: 7, pointerType: 'touch', isPrimary: true, clientX, clientY: y,
  }))
  send('pointerdown', x)
  for (let i = 1; i <= 5; i += 1) send('pointermove', x + (dx * i) / 5)
  send('pointerup', x + dx)
})

describe('Stepping between cards', () => {
  beforeEach(() => {
    cy.viewport(1440, 900)
  })

  it('steps through the records nearest the one opened, and keeps the popup still', () => {
    visit('?country=Madagascar')
    openRecord()
    cy.get('.leaflet-popup .record-pager__count').invoke('text').should('match', /^1 of [\d,]+, nearest first$/)
    step('prev').should('be.disabled')

    leaflet().then((map) => {
      const first = map._popup.getLatLng() // eslint-disable-line no-underscore-dangle
      const distances = []
      const note = () => distances.push(map.distance(first, map._popup.getLatLng())) // eslint-disable-line no-underscore-dangle

      step('next').then(placeOf).then((place) => {
        step('next').click()
        cy.get('.leaflet-popup .record-pager__count').invoke('text').should('match', /^2 of /)
        cy.get('.leaflet-popup .bio-popup', LONG)
        // The card and its buttons stay where they were. The map moved under them.
        step('next').then(placeOf).should('deep.equal', place)
        cy.wrap(null).then(note)

        // The arrow keys step too, and do not move the map as well.
        press('ArrowRight')
        cy.get('.leaflet-popup .record-pager__count').invoke('text').should('match', /^3 of /)
        step('next').then(placeOf).should('deep.equal', place)
        cy.wrap(null).then(note)
        press('ArrowRight')
        cy.get('.leaflet-popup .record-pager__count').invoke('text').should('match', /^4 of /)
        cy.wrap(null).then(note)
        press('ArrowLeft')
        cy.get('.leaflet-popup .record-pager__count').invoke('text').should('match', /^3 of /)
        step('next').then(placeOf).should('deep.equal', place)
      })

      // Each record is at least as far from the first as the one before it.
      cy.wrap(distances).should((list) => {
        expect(list).to.have.length(3)
        expect([...list].sort((a, b) => a - b)).to.deep.equal(list)
      })
    })

    // A record opened with a click starts the order again.
    cy.get('.leaflet-popup-close-button').click()
    cy.get('.leaflet-popup').should('not.exist')
    openRecord()
    cy.get('.leaflet-popup .record-pager__count', LONG).invoke('text').should('match', /^1 of /)
  })

  it('steps through the focused species alone', () => {
    visit(`?country=Madagascar&species=${encodeURIComponent(INDRI)}`)
    cy.get('.focus-card', LONG)
    settle()
    leaflet().then((map) => {
      let dots = 0
      map.eachLayer((layer) => {
        if (layer.getPopup && layer.getPopup() && /bio-focus-dot/.test(layer.options.className || '')) dots += 1
      })
      const dot = Object.values(map._layers).find((layer) => ( // eslint-disable-line no-underscore-dangle
        layer.getPopup && layer.getPopup() && /bio-focus-dot/.test(layer.options.className || '')))
      dot.fire('click', { latlng: dot.getLatLng() })
      cy.get('.leaflet-popup .record-pager__count', LONG)
        .should('have.text', `1 of ${dots.toLocaleString('en-GB')}, nearest first`)
    })
  })

  it('steps through the species list from the card', () => {
    visit(`?country=Madagascar&species=${encodeURIComponent(INDRI)}`)
    cy.get('.focus-card .card-pager__count', LONG).invoke('text').then((text) => {
      const [, at, of] = text.match(/^(\d+) of (\d+) species$/).map(Number)
      cy.get('.card-pager__step[data-step="next"]').then(placeOf).then((place) => {
        cy.get('.card-pager__step[data-step="next"]').click()
        cy.contains('.focus-card .card-pager__count', `${at + 1} of ${of} species`, LONG)
        cy.location('search').should('not.contain', 'Indri')
        cy.get('.card-pager__step[data-step="next"]').then(placeOf).should('deep.equal', place)
        // The keyboard focus stays on the button, so the arrow keys go on.
        cy.focused().should('have.attr', 'data-step', 'next')
        press('ArrowLeft')
        cy.contains('.focus-card .card-pager__count', `${at} of ${of} species`, LONG)
        cy.contains('.focus-card__common', 'Indri')
        cy.location('search').should('contain', 'species=Indri')
      })
    })
  })

  it('takes a swipe on a phone', () => {
    cy.viewport(390, 844)
    visit(`?country=Madagascar&species=${encodeURIComponent(INDRI)}`)
    cy.get('.focus-card .card-pager__count', LONG).invoke('text').then((text) => {
      const [, at, of] = text.match(/^(\d+) of (\d+) species$/).map(Number)
      // Up and down is left to scrolling, and a short slide springs back.
      cy.get('.focus-card').then(($card) => swipe($card, -20))
      cy.wait(300)
      cy.contains('.focus-card .card-pager__count', `${at} of ${of} species`)
      cy.get('.focus-card').then(($card) => swipe($card, -120))
      cy.contains('.focus-card .card-pager__count', `${at + 1} of ${of} species`, LONG)
      cy.get('.focus-card').then(($card) => swipe($card, 120))
      cy.contains('.focus-card .card-pager__count', `${at} of ${of} species`, LONG)
    })

    // The same on a record's popup.
    cy.get('#app-filters-species').then(($list) => $list[0].selectize.setValue(''))
    cy.get('.focus-card').should('not.exist')
    settle()
    openRecord()
    cy.get('.leaflet-popup .record-pager__count').invoke('text').should('match', /^1 of /)
    // The map's own buttons leave the popup's close button free.
    cy.get('.leaflet-popup-close-button').should(pressable)
    cy.get('.leaflet-popup-content-wrapper').then(($card) => swipe($card, -120))
    cy.get('.leaflet-popup .record-pager__count').invoke('text').should('match', /^2 of /)
    // No country was chosen on the way.
    cy.location('search').should('contain', 'country=Madagascar')
  })

  it('gives a popup the whole map on a phone, and the species card back after', () => {
    cy.viewport(390, 844)
    visit(`?country=Madagascar&species=${encodeURIComponent(INDRI)}`)
    // The map's own buttons sit below the card.
    cy.get('.focus-card', LONG).should('be.visible').then(($card) => {
      cy.get('.leaflet-control-zoom, .leaflet-control-layers').each(($control) => {
        expect($control[0].getBoundingClientRect().top)
          .to.be.at.least($card[0].getBoundingClientRect().bottom)
      })
    })
    openRecord()
    cy.get('.focus-card').should('not.be.visible')
    cy.get('.leaflet-popup-close-button').should(pressable)
    cy.get('.leaflet-popup .record-pager__step[data-step="next"]').should(pressable).click()
    cy.get('.leaflet-popup .record-pager__count').invoke('text').should('match', /^2 of /)
    cy.get('.focus-card').should('not.be.visible')
    cy.get('.leaflet-popup-close-button').click()
    cy.get('.focus-card').should('be.visible')
    cy.get('.focus-card .card-pager__step[data-step="next"]').should(pressable)
  })

  it('keeps a popup clear of the species card on a wide screen', () => {
    visit(`?country=Madagascar&species=${encodeURIComponent(INDRI)}`)
    cy.get('.focus-card', LONG).then(($card) => leaflet().then((map) => {
      const card = $card[0].getBoundingClientRect()
      const dot = Object.values(map._layers).find((layer) => ( // eslint-disable-line no-underscore-dangle
        layer.getPopup && layer.getPopup() && /bio-focus-dot/.test(layer.options.className || '')))
      // A dot just left of the card, whose popup would reach under it.
      const point = map.latLngToContainerPoint(dot.getLatLng())
      map.panBy([point.x - (card.left - 80), point.y - 500], { animate: false })
      dot.fire('click', { latlng: dot.getLatLng() })
      cy.get('.leaflet-popup .bio-popup', LONG)
      settle()
      cy.get('.leaflet-popup').should(($popup) => {
        expect($popup[0].getBoundingClientRect().right).to.be.at.most(card.left)
      })
      cy.get('.leaflet-popup-close-button').should(pressable)
      step('next').should(pressable)
    }))
  })
})

describe('Panels around the map', () => {
  // Connect Cloud's Free plan adds a badge like this one to the bottom-right
  // corner, with its parts closed to the page.
  const addBadge = () => cy.document().then((doc) => {
    const badge = doc.createElement('posit-connect-cloud-badge')
    badge.setAttribute('style', 'all: initial; display: contents')
    badge.attachShadow({ mode: 'closed' }).innerHTML = '<div style="position: fixed; '
      + 'right: 8px; bottom: 10px; width: 250px; height: 82px; z-index: 2147483647; '
      + 'background: #111"></div>'
    doc.body.appendChild(badge)
  })
  const badgeTop = (win) => win.innerHeight - 10 - 82

  it('puts the welcome card away when a record opens', () => {
    cy.viewport(390, 844)
    cy.visit('/?country=Madagascar')
    cy.get('path.leaflet-interactive', LONG).should('exist')
    settle()
    cy.get('#welcome-card').should('be.visible')
    openRecord()
    cy.get('#welcome-card').should('not.be.visible')
    cy.get('.leaflet-popup-close-button').should(pressable)
  })

  it('keeps the colour key clear of the host badge on a laptop', () => {
    visit('?country=Peru')
    addBadge()
    cy.window().then((win) => {
      cy.get('.legend').should(($legend) => {
        expect($legend[0].getBoundingClientRect().bottom).to.be.at.most(badgeTop(win))
      })
    })
  })

  it('keeps the colour key clear of the host badge on a phone, until it goes', () => {
    cy.viewport(390, 844)
    visit('?country=Peru')
    const key = () => cy.contains('button', 'Colour key')
    let bottom
    key().then(($key) => { bottom = $key[0].getBoundingClientRect().bottom })
    addBadge()
    key().should(pressable).click()
    cy.get('.legend__close').should(pressable).click()
    cy.document().then((doc) => doc.querySelector('posit-connect-cloud-badge').remove())
    key().should(($key) => {
      expect($key[0].getBoundingClientRect().bottom).to.be.closeTo(bottom, 1)
    })
  })
})
