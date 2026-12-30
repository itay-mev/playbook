import { coachPortrait } from './cinema.js'
import { homeTeam, badge, visitor } from './teams.js'
import { maps, fixture, stops, visit, startRound, choices, icon } from './journey.js'

const ball = 'M12 2a10 10 0 1 0 .001 0M5 5l14 14M5 19 19 5M2 11Q11 12 11 2M13 22Q13 13 22 13'
const gift = 'M3 10h18v11H3zM2 6h20v4H2zM12 6v15M12 6C4 6 5-2 9 2l3 4c8 0 7-8 3-4z'
const draft = 'M9 2 4 4 2 10l4 1v11h12V11l4-1-2-6-5-2q-3 5-6 0M9 13h6m-3-3v6'
const trophy = 'M6 3h12v6q0 6-6 7-6-1-6-7ZM6 5H2q0 7 5 7m11-7h4q0 7-5 7M12 16v5m-5 0h10'
function node({ x, y, label, info, path, cmd, done, match, caption, skipped, kind: marker }) {
  const tag = cmd ? 'button' : 'div'
  const side = x < 50 ? 'west' : 'east'
  const kind = marker || (match ? 'gamepin' : 'eventpin ' + side)
  return `<${tag} class="pin ${cmd ? 'live' : ''} ${done ? 'done' : ''} ${skipped ? 'skipped' : ''} ${kind}" style="left:${x}%;top:${y / 2}%" ${cmd ? 'data-do="season:' + cmd + '"' : ''} aria-label="${label}">
  <svg viewBox="0 0 24 24"><path d="${path}"/></svg>
  <strong class="${match || marker ? 'fixture' : 'stopname'}">${caption || label}</strong>
  <span class="details"><strong>${label}</strong>${info}</span></${tag}>`
}
function stopNote(record) {
  const prefix = record.event + ' · '
  return record.event && record.note.startsWith(prefix) ? record.note.slice(prefix.length) : record.note
}
function teamProgress(r, record, catalog, format) {
  const boosts = []
  if (r.conditioning > 0 && record?.id !== 'conditioning') boosts.push('+' + r.conditioning + ' Stamina')
  if (r.stripe > 0 && record?.id !== 'stripe') boosts.push('+' + r.stripe + ' Free Throw')
  const bonus = boosts.length ? '<div class="actboost">' + boosts.join(' · ') + '</div>' : ''
  if (!record) return bonus
  const title = record.event || stops[record.id][0]
  const effect = record.earned ? '<div class="tendencynote">' + format(catalog.tendencies[record.earned]) + '</div>' : ''
  return bonus + `<div class="prepnote ${record.event ? 'revealed' : ''}">
   <strong>${icon(record.id)}${title}</strong>
   ${stopNote(record)}${effect}</div>`
}
export function atlas(r, next, b, catalog, format) {
  const map = maps[r.act],
    record = visit(r)
  const wins = r.results.filter((m) => m.home > m.away).length
  let nodes = '',
    lines = ''
  const road = (x, y, xx, yy, style) => {
    lines += `<path class="${style}" d="M${x} ${y} C${x} ${y - 5},${xx} ${yy + 5},${xx} ${yy}"/>`
  }
  const centers = [47, 56, 42, 52, 46, 50]
  const origin = r.act ? 'Tryouts' : 'Draft'
  nodes += node({ x: centers[0], y: 190, label: origin, info: r.roster.length + ' players', path: draft, done: true, kind: 'draftpin' })
  for (let i = 0; i < centers.length; i++) {
    const pair = choices(r, i)
    const x = centers[i],
      y = 170 - i * 30,
      current = i === r.round,
      won = i < r.round || (current && !!r.reward)
    const chosen = r.journal?.[6 * r.act + i]
    const result = r.results.findLast((m) => m.act === r.act && m.round === i)
    const label = fixture(r, i)
    const club = i < startRound(r) ? r.friendlies[i] : i === startRound(r) && r.round <= i ? r.bracket[1] : ''
    const name = current ? next.opponent : result?.opponent || club
    const away = name ? visitor(r, name) : null
    const info = current && !won
      ? coachPortrait(next.rival.id) + next.rival.name +
        '<br>' +
        catalog.cards[next.offense].name +
        ' · ' +
        catalog.cards[next.defense].name
      : result
        ? result.home + ' – ' + result.away
        : i < startRound(r)
          ? 'Conference'
          : map.name
    nodes += node({
      x,
      y,
      label: name ? name + ' ' + away.name : label,
      info,
      path: i === 5 ? trophy : ball,
      match: true,
      cmd: current && record && !won ? 'play' : null,
      done: won,
      caption: label + (name ? '<small>' + badge(away) + name +
        (result && won ? ' · ' + info : '') + '</small>' : ''),
    })
    if (i < 5 || r.act < 2) {
      const claiming = current && !!r.reward
      const bonus = i === 5 ? 'Title tendency' : i === 0 && i < startRound(r) ? 'Training camp'
        : i === 1 && i < startRound(r) && r.roster.length < 10 ? 'Recruit' : ''
      const label = bonus ? 'Card + ' + bonus : 'Card reward'
      road(x, y, x, y - 10, won ? 'ink' : '')
      nodes += node({
        x, y: y - 10, label, info: i < r.round ? 'Complete' : 'Add a card or skip.',
        path: gift, cmd: claiming ? 'spoils' : null, done: i < r.round, kind: 'rewardpin',
      })
    }
    pair.forEach((id, j) => {
      // Keep pin placement stable across previews and retries, independent of game rolls.
      const offset = Math.imul(r.seed ^ (12 * r.act + 2 * i + j), 0x9e3779b1) >>> 0
      const fx = (j ? 67 : 24) + (offset % 10),
        fy = y + 9 + (offset >>> 30)
      const active = current && !chosen && !won,
        done = chosen?.id === id
      const skipped = chosen && !done
      const style = done ? 'ink' : active ? 'fresh' : skipped ? 'bypassed' : ''
      road(centers[i - 1] ?? centers[0], y + 20, fx, fy, style)
      road(fx, fy, x, y, style)
      const [title, detail, path] = stops[id]
      nodes += node({
        x: fx,
        y: fy,
        label: done && chosen.event ? chosen.event : title,
        info: done ? stopNote(chosen) : detail,
        path,
        cmd: active ? 'stop-' + id : null,
        done,
        skipped,
      })
    })
  }
  const own = homeTeam(r)
  const progress = centers.map((_, i) => `<i class="${i < r.round || (i === r.round && r.reward) ? 'played' : i === r.round ? 'upnext' : ''}"></i>`).join('')
  return `<div class="seasonmap">
 <aside class="teamstrip">
 <div class="pennant">Act ${r.act + 1}<span>Game ${r.round + 1} / 6</span></div>
 <div class="actprogress" aria-hidden="true">${progress}</div>
 <h1>${map.name}</h1>
 <div class="teamname">${badge(own)} ${own.name} <span>${wins}–${r.results.length - wins}</span></div>
 ${teamProgress(r, r.reward ? null : record, catalog, format)}
 ${r.rematches ? '<strong class="retry">Retry ' + r.rematches + '</strong>' : ''}
 </aside>
 <div class="scrollcourt" tabindex="0"><div class="chart">
 <svg class="lines" viewBox="0 0 100 200" preserveAspectRatio="none">${lines}</svg>${nodes}</div></div>
 <nav class="seasonnav">${b('team', 'Roster') + b('deck', 'Deck')}</nav></div>`
}
