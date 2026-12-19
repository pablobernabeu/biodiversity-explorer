// Choosing countries on the map, in the list and through a link.

const COUNTRY = '#app-filters-country'
const SPECIES = '#app-filters-species'
const LONG = { timeout: 30000 }

const leaflet = () => cy.window(LONG).should((win) => {
  expect(win.HTMLWidgets && win.HTMLWidgets.find('#app-map-map')).to.exist // eslint-disable-line
}).then((win) => win.HTMLWidgets.find('#app-map-map').getMap())

// Wait until the map has held still for a while, because a press on a moving map
// only stops it.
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

// Act on the place that the map shows at a latitude and longitude.
const at = (lat, lng, action) => {
  settle()
  leaflet().then((map) => {
    const { x, y } = map.latLngToContainerPoint([lat, lng])
    cy.get('.leaflet-container')[action](x, y)
  })
}

// Press, move or release at a place on the screen. Like a real mouse, this sends a
// pointer event and a mouse event to whatever lies there. The pause lets Leaflet
// draw the map between two steps of a drag.
const mouse = (step, x, y) => {
  cy.window().then((win) => {
    const target = win.document.elementFromPoint(x, y)
    const details = {
      bubbles: true, cancelable: true, view: win, clientX: x, clientY: y, button: 0, buttons: 1,
    }
    target.dispatchEvent(new win.PointerEvent(`pointer${step}`, { ...details, pointerId: 1, pointerType: 'mouse' }))
    target.dispatchEvent(new win.MouseEvent(`mouse${step}`, details))
  })
  cy.wait(150)
}

// Press and release at a place on the screen, whatever lies there by then.
const pressAt = ($element) => {
  const { left, top, width, height } = $element[0].getBoundingClientRect()
  const [x, y] = [left + width / 2, top + height / 2]
  mouse('down', x, y)
  mouse('up', x, y)
  cy.window().then((win) => win.document.elementFromPoint(x, y).dispatchEvent(
    new win.MouseEvent('click', {
      bubbles: true, cancelable: true, view: win, clientX: x, clientY: y, detail: 1,
    }),
  ))
}

// How many of a country's dots the panels leave in view.
const dotsInView = (bounds) => leaflet().then((map) => {
  const doc = map.getContainer().ownerDocument
  const panels = [...doc.querySelectorAll('.sidebar, .legend, .focus-card')]
    .map((panel) => panel.getBoundingClientRect())
  let count = 0
  map.eachLayer((layer) => {
    if (!layer.getRadius || !bounds.contains(layer.getLatLng())) return
    const { x, y } = map.latLngToContainerPoint(layer.getLatLng())
    const hidden = panels.some(({ left, right, top, bottom }) => (
      x > left && x < right && y > top && y < bottom))
    const { x: width, y: height } = map.getSize()
    if (!hidden && x > 0 && y > 0 && x < width && y < height) count += 1
  })
  return count
})

const visit = (search = '') => {
  cy.visit(`/${search}`, {
    onBeforeLoad: (win) => win.localStorage.setItem('bioxWelcomeDismissed', '1'),
  })
  cy.get('path.leaflet-interactive', LONG).should('exist')
}

const bar = (text) => cy.contains('.country-bar button', text)
// The list holds a country already, and Backspace makes room for a search.
const pick = (country) => {
  cy.get(`${COUNTRY}-selectized`).click().type(`{backspace}${country}{enter}`)
}
const name = (country) => cy.contains('.country-name', new RegExp(`^${country}$`))
const shows = (...countries) => {
  cy.get('.country-chip__name', LONG)
    .should(($chips) => {
      expect([...$chips].map((chip) => chip.textContent)).to.deep.equal(countries)
    })
  cy.location('search', LONG).should('contain', `country=${countries.map(encodeURIComponent).join('%2C')}`)
  cy.get('.country-bar__status', LONG).should(($status) => {
    countries.forEach((country) => expect($status.text()).to.contain(country))
  })
}

