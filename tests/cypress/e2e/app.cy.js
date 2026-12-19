describe('Biodiversity Explorer', () => {
  beforeEach(() => {
    cy.visit('/')
  })

  it('renders the themed shell with the control sidebar', () => {
    cy.contains('Biodiversity Explorer').should('be.visible')
    cy.get('.sidebar').should('be.visible')
    cy.contains('.sidebar label', 'Country').should('be.visible')
    cy.contains('Conservation status').should('be.visible')
  })

  it('renders the map and the conservation legend', () => {
    cy.get('.leaflet-container', { timeout: 30000 }).should('exist')
    cy.get('.leaflet-tile-loaded', { timeout: 30000 }).should('exist')
    cy.get('.legend').contains('Critically Endangered')
  })

  it('shows the summary value boxes', () => {
    cy.get('.stat', { timeout: 30000 }).should('have.length.at.least', 4)
    cy.contains('Observations').should('be.visible')
    cy.contains('Threatened').should('be.visible')
  })

  it('covers a photo of a dead animal until it is clicked', () => {
    cy.get('.leaflet-container', { timeout: 30000 }).should('exist')
    // The only open photo of this insect is of a museum specimen.
    cy.contains('button', 'Got it').click()
    cy.get('[id$="species-selectized"]').type('Zanna madagascariensis{enter}')
    cy.get('.focus-card .photo-screen__button', { timeout: 30000 })
      .should('contain', 'This photo shows a dead animal')
    cy.get('.focus-card__photolink').should('not.be.visible')
    cy.get('.focus-card__photo').should('not.have.attr', 'src')
    cy.get('.focus-card .photo-screen__button').click()
    cy.get('.photo-screen__button').should('not.be.visible')
    cy.get('.focus-card__photolink').should('be.visible')
    cy.get('.focus-card__photo').should('have.attr', 'src')
  })

  it('shows every photo of a dead animal once asked, until asked not to', () => {
    cy.get('.leaflet-container', { timeout: 30000 }).should('exist')
    cy.contains('button', 'Got it').click()
    cy.get('[id$="species-selectized"]').type('Zanna madagascariensis{enter}')
    cy.contains('.focus-card label', 'Show all photos of dead animals', { timeout: 30000 }).click()
    cy.get('.focus-card__photolink').should('be.visible')
    cy.get('.focus-card__photo').should('have.attr', 'src')

    // The choice holds for a popup that opens later, here of a frog whose own
    // photo shows it dead.
    cy.window().then((win) => {
      const map = win.HTMLWidgets.find('#app-map-map').getMap()
      map.eachLayer((layer) => {
        const popup = layer.getPopup && layer.getPopup()
        if (popup && String(popup.getContent()).includes('data-record=4442361117>')) {
          layer.fire('click', { latlng: layer.getLatLng() })
        }
      })
    })
    cy.get('.leaflet-popup .bio-popup__imglink', { timeout: 30000 }).should('be.visible')
    cy.get('.leaflet-popup .photo-screen__button').should('not.be.visible')
    cy.get('.leaflet-popup .photo-screen__allow').should('be.checked')

    // It also holds for later visits, until the box is cleared.
    cy.reload()
    cy.get('.focus-card__photolink', { timeout: 30000 }).should('be.visible')
    cy.get('.focus-card .photo-screen__allow').should('be.checked').uncheck()
    cy.get('.focus-card .photo-screen__button').should('be.visible')
    cy.get('.focus-card__photolink').should('not.be.visible')
  })

  it('opens the timeline modal', () => {
    cy.get('.leaflet-container', { timeout: 30000 }).should('exist')
    cy.contains('View timeline').click()
    cy.get('.modal-content', { timeout: 10000 }).should('be.visible')
    // The chart title is drawn inside the plot image, so check its alt text.
    cy.get('.modal-content img[alt*="observations"]', { timeout: 30000 }).should('be.visible')
  })
})
