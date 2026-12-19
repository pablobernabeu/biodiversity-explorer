# Technical notes

These notes explain the design decisions behind Biodiversity Explorer and its
data package, `gbifexplorer`, for readers who want to reuse the code or check
how the bundled data were made. The [README](../README.md) covers installation,
use and the commands that run the tests.

## Data pipeline

One script, [`app/logic/create_database.R`](../app/logic/create_database.R),
rebuilds the bundled database by calling `gbifexplorer::build_sample()` and
then `validate_sample()`. For each country, the sampler requests one page of
records per taxonomic group and per year, so the sample spans both taxonomy and
time. It keeps only records licensed CC0 or CC BY and resolves one
conservation status per species. With the default settings, it then keeps up
to five of the most recorded species in each group and country, and fills any
remaining places, up to 35 species per country, with threatened species. Each
species keeps at most 40 records and gains a common name and a representative
photo, credited to its creator with its licence. Species without a usable photo
are dropped.

The database also records how it was made. A `meta` table holds the build
date, the package version, the extraction method, the year range, the
licences, the curation limits and the rules used to resolve conservation status
and to choose photos. When the records came from a GBIF download, it also holds
the download's DOI. The app's About panel displays this manifest, and every CSV
export carries it in its header.

`build_sample()` can extract the records in two ways. The default `search`
method pages through GBIF's public occurrence API. It needs no account, but
GBIF limits the rate of requests. The `download` method makes a single
server-side request, which needs a GBIF account and returns a DOI for the exact
extract. The committed sample was built with the search method and has no
download DOI. The [submission guide](../paper/submission-guide.md) explains how
to give it one by registering it as a GBIF derived dataset.

## Conservation status

Each species receives one conservation status, taken from GBIF's species
endpoint (`/species/{key}/iucnRedListCategory`). The IUCN annotations on
individual occurrences are sparse. An early version of the pipeline relied on
them and labelled the lion "Not assessed", although the Red List classes it as
Vulnerable. The commonest annotation among a species' occurrences now serves
only as a fallback, used when the endpoint returns no category.

Two labels describe species without an assessment, and the app keeps them
apart. "Not Evaluated" is the IUCN's formal NE category, which GBIF reports for
species that the Red List has not yet assessed. "Not assessed" means that GBIF
carries no category for the species at all.

One further rule settles a conflict between the records and the Red List. A
species that GBIF lists as Extinct is labelled "Not assessed" if it was
observed alive in the ten years before the build. Museum specimens do not count
as evidence, because museums hold material of many extinct species. Such a
conflict means that the records use the name more broadly than the Red List
does. In the committed sample, the rule applies to one species. iNaturalist
files all Galápagos giant tortoises under *Chelonoidis niger*, a name the Red
List reserves for the extinct Floreana tortoise. The rule leaves "Extinct in
the Wild" alone, because species in that category survive in captivity and can
be recorded there.

## Photographs

Each species has a representative photo for its detail card. The sampler used
to take the first photo that GBIF returned for the species. That photo could
show a museum specimen or a dead animal, as it did for the Asiatic toad. The
sampler now asks iNaturalist first. Its community chooses a set of photos for
each taxon, and the sampler takes the first of them under a Creative Commons
licence. The taxon must carry the exact scientific name or list it as a
synonym, because the search can rank other taxa first. A name that matches
more than one taxon may be a homonym, so it is not used. When iNaturalist
offers no photo, the sampler takes a Creative Commons photo from GBIF. It
prefers human observations to specimens and skips organisms recorded as dead.

Every popup used to show the species photo, so all the records of a species
looked alike. Each record now keeps its own photo where GBIF holds one, and the
popup credits it as a photo from that record. Nearly half the records have
none, however. Bird counts, camera-trap tallies and museum specimens rarely come
with a photo that may be shown. Such a record shows a photo of its species that
someone took nearby, and the popup says how far away and links to the
observation it comes from. Only where there is no such photo does it show the
species photo, labelled as not from that record. The popup also notes when the
organism was found dead, as recorded in the Darwin Core
`vitality` field. Every photo in a popup takes the same height, so a tall photo
does not push the popup off the map.