describe('Choosing countries', () => {
  beforeEach(() => {
    cy.viewport(1440, 900)
  })

  it('switches country by a click on its name, and back', () => {
    visit()
    shows('Madagascar')
    bar('Back').should('not.exist')
    bar('World map').click()
    settle()
    name('Peru').click()
    shows('Peru')
    cy.get(COUNTRY).should('have.value', 'Peru')
    bar('Back to Madagascar').click()
    shows('Madagascar')
    cy.get(COUNTRY).should('have.value', 'Madagascar')
    bar('Back').should('not.exist')
    bar('Keep').should('not.exist')
    // The view is the one from before: the whole world.
    settle()
    leaflet().then((map) => expect(map.getZoom()).to.equal(2))
  })

  it('switches country by a click on its land, and not on the sea or elsewhere', () => {
    visit()
    bar('World map').click()
    at(48, 2, 'click') // France
    cy.contains('.country-bar__note', 'Nothing to show there')
    at(0, -30, 'click') // the Atlantic
    shows('Madagascar')
    at(-8, -56, 'click') // Brazil
    shows('Brazil')
    at(-6, -52, 'click') // Brazil again, already shown and without dots there
    shows('Brazil')
    cy.get('.leaflet-popup').should('not.exist')
  })

  it('keeps countries beside one another, up to three', () => {
    visit()
    bar('World map').click()
    settle()
    name('Peru').click()
    bar('Keep Madagascar too').click()
    shows('Madagascar', 'Peru')
    cy.get('.stat-table tbody tr').should('have.length', 2)
    cy.contains('.country-hint', 'On the map: Madagascar and Peru.')

    pick('India')
    shows('India')
    bar('Keep Madagascar and Peru too').click()
    shows('India', 'Madagascar', 'Peru')

    // A fourth replaces them, says why, and can be undone.
    pick('China')
    shows('China')
    bar('Keep').should('not.exist')
    cy.contains('.country-bar__note', 'Three countries is the most at once.')
    bar('Back to India, Madagascar and Peru').click()
    shows('India', 'Madagascar', 'Peru')

    cy.get('[aria-label="Remove India from the map"]').click()
    shows('Madagascar', 'Peru')
    cy.get('[aria-label="Remove Peru from the map"]').click()
    shows('Madagascar')
    cy.get('.country-chip__remove').should('not.exist')
  })

  it('opens a link to several countries, with its species in focus', () => {
    visit('?country=Peru,Madagascar,Atlantis&groups=Mammals&species=Indri%20(Indri%20indri)')
    shows('Madagascar', 'Peru')
    cy.get('.focus-card', LONG).should('contain', 'Indri').and('contain', 'in Madagascar')
    cy.location('search').should('contain', 'species=Indri').and('contain', 'groups=Mammals')
    cy.get(SPECIES).should('have.value', 'Indri (Indri indri)')
  })

  it('drags and double-clicks without choosing a country', () => {
    visit()
    bar('World map').click()
    settle()
    // A drag that starts on a name moves the map.
    leaflet().then((map) => cy.wrap(map.getCenter().lng).as('before'))
    name('DR Congo').then(($button) => {
      const { left, top } = $button[0].getBoundingClientRect()
      const [x, y] = [left + 15, top + 12]
      mouse('down', x, y)
      mouse('move', x - 60, y)
      mouse('move', x - 140, y)
      mouse('up', x - 140, y)
      // The name has moved along with the pointer, so the browser ends with a click.
      cy.wrap($button).trigger('click', { clientX: x - 140, clientY: y, detail: 1, force: true })
    })
    settle()
    cy.get('@before').then((before) => {
      leaflet().then((map) => expect(map.getCenter().lng).to.be.greaterThan(before + 20))
    })
    shows('Madagascar')

    // On the sea a double click zooms, as on any map. On a country it chooses it
    // once, and adds no zoom of its own.
    at(-40, -20, 'dblclick')
    settle()
    leaflet().then((map) => expect(map.getZoom()).to.equal(3))
    shows('Madagascar')
    bar('World map').click()
    at(-25, 134, 'dblclick')
    shows('Australia')
    bar('Back to Madagascar').should('exist')
    settle()
    // The second click has not stopped the map on its way.
    leaflet().then((map) => {
      expect(map.getZoom()).to.equal(4)
      expect(map.getBounds().contains([[-39, 115], [-13, 152]])).to.equal(true)
    })
  })

  it('takes a double click on a button as one press', () => {
    visit('?country=Brazil,China,India')
    cy.get('[aria-label="Remove Brazil from the map"]').then(($button) => {
      const { left, top } = $button[0].getBoundingClientRect()
      cy.wrap($button).click()
      // China's button has moved to the same place.
      cy.window().then((win) => {
        const next = win.document.elementFromPoint(left + 8, top + 12)
        next.dispatchEvent(new win.MouseEvent('click', { bubbles: true, detail: 2 }))
      })
    })
    shows('China', 'India')
  })

  it('finishes a move when something else ends on the way', () => {
    visit()
    settle()
    bar('World map').click()
    leaflet().should((map) => expect(Number.isInteger(map.getZoom())).to.equal(false))
      .then((map) => { map.fire('moveend') })
    settle()
    leaflet().then((map) => expect(map.getZoom()).to.equal(2))

    // A popup that is still making room for itself does not hold the map back.
    bar('Madagascar').click()
    settle()
    cy.get('path.leaflet-interactive').first().click({ force: true })
    bar('World map').click()
    cy.get('.leaflet-popup').should('not.exist')
    settle()
    leaflet().then((map) => expect(map.getZoom()).to.equal(2))
  })

  it('changes country without redrawing the map or dropping a filter', () => {
    visit('?groups=Mammals')
    leaflet().then((map) => { map.sameAsBefore = true }) // eslint-disable-line no-param-reassign
    pick('Peru')
    shows('Peru')
    cy.location('search').should('contain', 'groups=Mammals')
    cy.contains('.stat', 'Observations')
    leaflet().then((map) => expect(map.sameAsBefore).to.equal(true))
  })

  it('shows a country alone when the list already holds it', () => {
    visit('?country=India,Brazil')
    shows('Brazil', 'India')
    cy.get(`${COUNTRY}-selectized`).click()
    cy.contains('.selectize-dropdown .option', /^India$/).click()
    shows('India')
  })

  it('shows every country name on a laptop', () => {
    cy.viewport(1366, 650)
    visit()
    bar('World map').click()
    settle()
    const allFree = () => cy.get('.country-name').should('have.length', 17).then(($names) => {
      const covered = [...$names].filter((element) => {
        const { left, top, width, height } = element.getBoundingClientRect()
        return [0.1, 0.9].some((part) => (
          element.ownerDocument.elementFromPoint(left + width * part, top + height / 2) !== element))
      })
      expect(covered.map((element) => element.textContent)).to.deep.equal([])
    })
    allFree()
    cy.get('.sidebar-toggle').click()
    cy.get('.sidebar').should('not.be.visible')
    bar('World map').click()
    settle()
    allFree()
  })

  it('shows countries clear of the panels on a tablet held sideways', () => {
    cy.viewport(1024, 768)
    visit('?country=Madagascar')
    pick('DR Congo')
    bar('Keep Madagascar too').click()
    shows('DR Congo', 'Madagascar')
    settle()
    cy.window().then((win) => {
      const Madagascar = win.L.latLngBounds([[-27, 42], [-11, 52]])
      dotsInView(Madagascar).should('be.greaterThan', 900)
    })

    // The species card is wider than the legend.
    visit('?country=Peru&species=Yellow-Spotted%20River%20Turtle%20(Podocnemis%20unifilis)')
    cy.get('.focus-card', LONG).should('contain', 'in Peru')
    pick('Brazil')
    cy.get('.focus-card', LONG).should('contain', 'in Brazil')
    settle()
    leaflet().then((map) => {
      const card = map.getContainer().ownerDocument.querySelector('.focus-card').getBoundingClientRect()
      const east = map.latLngToContainerPoint([-10, -35]).x
      expect(east).to.be.lessThan(card.left)
    })
  })

  it('leaves the map free between the panels', () => {
    visit()
    cy.window().then((win) => {
      const free = '.leaflet-container, .glass, .country-bar__message, button'
      const covered = []
      for (let x = 4; x < win.innerWidth; x += 12) {
        for (let y = 4; y < win.innerHeight; y += 12) {
          const element = win.document.elementFromPoint(x, y)
          if (!element.closest(free)) covered.push(`${x}, ${y}: ${element.id || element.className}`)
        }
      }
      expect(covered).to.deep.equal([])
    })
  })

  it('uses a click that closes a popup for nothing else', () => {
    visit('?country=Peru')
    settle()
    cy.get('path.leaflet-interactive').first().click({ force: true })
    cy.get('.bio-popup__link', LONG).should('have.attr', 'href').and('contain', 'gbif.org/occurrence/')
    cy.get('.leaflet-popup-content').should('contain', 'Peru')
    at(-2, -64, 'click') // Brazil
    cy.get('.leaflet-popup').should('not.exist')
    shows('Peru')
    at(-5, -64, 'click')
    shows('Brazil')

    // A name follows the same rule, here for an open list.
    bar('World map').click()
    settle()
    cy.get(`${COUNTRY}-selectized`).click()
    name('South Africa').click()
    cy.get('.selectize-dropdown').should('not.be.visible')
    settle()
    shows('Brazil')
    name('South Africa').click()
    shows('South Africa')
  })

  it('carries a lost focus back, and leaves the map alone when filters change', () => {
    visit()
    cy.get(`${SPECIES}-selectized`).type('Indri{enter}')
    cy.get('.focus-card', LONG).should('contain', 'in Madagascar')
    settle()
    leaflet().then((map) => cy.wrap(map.getZoom()).as('zoom'))
    cy.contains('.legend label', 'Taxonomic group').click()
    cy.contains('.legend__row', 'Mammals', LONG)
    settle()
    cy.get('@zoom').then((zoom) => leaflet().then((map) => expect(map.getZoom()).to.equal(zoom)))

    pick('Peru')
    shows('Peru')
    cy.contains('.country-bar__message', 'Indri (Indri indri) has no records in Peru', LONG)
    cy.get('.focus-card').should('not.exist')
    bar('Keep Madagascar too').click()
    cy.get('.focus-card', LONG).should('contain', 'in Madagascar')
    cy.location('search').should('contain', 'species=Indri')

    // The map keeps the view of 'Keep', and does not go on to the species.
    settle()
    leaflet().then((map) => expect(map.getZoom()).to.equal(3))
    pick('Peru')
    cy.contains('.country-bar__message', 'has no records in Peru', LONG)
      .contains('button', 'Dismiss').click()
    cy.get('.country-bar__message').should('not.exist')
    cy.focused().should('have.text', 'Peru')
  })

  it('says when the filters leave nothing, and clears them', () => {
    visit('?country=Madagascar&status=Vulnerable&years=2019,2019')
    cy.get('.country-bar__message', LONG).should('not.exist')
    visit('?country=Madagascar&status=Extinct')
    cy.contains('.country-bar__message', 'No records in Madagascar match your filters.', LONG)
      .contains('button', 'Clear filters').click()
    cy.get('path.leaflet-interactive', LONG).should('exist')
    cy.location('search').should('equal', '?country=Madagascar')
  })

  it('keeps every button in its place when a hint goes', () => {
    visit('?country=Madagascar&status=Extinct')
    cy.contains('.country-bar__message button', 'Clear filters', LONG)
    at(-19, 41, 'click') // the Mozambique Channel
    cy.contains('.country-bar__note', 'Nothing to show there')
    cy.contains('.country-bar__message button', 'Clear filters').then(pressAt)
    cy.get('.country-bar__note').should('have.text', '')
    cy.get('path.leaflet-interactive', LONG).should('exist')
    cy.location('search').should('equal', '?country=Madagascar')
  })

  it('works with a keyboard', () => {
    visit()
    // The names on the map are not Tab stops, and nor is anything around them.
    cy.get('.leaflet-marker-pane').find('[tabindex="0"], button:not([tabindex="-1"])').should('not.exist')
    pick('Peru')
    bar('Keep Madagascar too').focus().type('{enter}')
    shows('Madagascar', 'Peru')
    cy.focused().should('have.text', 'Madagascar')
    // A name still answers a press that has no pointer, after a drag.
    bar('World map').click()
    settle()
    name('Brazil').then(($button) => $button[0].click())
    shows('Brazil')
  })

  it('leaves the map free on a phone', () => {
    cy.viewport(390, 844)
    visit()
    cy.get('.sidebar').should('not.be.visible')
    bar('Madagascar').should('be.visible')
    cy.get('.legend__body').should('not.be.visible')
    cy.contains('button', 'Colour key').click()
    cy.contains('.legend', 'Critically Endangered').should('be.visible')
    cy.contains('button', 'Colour key').click()

    bar('World map').click()
    settle()
    name('DR Congo').click()
    shows('DR Congo')
    cy.contains('.country-bar button', 'Keep Madagascar too').should('be.visible')
    // The zoom buttons sit below the bar, however many rows it takes.
    cy.get('.country-bar').then(($bar) => {
      cy.get('.leaflet-control-zoom').should(($zoom) => {
        expect($zoom[0].getBoundingClientRect().top)
          .to.be.at.least($bar[0].getBoundingClientRect().bottom - 1)
      })
    })
    cy.contains('button', 'Filters').click()
    cy.get('.sidebar').should('be.visible')
    cy.contains('.stat', 'Observations').should('be.visible')
  })

  it('closes the colour key on a phone with its button, Escape or a press elsewhere', () => {
    cy.viewport(390, 844)
    visit('?country=Peru')
    settle()
    const key = () => cy.contains('button', 'Colour key')
    const closed = () => {
      cy.get('.legend__body').should('not.be.visible')
      key().should('have.attr', 'aria-expanded', 'false')
    }
    key().click()
    cy.get('.legend__body').should('be.visible')
    cy.get('.legend__close').should('be.visible').click()
    closed()

    key().click()
    cy.document().then((doc) => doc.dispatchEvent(
      new doc.defaultView.KeyboardEvent('keydown', { key: 'Escape', bubbles: true }),
    ))
    closed()

    // A press on another country only closes the key, as a press that closes a
    // popup does, and the next one chooses the country.
    key().click()
    at(4, -73, 'click') // Colombia
    closed()
    shows('Peru')
    at(4, -73, 'click')
    shows('Colombia')

    // A button elsewhere closes the key and does its own work.
    key().click()
    cy.contains('button', 'Filters').click()
    closed()
    cy.get('.sidebar').should('be.visible')
  })

  it('never leaves a phone between two distant countries', () => {
    cy.viewport(390, 844)
    const showsDots = () => {
      settle()
      cy.get('path.leaflet-interactive').should(($dots) => {
        const visible = [...$dots].filter((dot) => {
          const { left, top } = dot.getBoundingClientRect()
          return left > 0 && left < 390 && top > 0 && top < 844
        })
        expect(visible.length).to.be.greaterThan(500)
      })
    }
    visit('?country=Australia,Peru')
    shows('Australia', 'Peru')
    showsDots()

    visit('?country=Peru')
    leaflet().then((map) => { map.setView([-25, 134], 3, { animate: false }) })
    settle()
    name('Australia').click()
    bar('Keep Peru too').click()
    cy.contains('.country-bar__note', 'Too far apart to show together here.')
    shows('Australia', 'Peru')
    showsDots()
    // Two quick presses on a zoom button, the first of which takes the note away.
    cy.get('.leaflet-control-zoom-in').then(($zoom) => { pressAt($zoom); pressAt($zoom) })
    cy.get('.country-bar__note').should('have.text', '')
    shows('Australia', 'Peru')
    leaflet().then((map) => expect(map.getZoom()).to.be.greaterThan(3))
    bar('World map').click()
    showsDots()
  })
})
