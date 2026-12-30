import { homeTeam, badge, visitor } from './teams.js'
import { maps, fixture, stops, visit, startRound, choices, icon } from './journey.js'

const ball = 'M12 2a10 10 0 1 0 .001 0M5 5l14 14M5 19 19 5M2 11Q11 12 11 2M13 22Q13 13 22 13'
const trophy = 'M6 3h12v6q0 6-6 7-6-1-6-7ZM6 5H2q0 7 5 7m11-7h4q0 7-5 7M12 16v5m-5 0h10'
function node({ x, y, label, info, path, cmd, done, match, caption, skipped }) {
  const tag = cmd ? 'button' : 'div'
  const side = x < 50 ? 'west' : 'east'
  const kind = match ? 'gamepin' : 'eventpin ' + side
  return `<${tag} class="pin ${cmd ? 'live' : ''} ${done ? 'done' : ''} ${skipped ? 'skipped' : ''} ${kind}" style="left:${x}%;top:${y}em" ${cmd ? 'data-do="season:' + cmd + '"' : ''} aria-label="${label}">
  <svg viewBox="0 0 24 24"><path d="${path}"/></svg>
  <strong class="${match ? 'fixture' : 'stopname'}">${caption || label}</strong>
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
  for (let i = 0; i < centers.length; i++) {
    const pair = choices(r, i)
    const x = centers[i],
      y = 118 - i * 21,
      current = i === r.round
    const chosen = r.journal?.[6 * r.act + i]
    const result = r.results.findLast((m) => m.act === r.act && m.round === i)
    const label = fixture(r, i)
    const club = i < startRound(r) ? r.friendlies[i] : i === startRound(r) && r.round <= i ? r.bracket[1] : ''
    const name = current ? next.opponent : result?.opponent || club
    const away = name ? visitor(r, name) : null
    const info = current
      ? catalog.coaches[next.rival].name +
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
      cmd: current && record ? 'play' : null,
      done: i < r.round,
      caption: label + (name ? '<small>' + badge(away) + name +
        (result && !current ? ' · ' + info : '') + '</small>' : ''),
    })
    pair.forEach((id, j) => {
      // Keep pin placement stable across previews and retries, independent of game rolls.
      const offset = Math.imul(r.seed ^ (12 * r.act + 2 * i + j), 0x9e3779b1) >>> 0
      const fx = (j ? 67 : 24) + (offset % 10),
        fy = y + 9 + (offset >>> 30)
      const active = current && !chosen,
        done = chosen?.id === id
      const skipped = chosen && !done
      const style = done ? 'ink' : active ? 'fresh' : skipped ? 'bypassed' : ''
      if (i) road(centers[i - 1], y + 21, fx, fy, style)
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
  const progress = centers.map((_, i) => `<i class="${i < r.round ? 'played' : i === r.round ? 'upnext' : ''}"></i>`).join('')
  return `<div class="seasonmap">
 <aside class="teamstrip">
 <div class="pennant">Act ${r.act + 1}<span>Game ${r.round + 1} / 6</span></div>
 <div class="actprogress" aria-hidden="true">${progress}</div>
 <h1>${map.name}</h1>
 <div class="teamname">${badge(own)} ${own.name} <span>${wins}–${r.results.length - wins}</span></div>
 ${teamProgress(r, record, catalog, format)}
 ${r.rematches ? '<strong class="retry">Retry ' + r.rematches + '</strong>' : ''}
 </aside>
 <div class="scrollcourt" tabindex="0"><div class="chart">
 <svg class="lines" viewBox="0 0 100 140" preserveAspectRatio="none">${lines}</svg>${nodes}</div></div>
 <nav class="seasonnav">${b('team', 'Roster') + b('deck', 'Deck')}</nav></div>`
}
