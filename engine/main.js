import { menu, output } from './options.js'
import { badge, homeTeam } from './teams.js'
import { interlude, portrait, coachPortrait, thumbnail } from './cinema.js'
import { createScene } from './arena.js'
import { Campaign, cardOffers } from './campaign.js'
import { practiceOverlay, trainingBonuses } from './events.js'
import { cardTypes, cardAvailable } from './cards.js'
import { rewardCard } from './compendium.js'
import { coachGrid, starter, mastered, padlock } from './profiles.js'
import { Game, catalog, clamp } from './game.js'
import { inBonus } from './officials.js'
const $ = (selector) => document.querySelector(selector)
const hud = $('#hud'),
  overlay = $('#overlay'),
  drag = $('#drag')
const icons = {
  profile: 'M12 2a4 4 0 1 1 0 8 4 4 0 0 1 0-8M4 21v-2a8 6 0 0 1 16 0v2Z',
  roster: 'M3 21v-2a6 6 0 0 1 12 0v2 M13 4a4 4 0 0 1 0 7 M17 13q5 0 5 7 M5 7a4 4 0 1 1 8 0a4 4 0 1 1-8 0',
  timeout: 'M5 7V3h14v4M12 3v18M9 21h6',
  back: 'M9 3L3 9l6 6M3 9h12a6 6 0 0 1 0 12H9',
  discard: 'M3 6h18M6 6l1 15h10l1-15M9 5V3h6v2M10 10v7M14 10v7',
  deck: 'M2 7l10-5 10 5-10 5zM2 12l10 5 10-5M2 17l10 5 10-5',
  energy: 'M14 2L4 14h7l-1 8 10-12h-7z',
  close: 'M5 5l14 14M5 19L19 5',
  offense: 'M4 17a2 2 0 1 0 .1 0M6 14q.5-7 11-7M14 3l5 4-5 4M15 15l6 6m-6 0 6-6',
  defense: 'M12 2L3 6v6q0 6 9 10 9-4 9-10V6zM12 7v10M8 9l4-2 4 2',
  assignment: 'M2 12h5m10 0h5M12 2v5m0 10v5M12 4a8 8 0 1 0 .01 0M12 10a2 2 0 1 0 .01 0',
  play: 'M4 19Q2 6 17 6m-4-4 5 4-5 4M16 14l6 6m0-6-6 6M6 19a2 2 0 1 0-4 0 2 2 0 1 0 4 0',
  action: 'M8 5H4v17h16V5h-4M8 3h8v4H8zM8 12h8M8 16h6',
  adjustment: 'M3 7h9m5 0h4M3 17h4m5 0h9M14 4a3 3 0 1 0 .1 0M10 14a3 3 0 1 0 .1 0',
}
const icon = (name) => '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="' + icons[name] + '"/></svg>'
const kinds = Object.fromEntries(Object.entries(cardTypes).map(([id, type]) => [id, type[2]]))
const format = (c) =>
  c.description
    .replace(/\{(\+?)(\w+)\}/g, (_, sign, k) => {
      const value = k === 'duration' ? c.duration.amount : c.values[k] ?? c[k]
      return (value < 0 ? '' : sign) + value
    })
    .replace(/\[([^\]]+)\]/g, '<em>$1</em>')
const act = (key, content, cls = 'icon', label = '', disabled = false) =>
  `<button class="${cls}" data-do="${key}" aria-label="${label || key}" ${disabled ? 'disabled' : ''}>${content}</button>`
let g,
  pausedMatch,
  render,
  modal = '',
  revision = -1,
  dragging = null,
  targets = [],
  tab = 0,
  choice = null,
  sub = -1,
  selected = -1
let audio,
  prevScore = [0, 0],
  rewards = [],
  quickOffers,
  earned = ''