Photos whose licence is missing or unrecognised are left out, because showing
them would need the creator's permission. GBIF records licences in many forms,
from URLs and codes to spelled-out names, and one parser reads them all into
short labels such as 'CC BY-NC 4.0'. Scans of museum ledgers and specimen tags,
which GBIF also files as images, are skipped. So are photos on three servers
that refuse to send their images to other websites. iNaturalist photos are
linked in their 500-pixel size, so they load faster than the originals.

`refresh_photos()` applies these rules to an existing database without
rebuilding it. The committed sample was refreshed in this way on 2026-12-16, so
its records and statuses did not change. In it, 9,381 of the 17,466 records
have a photo of their own. Of the 463 species, 441 have a photo from
iNaturalist and 20 a photo from GBIF. The other two, *Culicoides imicola* and
*Pristimantis carranguerorum*, have no photo that can be shown, and the app
says so.

`add_nearby_photos()` finds the photos taken nearby, and `refresh_photos()`
ends with it. It looks for research-grade iNaturalist observations of the
species, which the community has identified to species, of wild organisms and
with a photo under a Creative Commons licence. It searches within 5 degrees of a
country's records of the species, because a photo from another continent says
little about a record and a wider search would double the time the step takes.
For animals, it takes only observations annotated as alive, so that no photo of
a dead animal arrives without a screen. Each record takes the nearest photo that
no closer record has taken. Where there are fewer photos than records, each
photo serves as few records as it can, and the species photo takes the records
furthest from them. Photos that the sample already shows, as a record's own or
as a species photo, are left out. iNaturalist asks for no more than one request
a second, so the step took 21 minutes for the committed sample.

The committed sample gained these photos on 2026-12-19. Of the 8,085 records
without a photo of their own, 6,270 now show one taken nearby, and 5,074
different photos serve them. Half were taken within 67 km of their record and
nine in ten within 520 km. Across the sample, 14,542 different photos now
appear, against 9,754 before. The records whose photo also appears on five or
more others fell from 7,690 to 2,202, and no photo now appears on more than 51
records, against 115 before. Most of the 2,202 belong to species of which
iNaturalist holds few or no suitable photos near their records. Some are rarely
photographed at all, some are domestic or cultivated, and others, such as
mosquitoes and fleas, are seldom annotated as alive.

### Photos of dead animals

Some records document roadkill, strandings or museum specimens. Their photos
stay in the sample, but a screen covers each one, says that the photo shows a
dead animal and reveals it on a click. The photo does not load before the click.
Plants are never covered, so herbarium sheets show as usual.

A box under each screen, 'Show all photos of dead animals', is for readers who
would rather not click each one. Ticked, it reveals every such photo on the
page, and each popup or card that opens later shows its photo uncovered, with
the box ticked. The browser keeps the choice for later visits, and clearing any
of the boxes covers all the photos again. `app/js/photos.js` handles both the
screens and the box.

Two columns mark these photos, `occurrence_image_shows_dead` for the record's
own photo and `image_shows_dead` for the species photo. A photo is marked when
GBIF records the animal as dead or as a collected specimen. Most records leave
`vitality` empty, however, so the photos were also checked by sight with an AI
model (Claude Opus 5.5) in December 2026. The model viewed 7,814 animal photos
as thumbnails and judged the 402 doubtful ones again at a larger size. The
photos it found are listed in
[`dead_animal_photos.csv`](../gbifexplorer/inst/extdata/dead_animal_photos.csv),
with a note of what each shows. Doubtful cases are listed as `uncertain` and
covered too.

In the committed sample, 225 of the 9,381 record photos (2.4%) and 7 of the 461
species photos are covered. The check has limits. The photos included 149 of
animals that GBIF records as dead, and the thumbnails alone revealed 124 of
them. Most of the other 25 show an animal that looks alive. Of the photos of
animals that GBIF records as alive, 300 were viewed and 974 were not. Photos
added by a later rebuild or refresh are marked from their records only, until
someone checks them and extends the list.

Photos taken nearby avoid most of this, because those of animals come only from
observations annotated as alive. None of them is flagged. A look at 60 of them,
drawn at random, found no dead animal, although a few showed a cultivated plant
or what may be a pet.

