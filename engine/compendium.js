import { catalog } from './game.js'
import { thumbnail, portrait } from './cinema.js'
import { badge, homeTeam } from './teams.js'
import { cardAvailable, cardChallenges, cardTypes, starterDeck } from './cards.js'
import { coaches, coachGrid, mastered, modifiers, padlock, playerChallenges, specialties } from './profiles.js'

export const sections = ['Coaches', 'Cards', 'Players', 'Career']
export function rewardCard(id, key, format, owned) {
  const card = catalog.cards[id]
  const [kind, , color] = cardTypes[card.kind]
  const action = key ? 'data-do="' + key + '"' : 'data-inspect="' + id + '" aria-haspopup="dialog"'
  return '<button class="rewardcard" ' + action +
    ' style="--kind:' + color + '"><div class="type"><b>' + card.cost + '</b>' + kind +
    '</div>' + thumbnail(id) + '<strong>' + card.name + '</strong><p>' + format(card) +
    '</p><small>' + (owned ? 'Extra copy · ' : '') + card.tags.join(' · ') + '</small></button>'
}
const tip = (text) => '<span role="tooltip">' + text + '</span>'
const note = (text) => '<div class="micro">' + text + '</div>'
function toggle(key, text, active, locked = '', help = '') {
  const command = locked ? 'aria-disabled="true"' : 'data-do="season:' + key + '"'
  return '<button class="bookchoice" ' + command + ' aria-pressed="' + active + '">' +
    (locked ? padlock : '') + text + (locked || help ? tip(locked || help) : '') + '</button>'
}

export function deckTiles(deck, format, starter = false, remove = false) {
  if (!deck.length) return '<p>Empty</p>'
  return '<div class="deckstrip' + (starter ? '' : ' cardgrid') + '">' + deck.map((id, i) => {
    const card = catalog.cards[id]
    const signature = starter && i >= catalog.base_deck.length
    const action = remove ? 'data-do="season:cut-' + i + '"' : 'data-inspect="' + id + '" aria-haspopup="dialog"'
    return '<button ' + action + ' aria-label="' + card.name + '" class="deckthumb' +
      (signature ? ' signature' : '') + '" style="--kind:' + cardTypes[card.kind][2] + '">' + thumbnail(id) +
      (starter ? tip('<b>' + card.name + ' · ' + card.cost + '</b><br>' + format(card)) :
        '<strong>' + card.name + '</strong>') + '</button>'
  }).join('') + '</div>'
}

export function coachView(c, book) {
  const { profile, preview: id, alternate } = c
  const coach = catalog.coaches[id]
  const mastery = mastered(profile, id)
  const deck = starterDeck(id, alternate)
  const record = profile.career.coaches[id]
  const tiles = deckTiles(deck, c.ui.format, true)
  const footer = book
    ? note((record?.wins || 0) + ' wins · ' + (record?.losses || 0) + ' losses · ' + (record?.titles || 0) + ' national titles')
    : c.button('coach-' + id, 'Select', 'action')
  return '<div class="coachselect"><div>' +
    coachGrid(profile, id, c.ui.face, 'season:preview-', book) +
    '<div class="deckpick">' + toggle('loadout-standard', coach.style, !alternate) +
    toggle('loadout-alternate', coach.alternate.name, alternate, mastery ? '' : 'Win a national title with ' + coach.name + '.') +
    '</div>' + tiles + '</div>' +
    '<aside class="coachpreview">' + c.ui.face(id, true) + '<h2>' + coach.name + '</h2><p>' +
    coaches[id].effect + '</p>' + footer + '</aside></div>'
}

