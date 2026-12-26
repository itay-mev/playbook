import { interlude } from './cinema.js'
import { createScene, teal, orange } from './arena.js'
import { Campaign } from './campaign.js'
import { Game, catalog, clamp } from './game.js'
const $ = (selector) => document.querySelector(selector)
const hud = $('#hud'),
  overlay = $('#overlay'),
  drag = $('#drag')
const icons = {
  roster: 'M3 21v-2a6 6 0 0 1 12 0v2 M13 4a4 4 0 0 1 0 7 M17 13q5 0 5 7 M5 7a4 4 0 1 1 8 0a4 4 0 1 1-8 0',
  timeout: 'M5 7V3h14v4M12 3v18M9 21h6',
  pause: 'M7 4v16M17 4v16',
  play: 'M7 4l12 8L7 20z',
  discard: 'M3 6h18M6 6l1 15h10l1-15M9 5V3h6v2M10 10v7M14 10v7',
  deck: 'M2 7l10-5 10 5-10 5zM2 12l10 5 10-5M2 17l10 5 10-5',
  energy: 'M14 2L4 14h7l-1 8 10-12h-7z',
  close: 'M5 5l14 14M5 19L19 5',
  offense: 'M4 17a2 2 0 1 0 .1 0M6 14q.5-7 11-7M14 3l5 4-5 4M15 15l6 6m-6 0 6-6',
  defense: 'M12 2L3 6v6q0 6 9 10 9-4 9-10V6zM12 7v10M8 9l4-2 4 2',
  assignment: 'M2 12h5m10 0h5M12 2v5m0 10v5M12 4a8 8 0 1 0 .01 0M12 10a2 2 0 1 0 .01 0',
  adjustment: 'M3 7h9m5 0h4M3 17h4m5 0h9M14 4a3 3 0 1 0 .1 0M10 14a3 3 0 1 0 .1 0',
  volume: 'M3 9h4l5-5v16l-5-5H3zM16 8q4 4 0 8M19 5q7 7 0 14',
  mute: 'M3 9h4l5-5v16l-5-5H3zM16 9l6 6m-6 0 6-6',
}
const icon = (name) => '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="' + icons[name] + '"/></svg>'
const kinds = { offense: '#086576', defense: '#a33226', assignment: '#62387e', adjustment: '#226448' }
const mark = (team) =>
  '<svg viewBox="0 0 42 42" class="mark"><path d="' +
  (team
    ? 'M21 2Q21 11 29 15L31 9Q45 32 23 40Q31 32 20 24Q20 32 12 35Q0 28 9 13L13 19Q13 10 21 2'
    : 'M1 30C15 27 9 3 30 5Q38 6 36 16Q29 9 25 16Q23 26 41 24Q31 36 18 31Q10 37 1 30M8 26Q17 24 22 10Q14 22 8 26') +
  '"/></svg>'
const format = (c) =>
  c.description
    .replace(/\{(\+?)(\w+)\}/g, (_, sign, k) => sign + (c.values[k] ?? c[k]))
    .replace(/\[([^\]]+)\]/g, '<em>$1</em>')
const act = (key, content, cls = 'icon', title = '', disabled = false) =>
  `<button class="${cls}" data-do="${key}" aria-label="${title || key}" title="${title}" ${disabled ? 'disabled' : ''}>${content}</button>`
let g,
  render,
  modal = '',
  revision = -1,
  dragging = null,
  targets = [],
  tab = 0,
  choice = null,
  sub = -1,
  selected = -1
let soundOn = true,
  audio,
  prevScore = [0, 0],
  rewards = [],
  earned = ''
