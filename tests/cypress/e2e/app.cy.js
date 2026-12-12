describe('Biodiversity Explorer', () => {
  beforeEach(() => {
    cy.visit('/')
  })

  it('renders the themed shell with the control sidebar', () => {
    cy.contains('Biodiversity Explorer').should('be.visible')
    cy.get('.sidebar').should('be.visible')
    cy.contains('Country').should('be.visible')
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

  it('opens the timeline modal', () => {
    cy.get('.leaflet-container', { timeout: 30000 }).should('exist')
    cy.contains('View timeline').click()
    cy.get('.modal-content', { timeout: 10000 }).should('be.visible')
    // The chart title is drawn inside the plot image, so check its alt text.
    cy.get('.modal-content img[alt*="observations"]', { timeout: 30000 }).should('be.visible')
  })
})