## The gbifexplorer package

The sampling, curation and analysis functions live in
[`gbifexplorer`](../gbifexplorer/), an R package in this repository with its
own documentation, vignette and tests. The app imports the package and adds the
interface on top of it. Anyone who wants a curated teaching sample from GBIF
can install the package and build one without the app. The vignette walks
through the analysis functions on a small sample that ships with the package
and needs no network access.

## Storage

The sample is a SQLite database, written with DBI and RSQLite. Its occurrence
table is indexed on country and species and on taxonomic group, and the file is
compacted with `VACUUM` when it is written. The app reads the whole table once
at start-up, closes the connection straight away and filters in memory with
data.table. The indexes therefore matter only for direct SQL queries on the
file, such as the per-country summary that `validate_sample()` prints after
each build.

## Application design

The app is built on Appsilon's Rhino framework. Its `box` modules keep the pure
functions in `app/logic` apart from the Shiny modules in `app/view`. The map,
summary, timeline and table all read the current selection of countries,
taxonomic groups, statuses and years from one reactive expression. The country
comparison shows the mix of conservation statuses in every country, or in any
the reader picks, so it applies only the group and year filters. A separate
species focus drives the highlight on the map, the detail card and the timeline.

The map is drawn once. Changes to the selection go through a Leaflet proxy,
which redraws only the markers and leaves the reader's pan and zoom as they
were. The less precise a record's coordinates, the fainter its marker. Imprecise
records thus stay visible without carrying equal weight. Each basemap credits
the sources that Esri currently lists for its tiles.

### Choosing countries on the map

Countries can be chosen on the map or in the list. A click on a country's name
or land shows that country alone, as the list does. The click cannot also mean
'add this country', because a stray click would then crowd the map. The bar
above the map offers that as a second step instead, with a button that keeps the
previous countries and another that goes back to them. Going back restores the
view and the focused species too.

A map also receives many clicks that are not choices, so the app sets these
apart:

- A drag never chooses a country, even when it starts on a country's name.
- A click that closes a popup or an open list does only that, and so does a
  press that stops a gliding map.
- A click on a country already shown does not remove it. Only the button in the
  bar does.
- The second click of a double click is ignored, on the map and in the bar,
  because the first one may have put something else under the pointer.
- A click on the sea or on another country changes nothing. The first time, a
  line of text explains which countries can be clicked.

At most three countries can be on the map at once. With more, the map and the
charts would be hard to read. The figures are given for each country and never
added up, because the sample holds a capped number of species and records for
each.

The browser holds the choice of countries, in two ordinary Shiny inputs: the
list, and a hidden list for the other countries on the map. The server reads
them and never writes to them, so the map and the list cannot chase each other.
The scripts are in [`app/js`](../app/js). `selection.js` decides what each
action does, `bar.js` draws the bar, `land.js` handles clicks on the map and
`camera.js` moves it. The camera stays still if at least half of the chosen
country is in view and large enough to look at. When it does move, it keeps
clear of the panels.

A small screen cannot show two opposite sides of the world at once, and a view
halfway between two distant countries would show neither. In that case, the
camera frames the country chosen last, with any other that fits beside it, and
the bar says that the rest are a press away. That line floats over the map, so
that no button moves from under a finger when it goes.

To tell which country a click falls in, the browser checks it against outlines
from Natural Earth (1:50m, version 5.1.2, public domain).
[`create_country_shapes.R`](../app/logic/create_country_shapes.R) reduces them
to the 17 countries and simplifies them to 113 KB. The outlines are never drawn.
Natural Earth shows which state controls a territory in practice, and using its
outlines takes no position on disputed borders.

### Stepping from one card to the next

The species card and each record's popup carry two arrow buttons that step to a
neighbouring card. The arrow keys do the same, and so does a sideways swipe
across the card on a phone, to the left for the next card, as in a photo
gallery.

The species card steps through the 'Focus on a species' list in its own
alphabetical order, and each step counts as a pick in that list. A popup steps
through records in order of distance from the dot first opened, so that its
neighbours are the records around it. Records from the same place come first.
Their dots lie on top of one another, and a click reaches only the top one. A
popup of the focused species steps through that species' records alone, and
any other popup through the remaining records.