const campaign = new Campaign({
  interlude,
  sound,
  panel: seasonScreen,
  home,
  practice,
  recruits: (pair) => {
    view = { pair, start: performance.now(), time: 0 }
  },
  fresh,
  act,
  face,
  format,
  list,
})
function enable() {
  if (soundOn) {
    audio ??= new AudioContext()
    if (audio.state === 'suspended') audio.resume()
  }
}
function sound(id) {
  if (!soundOn || !audio) return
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
    node.connect(gain).connect(ctx.destination)
    node.start(a)
    node.stop(a + d + 0.02)
  }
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
    source.connect(filter).connect(ctx.destination)
    source.start()
    tone(740, 780, 0.17, 0.037, 'sine', 0.08)
    tone(1100, 1190, 0.19, 0.03, 'sine', 0.17)
  }
}
let view
function cut() {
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
  campaign.current = null
  modal = 'home'
  view = { time: 0 }
  overlay.innerHTML = `<section class="home"><div class="titlelock"><div class="college">College basketball</div><h1>Playbook</h1>
  ${act('campaign', 'Start', 'action', 'Start')}
  ${act('season:exhibition', 'Quick game', 'quick', 'Quick game')}</div></section>`
  cut()
}
function practice(player, shots) {
  view = { player, shots, start: performance.now(), time: 0 }
}
function seasonScreen(title, body) {
  const transition = modal !== 'season' || ['film', 'map'].includes(campaign.page)
  leaveCourt()
  modal = 'season'
  const map = campaign.page === 'map',
    film = campaign.page === 'film',
    drafting = campaign.page === 'draft'
  const back = ['slots', 'coaches', 'draft', 'event', 'reward', 'decision'].includes(campaign.page)
  overlay.innerHTML =
    '<section class="campus ' +
    (map ? 'campusmap' : film ? 'practice' : drafting ? 'draftfloor' : '') +
    '">' +
    (map || film
      ? body
      : '<div class="sheet"><header><h1>' +
        title +
        '</h1>' +
        (back ? act('season:exit', campaign.page === 'slots' ? 'Home' : 'Saves') : '') +
        '</header>' +
        body +
        '</div>') +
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
function fresh(coach, run, seed) {
  view = null
  cut()
  g = new Game(coach, run, seed)
  g.sound = sound
  revision = -1
  prevScore = [0, 0]
  rewards = []
  earned = ''
  close()
  draw()
  if (run?.roster)
    interlude('Tide', 'Act ' + (run.act + 1) + ' / Starting lineup', run.roster.slice(0, 5), g.opponent)
}
function card(id, i, big = false) {
  const c = catalog.cards[id],
    w = g.hand.length
  const n = i - (w - 1) * 0.5,
    x = n * Math.min(10.55, 52 / Math.max(1, w - 1)),
    y = x * x * 0.0024
  return `<div class="${big ? 'big' : 'card' + (g.can(i) ? '' : ' lock')}" data-card="${i}" style="--x:${x}em;--y:${y}em;--r:${x * 0.28}deg;--kind:${kinds[c.kind]}">
 <div class="type"><b>${g.cost(id)}</b>${c.kind}${big && ['offense', 'defense'].includes(c.kind) ? ' scheme' : ''}</div><div class="art">${icon(c.kind)}</div>
 ${big ? '<h2>' + c.name + '</h2><p>' + format(c) + '</p>' : '<strong>' + c.name + '</strong><small>' + (g.can(i) ? (i + 1) % 10 : 'locked') + '</small>'}</div>`
}
function brand(i) {
  const pop = g.score[i] > prevScore[i]
  prevScore[i] = g.score[i]
  return `<div style="--team:${i ? orange : teal}" class="brand ${i ? 'away' : ''}">${mark(i)}<div class="team"><strong>${
    i
      ? g.opponent.length <= 5
        ? g.opponent
        : g.opponent
            .split(' ')
            .map((s) => s.slice(0, 2))
            .join('')
            .slice(0, 4)
      : 'Tide'
  }</strong><small>${g.fouls[i] >= (g.q > 4 ? 4 : 5) ? 'PENALTY' : g.fouls[i] + ' FOUL' + (g.fouls[i] === 1 ? '' : 'S')}</small></div><span class="points ${pop ? 'pop' : ''}">${g.score[i]}</span></div>`
}
function draw() {
  revision = g.revision
  const scheme = (id, k, c) =>
    `<button data-do="scheme:${k}" class="scheme panel" style="--team:${c}">${icon(k)}<div><small class="micro">${k}</small><strong>${catalog.cards[id]?.name || 'Basic'}</strong></div></button>`
  const counter = (ic, n, c) =>
    `<div class="counter panel" title="${ic === 'discard' ? 'Discards' : 'Play Calls'}" style="color:${c}">${icon(ic)}<strong>${n} / 3</strong></div>`
  const pile = (k, n) =>
    act(
      k,
      icon(k) + '<strong>' + n + '</strong><small class="micro">' + k + '</small>',
      'pile panel',
      k === 'deck' ? 'Remaining deck' : 'Discard pile',
    )
  hud.innerHTML = `<div class="left toolbar">${act('roster', icon('roster') + '<b>Roster</b>')}${act('sound', icon(soundOn ? 'volume' : 'mute'), 'icon', 'Sound')}${g.stop === 'Start Game' || g.final ? act('campaign', campaign.current ? 'Map' : 'Campaign') : ''}${!campaign.current && g.stop === 'Start Game' && !g.tendencies.length ? act('tab:1', catalog.coaches[g.coach].name, 'icon', 'Choose coach') : ''}</div>
 <div class="score">${brand(0)}<div class="timer"><strong id="clock"></strong><small>${g.q <= 4 ? 'Q' + g.q : 'OT' + (g.q - 4)} <b id="shot"></b></small></div>${brand(1)}</div>
 <div class="right toolbar">${act('timeout', icon('timeout') + '<b>' + (g.requested ? 'Called' : 'Timeout') + '</b><i>' + g.left + '/4</i>', 'icon', 'Timeout', !!g.stop || g.returning || g.requested || !g.left || g.final)}
 ${act('pause', icon(g.paused ? 'play' : 'pause') + '<b>' + (g.paused ? 'Resume' : 'Pause') + '</b>', 'icon', 'Pause', !!g.stop || g.returning || g.final)}</div>
 <div class="left dock">${scheme(g.o, 'offense', teal)}${scheme(g.d, 'defense', orange)}${g.final || g.stop ? act('start', g.final ? 'Rewards' : g.stop, 'action') : ''}</div>
 <div class="hand">${g.hand.map((id, i) => card(id, i)).join('')}</div>
 <div class="right resources">${counter('discard', g.swaps, '#c5e0f0')}${counter('energy', g.energy, '#ffde7d')}<div class="piles">${pile('discard', g.discard.length)}${pile('deck', g.pile.length)}</div></div><div id="notice"></div>${g.stage === 'timeout' && !g.returning ? '<div class="huddle"><small class="micro">Timeout &nbsp; / &nbsp; Tide</small><strong>' + catalog.coaches[g.coach].name + '</strong></div>' : ''}`
  timer()
}
function timer() {
  const t = Math.ceil(g.clock)
  $('#clock').textContent = g.final ? 'FINAL' : Math.floor(t / 60) + ':' + String(t % 60).padStart(2, '0')
  $('#shot').textContent = g.stop
    ? g.trip
      ? 'TIMEOUT'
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
  modal = ''
  targets = []
  choice = null
  selected = -1
  sub = -1
  overlay.innerHTML = ''
  cancelDrag()
}
function panel(title, body, key) {
  modal = key
  overlay.innerHTML =
    '<section class="panel modal"><div class="row head"><h1>' +
    title +
    '</h1>' +
    act('close', icon('close'), 'icon', 'Close') +
    '</div>' +
    body +
    '</section>'
}
function list(ids, items = catalog.cards) {
  const counts = new Map()
  for (const id of ids) counts.set(id, (counts.get(id) || 0) + 1)
  return (
    [...counts]
      .sort(([a], [b]) => items[a].name.localeCompare(items[b].name))
      .map(
        ([id, n]) =>
          '<div class="item"><b>' +
          items[id].name +
          (n > 1 ? ' ×' + n : '') +
          '</b><span>' +
          format(items[id]) +
          '</span></div>',
      )
      .join('') || '<p>Nothing here yet.</p>'
  )
}
function face(i) {
  const c = ['#f8b477', '#733822', '#bc673d', '#845038', '#e6ac7a'][i]
  return `<svg class="portrait" viewBox="0 0 90 100" stroke="none" style="stroke:none"><rect width="90" height="100" rx="12" fill="#124854"/><path fill="#142132" d="M5 100L8 83 33 69H57L82 83 86 100Z"/><path fill="#fff5dc" d="M29 69L45 100 61 69Z"/><path fill="${c}" d="M23 26L37 12H59L68 32 62 61 52 73H37L26 60Z"/><path fill="#221d24" d="M22 45L19 22 28 10 49 ${i * 3} 68 14 70 36 62 45 59 28 30 31 28 43Z"/><path stroke="#18151a" stroke-width="4" d="M32 41H40M50 41H58M40 59H50"/></svg>`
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
  if (!n)
    body = [...g.home, ...g.reserves[0]]
      .map((p) =>
        act(
          'sub:' + p.i,
          `<b>${p.i >= 10 ? 'RES' : p.role} &nbsp; #${p.n} &nbsp; ${p.name}</b><span>${p.pts} PTS &nbsp; ${p.boards} REB &nbsp; ${p.fouls} PF</span> OVR ${p.skill}`,
          'item ' + (p.i === sub ? 'chosen' : ''),
          '',
          !g.stop || p.fouls >= 6,
        ),
      )
      .join('')
  if (n === 1) {
    const c = catalog.coaches[g.coach]
    body =
      '<div class="row">' +
      face(Object.keys(catalog.coaches).indexOf(g.coach)) +
      '<div><h2>' +
      c.name +
      '</h2><p>' +
      format(c) +
      '</p></div></div>'
    body += '<h2>' + g.opponent + ' · ' + catalog.coaches[g.rival].name + '</h2>'
    if (!campaign.current && g.stop === 'Start Game' && !g.tendencies.length)
      body += Object.entries(catalog.coaches)
        .map(([id, c]) => act('coach:' + id, '<b>' + c.name + '</b><span>' + format(c) + '</span>', 'item'))
        .join('')
  }
  if (n === 2) body = list(g.tendencies, catalog.tendencies)
  if (n === 3) body = list(g.deck)
  panel('Roster', nav + body, 'roster')
}
function inspect(i, id = g.hand[i]) {
  if (!id) return
  selected = i
  modal = 'card'
  overlay.innerHTML = card(id, i, true)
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
            '<strong>#' + p.n + '</strong>' + p.name + '<small>' + p.role + '</small>',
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
function summary() {
  if (campaign.current) {
    rewards = ['campaign']
    campaign.finish(g)
    return
  }
  if (!rewards.length) {
    const pool = Object.keys(catalog.cards)
    for (let i = 0; i < 3; i++) rewards.push(pool.splice(Math.floor(g.rng() * pool.length), 1)[0])
    const rest = Object.keys(catalog.tendencies).filter((id) => !g.tendencies.includes(id))
    earned = rest[Math.floor(g.rng() * rest.length)]
  }
  panel(
    'Tide ' + g.score[0] + ' • ' + g.score[1] + ' ' + g.opponent,
    (earned ? '<h2>New tendency</h2>' + list([earned], catalog.tendencies) : '') +
      '<h2>Add a card</h2>' +
      rewards
        .map((id) =>
          act(
            'reward:' + id,
            '<b>' + catalog.cards[id].name + '</b><span>' + format(catalog.cards[id]) + '</span>',
            'item',
          ),
        )
        .join('') +
      '<div class="row">' +
      act('reward:', 'Skip and play', 'action') +
      act('reset', 'New run') +
      '</div>',
    'final',
  )
}
function command(key) {
  const [op, val] = key.split(':'),
    i = Number(val)
  if (op === 'campaign') return campaign.current ? campaign.hub() : campaign.menu()
  if (key === 'season:exit') return campaign.exit()
  if (op === 'season') return campaign.command(val)
  if (!g) return
  if (op === 'start') g.final ? summary() : g.begin()
  if (op === 'pause' && !g.final && !g.stop && !g.returning) {
    g.paused = !g.paused
    g.revision++
  }
  if (op === 'timeout') g.timeout()
  if (op === 'roster') roster()
  if (op === 'tab') roster(i)
  if (op === 'close') modal === 'season' ? campaign.exit() : close()
  if (op === 'scheme') inspect(-1, g[val[0]])
  if (op === 'deck') panel('Remaining deck', list(g.pile), 'deck')
  if (op === 'discard') panel('Discard pile', list(g.discard), 'discard')
  if (op === 'sound') {
    soundOn = !soundOn
    draw()
  }
  if (op === 'sub') {
    if (i < 5) sub = i
    else {
      g.sub(sub, i)
      sub = -1
    }
    roster()
  }
  if (
    op === 'coach' &&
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
  if (op === 'reward')
    fresh(
      g.coach,
      {
        deck: val ? [...g.deck, val] : g.deck,
        tendencies: earned ? [...g.tendencies, earned] : g.tendencies,
      },
      g.seed,
    )
  if (op === 'reset') fresh()
  if (revision !== g.revision) draw()
}
function cancelDrag() {
  dragging = null
  drag.innerHTML = ''
  document.querySelectorAll('.hot').forEach((b) => b.classList.remove('hot'))
}
document.addEventListener('animationstart', (e) => {
  if (e.target.matches('.tally span')) sound(e.target.classList.contains('hit') ? 'net' : 'rim')
})
document.addEventListener('click', (e) => {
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
  if (modal || e.button !== 0) return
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
  cancelDrag()
  if (g.hand[i] !== id || modal) return
  if (!active) {
    inspect(i)
    return
  }
  const dest = document.elementFromPoint(e.clientX, e.clientY)?.closest('[data-do]')?.dataset.do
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
  if (e.key === 'F11' && window.chrome?.webview) {
    e.preventDefault()
    window.chrome.webview.postMessage('fullscreen')
    return
  }
  if (e.repeat) return
  document.querySelector('.walkon')?.remove()
  enable()
  if (modal === 'home') {
    if (e.key === 'Enter' && !e.target.closest('button')) {
      e.preventDefault()
      campaign.menu()
    }
    return
  }
  if (modal === 'season' && e.key === 'Escape') {
    campaign.exit()
    return
  }
  if (e.key === 'Escape') {
    if (modal || dragging) close()
    else command('pause')
    return
  }
  if (modal) {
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
  if (e.key === 'Enter') {
    e.preventDefault()
    command(g.paused ? 'pause' : 'start')
  }
  if (e.key === ' ') {
    e.preventDefault()
    command('pause')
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
    if (!g) {
      clock = -1
      acc = 0
      if (view) {
        view.time = view.start ? Math.max(0, (now - view.start) * 0.001) : view.time + dt
        if (matchMedia('(prefers-reduced-motion: reduce)').matches) view.time = view.player ? 10.5 : 1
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
      if (modal === 'roster') roster(tab)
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