const options = menu({
  home,
  freeze: () => {
    cancelDrag()
    document.querySelector('.walkon')?.remove()
  },
  resume: (elapsed) => {
    if (view?.start) view.start += elapsed
  },
})
const menuButton = () => act('menu', 'Menu', 'icon menubutton', 'Menu')
const campaign = new Campaign({
  confirm: options.confirm,
  unlocks: options.unlocks,
  interlude,
  sound,
  panel: seasonScreen,
  home,
  practice,
  recruits: (pair) => {
    view = { kit: homeTeam(campaign.current), pair, start: performance.now(), time: 0 }
  },
  fresh,
  act,
  face: coachPortrait,
  format,
  list,
})
function enable() {
  audio ??= new AudioContext()
  if (audio.state === 'suspended') audio.resume()
}
function sound(id) {
  if (!audio) return
  const ctx = audio,
    t = ctx.currentTime
  const tone = (f, end, d, v, type = 'sine', delay = 0) => {
    const node = ctx.createOscillator(),
      gain = ctx.createGain(),
      a = t + delay
    node.type = type
    node.frequency.setValueAtTime(f, a)
    node.frequency.exponentialRampToValueAtTime(end, a + d)
    gain.gain.setValueAtTime(0.00001, a)
    gain.gain.linearRampToValueAtTime(v, a + 0.007)
    gain.gain.exponentialRampToValueAtTime(0.0001, a + d)
    node.connect(gain).connect(output(ctx, id))
    node.start(a)
    node.stop(a + d + 0.02)
  }
  if (id === 'horn') tone(280, 265, 0.18, 0.04, 'sawtooth')
  if (id === 'buzzer') tone(148, 145, 0.64, 0.071, 'sawtooth')
  if (id === 'whistle') {
    tone(3070, 3230, 0.26, 0.052)
    tone(3220, 3390, 0.27, 0.04)
  }
  if (id === 'bounce') {
    tone(171, 54, 0.15, 0.18)
    tone(398, 115, 0.065, 0.027, 'triangle')
  }
  if (id === 'pass') tone(360, 125, 0.093, 0.018, 'triangle')
  if (id === 'slam') {
    tone(153, 52, 0.245, 0.24, 'triangle')
    tone(498, 178, 0.28, 0.09)
    tone(257, 79, 0.18, 0.065, 'sawtooth', 0.014)
  }
  if (id === 'rim') {
    tone(570, 440, 0.21, 0.058, 'triangle')
    tone(235, 102, 0.12, 0.06)
  }
  if (id === 'card') tone(365, 750, 0.085, 0.042, 'triangle')
  if (id === 'net') {
    const buffer = ctx.createBuffer(1, ctx.sampleRate * 0.44, ctx.sampleRate),
      ch = buffer.getChannelData(0)
    for (let j = 0; j < ch.length; j++)
      ch[j] = (Math.random() - 0.5) * 0.23 * Math.sin((j / ch.length) * Math.PI) ** 4
    const source = ctx.createBufferSource(),
      filter = ctx.createBiquadFilter()
    source.buffer = buffer
    filter.frequency.value = 4200
    source.connect(filter).connect(output(ctx, id))
    source.start()
    tone(740, 780, 0.17, 0.037, 'sine', 0.08)
    tone(1100, 1190, 0.19, 0.03, 'sine', 0.17)
  }
}
let view
function cut() {
  if (matchMedia('(prefers-reduced-motion: reduce)').matches) return
  const wipe = document.createElement('div')
  wipe.className = 'cut'
  document.body.append(wipe)
  wipe.onanimationend = () => wipe.remove()
}
function leaveCourt() {
  cancelDrag()
  hud.replaceChildren()
  g = null
  view = null
  document.querySelector('.walkon')?.remove()
}
function home() {
  leaveCourt()
  pausedMatch = null
  campaign.current = null
  modal = 'home'
  view = { time: 0 }
  overlay.innerHTML = `<section class="home">
  ${act('profiles', icon('profile') + ' Profile ' + (campaign.profile.id + 1), 'icon profilebutton', 'Profiles')}
  <div class="titlelock"><h1>Playbook</h1>
  <nav aria-label="Main menu">
    ${act('campaign', 'Start', 'action', 'Start')}
    ${act('compendium', 'Compendium', 'action', 'Compendium')}
    ${act('settings', 'Settings', 'action', 'Settings')}
    ${act('exit', 'Exit', 'action', 'Exit')}
  </nav></div></section>`
  cut()
  if (campaign.profile.pendingUnlocks?.length) {
    render(null, 0, view)
    campaign.presentUnlocks()
  }
}
function practice(player, shots, team) {
  const r = campaign.current
  const drill = team ? { conditioning: r.roster } :
    { player, shots, rebounder: r.roster.find((p) => p.look !== player.look) }
  view = { kit: homeTeam(r), ...drill, start: performance.now(), time: 0 }
}
// Keep existing controls, focus, scroll offsets and entrance animations on same-view updates.
// These fragments contain display markup and buttons only. Settings owns its live inputs.
function updateView(root, html) {
  const template = document.createElement('template')
  template.innerHTML = html
  function sync(parent, next) {
    const old = Array.from(parent.childNodes)
    next.childNodes.forEach((node, i) => {
      const current = old[i]
      if (!current) return parent.append(node.cloneNode(true))
      if (current.isEqualNode(node)) return
      if (
        current.nodeName !== node.nodeName ||
        current.nodeType !== Node.ELEMENT_NODE ||
        current.dataset.do !== node.dataset.do
      ) {
        current.replaceWith(node.cloneNode(true))
        return
      }
      for (const attr of current.getAttributeNames())
        if (!node.hasAttribute(attr)) current.removeAttribute(attr)
      for (const attr of node.attributes)
        if (current.getAttribute(attr.name) !== attr.value) current.setAttribute(attr.name, attr.value)
      sync(current, node)
    })
    for (const child of old.slice(next.childNodes.length)) child.remove()
  }
  sync(root, template.content)
}
function seasonScreen(title, body) {
  if (
    modal === 'season' &&
    ['identity', 'coaches', 'compendium', 'event', 'reward', 'difficulty'].includes(campaign.page) &&
    $('.page-' + campaign.page) &&
    $('.sheet h1').textContent === title
  ) {
    updateView($('.sheet .season').parentElement, '<header><h1>' + title + '</h1></header>' + body)
    return
  }
  const transition = modal !== 'season' || ['film', 'map'].includes(campaign.page)
  leaveCourt()
  modal = 'season'
  const map = campaign.page === 'map',
    film = campaign.page === 'film',
    drafting = campaign.page === 'draft'
  const back = !map && (!film || campaign.current?.event)
  overlay.innerHTML =
    '<section class="campus ' +
    (map ? 'campusmap' : film ? 'practice' : drafting ? 'draftfloor' : '') +
    '">' +
    (map || film
      ? body
      : '<div class="sheet"><header><h1>' + title + '</h1>' + '</header>' + body + '</div>') +
    (['launch', 'profiles', 'compendium', 'archive'].includes(campaign.page) ? '' : menuButton()) +
    (back ? act('season:exit', icon('back'), 'icon backarrow', 'Back') : '') +
    '</section>'
  if (map) {
    const scroll = $('.scrollcourt'),
      pin = $('.pin.live')
    if (pin) scroll.scrollTop = pin.offsetTop - scroll.clientHeight * 0.7
    const hover = (e) => {
      const target = e.target.closest('.pin')
      if (!target) return
      const tip = target.querySelector('.details')
      const r = target.getBoundingClientRect()
      tip.style.left = (r.left > innerWidth * 0.68 ? r.left - tip.offsetWidth - 14 : r.right + 14) + 'px'
      tip.style.top = clamp(r.top, 12, innerHeight - tip.offsetHeight - 12) + 'px'
    }
    scroll.onpointerover = scroll.onfocusin = hover
    scroll.onscroll = () => {
      const pin = scroll.querySelector('.pin:hover,.pin:focus-visible')
      if (pin) hover({ target: pin })
    }
  }
  if (transition) cut()
}
function fresh(coach = starter, run, seed, offerHistory) {
  view = null
  pausedMatch = null
  cut()
  g = new Game(coach, run, seed)
  g.sound = sound
  revision = -1
  prevScore = [0, 0]
  rewards = []
  quickOffers = offerHistory || { act: 0, round: 0 }
  earned = ''
  close()
  draw()
  if (run?.roster)
    interlude(
      g.kits[0].name,
      'Act ' + (run.act + 1) + ' / Starting lineup',
      run.roster.slice(0, 5),
      g.opponent + ' ' + g.kits[1].name,
      g.kits[0],
    )
}
function card(id, i) {
  const c = catalog.cards[id],
    w = g.hand.length
  const n = i - (w - 1) * 0.5,
    x = n * Math.min(10.55, 52 / Math.max(1, w - 1)),
    y = x * x * 0.0024
  const playable = g.can(i)
  return `<div class="card${playable ? '' : ' lock'}" data-card="${i}" style="--x:${x}em;--y:${y}em;--r:${x * 0.28}deg;--kind:${kinds[c.kind]}">
 <div class="type"><b>${g.cost(id)}</b>${c.kind}</div>${thumbnail(id)}
 <strong class="${c.name.length > 12 ? 'long' : ''}">${c.name}</strong><small>${playable ? (i + 1) % 10 : padlock}</small></div>`
}
function expandedCard(id, cost = catalog.cards[id].cost) {
  const c = catalog.cards[id]
  return `<div class="big" style="--kind:${kinds[c.kind]}">
    <div class="type"><b>${cost}</b>${icon(c.kind)}${cardTypes[c.kind][0]}</div>${thumbnail(id)}
    <h2>${c.name}</h2><p>${format(c)}</p></div>`
}
// Inspect without replacing the underlying menu, scroll position or selected reward.
const preview = document.createElement('dialog')
preview.className = 'cardpreview'
document.body.append(preview)
function previewCard(id) {
  if (!catalog.cards[id]) return
  preview.setAttribute('aria-label', catalog.cards[id].name)
  preview.innerHTML = expandedCard(id) + '<button aria-label="Close">' + icon('close') + '</button>'
  preview.showModal()
}
preview.onclick = () => preview.close()
preview.onclose = () => {
  if (!preview.open) preview.replaceChildren()
}
function brand(i) {
  const pop = g.score[i] > prevScore[i]
  prevScore[i] = g.score[i]
  const t = g.kits[i]
  const bonus = !g.final && inBonus(g, i) ? '<small class="bonus">BONUS</small>' : ''
  return `<div style="--team:${t.hex}" class="brand ${i ? 'away' : ''}">${badge(t)}<div class="team"><strong>${t.name}</strong>${bonus}</div><span class="points ${pop ? 'pop' : ''}">${g.score[i]}</span></div>`
}
function huddle() {
  if (g.stage !== 'timeout' || g.returning) return ''
  const adjustment = g.rivalAdjustment
  const report = adjustment ? '<div class="rivalchange"><small>' + g.opponent + ' adjusts</small><strong>' +
    adjustment.title + '</strong>' + adjustment.reason + '</div>' : ''
  if (!g.breakTitle)
    return (
      '<div class="huddle"><small class="micro">Timeout &nbsp; / &nbsp; ' +
      g.kits[g.awayTimeout ? 1 : 0].name +
      '</small><strong>' +
      catalog.coaches[g.awayTimeout ? g.rival : g.coach].name +
      '</strong>' + report + '</div>'
    )
  const periods = g.periodScores
  return `<div class="huddle intermission"><strong>${g.breakTitle}</strong>
 <table><thead><tr><th></th>${periods.map((_, i) => '<th>' + (i < 4 ? 'Q' + (i + 1) : 'OT' + (i - 3)) + '</th>').join('')}</tr></thead>
 <tbody>${g.kits.map((kit, i) => '<tr><th>' + badge(kit) + kit.name + '</th>' + periods.map((s) => '<td>' + s[i] + '</td>').join('') + '</tr>').join('')}</tbody></table>${report}</div>`
}
function boxScore() {
  const statKeys = [
    'pts',
    'boards',
    'assists',
    'steals',
    'fg',
    'fga',
    'three',
    'threeA',
    'ft',
    'fta',
    'fouls',
  ]
  const line = (s) =>
    [
      s.pts,
      s.boards,
      s.assists,
      s.steals,
      s.fg + '–' + s.fga,
      s.three + '–' + s.threeA,
      s.ft + '–' + s.fta,
      s.fouls,
    ]
      .map((value) => '<td>' + value + '</td>')
      .join('')
  const teams = g.kits
    .map((kit, i) => {
      const team = [...(i ? g.away : g.home), ...g.reserves[i]]
      const totals = Object.fromEntries(statKeys.map((k) => [k, 0]))
      const rows = team
        .map((p) => {
          const data = { ...p.stats, pts: p.pts, boards: p.boards, fouls: p.fouls }
          for (const k of statKeys) totals[k] += data[k]
          return `<tr><th>${portrait(p, kit)}<small>${p.n}</small> ${p.name}</th>${line(data)}</tr>`
        })
        .join('')
      return `<table style="--kit:${kit.hex}">
 <thead><tr><th>${badge(kit)} ${kit.name}</th><th>PTS</th><th>REB</th><th>AST</th><th>STL</th><th>FG</th><th>3P</th><th>FT</th><th>PF</th></tr></thead>
 <tbody>${rows}</tbody><tfoot><tr><th>Total</th>${line(totals)}</tr></tfoot></table>`
    })
    .join('')
  if (modal === 'box') return updateView($('.boxscore'), teams)
  modal = 'box'
  cancelDrag()
  overlay.innerHTML = '<section class="boxscore" role="dialog" aria-label="Box score">' + teams + '</section>'
}
function activeEffect(order) {
  const { kind, name, values } = catalog.cards[order.id]
  const stats = Object.entries(values)
    .filter(([key, n]) => key !== 'possessions' && n)
    .map(([key, n]) => `<b class="${n < 0 ? 'loss' : ''}">${n > 0 ? '+' : ''}${n} ${key.replaceAll('_', ' ')}</b>`)
    .join('')
  const players = g.affectedPlayers(order).map((p) => {
    const kit = g.kits[p.team]
    return `<div style="--team:${kit.hex}">${portrait(p, kit)}${p.name}${p.team ? '' : stats}</div>`
  })
  const left = Number.isFinite(order.life) ? `<strong>${order.life + Number(order.counting)}</strong>` : ''
  return `<button class="effect" data-effect="${order.id}" data-inspect="${order.id}" style="--kind:${kinds[kind]}">
    ${icon(kind)}<strong>${name}</strong>${left}
    <div role="tooltip">${players.join('')}</div></button>`
}
function draw() {
  revision = g.revision
  const scheme = (id, k) =>
    `<button data-do="scheme:${k}" class="scheme panel">${icon(k)}<div><small class="micro">${k}</small><strong>${catalog.cards[id]?.name || 'Basic'}</strong></div></button>`
  const counter = (ic, n, c) =>
    `<div class="counter panel" aria-label="${ic === 'discard' ? 'Discards' : 'Play Calls'}" style="color:${c}">${icon(ic)}<strong>${n} / ${ic === 'discard' ? g.exchangeLimit : 3}</strong></div>`
  const pile = (k, n) =>
    act(
      k,
      icon(k) + '<strong>' + n + '</strong>',
      'pile panel',
      k === 'deck' ? 'Remaining deck' : 'Discard pile',
    )
  updateView(
    hud,
    `<div class="left toolbar">${act('roster', icon('roster') + '<b>Roster</b>' + (g.pendingSubs.size ? '<i>' + g.pendingSubs.size + ' queued</i>' : ''))}${campaign.current ? act('map', 'Map') : g.stop === 'Start Game' || g.final ? act('campaign', 'Campaign') : ''}</div>
 <button class="score" data-do="box" aria-label="Box score" aria-expanded="${modal === 'box'}">${brand(0)}<div class="timer"><strong id="clock"></strong><small>${g.q <= 4 ? 'Q' + g.q : 'OT' + (g.q - 4)} <b id="shot"></b></small></div>${brand(1)}</button>
 <div class="right toolbar">${act('timeout', icon('timeout') + '<b>' + (g.requested ? 'Called' : 'Timeout') + '</b><i>' + g.left + '/' + g.timeoutLimit + '</i>', 'icon', 'Timeout', !g.canTimeout)}
 ${menuButton()}</div>
 <div class="left dock"><div class="effects">${g.orders.map(activeEffect).join('')}</div>${scheme(g.o, 'offense')}${scheme(g.d, 'defense')}${g.final || g.stop === 'Continue' ? act('start', g.final ? 'Rewards' : g.stop, 'action') : ''}</div>
 ${g.stop === 'Start Game' ? act('start', g.stop, 'tipoffStart', g.stop) : ''}
 <div class="hand">${g.hand.map((id, i) => card(id, i)).join('')}</div>
 <div class="right resources">${counter('discard', g.swaps, '#c5e0f0')}${counter('energy', g.energy, '#ffde7d')}<div class="piles">${pile('discard', g.discard.length)}${pile('deck', g.pile.length)}</div></div><div id="notice"></div>${huddle()}`,
  )
  timer()
}
function timer() {
  const t = Math.ceil(g.clock)
  $('#clock').textContent = g.final ? 'FINAL' : Math.floor(t / 60) + ':' + String(t % 60).padStart(2, '0')
  $('#shot').textContent = g.stop
    ? g.trip
      ? g.breakTitle
        ? 'BREAK'
        : 'TIMEOUT'
      : 'TIPOFF'
    : g.paused
      ? 'PAUSE'
      : g.final
        ? 'FT'
        : g.stage === 'tip'
          ? 'TIP'
          : g.interruption && !g.interruption.quick
            ? 'FOUL'
            : Math.ceil(g.shotClock)
  $('#notice').textContent = g.messageTime > 0 ? g.message : ''
}
function close() {
  if (modal === 'box') $('.score')?.setAttribute('aria-expanded', 'false')
  modal = ''
  targets = []
  choice = null
  selected = -1
  sub = -1
  overlay.innerHTML = ''
  cancelDrag()
}
function panel(title, body, key) {
  if (modal === key) {
    $('.modal h1').textContent = title
    updateView($('.panelbody'), body)
    return
  }
  modal = key
  cancelDrag()
  overlay.innerHTML =
    '<section class="panel modal"><div class="row head"><h1>' +
    title +
    '</h1>' +
    act('close', icon('close'), 'icon', 'Close') +
    '</div><div class="panelbody">' +
    body +
    '</div></section>'
}
function list(ids, items = catalog.cards) {
  const counts = new Map()
  const cards = items === catalog.cards
  for (const id of ids) counts.set(id, (counts.get(id) || 0) + 1)
  return (
    [...counts]
      .sort(([a], [b]) => items[a].name.localeCompare(items[b].name))
      .map(
        ([id, n]) =>
          (cards ? '<button class="item" data-inspect="' + id + '" aria-haspopup="dialog">' + thumbnail(id)
            : '<div class="item">') +
          '<b>' +
          items[id].name +
          (n > 1 ? ' ×' + n : '') +
          '</b><span>' +
          format(items[id]) +
          (cards ? '</span></button>' : '</span></div>'),
      )
      .join('') || '<p>Nothing here yet.</p>'
  )
}
function roster(n = 0) {
  tab = n
  const nav =
    '<div class="row tabs">' +
    ['Lineup', 'Coach', 'Tendencies', 'Full deck']
      .map((s, i) => act('tab:' + i, s, 'icon ' + (n === i ? 'chosen' : '')))
      .join('') +
    '</div>'
  let body = ''
  if (!n) {
    const row = (p) => {
      const active = p.i < 5,
        incoming = g.pendingSubs.get(p)
      const queued = [...g.pendingSubs.values()].includes(p)
      const status =
        p.fouls >= 6
          ? 'Fouled out'
          : incoming
            ? 'Cancel · #' + incoming.n
            : queued
              ? 'Queued'
              : sub === p.i
                ? 'Selected'
                : active
                  ? 'Sub out'
                  : g.stop
                    ? 'Sub in'
                    : 'Queue'
      return act(
        'sub:' + p.i,
        `${portrait(p, g.kits[0])}<b>${p.role} #${p.n} &nbsp; ${p.name}</b><span>${p.pts} PTS &nbsp; ${p.boards} REB &nbsp; ${p.fouls} PF</span><small>${p.skill} OVR</small><em>${status}</em>`,
        'item ' + (sub === p.i || incoming || queued ? 'chosen' : ''),
        status,
        p.fouls >= 6 || g.final,
      )
    }
    body =
      trainingBonuses(g) + '<div class="rotation"><div><h2>On court</h2>' +
      g.home.map(row).join('') +
      '</div><div><h2>Bench</h2>' +
      g.reserves[0].map(row).join('') +
      '</div></div>'
  }
  if (n === 1) {
    const c = catalog.coaches[g.coach]
    body =
      '<div class="row">' +
      coachPortrait(g.coach) +
      '<div><h2>' +
      c.name +
      '</h2><p>' +
      format(c) +
      '</p></div></div>'
    body +=
      '<div class="row">' +
      coachPortrait(g.rival) +
      '<h2>' +
      g.opponent +
      ' · ' +
      catalog.coaches[g.rival].name +
      '</h2></div>'
    body += '<p>' + catalog.cards[g.rivalCover].name + (g.rivalPlan ? ' · ' + g.rivalPlan.title + ' · ' + g.rivalPlan.reason : '') + '</p>'
    if (!campaign.current && g.stop === 'Start Game' && !g.tendencies.length) {
      body += coachGrid(campaign.profile, g.coach, coachPortrait, 'coach:')
      if (mastered(campaign.profile, g.coach)) body += act('alternate', c.alternate.name, 'action')
    }
  }

  if (n === 2) body = list(g.tendencies, catalog.tendencies)
  if (n === 3) body = list(g.deck)
  panel('Roster', nav + '<div class="rosterpage" data-tab="' + n + '">' + body + '</div>', 'roster')
}
function inspect(i, id = g.hand[i]) {
  if (!id) return
  selected = i
  modal = 'card'
  cancelDrag()
  overlay.innerHTML = expandedCard(id, g.cost(id))
}
function play(i) {
  if (!g.can(i)) {
    close()
    g.notify('Card unavailable')
    return
  }
  const c = catalog.cards[g.hand[i]]
  if (targets.length === c.targets.length) {
    g.play(i, targets)
    sound('card')
    close()
    return
  }
  choice = { i, id: g.hand[i] }
  const own = c.targets[targets.length] === 'ally'
  const hint = (p) => {
    const old = own && g.replacing(choice.id, p)
    return old ? 'Replaces ' + catalog.cards[old].name : p.role
  }
  panel(
    c.name,
    '<p>' +
      format(c) +
      '</p><h2>' +
      (own ? 'Your player' : 'Opponent') +
      '</h2><div class="pick">' +
      (own ? g.home : g.away)
        .map((p) =>
          act(
            'target:' + p.i,
            portrait(p, g.kits[p.team]) +
              '<strong>#' +
              p.n +
              '</strong>' +
              p.name +
              '<small>' +
              hint(p) +
              '</small>',
            'panel',
            '',
            targets.includes(p),
          ),
        )
        .join('') +
      '</div>',
    'target',
  )
}
function summary(pick = '') {
  if (preview.open) preview.close()
  if (campaign.current) {
    rewards = ['campaign']
    campaign.finish(g)
    return
  }
  if (!rewards.length) {
    quickOffers.deck = g.deck
    rewards = cardOffers(quickOffers, (n) => Math.floor(g.rng() * n), campaign.profile)
    quickOffers.round++

    const rest = Object.keys(catalog.tendencies).filter((id) => !g.tendencies.includes(id))
    earned = rest[Math.floor(g.rng() * rest.length)]
  }
  panel(
    g.kits[0].name + ' ' + g.score[0] + ' • ' + g.score[1] + ' ' + g.opponent,
    '<div class="quickreward">' +
      (earned ? '<p class="perk"><b>New tendency · ' + catalog.tendencies[earned].name + '</b> ' +
        format(catalog.tendencies[earned]) + '</p>' : '') +
      '<h2>Add a card</h2><div class="rewardcards">' +
      rewards.map((id) => rewardCard(id, 'pick:' + id, format, g.deck.includes(id), pick === id)).join('') +
      '</div><div class="rewardactions">' + (pick ? act('reward:' + pick, 'Add', 'action') : '') +
      '</div>' + act('reset', 'New run') + act('reward:', 'Skip', 'action skip') + '</div>',
    'final',
  )
}
function command(key) {
  const [op, val] = key.split(':'),
    i = Number(val)
  if (op === 'menu') return options.show()
  if (modal === 'home' && op === 'profiles') return campaign.profiles()
  if (modal === 'home' && op === 'compendium') return campaign.coachScreen(true)
  if (modal === 'home' && op === 'settings') return options.settings()
  if (modal === 'home' && op === 'exit') return options.exit()
  if (op === 'campaign') return campaign.menu()
  if (op === 'map' && g && campaign.current && !g.final) {
    // The season screens detach the court. Keep the live match out of the save slot.
    pausedMatch = g
    return campaign.hub()
  }
  if (key === 'season:play' && pausedMatch) {
    document.querySelectorAll('.cut').forEach((wipe) => wipe.remove())
    g = pausedMatch
    pausedMatch = null
    close()
    draw()
    return
  }
  if (key === 'season:exit') return campaign.exit()
  if (op === 'season') return campaign.command(val)
  if (!g) return
  if (op === 'box') {
    if (modal === 'box') close()
    else {
      boxScore()
      $('.score').setAttribute('aria-expanded', 'true')
    }
    return
  }
  if (op === 'start') g.final ? summary() : g.begin()
  if (op === 'timeout') g.timeout()
  if (op === 'roster') roster()
  if (op === 'tab') {
    const switching = modal === 'roster' && tab !== i
    sub = -1
    roster(i)
    if (switching) $('.rosterpage').scrollTop = 0
  }
  if (op === 'close') modal === 'season' ? campaign.exit() : close()
  if (op === 'alternate' && !campaign.current && !g.trip && !g.tendencies.length && mastered(campaign.profile, g.coach))
    fresh(g.coach, { alternate: true })
  if (op === 'scheme') inspect(-1, g[val[0]])
  if (op === 'deck') panel('Remaining deck', list(g.pile), 'deck')
  if (op === 'discard') panel('Discard pile', list(g.discard), 'discard')
  if (op === 'sub') {
    const queued = [...g.pendingSubs].find(([out, enter]) => out.i === i || enter.i === i)
    if (queued) {
      g.cancelSub(queued[0].i)
      sub = -1
    } else if (i === sub) sub = -1
    else if (sub < 0 || i < 5 === sub < 5) sub = i
    else {
      g.sub(Math.min(sub, i), Math.max(sub, i))
      sub = -1
    }
    roster()
  }
  if (
    op === 'coach' &&
    campaign.profile.coaches.includes(val) &&
    !campaign.current &&
    !g.trip &&
    g.deck.length === catalog.base_deck.length + catalog.coaches[g.coach].grants.length &&
    !g.tendencies.length
  )
    fresh(val)
  if (op === 'target' && choice) {
    if (g.hand[choice.i] !== choice.id) {
      close()
      return
    }
    targets.push(g.ten[i])
    play(choice.i)
  }
  if (op === 'pick' && modal === 'final' && rewards.includes(val)) return summary(val)
  if (op === 'reward' && modal === 'final' && !campaign.current && (!val || (rewards.includes(val) && cardAvailable(val, campaign.profile))))
    fresh(
      g.coach,
      {
        deck: val ? [...g.deck, val] : g.deck,
        tendencies: earned ? [...g.tendencies, earned] : g.tendencies,
      },
      g.seed,
      quickOffers,
    )
  if (op === 'reset') fresh()
  if (revision !== g.revision) draw()
}
function cancelDrag() {
  dragging = null
  drag.innerHTML = ''
  document.querySelectorAll('.hot').forEach((b) => b.classList.remove('hot'))
}
document.addEventListener('click', (e) => {
  if (options.active || preview.contains(e.target)) return
  const inspect = e.target.closest('[data-inspect]')
  if (inspect) return previewCard(inspect.dataset.inspect)
  const art = e.target.closest('.candidates .item .art') ||
    e.target.closest('.rewardcard[aria-pressed=true]')?.querySelector('.art')
  if (art) return previewCard(art.dataset.art)
  const key = e.target.closest('[data-do]')?.dataset.do
  if (key) command(key)
  else if (e.target === overlay && g) close()
})
document.addEventListener('pointerdown', (e) => {
  if (document.querySelector('.walkon')) {
    document.querySelector('.walkon').remove()
    e.preventDefault()
    return
  }
  enable()
  if (options.active || preview.open || modal || e.button !== 0) return
  const card = e.target.closest('.card')
  if (card) {
    const i = +card.dataset.card
    dragging = { x: e.clientX, y: e.clientY, i, id: g.hand[i], el: card, active: false }
  }
})
document.addEventListener('pointermove', (e) => {
  if (!dragging) return
  const d = dragging
  if (!d.active && Math.hypot(d.x - e.clientX, d.y - e.clientY) < 6) return
  if (!d.active) {
    drag.innerHTML = d.el.outerHTML
    d.active = true
  }
  drag.style.left = e.clientX + 'px'
  drag.style.top = e.clientY + 'px'
  document
    .querySelectorAll('.pile,.scheme')
    .forEach((b) => b.classList.toggle('hot', b.matches(':hover') && b.dataset.do !== 'deck'))
})
document.addEventListener('pointerup', (e) => {
  if (!dragging) return
  const { i, id, active } = dragging
  const dest = document.elementFromPoint(e.clientX, e.clientY)?.closest('[data-do]')?.dataset.do
  cancelDrag()
  if (g.hand[i] !== id || modal) return
  if (!active) {
    inspect(i)
    return
  }
  if (dest === 'discard') {
    if (g.exchange(i)) sound('card')
    else g.notify(g.stop ? 'No discards left' : 'Discard during a timeout')
  } else if (
    dest === 'scheme:' + catalog.cards[id].kind ||
    (!dest && e.clientY < innerHeight * 0.74 && e.clientY > innerHeight * 0.11)
  )
    play(i)
})
addEventListener('pointercancel', cancelDrag)
addEventListener('blur', cancelDrag)
addEventListener('keydown', (e) => {
  if (e.key === 'F11') {
    e.preventDefault()
    if (!e.repeat) options.fullscreen()
    return
  }
  if (preview.open) return
  if (options.active) {
    if (e.key === 'Escape') {
      e.preventDefault()
      if (!e.repeat) options.back()
    }
    return
  }
  if (e.repeat) return
  if ($('.walkon')) {
    $('.walkon').remove()
    e.preventDefault()
    return
  }
  if (g && $('.cut')) return
  enable()
  if (modal === 'home') {
    if (['ArrowUp', 'ArrowDown'].includes(e.key)) {
      e.preventDefault()
      const entries = [...document.querySelectorAll('.home nav button')]
      const index = entries.indexOf(document.activeElement)
      const next = e.key === 'ArrowDown' ? index + 1 : (index < 0 ? 0 : index) - 1
      entries[(next + entries.length) % entries.length].focus()
      return
    }
    if (e.key === 'Enter' && !e.target.closest('button')) {
      e.preventDefault()
      campaign.menu()
    }
    return
  }
  if (e.key === 'Escape') {
    e.preventDefault()
    if (modal === 'season' && ['profiles', 'compendium', 'archive', 'launch'].includes(campaign.page)) campaign.exit()
    else if (modal && modal !== 'season') close()
    else options.show()
    return
  }
  if (modal) {
    if (modal === 'box' && e.target.closest('button.score')) return
    if (modal === 'season' && e.key === 'Enter' && !e.target.closest('button'))
      $('.pin.live.gamepin, .filmfoot button')?.click()
    if (modal === 'card' && selected >= 0) {
      if (e.key.toLowerCase() === 'd') {
        g.exchange(selected)
        close()
      }
      if (e.key === ' ' || e.key.toLowerCase() === 'p') {
        const i = selected
        close()
        play(i)
      }
    }
    return
  }
  if (e.target.matches('button.score:focus-visible') && ['Enter', ' '].includes(e.key)) return
  if (e.key === 'Enter') {
    e.preventDefault()
    command('start')
  }
  if (e.key === ' ') {
    e.preventDefault()
    options.show()
  }
  if (e.key.toLowerCase() === 't') command('timeout')
  if (/^\d$/.test(e.key)) inspect((Number(e.key) + 9) % 10)
})
async function boot() {
  await Promise.all([
    document.fonts.load('800 40px barlow-condensed'),
    document.fonts.load('600 18px barlow'),
  ])
  render = createScene($('#arena'))
  home()
  let last = performance.now(),
    acc = 0,
    clock = -1,
    bounce = 0
  function frame(now) {
    const dt = clamp((now - last) * 0.001, 0, 0.12)
    last = now
    if (options.active || pausedMatch) {
      requestAnimationFrame(frame)
      return
    }
    if (!g) {
      clock = -1
      acc = 0
      if (view) {
        view.time = view.start ? Math.max(0, (now - view.start) * 0.001) : view.time + dt
        if (matchMedia('(prefers-reduced-motion: reduce)').matches) view.time = view.player ? 10.5 : view.conditioning ? 7 : 1
        if ((view.player || view.conditioning) && !view.finished) practiceOverlay(view, sound)
        render(null, dt, view)
      }
      requestAnimationFrame(frame)
      return
    }
    acc += dt
    while (acc >= 1 / 120) {
      g.step(1 / 120)
      acc -= 1 / 120
    }
    if (g.holder && g.active) {
      const beat = Math.floor((g.time * 8.8) / Math.PI + 0.5)
      if (beat !== bounce && g.holder.raise < 0.25) sound('bounce')
      bounce = beat
    }
    if (g.messageTime > 0) {
      g.messageTime -= dt
      if (g.messageTime <= 0) $('#notice').textContent = ''
    }
    if (revision !== g.revision) {
      if (modal === 'roster' && tab === 0) roster(tab)
      if (modal === 'box') boxScore()
      if (g.final && !rewards.length) summary()
      if (!g) {
        requestAnimationFrame(frame)
        return
      }
      draw()
    }
    const current = g.stage + ':' + (100 * Math.ceil(g.clock) + Math.ceil(g.shotClock || 0))
    if (clock !== current) {
      timer()
      clock = current
    }
    render(g, dt)
    requestAnimationFrame(frame)
  }
  requestAnimationFrame(frame)
}
boot()
