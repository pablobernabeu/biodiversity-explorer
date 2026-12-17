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
    cy.get('.photo-screen__button').should('not.exist')
    cy.get('.focus-card__photolink').should('be.visible')
    cy.get('.focus-card__photo').should('have.attr', 'src')
  })

  it('opens the timeline modal', () => {
    cy.get('.leaflet-container', { timeout: 30000 }).should('exist')
    cy.contains('View timeline').click()
    cy.get('.modal-content', { timeout: 10000 }).should('be.visible')
    // The chart title is drawn inside the plot image, so check its alt text.
    cy.get('.modal-content img[alt*="observations"]', { timeout: 30000 }).should('be.visible')
  })
})
