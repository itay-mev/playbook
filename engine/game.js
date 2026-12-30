import { gather, finishStep } from './finish.js'
import { identity, homeTeam, visitingCoach } from './teams.js'
import { starterDeck } from './cards.js'
import { adjustOpponent, rivalHelper, scout } from './opponents.js'
import { baseShot, contest, passProtection, rebound, runningSpeed } from './ratings.js'
import catalog from '../resources/coaching.json' with { type: 'json' }
import {
  court,
  threePoint,
  tip as startTip,
  circle,
  resetTeamFouls,
  officiate,
  shootingContact,
  afterShot,
  reachIn,
  baseline,
  collect,
  looseBall,
  pickupSpot,
  moveCrew,
} from './officials.js'
export { catalog }
export const clamp = (x, a, b) => Math.max(a, Math.min(b, x))
const mix = (a, b, t) => a + (b - a) * t
const distance = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
const isPress = (id) => id.startsWith('press_') || id.endsWith('_press')
const calledPlay = (card) => card.kind === 'play' && card.duration?.type === 'offensive_possessions'
const transition = (id) => id === 'crash_the_glass' || id === 'get_back'
const matchup = (id) => ['the_box', 'chauffeur', 'three_and_d'].includes(id)
function applyOrder(orders, next) {
  if (next.id === 'reset') return orders.filter((o) => catalog.cards[o.id].kind !== 'assignment')
  return orders.filter((o) => o.id !== next.id &&
    !(transition(o.id) && transition(next.id)) &&
    !(matchup(o.id) && matchup(next.id) && o.targets[0] === next.targets[0])).concat(next)
}
const basket = court.rim
const roles = ['PG', 'SG', 'SF', 'PF', 'C']
const names = [
  'Cole',
  'Reyes',
  'Ward',
  'Banks',
  'Okafor',
  'Young',
  'Carter',
  'Blake',
  'Lewis',
  'Davis',
  'Miles',
  'Grant',
]
const numbers = [3, 11, 14, 24, 34, 7, 23, 10, 15, 41, 8, 20]
const row = (x, z) => ({ x, z })
const start = [
  [0.3, 0],
  [-2, -5],
  [-2, 5],
  [-4.5, -2.7],
  [-4.5, 2.7],
]
export class Game {
  constructor(coach = 'kyro_austin', run = {}, seed = 386) {
    this.seed = seed
    this.rng = () => (this.seed = (Math.imul(1664525, this.seed) + 1013904223) >>> 0) / 4294967296
    this.coach = coach
    this.deck = run.deck?.slice() || starterDeck(coach, run.alternate)
    this.calls = {}
    this.maxDeficit = 0
    this.exchangeLimit = run.modifiers?.includes('exchanges') ? 1 : 3
    this.timeoutLimit = run.modifiers?.includes('timeouts') ? 2 : 4
    this.tendencies = run.tendencies?.slice() || []
    this.stripe = run.stripe ?? 0
    this.freeThrowBonus = this.tendencies.reduce((n, id) => n + (catalog.tendencies[id]?.values.free_throw || 0), this.stripe) / 100
    this.pile = this.deck.slice()
    this.discard = []
    this.hand = []
    this.o = ''
    this.d = ''
    this.orders = []
    this.queue = []
    this.score = [0, 0]
    this.q = 1
    this.left = this.timeoutLimit
    this.awayLeft = 4
    this.run = 0
    this.lastTimeout = -10
    this.pendingSubs = new Map()
    this.subWait = 0
    this.clock = 90
    this.time = 0
    this.stop = 'Start Game'
    this.paused = false
    this.final = false
    this.trip = 0
    this.ball = { x: 0.8, z: 0, y: 1 }
    this.streak = 0
    this.lastMiss = false
    this.flash = 0
    this.side = 0
    this.dir = 1
    this.players = names.map((name, i) => {
      const [x, z] = start[i % 5],
        team = +(i >= 5 && i < 10)
      return {
        name,
        n: numbers[i],
        i,
        role: roles[i % 5],
        team,
        x: team ? (i === 5 ? 1.8 : -x) : x,
        z,
        angle: team ? -1.57 : 1.57,
        vx: 0,
        vz: 0,
        step: i,
        jump: 0,
        raise: 0,
        reach: 0,
        pts: 0,
        skill: 64 + Math.floor(this.rng() * 12),
        height: [1.84, 1.9, 1.96, 2.04, 2.13][i % 5],
      }
    })
    this.ten = this.players.slice(0, 10)
    this.home = this.ten.slice(0, 5)
    this.away = this.ten.slice(5)
    this.kits = [homeTeam(run), run.awayKit || identity(1, 7)]
    this.periodScores = []
    this.opponent = run.opponent || 'Flare'
    this.rival = visitingCoach(run.seed ?? seed, this.opponent)
    this.rivalScheme = run.offense || 'motion'
    this.rivalCover = run.defense || 'pressure_man'
    this.rivalReads = []
    this.rivalPlan = this.rivalAdjustment = null
    this.reserves = [[], []]
    this.conditioning = run.conditioning ?? 0
    const fill = (p, data) =>
      Object.assign(p, data, {
        stamina: p.team ? 0 : this.conditioning,
        pts: 0,
        fouls: 0,
        boards: 0,
        stats: { fg: 0, fga: 0, three: 0, threeA: 0, ft: 0, fta: 0, assists: 0, steals: 0 },
      })
    for (const p of this.ten) {
      fill(p, p.team ? run.visitors?.[p.i - 5] : run.roster?.[p.i])
      p.look ??= p.i
    }
    this.players = this.ten.slice()
    for (let team = 0; team < 2; team++) {
      const list = team ? run.visitors : run.roster
      const fallback = team
        ? ['Hall', 'James', 'Fox', 'Rios', 'Hill']
        : ['Miles', 'Grant', 'Taylor', 'Brooks', 'Ellis']
      for (let j = 0; j < (list ? list.length - 5 : 5); j++) {
        const p = fill(
          {
            ...this.ten[team * 5 + j],
            i: this.players.length,
            look: 10 + team * 5 + j,
            name: fallback[j],
            n: [8, 20, 26, 31, 44][j],
            skill: 67 + j,
          },
          list?.[j + 5],
        )
        p.look = list?.[j + 5]?.look ?? 10 + team * 5 + j
        this.reserves[team].push(p)
        this.players.push(p)
      }
    }
    this.stage = 'setup'
    this.arm = 0
    this.revision = 0
    this.refill()
    // Campaign preparation never consumes game randomness or duplicates cards.
    const prep = run.prep
    if (prep?.pin && !this.hand.includes(prep.pin)) {
      const at = this.pile.indexOf(prep.pin)
      if (at >= 0) {
        const same = this.hand.findIndex((id) => catalog.cards[id].kind === catalog.cards[prep.pin].kind)
        const slot = same < 0 ? 0 : same
        ;[this.hand[slot], this.pile[at]] = [prep.pin, this.hand[slot]]
      }
    }
    if (prep?.extra) {
      const saved = this.seed
      this.seed = saved ^ 0x19ad3781
      this.draw(prep.extra)
      this.seed = saved
    }
    if (prep?.boost) for (const p of this.players) if (!p.team) p.skill = Math.min(99, p.skill + prep.boost)
    if (prep?.spotlight) {
      const p = this.players.find((p) => !p.team && p.id === prep.spotlight)
      if (p) p.skill = Math.min(99, p.skill + 10)
    }
    if (prep?.injury) {
      const p = this.players.find((p) => !p.team && p.id === prep.injury)
      if (p) p.skill -= 6
    }
    circle(this)
  }
  get active() {
    return !this.stop && !this.paused && !this.final
  }
  get attacking() {
    return this.side ? this.away : this.home
  }
  get defending() {
    return this.side ? this.home : this.away
  }
  get hoop() {
    return row(this.dir * basket, 0)
  }
  get overtime() {
    return this.q > 4
  }
  notify(text) {
    this.message = text
    this.messageTime = 1.8
    this.revision++
  }
  take() {
    if (!this.pile.length) {
      this.pile = this.discard
      this.discard = []
    }
    if (this.pile.length) return this.pile.splice(Math.floor(this.rng() * this.pile.length), 1)[0]
  }
  draw(n) {
    while (n-- > 0 && this.hand.length < 10) {
      const id = this.take()
      if (!id) break
      this.hand.push(id)
    }
  }
  refill() {
    this.energy = 3
    this.swaps = this.exchangeLimit
    this.used = false
    this.draw(5 - this.hand.length)
    this.revision++
  }
  exchange(i) {
    if (!this.stop || !this.swaps || !this.hand[i] || this.final) return false
    const next = this.take()
    if (!next) return false
    this.discard.push(this.hand[i])
    this.hand[i] = next
    this.swaps--
    this.revision++
    return true
  }
  cost(id) {
    const c = catalog.cards[id]
    return c.cost - (this.stop ? c.stoppage_discount || 0 : 0)
  }
  can(i) {
    const id = this.hand[i],
      c = catalog.cards[id]
    if (!c || this.final || this.energy < this.cost(id)) return false
    // A live play can be followed by a call for the next offense. Don't silently
    // spend a second card on an offense that hasn't started yet.
    if (calledPlay(c) && (this.queue.some((o) => calledPlay(catalog.cards[o.id])) ||
      this.orders.some((o) => o.life > 0 && calledPlay(catalog.cards[o.id])))) return false
    return ['offense', 'defense'].includes(c.kind) ? !!this.stop : !this.stop || !this.used
  }
  play(i, targets = []) {
    if (!this.can(i)) return false
    const id = this.hand[i],
      c = catalog.cards[id]
    if (
      targets.length !== c.targets.length ||
      new Set(targets).size !== targets.length ||
      targets.some((p, j) => !(c.targets[j] === 'ally' ? this.home : this.away).includes(p))
    )
      return false
    this.energy -= this.cost(id)
    this.calls[id] = (this.calls[id] || 0) + 1
    this.hand.splice(i, 1)
    if (['offense', 'defense'].includes(c.kind)) {
      const slot = c.kind[0]
      if (this[slot]) this.discard.push(this[slot])
      this[slot] = id
      this.notify(c.name + ' installed')
    } else {
      this.used = true
      this.draw(c.draw || 0)
      this.discard.push(id)
      if (c.kind === 'action' && id !== 'reset') {
        this.notify(c.name)
        return true
      }
      if (id === 'reset') this.queue = this.queue.filter((o) => catalog.cards[o.id].kind !== 'assignment')
      const duration = c.duration || { type: 'game' }
      this.queue.push({ id, targets, q: this.q, duration, life: duration.amount ?? Infinity })
      this.notify(c.name + ' queued')
    }
    return true
  }
  sub(i, j) {
    const starter = this.home[i],
      reserve = this.players[j]
    if (
      this.final ||
      !starter ||
      starter.fouls >= 6 ||
      !this.reserves[0].includes(reserve) ||
      reserve.fouls >= 6
    )
      return false
    if (this.stop) this.swap(starter, reserve)
    else {
      if ([...this.pendingSubs.values()].includes(reserve)) return false
      this.pendingSubs.set(starter, reserve)
      this.revision++
    }
    return true
  }
  cancelSub(i) {
    if (this.pendingSubs.delete(this.home[i])) this.revision++
  }
  checkIn(shooter = null) {
    const names = []
    for (const [out, enter] of this.pendingSubs) {
      if (out === shooter) continue
      names.push(enter.name)
      this.swap(out, enter)
    }
    if (!names.length) return
    if (!this.stop) {
      this.subWait = 2.4
      this.sound?.('horn')
    }
    this.notify(names.join(' · ') + ' in')
  }
  swap(a, b) {
    for (const [out, enter] of this.pendingSubs) if (out === a || enter === b) this.pendingSubs.delete(out)
    for (const k of [
      'name',
      'n',
      'skill',
      'pts',
      'stats',
      'boards',
      'height',
      'fouls',
      'look',
      'specialty',
      'id',
    ])
      [a[k], b[k]] = [b[k], a[k]]
    // Swaps reuse court slots. A replacement must never inherit a targeted order.
    this.orders = this.orders.filter((o) => !o.targets.includes(a))
    this.queue = this.queue.filter((o) => !o.targets.includes(a))
    if (this.call?.targets.includes(a)) this.call = null
    this.revision++
  }
  begin() {
    if (!this.stop || this.final) return
    const tip = this.stop === 'Start Game'
    this.rivalAdjustment = null
    this.stop = ''
    this.paused = false
    this.swaps = 0
    if (tip) startTip(this)
    else if (this.restart) {
      this.breakTitle = ''
      this.returning = true
    }
    this.revision++
  }
  resumeTrip() {
    if (this.restart) {
      this.returning = false
      const { side, owner } = this.restart
      this.restart = null
      this.possession(side, owner)
    }
    this.revision++
  }
  timeout() {
    if (!this.canTimeout) return false
    this.left--
    this.requested = true
    this.notify('Timeout at next possession')
    return true
  }
  get canTimeout() {
    return !this.stop && !this.returning && !this.final && this.left > 0 && !this.requested && this.stage !== 'landing'
  }
  order(id) {
    return this.orders.find((o) => o.id === id)?.targets
  }
  replacing(id, player) {
    if (!matchup(id)) return
    const pending = this.queue.reduce(applyOrder, this.orders.filter((o) => o.life > 0))
    return pending.find((o) => o.id !== id && matchup(o.id) && o.targets[0] === player)?.id
  }
  expireOrders(stoppage = false) {
    this.orders = this.orders.filter((o) => {
      switch (o.duration?.type) {
        case 'instant': return false
        case 'quarter': return o.q === this.q
        case 'half': return Math.ceil(o.q / 2) === Math.ceil(this.q / 2) && (o.q <= 4 || this.q === o.q)
        case 'until_stoppage': return !stoppage
        case 'conditional':
          if (o.duration.condition === 'until_target_scores') return o.targets[0]?.pts === o.startPoints
          if (o.duration.condition === 'until_opponent_scores') return this.score[1] === o.startPoints
          return this.score[0] === o.startPoints
        default: return o.life > 0
      }
    })
  }
  topScorer() {
    return this.away.reduce((a, b) => (b.pts > a.pts ? b : a))
  }
  affectedPlayers({ id, targets }) {
    const defending = this.side && !this.restart
    if (id === 'paint_bullies') return this.home.slice(3)
    if (id === 'crash_the_glass') return this.home.slice(1)
    if (id === 'get_back') return this.home.slice(0, 3)
    if (id === 'the_box' || id === 'chauffeur') {
      const opponent = defending
        ? this.mark[this.home.indexOf(targets[0])]
        : id === 'the_box' ? this.topScorer() : this.away[0]
      return [targets[0], opponent]
    }
    if (id === 'shut_down' && defending) {
      const i = this.mark.indexOf(targets[0])
      return [this.home[i], this.home[(i + 1) % 5], targets[0]]
    }
    return targets
  }
  set(stage) {
    if (stage === 'load') {
      this.call = null
      // A lob receiver already started the jump while the ball was in flight.
      this.dunk ??= gather(this)
    }
    this.stage = stage
    this.age = 0
  }
  possession(side, owner) {
    this.dunk = null
    this.side = side
    this.dir = (side ? -1 : 1) * (this.q >= 3 ? -1 : 1)
    this.holder = owner
    this.flight = null
    this.trip++
    this.cutUsed = this.faked = false
    this.cutter = this.biting = null
    this.energy = 3
    this.shotClock = 24
    this.passes = 0
    this.screen = false
    this.assisted = false
    for (const o of this.queue) {
      if (o.duration?.type === 'conditional') {
        const key = o.duration.condition
        o.startPoints = key === 'until_target_scores' ? o.targets[0]?.pts : this.score[+(key === 'until_opponent_scores')]
      }
      this.orders = applyOrder(this.orders, o)
    }
    this.queue = []
    this.expireOrders()
    for (const order of this.orders) {
      const type = order.duration?.type
      order.counting = type === 'possessions' || type === (side ? 'defensive_possessions' : 'offensive_possessions')
      if (order.counting) order.life--
    }
    this.scheme = side ? this.rivalScheme : this.o || 'read_and_react'
    this.cover = side ? this.d : this.rivalCover
    this.pg = (!side && this.order('interim_point_guard')?.[0]) || this.attacking[0]
    this.call = side ? null : this.orders.find((o) => calledPlay(catalog.cards[o.id]))
    // Free the selected receiver to run the play, including a call for the point guard.
    if (this.call?.targets[0] === this.pg) this.pg = this.pg === this.home[0] ? this.home[2] : this.home[0]
    this.lane = this.rng() < 0.5 ? -1 : 1
    this.mark = this.attacking.slice()
    if (side) {
      const assign = (p, q) => {
        const i = this.defending.indexOf(p),
          j = this.mark.indexOf(q)
        if (i >= 0 && j >= 0) [this.mark[i], this.mark[j]] = [q, this.mark[i]]
      }
      const box = this.order('the_box')
      if (box) assign(box[0], this.topScorer())
      for (const id of ['chauffeur', 'three_and_d', 'switch_on']) {
        const t = this.order(id)
        if (!t) continue
        if (id === 'switch_on') assign(t[0], this.mark[this.home.indexOf(t[1])])
        else assign(t[0], t[1] || this.pg)
      }
    } else if (this.order('weak_link')) {
      const [p, q] = this.order('weak_link'),
        i = this.away.indexOf(q),
        j = this.home.indexOf(p)
      ;[this.mark[i], this.mark[j]] = [this.mark[j], this.mark[i]]
    }
    this.set(owner === this.pg ? 'advance' : 'outlet')
    if (this.inbound) {
      baseline(this, owner, this.inbound)
      this.inbound = null
    }
    this.revision++
  }
  points(side, n) {
    this.score[side] += n
    this.maxDeficit = Math.max(this.maxDeficit, this.score[1] - this.score[0])
    this.run = side ? 0 : this.run + n
  }
  wantsTimeout(side) {
    if (!side || !this.awayLeft || this.clock <= 0 || this.trip - this.lastTimeout < 4) return false
    const deficit = this.score[0] - this.score[1]
    const late =
      (this.q === 2 || this.q >= 4) &&
      this.clock <= 22 &&
      deficit >= -4 &&
      deficit <= 8 &&
      this.lastLate !== this.q
    return late || this.run >= 5 || (deficit >= 4 && this.run >= 3)
  }
  deadBall(side, owner) {
    this.dunk = null
    if (this.clock <= 0) {
      this.periodScores.push(
        this.score.map((total, i) => total - this.periodScores.reduce((sum, s) => sum + s[i], 0)),
      )
      if (this.q >= 4 && this.score[0] !== this.score[1]) {
        this.final = true
        this.sound?.('buzzer')
        this.revision++
        this.set('final')
        return
      }
      this.sound?.('buzzer')
      if (this.requested) this.left++
      this.breakTitle =
        this.q === 2
          ? 'Halftime'
          : this.q >= 4
            ? 'Overtime' + (this.q > 4 ? ' ' + (this.q - 3) : '')
            : 'End of Q' + this.q
      this.messageTime = 0
      this.q++
      side = this.q === 4 ? this.tipWinner : 1 - this.tipWinner
      owner = (side ? this.away : this.home)[3]
      this.inbound = 'quarter'
      resetTeamFouls(this)
      this.clock = this.q > 4 ? 45 : 90
      this.run = 0
      if (this.q === 3) {
        this.left = this.timeoutLimit
        this.awayLeft = 4
      }
    }
    this.awayTimeout = !this.breakTitle && !this.requested && this.wantsTimeout(side)
    // Possession is settled. Finish the catch before the huddle or any substitutions.
    if (this.stage === 'rebound' && !this.breakTitle && (this.requested || this.awayTimeout)) {
      this.set('landing')
      return
    }
    if (this.requested || this.breakTitle || this.awayTimeout) {
      if (this.awayTimeout) {
        this.awayLeft--
        if (this.clock <= 22) this.lastLate = this.q
      }
      this.lastTimeout = this.trip
      this.run = 0
      this.requested = false
      this.stop = 'Continue'
      this.expireOrders(true)
      for (const order of this.orders) order.counting = false
      this.checkIn()
      this.restart = { side, owner }
      adjustOpponent(this)
      this.refill()
      this.set('timeout')
      if (!this.breakTitle) this.sound?.('whistle')
      return
    }
    if (this.inbound === 'sideline') this.checkIn()
    this.possession(side, owner)
  }
  grip(dt) {
    const p = this.holder
    if (!p) return
    const lift = clamp(p.raise, 0, 1),
      dribble = Math.abs(Math.cos(this.time * 8.8))
    const start = { ...this.ball }
    const forward = 0.4,
      lateral = 0.38 * (1 - lift)
    this.ball.x = p.x + Math.sin(p.angle) * forward + Math.cos(p.angle) * lateral
    this.ball.z = p.z + Math.cos(p.angle) * forward - Math.sin(p.angle) * lateral
    this.ball.y = mix(0.15 + dribble * 0.97, p.height + 0.37, lift) + p.jump
    // Keep the ball continuous as a catch changes into a live dribble.
    const gap = Math.hypot(this.ball.x - start.x, this.ball.y - start.y, this.ball.z - start.z)
    const u = Math.min(1, (dt * 11) / Math.max(0.001, gap))
    for (const k of ['x', 'y', 'z']) this.ball[k] = mix(start[k], this.ball[k], u)
  }
  fly(kind, end, t, arc, who = null) {
    this.flight = { kind, start: { ...this.ball }, end, t, arc, who }
    this.thrower = this.holder
    this.holder = null
    this.set(kind)
  }
  pass(p) {
    if (!p || p === this.holder) return
    this.passes++
    // Lead a moving receiver. A stationary wing steps out to meet the pass.
    const backcourt = this.dir * p.x < 3
    const speed = Math.hypot(p.vx, p.vz)
    const gap = Math.max(1, distance(this.holder, p))
    const vx = backcourt ? this.dir * 4.6 : speed > 1.2 ? p.vx * 0.72 : ((this.holder.x - p.x) * 1.6) / gap
    const vz = backcourt ? -p.z * 0.5 : speed > 1.2 ? p.vz * 0.72 : ((this.holder.z - p.z) * 1.6) / gap
    const lead = clamp(gap / 15, 0.24, 0.8)
    const end = { x: clamp(p.x + vx * lead, -12.9, 12.9), y: 1.32, z: clamp(p.z + vz * lead, -6.9, 6.9) }
    const t = clamp(distance(this.holder, end) / 15, 0.24, 1.45)
    this.fly('pass', end, t, 0.21 + t * 0.35, p)
    this.flight.lead = { ...end, vx, vz }
    this.sound?.('pass')
  }
  gap(p) {
    return Math.min(...this.defending.map((a) => distance(p, a)))
  }
  // The first read takes priority over the installed scheme. Let the receiver
  // get to the wing or block, but don't hold the ball forever against a denial.
  entryStep() {
    const call = this.call
    if (!call) return this.set('read')
    const [receiver] = call.targets
    const lob = call.id === 'alley_oop'
    const give = call.id === 'give_and_go'
    const ready = give ? this.dir * receiver.x > 4 : distance(receiver, this.hoop) < (lob ? 2.1 : 3)
    if (!ready && this.age < 1.65) return
    this.call = null
    if (!ready) return this.decision()
    if (give) {
      this.cutter = this.holder
      this.cutUsed = true
      this.lane = -(Math.sign(receiver.z) || this.lane)
    }
    // The lob meets a jumping receiver just outside the cylinder. When the
    // takeoff lane is crowded, throw a contestable high pass to the block.
    const jump = lob && gather(this, receiver)
    if (jump) {
      this.dunk = jump
      this.passes++
      this.fly('pass', { x: jump.rim - jump.x * 0.47, z: -jump.z * 0.47, y: 3.19 }, 0.5, 0.83, receiver)
      this.flight.lob = true
      this.sound?.('pass')
    } else {
      this.pass(receiver)
      if (lob) {
        this.flight.arc = 1.15
        this.flight.end.y = receiver.height
      }
    }
    this.flight.play = call.id
  }
  paceRead(p, close, open) {
    const center = this.attacking[4]
    if (p === center && close < 3.3) {
      this.set(close < 2.2 ? 'load' : 'drive')
      return true
    }
    if (this.clock < 2 || this.shotClock < 2 || close < 3.5) return false
    const rim = this.hoop
    if (
      close < 8.15 &&
      open > 1.53 &&
      threePoint(close, p.z) &&
      this.rng() < (p.specialty === 'Shooter' ? 0.9 : 0.58)
    ) {
      this.set('load')
      return true
    }
    // A cutter needs a weak-side lane past the first line of help.
    if (!this.cutUsed && !this.passes && !(!this.side && this.order('weak_link'))) {
      const wing = this.attacking.slice(1, 4).filter((q) => q !== p && this.dir * q.x > 4)
      const lane = (q) => {
        const help = Math.min(
          ...this.defending.map((d) => distance(d, { x: mix(q.x, rim.x, 0.45), z: q.z * 0.6 })),
        )
        return help + (q.specialty === 'Slasher' ? 1 : 0) + (q.z * this.lane > 0 ? 0.55 : 0)
      }
      const best = wing.sort((a, b) => lane(b) - lane(a))[0]
      if (best && lane(best) > 1.35 && this.rng() < 0.56) {
        this.cutter = best
        this.cutUsed = true
        this.lane = Math.sign(best.z) || 1
        this.set('slash')
        return true
      }
    }
    if (!this.faked && open < 2.05 && open > 0.62 && close < 8.7 && this.rng() < 0.46) {
      const defender = this.defending.reduce((a, b) => (distance(a, p) < distance(b, p) ? a : b))
      const closing = (p.x - defender.x) * defender.vx + (p.z - defender.z) * defender.vz > 1
      this.biting =
        this.rng() < (closing ? 0.78 : defender.specialty === 'Stopper' ? 0.22 : 0.46) ? defender : null
      this.faked = true
      this.set('fake')
      return true
    }
    return false
  }
  paceStep() {
    if (this.stage === 'fake') {
      if (this.age < 0.43) return
      if (this.biting) {
        this.biting.recover = 0.35
        this.assisted = false
        this.set('drive')
      } else this.decision()
      this.biting = null
      return
    }
    if (this.age < 0.34) return
    const q = this.cutter,
      c = this.attacking[4]
    // If help leaves the block, feed the big. Otherwise hit the cutter in stride.
    const called = !this.side && (this.order('backdoor') || this.order('give_and_go'))
    if (!called && this.gap(c) > 1.55 && distance(c, this.hoop) < 2.7) this.pass(c)
    else if (this.gap(q) > 1.12 && this.dir * q.x > 7) this.pass(q)
    else if (this.age > 0.7) {
      this.cutter = null
      this.decision()
    }
  }
  decision() {
    if (this.clock > 1 && reachIn(this)) {
      this.call = null
      return
    }
    const p = this.holder,
      close = distance(p, this.hoop),
      open = this.gap(p)
    if (this.clock < 0.6 || this.shotClock < 1 || close < 1.9) {
      this.set('load')
      return
    }
    if (!this.side) {
      const shooter = this.order('green_light')?.[0]
      if (this.call) {
        const [receiver] = this.call.targets
        if (receiver === p) return this.pass(this.pg)
        this.lane = Math.sign(receiver.z) || 1
        if (this.call.id !== 'backdoor') return this.set('entry')
        this.call = null
        this.cutUsed = true
        this.cutter = receiver
        this.set('slash')
        return
      }
      if (shooter && this.gap(shooter) > 1.5 && threePoint(distance(shooter, this.hoop), shooter.z)) {
        if (p === shooter && close < 8.6) return this.set('load')
        if (p !== shooter && this.passes < 2 && this.dir * shooter.x > 4) return this.pass(shooter)
      }
    }
    if (this.scheme === 'space_and_pace' && this.paceRead(p, close, open)) return
    if (this.screen && p === this.attacking[4] && this.scheme === 'pick_and_roll' && close > 2) {
      this.set('drive')
      this.assisted = false
      return
    }
    const options = this.attacking.filter((a) => a !== p)
    const value = (a) => this.gap(a) * 1.45 - distance(a, this.hoop) * 0.12 + this.rng() * 1.3
    let best = options.map((a) => [a, value(a)]).sort((a, b) => b[1] - a[1])[0][0]
    if (this.screen && !this.passes && this.rng() < 0.68) best = this.attacking[4]
    if (!this.side && !this.passes && this.order('weak_link')) best = this.order('weak_link')[0]
    const cut = ['motion', 'princeton', 'read_and_react'].includes(this.scheme)
    const shootMore = !this.side && this.tendencies.includes('off_the_dribble')
    if (
      this.passes < 3 &&
      best !== p &&
      this.scheme !== 'isolation' &&
      ((this.passes === 0 && (cut || this.screen)) ||
        this.rng() < (open < 1.4 ? 0.65 : 0.22) * (shootMore ? 0.65 : 1))
    ) {
      this.pass(best)
      return
    }
    const attack = ['dribble_drive', 'isolation', 'pick_and_roll'].includes(this.scheme)
    if (close < 3 || (open > 2.1 && close < 7.8) || this.rng() < (attack ? 0.18 : 0.46)) {
      this.set('load')
    } else {
      this.set('drive')
      this.assisted = false
    }
  }
  shoot() {
    const p = this.holder,
      d = distance(p, this.hoop),
      open = this.gap(p)
    const arc = threePoint(d, p.z)
    this.value = arc ? 3 : 2
    let bonus = -Math.max(...this.defending.map((q) => (distance(q, p) < 1.52 ? contest(q) : 0)))
    if (this.side) {
      if (this.rival.style === 'spacing' && arc && open > 1.5) bonus += 0.04
      if (this.rival.style === 'screens' && this.screen) bonus += 0.03
    } else if (
      (this.rival.style === 'zone' && this.cover.startsWith('zone')) ||
      (this.rival.style === 'press' && isPress(this.cover))
    )
      bonus -= 0.04
    if (!this.side) {
      if (this.coach === 'ike_joel' && arc && open > 1.5) bonus += 0.04 * (this.lastMiss ? 2 : 1)
      if (this.coach === 'kyro_austin' && this.screen && p === this.pg) bonus += 0.044
      if (this.tendencies.includes('off_the_dribble') && !this.assisted) bonus += 0.015
      if (this.tendencies.includes('game_time') && this.q === 4 && this.clock < 18 && arc) bonus += 0.1
      if (this.order('weak_link')?.[0] === p && d < 3) bonus += 0.07
      if (arc && open > 1.5 && this.order('green_light')?.[0] === p) {
        bonus += catalog.cards.green_light.values.three_point / 100
        this.orders = this.orders.filter((o) => o.id !== 'green_light')
        this.revision++
      }
    } else {
      if (this.order('the_box') && p === this.mark[this.home.indexOf(this.order('the_box')[0])]) bonus -= 0.06
      if (this.coach === 'terance_caelan' && this.cover.startsWith('zone')) bonus -= 0.04
      if (this.coach === 'harley_ramsey' && isPress(this.cover)) bonus -= 0.05
    }
    const dunk = this.dunk?.p === p
    const chance = clamp(
      (dunk ? 0.18 : 0) +
        baseShot(p, d, arc) +
        bonus +
        clamp((open - 1.45) * 0.13, -0.21, 0.12) -
        Math.max(0, d - 8) * 0.1,
      0.04,
      0.93,
    )
    this.made = this.rng() < chance
    if (!this.side)
      scout(this, { shooter: p.stats, made: this.made, inside: d < 3, openThree: arc && open > 1.5 })
    if (!this.side && arc) this.lastMiss = !this.made
    const a = this.rng() * Math.PI * 2,
      r = this.made ? 0.045 : 0.23
    this.shooter = p
    shootingContact(this, arc)
    this.fly(
      'shot',
      { x: this.hoop.x + r * Math.cos(a), y: 3.05, z: r * Math.sin(a) },
      dunk ? 0.103 : clamp(0.43 + d * 0.067, 0.5, 1.35),
      dunk ? 0.036 : 0.6 + d * 0.109,
    )
    this.sound?.('shot')
  }
  flightStep(dt) {
    const f = this.flight
    if (f.kind === 'gather') {
      if (collect(this, f.motion, f.who, dt)) {
        this.holder = f.who
        this.flight = null
        this.inbound = 'baseline'
        this.deadBall(1 - this.side, this.holder)
      }
      return
    }
    const t = clamp(this.age / f.t, 0, 1),
      b = this.ball
    if (f.who && !f.lob) {
      const catchX = f.who.x + 0.32 * Math.sin(f.who.angle)
      const catchZ = f.who.z + 0.32 * Math.cos(f.who.angle)
      f.end.x = f.lead ? mix(f.lead.x, catchX, t * t) : catchX
      f.end.z = f.lead ? mix(f.lead.z, catchZ, t * t) : catchZ
    }
    for (const k of ['x', 'y', 'z']) b[k] = mix(f.start[k], f.end[k], t)
    b.y += 4 * t * (1 - t) * f.arc
    if (t < 1) return
    this.flight = null
    if (f.kind === 'pass') {
      const defender = this.defending.reduce((a, p) => (distance(p, b) < distance(a, b) ? p : a))
      const safe = this.side
        ? 0
        : (this.tendencies.includes('glue') ? 0.02 : 0) +
          (this.order('interim_point_guard')?.[0] === this.thrower ? 0.03 : 0) +
          (this.order('safe_hands')?.[0] === this.thrower ? catalog.cards.safe_hands.values.passing / 100 : 0) -
          (this.tendencies.includes('locker_room_issues') ? 0.01 : 0)
      const lob = f.play === 'alley_oop'
      if (!f.lob && distance(defender, b) < (lob ? 1.55 : 1) &&
        this.rng() < (lob ? 0.32 : 0.16) - safe - passProtection(this.thrower)) {
        this.holder = defender
        defender.stats.steals++
        if (!this.side && isPress(this.cover)) scout(this, { pressSteal: true })
        this.notify(defender.name + ' steals')
        this.deadBall(1 - this.side, defender)
        return
      }
      this.holder = f.who
      this.assisted = true
      this.passer = this.thrower
      if (f.play === 'give_and_go') return this.set('slash')
      if (f.play === 'post_up') return this.set('post')
      if (lob) return this.set('load')
      if (f.who.x * this.dir < 3) {
        this.passes = 0
        this.set('advance')
      } else this.set(f.who === this.cutter && distance(f.who, this.hoop) > 2 ? 'drive' : 'read')
      if (this.stage === 'drive') this.assisted = false
      this.cutter = null
    } else if (f.kind === 'shot') {
      const line = this.shooter.stats
      // Missed shots on shooting fouls are not field goal attempts.
      if (this.made || !this.pendingShots) {
        line.fga++
        if (this.value === 3) line.threeA++
        this.revision++
      }
      if (this.made) {
        line.fg++
        if (this.value === 3) line.three++
        if (this.assisted && this.passer && this.passer !== this.shooter && this.passer.team === this.side)
          this.passer.stats.assists++
        this.points(this.side, this.value)
        this.shooter.pts += this.value
        this.flash = 0.7
        this.scoringSide = this.side
        if (this.dunk) this.sound?.('slam')
        this.sound?.('net')
        this.fly('net', { ...b, y: 2.34 }, 0.16, 0)
      } else {
        this.sound?.('rim')
        if (afterShot(this)) return
        const end = { x: b.x - this.dir * (0.6 + this.rng() * 2.1), z: (this.rng() - 0.5) * 4, y: 2.42 }
        this.fly('rebound', end, 0.6, 0.58)
      }
    } else if (f.kind === 'net') {
      if (afterShot(this)) return
      const p = this.defending.reduce((a, p) => (distance(p, b) < distance(a, b) ? p : a))
      this.flight = { kind: 'gather', who: p, motion: looseBall(this.dir, false, p.z < 0 ? -1 : 1) }
      this.set('gather')
    } else {
      let best = -Infinity
      const box = this.side && this.order('box_out')
      for (const p of this.ten) {
        const skill =
          rebound(p) + (p.team === 0 && this.coach === 'jozef_seweryn' ? 0.18 * (1 + this.streak) : 0)
        const boost = box && p === box[0] && distance(p, box[1]) < 2 ? catalog.cards.box_out.values.rebound / 10 : 0
        const score = skill + boost - distance(b, p) + this.rng() * 1.25 + (p.team !== this.side ? 0.55 : 0)
        if (score > best) {
          this.holder = p
          best = score
        }
      }
      this.holder.boards++
      scout(this, { rebound: this.holder.team })
      this.revision++
      this.streak = this.holder.team ? 0 : this.streak + 1
      if (this.holder.team === this.side && this.clock > 0) {
        this.shotClock = 14
        this.screen = this.assisted = false
        this.passes = 0
        this.set('read')
        this.notify(this.holder.name + ' · Offensive rebound')
        return
      }
      this.deadBall(this.holder.team, this.holder)
    }
  }
  targets() {
    const a = this.attacking,
      d = this.defending,
      s = this.dir,
      k = this.lane,
      b = this.ball
    const advancing = ['outlet', 'advance'].includes(this.stage)
    const reb = ['shot', 'rebound', 'net'].includes(this.stage)
    const set = (p, x, z) => {
      p.tx = clamp(x * s, -13.65, 13.65)
      p.tz = clamp(z, -7.1, 7.1)
    }
    if (this.stage === 'gather') {
      const { who, motion } = this.flight
      const q = pickupSpot(b, motion, s)
      for (const p of this.ten) {
        const i = p.i % 5
        if (p === who) set(p, s * q.x, q.z)
        else set(p, (p.team === this.side ? 2.6 : 6.4) - [0, 1, 1, 2.5, 2.5][i], [-1, -5.9, 5.9, 3, -3][i])
      }
      return
    }
    const spot = [
      [4.6, 0],
      [9.8, -6.8],
      [11.6, 6.8],
      [6, 5],
      [10.9, -2.4],
    ]
    const spread = this.scheme === 'space_and_pace' || this.scheme === 'isolation'
    if (spread) {
      spot[4] = [6, -5.6]
      spot[3] = [5.8, 5.6]
    }
    if (this.scheme === 'space_and_pace') {
      spot[4] = [11.45, -k * 1.52]
      spot[3] = [5.5, -k * 5.3]
      spot[1] = [9.8, -6.6]
      spot[2] = [9.8, 6.6]
    }
    if (this.scheme === 'princeton') spot[4] = [8.4, 0]
    if (this.screen)
      spot[4] =
        this.stage === 'screen' && this.age < 0.59
          ? [6.1, k * 1.5]
          : this.scheme === 'pick_and_pop'
            ? [5.4, -k * 3.4]
            : [11.5, k * 0.84]
    if (!advancing && ['motion', 'princeton', 'read_and_react'].includes(this.scheme)) {
      const t = this.time * 0.98
      spot[1] = [10 + Math.sin(t) * 1.7, Math.cos(t) * 5.9]
      spot[2] = [8.6 - Math.sin(t) * 2.7, -Math.cos(t) * 6.4]
    }
    for (let i = 0; i < 5; i++) {
      const p = a[i]
      let [x, z] = spot[i]
      if (advancing && p !== this.pg) {
        x = Math.min(x, s * b.x + [3, 5.8, 4.6, 1.4, 7][i])
        z = [2, -5.6, 5.6, 3.3, -2.6][i]
      }
      if (!this.side && p === this.order('three_and_d')?.[0] && !advancing) {
        x = 8
        z = b.z > 0 ? -6.1 : 6.1
      }
      if (!this.side && p === this.order('green_light')?.[0] && !advancing) {
        x = 8.45
        z = (Math.sign(p.z) || k) * 6.38
      }
      if (this.call && !advancing) {
        if (this.call.targets[0] === p) {
          if (this.call.id === 'give_and_go') {
            x = 7.1
            z = k * 4.4
          } else if (this.call.id !== 'backdoor') {
            x = 10.9
            z = k * (this.call.id === 'post_up' ? 1.65 : 0.7)
          }
        } else if (x > 9 && Math.abs(z) < 3) z = -k * 4.8
      }
      if (p === this.cutter && (this.stage === 'slash' || this.flight?.kind === 'pass')) {
        x = 11.65
        z = k * 1.02
      }
      if (p === this.holder) {
        if (this.stage === 'post') {
          x = 11.45
          z = k * 0.96
        } else if (this.stage === 'drive') {
          x = 12.1
          z = k * 0.55
        } else if (this.stage === 'advance') {
          x = 5.05
          z = k * 1.1
        } else if (this.stage === 'screen') {
          const turn = clamp((this.age - 0.29) / 0.69, 0, 1)
          x = 5.5 + turn * 1.65
          z = k * (2.5 + 0.55 * Math.sin(turn * Math.PI))
        } else if (this.stage === 'read' || this.stage === 'outlet' || this.stage === 'slash') {
          // Continue through the catch, then probe across the defense while reading the cut.
          const glide = this.stage === 'slash' ? 0.06 : 0.18
          x = s * (p.x + p.vx * glide) + (this.stage === 'outlet' ? 0.68 : 0.13)
          z = p.z + p.vz * glide + (this.stage === 'slash' ? -k * 0.49 : 0)
        } else {
          x = s * p.x
          z = p.z
        }
      }
      if (this.flight?.lead && this.flight.who === p && p !== this.cutter) {
        const { lead, t } = this.flight
        // Aim through the catch point instead of braking to a stop on it.
        const ahead = 1 / (1 + 4.2 * (t - this.age))
        x = s * (lead.x + lead.vx * ahead * 0.23)
        z = lead.z + lead.vz * ahead * 0.23
      }
      set(p, x, z)
    }
    const zone = this.cover.startsWith('zone')
    const rows = zone ? this.cover.slice(5).split('_').map(Number) : []
    const press = isPress(this.cover)
    const helper = rivalHelper(this)
    const perimeter = !this.side && this.rivalPlan?.kind === 'perimeter'
    const hug = this.cover === 'sagging_man' ? 2.4 : press ? 0.62 : 1.18
    for (let i = 0; i < 5; i++) {
      const p = d[i],
        q = this.mark[i]
      let x = s * q.x,
        z = q.z
      const len = Math.max(0.1, distance(q, this.hoop))
      const gap = Math.min(len * 0.68, perimeter && len > 6.4 ? 0.97 : hug + (q === this.holder ? 0 : 0.6))
      x += ((basket - x) * gap) / len
      z -= (z * gap) / len
      if (advancing && !press && s * b.x < 1) x = Math.max(x, Math.min(7, s * b.x + 5 + i * 0.8))
      if (zone) {
        let j = i,
          n = 0
        while (j >= rows[n]) j -= rows[n++]
        x = 6.1 + (n * 5) / (rows.length - 1) + clamp(s * b.x - 6, -2, 2) * 0.36
        z = (j - (rows[n] - 1) / 2) * (rows[n] === 2 ? 5.9 : 4.15) + b.z * 0.32
        if (distance(q, b) < 1 && Math.hypot(x - s * b.x, z - b.z) < 3) {
          x = s * b.x + 1
          z = b.z
        }
      }
      if (
        this.side &&
        this.order('shut_down')?.[0] === this.holder &&
        i === (this.mark.indexOf(this.holder) + 1) % 5
      ) {
        x = s * b.x + 0.42
        z = b.z + 1
      }
      if (i === helper) {
        x = s * this.holder.x + 0.4
        z = this.holder.z + (this.holder.z > 0 ? -1 : 1)
      }
      if (this.screen && q === this.pg && distance(a[4], p) < 1.35) {
        x = s * p.x
        z = p.z
      }
      set(p, x, z)
    }
    if (reb) {
      const target = this.flight.kind === 'rebound' ? this.flight.end : this.hoop
      const box = this.side && this.order('box_out')
      const retreat = !this.side && this.order('get_back')
      const attackBoards = !this.side && this.order('crash_the_glass')
      for (const p of this.ten) {
        if (p === this.shooter && this.age < 0.3) continue
        if (retreat && p.i < 3) {
          set(p, -2, [0, -4, 4][p.i])
          continue
        }
        const crash = p.team
          ? this.rivalPlan?.kind === 'crash' && p.i % 5 >= 2
          : (attackBoards && p.i > 0) || (this.order('paint_bullies') && p.i >= 3)
        if (distance(p, target) < 4.4 || crash || this.flight.who === p) {
          const r = crash || this.stage === 'rebound' ? 0.28 : 1.25
          set(p, s * target.x + Math.sin(p.i * 4) * r, target.z + Math.cos(p.i * 4) * r)
        }
      }
      if (box) {
        const [p, q] = box
        const u = Math.min(1, 1.05 / Math.max(0.01, distance(q, target)))
        set(p, s * mix(q.x, target.x, u), mix(q.z, target.z, u))
      }
    }
  }
  move(dt) {
    this.targets()
    const comeback = this.score[0] < this.score[1] && this.tendencies.includes('winning_culture')
      ? catalog.tendencies.winning_culture.values.stamina : 0
    for (const p of this.ten) {
      if (this.dunk?.p === p) continue
      if (this.dunk) {
        const { rim, x, z } = this.dunk
        const dx = p.x - rim + x * 0.48,
          dz = p.z + z * 0.48
        const len = Math.hypot(dx, dz)
        if (len < 1.55 && len > 0.001) {
          p.tx = rim - x * 0.48 + (dx / len) * 1.35
          p.tz = -z * 0.48 + (dz / len) * 1.35
        }
      }
      let dx = p.tx - p.x,
        dz = p.tz - p.z
      if (p.recover > 0 || (p === this.biting && this.stage === 'fake' && this.age > 0.14)) {
        p.recover = Math.max(0, (p.recover || 0) - dt)
        dx = dz = 0
      }
      const norm = Math.hypot(dx, dz)
      const pace = runningSpeed(p, this.scheme, comeback)
      const v = Math.min(pace, norm * 4.2) / Math.max(norm, 0.01)
      dx *= v
      dz *= v
      for (const q of this.ten)
        if (q !== p) {
          const r = distance(q, p)
          if (r < 1.05 && r > 0.0001) {
            const f = ((1.05 - r) * (p === this.holder ? 4 : 11)) / r
            dx += (p.x - q.x) * f
            dz += (p.z - q.z) * f
          }
        }
      const accel = (dt * 26) / Math.max(dt * 26, Math.hypot(dx - p.vx, dz - p.vz))
      p.vx = mix(p.vx, dx, accel)
      p.vz = mix(p.vz, dz, accel)
      p.x = clamp(p.x + p.vx * dt, Math.min(p.x, -13.75), Math.max(p.x, 13.75))
      p.z = clamp(p.z + p.vz * dt, Math.min(p.z, -7.25), Math.max(p.z, 7.25))
      const speed = Math.hypot(p.vx, p.vz)
      p.step += dt * speed * 2.18
      const at =
        p === this.holder || (this.flight?.kind === 'shot' && p === this.shooter) ? this.hoop : this.ball
      const dir = speed > 3 && p !== this.holder ? Math.atan2(p.vx, p.vz) : Math.atan2(at.x - p.x, at.z - p.z)
      p.angle += Math.atan2(Math.sin(dir - p.angle), Math.cos(dir - p.angle)) * Math.min(1, dt * 14)
      const fake = this.stage === 'fake' && p === this.holder
      const fooled = this.stage === 'fake' && p === this.biting
      const load = this.stage === 'load' && p === this.holder,
        shoot = this.stage === 'shot' && p === this.shooter
      const contest =
        p.team !== this.side &&
        (this.dunk
          ? this.dunk.t > 0.31 && this.dunk.t < 0.94 && distance(p, this.dunk.p) < 1.65
          : this.stage === 'shot' && distance(p, this.shooter) < 1.8)
      const board = this.stage === 'rebound' && distance(p, this.flight.end) < 1.8
      const h = fooled
        ? this.age - 0.12
        : load
          ? this.age - 0.12
          : shoot
            ? this.age + 0.24
            : contest
              ? this.dunk
                ? this.dunk.t - 0.31
                : this.age
              : board
                ? this.age - 0.28
                : -1
      const y = h >= 0 ? Math.max(0, Math.sin(clamp(h / 0.58, 0, 1) * Math.PI)) * 0.55 : 0
      p.jump = Math.max(y, p.jump - dt * 2.95)
      p.raise = mix(
        p.raise,
        load
          ? clamp((this.age - 0.03) / 0.21, 0, 1)
          : fake
            ? Math.sin(Math.PI * clamp(this.age / 0.43, 0, 1))
            : fooled || (shoot && this.age < 0.25) || board || contest
              ? 1
              : 0,
        dt * 14,
      )
      p.reach = mix(
        p.reach,
        this.stage === 'pass' && (p === this.thrower || p === this.flight.who) ? 1 : 0,
        dt * 13,
      )
    }
  }
  step(dt) {
    if (!this.paused) moveCrew(this, dt)
    if (this.stage === 'timeout') {
      if (this.paused) return
      this.huddle = clamp(this.huddle + dt * (this.returning ? -0.39 : 0.31), 0, 1)
      if (this.returning && !this.huddle) this.resumeTrip()
      return
    }
    if (!this.active) return
    if (this.subWait > 0) {
      this.subWait = Math.max(0, this.subWait - dt)
      return
    }
    this.time += dt
    this.age += dt
    this.flash = Math.max(0, this.flash - dt)
    if (this.stage === 'landing') {
      // The clocks stay at the instant of control. Bring the ball down with the rebounder.
      for (const p of this.ten) {
        p.jump = Math.max(0, p.jump - dt * (1 + 15 * this.age))
        p.raise = mix(p.raise, p === this.holder ? 0.55 : 0, Math.min(1, dt * 10))
        p.vx *= Math.exp(-12 * dt)
        p.vz *= Math.exp(-12 * dt)
      }
      this.grip(dt)
      if (this.age >= 0.33) this.deadBall(this.holder.team, this.holder)
      return
    }
    if (this.dunk && this.interruption) {
      finishStep(this, dt)
    }
    if (officiate(this, dt)) return
    if (!this.pendingShots && !['net', 'gather'].includes(this.stage))
      this.clock = Math.max(0, this.clock - dt)
    if (!['shot', 'net', 'rebound', 'gather'].includes(this.stage)) {
      this.shotClock = Math.max(0, this.shotClock - dt)
      if (this.clock === 0 || this.shotClock === 0) {
        const next = this.defending.reduce((p, q) =>
          distance(p, this.ball) < distance(q, this.ball) ? p : q,
        )
        if (this.shotClock === 0 && this.clock > 0) {
          this.sound?.('buzzer')
          this.notify('Shot clock violation')
          this.inbound = 'sideline'
        }
        this.flight = null
        this.holder = next
        this.deadBall(1 - this.side, next)
        return
      }
    }
    this.move(dt)
    if (this.dunk) {
      const gathering = this.stage === 'load'
      finishStep(this, dt)
      if (gathering) return
    }
    if (this.flight) {
      this.flightStep(dt)
      return
    }
    this.grip(dt)
    if (this.stage === 'load') {
      if (this.age >= 0.36) this.shoot()
      return
    }
    if (this.clock <= 0.65 || this.shotClock <= 0.8) {
      this.set('load')
      return
    }
    if (this.stage === 'fake' || this.stage === 'slash') return this.paceStep()
    if (this.stage === 'entry') return this.entryStep()
    if (this.stage === 'post' && this.age >= 0.48) return this.set('load')
    if (this.stage === 'outlet' && this.age > 0.23) this.pass(this.pg)
    else if (this.stage === 'advance' && (this.holder.x * this.dir > 4.25 || this.age > 4)) {
      this.screen = !this.call && this.scheme.startsWith('pick_')
      this.set(this.screen ? 'screen' : 'read')
    } else if (this.stage === 'screen' && this.age > 0.99) this.decision()
    else if (this.stage === 'read' && this.age > (this.assisted ? 0.12 : 0.18)) {
      if (this.holder.x * this.dir < 3) {
        this.set('advance')
        this.passes = 0
      } else this.decision()
    } else if (this.stage === 'drive' && (distance(this.holder, this.hoop) < 1.65 || this.age > 1.65)) {
      if (
        this.scheme === 'space_and_pace' &&
        this.passes < 3 &&
        this.clock > 2.2 &&
        this.shotClock > 2.2 &&
        this.gap(this.holder) < 1.45
      ) {
        const kick = this.attacking
          .filter(
            (p) =>
              p !== this.holder &&
              threePoint(distance(p, this.hoop), p.z) &&
              distance(p, this.hoop) < 8.3 &&
              this.gap(p) > 1.52,
          )
          .sort((a, b) => this.gap(b) - this.gap(a))[0]
        if (kick && this.rng() < 0.64) return this.pass(kick)
      }
      if (!reachIn(this)) this.set('load')
    }
  }
}