function cardBook(c) {
  const { profile, filter } = c
  const category = cardTypes[filter]
  const entries = Object.entries(catalog.cards)
  const groups = Object.entries(cardTypes).map(([key, [label, help]]) =>
    toggle('filter-' + key, label, key === filter, '', help)).join('')
  const cards = entries.filter(([, card]) => card.kind === filter).map(([id, card]) => {
    const locked = !cardAvailable(id, profile)
    const tags = card.tags.join(' · ')
    const info = locked ? padlock + tip(cardChallenges[id][0]) :
      '<small>' + tags + ' · ' + (profile.career.calls[id] || 0) + ' played</small><p>' + c.ui.format(card) + '</p>'
    const tag = locked ? 'div' : 'button'
    const attrs = locked ? 'tabindex="0" aria-disabled="true"' : 'data-inspect="' + id + '" aria-haspopup="dialog"'
    return '<' + tag + ' class="entry" ' + attrs + '>' + thumbnail(id) +
      '<div><strong>' + card.name + '</strong>' + info + '</div></' + tag + '>'
  }).join('')
  return '<nav class="categories">' + groups + '</nav>' +
    '<div class="entries" style="--kind:' + category[2] + '">' + cards + '</div>'
}

function playerBook(profile) {
  const pool = Object.keys(specialties)
  return '<div class="entries">' + pool.map((name, i) => {
      const goal = playerChallenges[name]
      const locked = !!goal && !profile.archetypes.includes(name)
      return '<div class="entry" tabindex="0" aria-disabled="' + locked + '">' +
        portrait({ look: [0, 1, 2, 3, 4, 10, 11, 12][i] }, homeTeam()) +
        '<div><strong>' + name + '</strong>' + (locked ? padlock + tip(goal[0]) :
          '<small>' + (goal ? goal[3].join(' / ') : 'All positions') + '</small><p>' + specialties[name] + '</p>') +
        '</div></div>'
    }).join('') + '</div>'
}

function careerBook(profile) {
  const stats = profile.career
  const figures = [
    [stats.wins + '–' + stats.losses, 'Campaign record'],
    [stats.trophies, 'Trophies'],
    [stats.champions.length, 'National titles'],
    [stats.streak, 'Hardcore win streak'],
    [stats.comeback, 'Largest comeback'],
    [stats.scorer?.points || 0, stats.scorer?.name || 'Single-game high'],
  ]
  const archives = stats.champions.map((team, i) => {
    const kit = homeTeam(team)
    return '<button class="item" data-do="season:archive-' + i + '">' + badge(kit) + '<b>' + kit.name +
      ' · ' + catalog.coaches[team.coach].name + '</b><span>' + (team.tour ? 'Normal' : 'Hardcore') +
      ' · 18–' + team.losses + '</span>Final · ' + team.home + '–' + team.away + ' vs ' + team.opponent + '</button>'
  }).reverse().join('')
  return '<div class="records">' +
    figures.map(([value, label]) => '<div><strong>' + value + '</strong>' + label + '</div>').join('') +
    '</div><h2>Challenge modifiers</h2><p>' +
    (stats.champions.length ? Object.values(modifiers).join(' · ') : 'Win a national title to unlock challenge modifiers.') +
    '</p><h2>Championship teams</h2>' + (archives || '<p>Win the National Championship to save the roster and deck here.</p>')
}
export function archiveView(c, team) {
  const coach = catalog.coaches[team.coach]
  const kit = homeTeam(team)
  return note(kit.name + ' · ' + coach.name + ' · ' + (team.alternate ? coach.alternate.name : coach.style)) +
    '<p>' + team.modifiers.map((id) => modifiers[id]).join(' · ') + '</p>' +
    '<h2>Roster</h2><div class="candidates">' + team.roster.map((p) => c.line(p, kit)).join('') +
    '</div><h2>Deck</h2>' + c.ui.list(team.deck) + '<h2>Tendencies</h2>' + c.ui.list(team.tendencies, catalog.tendencies)
}
export function compendium(c) {
  const nav = sections.map((name) => toggle('section-' + name, name, name === c.section)).join('')
  const view = c.section === 'Cards' ? cardBook(c)
    : c.section === 'Players' ? playerBook(c.profile)
    : c.section === 'Career' ? careerBook(c.profile)
    : coachView(c, true)
  return '<nav aria-label="Compendium" class="booknav">' + nav + '</nav>' + view
}