The buttons never move between two presses, so that a quick second press lands
where the first did. The card's buttons sit along its top edge, which stays put
when the next species needs more or less room, and a popup's sit along its
foot, which stays on the record's dot. The next popup opens where the last one
was, and the map moves under it until the new record's dot lies under the tip.
Only the contents slide in. On phones, a popup also stays below the map's zoom
and basemap buttons, which could otherwise cover its close button.

The arrow keys act on whatever holds the keyboard focus: the species card once
it has been clicked, and the map after a click on one of its dots. While a
popup is open, the left and right keys step through records and no longer pan
the map. `popups.js` orders the records and takes their steps, `card.js` takes
the species card's, and `steps.js` turns keys and swipes into steps.

### Panels on a phone

On a phone, the panels and the map share one narrow screen, so the panels take
turns. A record's popup needs the whole map, so the species card steps aside
while one is open and comes back when it closes. For half a second after it
returns, the card takes no presses, so that the second tap of a double tap on
the popup's close button cannot land on it. The map's zoom and basemap buttons
sit below the bar, and below the species card while it shows, which would
otherwise cover them.

The colour key folds under a button. Once open, it closes with its own close
button, with Escape or with a press anywhere else. A press on the map then only
closes the key, as a press that closes a popup does, so that it cannot also
switch the country. Opening the key or the controls also puts the welcome card
away, as it would lie over them. So does opening a record's popup, on any
screen, because the visitor has then begun to explore.

On Connect Cloud's Free plan, the host adds a badge to the bottom-right corner
of the page, where the colour key sits, until a visitor dismisses it. The
badge's parts are closed to the page, so `panels.js` finds its edges by asking
which element lies under a few points near the corner. It then lifts the key
just clear of it, and drops it back once the badge has gone.

On wider screens, a popup opens clear of the right-hand column, where the
species card and the legend would cover its close button and its step to the
next record.

### Keeping the map quick

Two changes in December 2026 kept the map usable with several countries on it.
The markers used to swell one by one, like a radar sweep, and the browser had to
repaint each of them in every frame. They now sit on four layers that fade in
and out at different times, which the graphics processor can do without
repainting. On a laptop with integrated graphics, dragging the map of Madagascar
(1,057 markers) rose from between two and four frames a second to about 55.
With three large countries on the map, it stayed at 53.

A popup now asks for its contents when it opens. Before, every popup was sent
along with its marker. Before compression, the messages for the first view fell
from 981 to 94 KB, and those for a change from Madagascar to Australia from
1,266 to 114 KB.

### Accessibility and sharing

A full-screen map is of little use to someone with a screen reader, so the same
selection is also available as a sortable, paginated HTML table in a dialogue
box. A live region announces the table's summary as it changes. The list and the
bar above the map do everything that a click on a country does, and the bar
announces which countries are shown. The legend,
popups and detail card name each conservation status in text beside its
colour, which also helps colour-blind readers. Animations, including the map's
fly-to, are switched off for anyone whose system asks for reduced motion.

The brand colours are defined in R, as `BRAND` in
[`app/logic/constants.R`](../app/logic/constants.R), so that the charts drawn
with ggplot2 share the interface's palette. The stylesheet repeats them as CSS
custom properties, and a test fails if the two copies disagree.

The full filter state is written to the page address, so any view can be shared
as a link and is restored when the link opens. A broken photo link gives way to
a labelled placeholder. A start-up check stops the app if its map settings and
the package's list of countries ever disagree.

## Testing

The package and the app each have a testthat suite. The package suite runs on
mock data and needs no network access. It covers curation, photo selection,
filtering, summaries and licence normalisation. The app suite exercises every
Shiny module with `shiny::testServer()` and checks the schema of the bundled
database. It fails if any bundled occurrence carries a licence other than CC0 or
CC BY, or if any record photo lacks a Creative Commons licence. It also fails if
more than a tenth of the photos show dead animals. Two Cypress specs drive the
running app in a browser, and one of them covers the choice of countries. GitHub
Actions runs the linters, both suites and the Cypress specs on every push to
`main` and on every pull request.
