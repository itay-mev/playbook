import { homeTeam, badge, visitor } from './teams.js'
import { maps, fixture, stops, visit, startRound, choices } from './journey.js'

const ball = 'M12 2a10 10 0 1 0 .001 0M5 5l14 14M5 19 19 5M2 11Q11 12 11 2M13 22Q13 13 22 13'
const trophy = 'M6 3h12v6q0 6-6 7-6-1-6-7ZM6 5H2q0 7 5 7m11-7h4q0 7-5 7M12 16v5m-5 0h10'
function node({ x, y, label, info, path, cmd, done, match, caption }) {
  const tag = cmd ? 'button' : 'div'
  return `<${tag} class="pin ${cmd ? 'live' : ''} ${done ? 'done' : ''} ${match ? 'gamepin' : ''}" style="left:${x}%;top:${y}em" ${cmd ? 'data-do="season:' + cmd + '"' : ''} aria-label="${label}">
  <svg viewBox="0 0 24 24"><path d="${path}"/></svg>
  ${caption ? '<strong class="fixture">' + caption + '</strong>' : ''}
  <span class="details"><strong>${label}</strong>${info}</span></${tag}>`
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
  map.forks.forEach((_, i) => {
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
      caption: label + (name ? '<small>' + badge(away) + name + '</small>' : ''),
    })
    pair.forEach((id, j) => {
      const fx = (j ? 73 : 25) + [0, -4, 3, -2, 4, 0][i],
        fy = y + 10 + (i % 2 === j ? 1 : -1)
      const active = current && !chosen,
        done = chosen?.id === id
      const style = done ? 'ink' : active ? 'fresh' : ''
      if (i) road(centers[i - 1], y + 21, fx, fy, style)
      road(fx, fy, x, y, style)
      const [title, detail, path] = stops[id]
      nodes += node({
        x: fx,
        y: fy,
        label: title,
        info: done ? chosen.note : detail,
        path,
        cmd: active ? 'stop-' + id : null,
        done,
      })
    })
  })
  const own = homeTeam(r)
  return `<div class="seasonmap">
 <aside class="teamstrip">
 <div class="pennant">Act ${r.act + 1}</div>
 <h1>${map.name}</h1>
 <div class="teamname">${badge(own)} ${own.name} <span>${wins}–${r.results.length - wins}</span></div>
 ${record ? '<div class="prepnote">' + record.note + '</div>' : ''}
 ${record?.earned ? '<div class="prepnote">' + format(catalog.tendencies[record.earned]) + '</div>' : ''}
 ${r.rematches ? '<div class="prepnote">Retry ' + r.rematches + '</div>' : ''}
 </aside>
 <div class="scrollcourt" tabindex="0"><div class="chart">
 <svg class="lines" viewBox="0 0 100 140" preserveAspectRatio="none">${lines}</svg>${nodes}</div></div>
 <nav class="seasonnav">${b('team', 'Roster') + b('deck', 'Deck')}</nav></div>`
}
