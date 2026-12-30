const host = window.chrome?.webview
const storage = 'playbook.settings.v1'
const levels = { master: 100, court: 100, interface: 100 }
try {
  const saved = JSON.parse(localStorage.getItem(storage))
  for (const key in levels) if (saved?.[key] >= 0 && saved[key] <= 100) levels[key] = Number(saved[key])
} catch {}
const buses = {}
function update() {
  for (const key in buses) buses[key].gain.value = levels[key] * 0.01
  try {
    localStorage.setItem(storage, JSON.stringify(levels))
  } catch {}
}
export function output(ctx, id) {
  if (!buses.master) {
    for (const name in levels) {
      const node = (buses[name] = ctx.createGain())
      node.connect(name === 'master' ? ctx.destination : buses.master)
    }
    update()
  }
  return id === 'card' ? buses.interface : buses.court
}

export function menu({ home, freeze, resume }) {
  const box = document.createElement('dialog')
  box.className = 'options'
  document.body.append(box)
  let entered,
    confirm,
    acknowledge,
    returnToMenu = false,
    full = false
  function open(title, content) {
    box.innerHTML = '<h2>' + title + '</h2>' + content
    box.setAttribute('aria-label', title)
    if (!box.open) {
      entered = performance.now()
      freeze()
      box.showModal()
    }
    box.querySelector('[data-menu=back]')?.focus()
  }
  function dismiss() {
    if (!box.open) return
    box.close()
    box.replaceChildren()
    confirm = null
    resume(performance.now() - entered)
    acknowledge?.()
    acknowledge = null
  }
  function fullscreen() {
    if (host) return host.postMessage('fullscreen')
    const request = document.fullscreenElement
      ? document.exitFullscreen()
      : document.documentElement.requestFullscreen()
    request.catch(() => sync(!!document.fullscreenElement))
  }
  function sync(state) {
    full = state
    const toggle = box.querySelector('[data-full]')
    if (toggle) toggle.checked = state
  }
  host?.addEventListener('message', (e) => sync(e.data === true))
  document.addEventListener('fullscreenchange', () => sync(!!document.fullscreenElement))
  function button(key, label) {
    return '<button class="icon" data-menu="' + key + '">' + label + '</button>'
  }
  function show() {
    open('Menu', button('home', 'Main Menu') + button('settings', 'Settings') + button('back', 'Close'))
  }
  function settings(fromMenu = false) {
    returnToMenu = fromMenu
    open(
      'Settings',
      Object.entries({ master: 'Master', court: 'Court', interface: 'Interface' })
        .map(
          ([key, title]) =>
            `<label>${title}<input type="range" min="0" max="100" data-level="${key}" style="--level:${levels[key]}%" value="${levels[key]}"><output>${levels[key]}%</output></label>`,
        )
        .join('') +
        '<label>Fullscreen<input type="checkbox" data-full ' +
        (full ? 'checked' : '') +
        '></label>' +
        button('back', 'Done'),
    )
  }
  function back() {
    if (returnToMenu && box.querySelector('[data-full]')) show()
    else dismiss()
  }
  box.oncancel = (e) => {
    e.preventDefault()
    back()
  }
  box.onkeydown = (e) => {
    if (!e.target.matches('button') || !['ArrowUp', 'ArrowDown'].includes(e.key)) return
    const entries = [...box.querySelectorAll('button')]
    if (entries.length < 2) return
    e.preventDefault()
    const next = entries.indexOf(e.target) + (e.key === 'ArrowDown' ? 1 : -1)
    entries[(next + entries.length) % entries.length].focus()
  }
  box.oninput = (e) => {
    const key = e.target.dataset.level
    if (!key) return
    levels[key] = e.target.valueAsNumber
    e.target.style.setProperty('--level', levels[key] + '%')
    e.target.nextElementSibling.textContent = levels[key] + '%'
    update()
  }
  box.onchange = (e) => {
    if (e.target.matches('[data-full]')) fullscreen()
  }
  box.onclick = (e) => {
    const key = e.target.dataset.menu
    if (key === 'home') {
      dismiss()
      home()
    }
    if (key === 'settings') settings(true)
    if (key === 'back') back()
    if (key === 'yes') {
      const ok = confirm
      dismiss()
      ok()
    }
  }
  return {
    get active() {
      return box.open
    },
    show,
    settings,
    exit() {
      if (host) return host.postMessage('exit')
      window.close()
      // A browser can refuse to close a tab the player opened manually.
      setTimeout(() => {
        if (!window.closed) open('Close this tab to exit', button('back', 'Back'))
      }, 250)
    },
    fullscreen,
    back,
    unlocks(items, done) {
      acknowledge = done
      open('New unlocks', '<div class="unlocks"></div>' + button('back', 'Continue'))
      const list = box.querySelector('.unlocks')
      for (const item of items) {
        const [type, name] = item.split(' · ')
        const row = document.createElement('div')
        if (name) {
          const label = document.createElement('small')
          label.textContent = type
          row.append(label)
        }
        row.append(name || type)
        list.append(row)
      }
    },
    confirm(title, ok, label = 'Delete') {
      confirm = ok
      open(title, button('yes', label) + button('back', 'Cancel'))
    },
  }
}
