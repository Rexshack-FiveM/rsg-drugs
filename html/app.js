// The page of a lab and the small panel for work and supply runs. It only shows what the server sends and asks for changes.
const app = document.getElementById('app')
const hud = document.getElementById('hud')
const S = { labels: {}, data: null, people: null, confirm: null, busy: false }
const huds = {}

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue
    if (k === 'class') el.className = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) el.append(kid)
  return el
}

const NS = 'http://www.w3.org/2000/svg'
const PATHS = { leaf: 'M12 21v-9M12 14c-5 0-8-3-8-8 5 0 8 3 8 8zM12 12c0-4 3-7 8-7 0 5-3 8-8 8', flask: 'M9 3h6M10 3v6L5 19a1.4 1.4 0 0 0 1.3 2h11.4A1.4 1.4 0 0 0 19 19l-5-10V3M8 14h8', close: 'M6 6l12 12M18 6L6 18' }
function icon(name) {
  const svg = document.createElementNS(NS, 'svg')
  svg.setAttribute('viewBox', '0 0 24 24')
  svg.setAttribute('aria-hidden', 'true')
  const path = document.createElementNS(NS, 'path')
  path.setAttribute('d', PATHS[name])
  svg.append(path)
  return svg
}

const list = (x) => (Array.isArray(x) ? x : []) // an empty Lua table can arrive as an object
const t = (key, ...args) => args.reduce((text, a) => text.replace(/%[sd]/, () => a), S.labels[key] ?? key).replaceAll('%%', '%')
const money = (n) => '$' + Number(n || 0).toLocaleString('en-US')

async function post(name, data = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(data) })
    return (await res.json()) || { ok: false, err: 'err_generic' }
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}

function toast(text, good) {
  app.querySelector('.toast')?.remove()
  const el = h('div', { class: good ? 'toast good' : 'toast', role: 'alert' }, text)
  app.append(el)
  setTimeout(() => el.remove(), 4500)
}

// The words for a kind of lab: weed has its own, the others share the ones ending in _lab.
const own = (key, kind) => (kind === 'weed' ? key : key + '_lab')

// One request at a time; afterwards the page is read again.
async function act(name, data) {
  if (S.busy) return
  S.busy = true
  S.confirm = null
  draw()
  const res = await post(name, data)
  if (!res.close) {
    const again = await post('page')
    if (again.ok) S.data = again
  }
  S.busy = false
  S.people = null
  draw()
  if (!res.ok || res.msg) toast(t(res.ok ? res.msg : res.err || 'err_generic', ...list(res.args)), res.ok)
}

const button = (cls, text, onclick, disabled) => h('button', { class: ('btn ' + cls).trim(), onclick, disabled: disabled || S.busy }, text)
// The first press asks, the second does it.
function sure(id, cls, text, question, go, disabled) {
  if (S.confirm === id) return button('stop', question, go)
  return button(cls, text, () => { S.confirm = id; draw() }, disabled)
}

function bar(label, value, share, hot) {
  const fill = h('i')
  fill.style.width = Math.max(0, Math.min(100, share)) + '%'
  return h('div', {}, h('div', { class: 'fact' }, h('span', {}, label), h('b', {}, value)), h('div', { class: hot ? 'bar hot' : 'bar' }, fill))
}

function saleCard(d) {
  const s = d.sale
  return h('div', { class: 'card' },
    h('div', { class: 'top' }, h('div', { class: 'name' }, d.name, h('small', {}, t(s.kind === 'weed' ? 'ui_sale_help' : 'ui_sale_help_' + s.kind, s.supplies, money(s.unit)))), h('div', { class: 'price' }, money(s.price))),
    h('ol', { class: 'steps' }, ['ui_step1', own('ui_step2', s.kind), own('ui_step3', s.kind), 'ui_step4'].map((key) => h('li', {}, t(key)))),
    h('div', { class: 'acts' }, sure('buy', 'go', t('ui_buy'), t('ui_buy_sure', money(s.price)), () => act('buy', { price: s.price }))))
}

function raidCard(d) {
  return h('div', { class: 'card' }, h('div', { class: 'top' }, h('div', { class: 'name' }, t('ui_raid'), h('small', {}, t('ui_raid_help'))), button('stop', t('ui_raid_go'), () => post('raid'))))
}

async function findPeople(id) {
  const res = await post('nearby')
  S.people = { id, rows: res.ok ? list(res.people) : [] }
  draw()
}

function keysBox(m, d) {
  const keys = list(m.keys)
  return h('div', { class: 'people' }, h('small', {}, t('ui_keys', keys.length, d.maxKeys)),
    keys.map((k) => h('div', { class: 'person' }, h('span', {}, k.name), button('', t('ui_take_key'), () => act('takeKey', { id: m.id, cid: k.cid })))),
    S.people?.id === m.id ? (S.people.rows.length ? S.people.rows.map((p) => h('div', { class: 'person' }, h('span', {}, p.name), button('go', t('ui_give'), () => act('giveKey', { id: m.id, target: p.id })))) : h('small', {}, t('ui_nobody')))
      : keys.length < d.maxKeys ? h('div', { class: 'acts' }, button('', t('ui_give_key'), () => findPeople(m.id))) : null)
}

function truckCard(m, d) {
  const out = m.truck.out
  return h('div', { class: 'card' }, h('div', { class: 'top' }, h('div', { class: 'name' }, t('ui_truck'), h('small', {}, m.truck.wait ? t('err_truck_wait', m.truck.wait) : t(out && !d.truck ? 'ui_truck_is_out' : 'ui_truck_help'))),
    m.truck.wait ? null : button('', t(out ? 'ui_truck_in' : 'ui_truck_out'), () => act(out ? 'truckIn' : 'truckOut', { id: m.id }))))
}

function labCard(m, d) {
  const beds = list(m.crop.beds)
  const growing = beds.filter((b) => b.stage > 0).length
  const waiting = beds.filter((b) => b.stage > 0 && b.left <= 0).length
  const mine = m.role === 'owner'
  return [
    h('div', { class: 'card' },
      h('div', { class: 'top' }, h('div', { class: 'name' }, m.name, h('small', {}, mine ? t('ui_yours') : t('ui_owner', m.owner))),
        d.inside || (m.truck?.out && !d.truck) ? null : button('go', t('ui_enter'), () => act('enter', { id: m.id }))),
      m.raid ? h('div', { class: 'notice' }, t('ui_warrant')) : null,
      h('div', { class: 'bars' },
        bar(t('ui_supplies'), `${m.supplies} / ${m.room}`, m.supplies / m.room * 100),
        bar(t('ui_heat'), `${m.heat} / 100`, m.heat, m.heat >= 70),
        bar(t(own('ui_beds', m.kind)), `${growing} / ${beds.length}`, growing / Math.max(1, beds.length) * 100),
        h('div', {}, h('div', { class: 'fact' }, h('span', {}, t(own('ui_waiting', m.kind))), h('b', {}, String(waiting))),
          h('div', { class: 'fact' }, h('span', {}, t(own('ui_drying', m.kind))), h('b', {}, String(m.crop.drying))),
          h('div', { class: 'fact' }, h('span', {}, t('ui_dry')), h('b', {}, String(m.crop.dry)))))),
    m.truck && !d.inside ? truckCard(m, d) : null,
    h('h2', {}, t('ui_get_supplies')),
    h('div', { class: 'card' },
      h('div', { class: 'top' }, h('div', { class: 'name' }, t('ui_order'), h('small', {}, m.order ? t('ui_on_the_way', m.order.n, m.order.minutes) : m.buy ? t('ui_order_help', m.buy.n, m.buy.minutes) : t('ui_full'))),
        m.buy && !m.order ? sure('order' + m.id, 'go', money(m.buy.price), t('ui_buy_sure', money(m.buy.price)), () => act('order', { id: m.id, n: m.buy.n, price: m.buy.price })) : null)),
    h('div', { class: 'card' },
      h('div', { class: 'top' }, h('div', { class: 'name' }, t('ui_run'), h('small', {}, m.run?.name ? t('ui_run_busy', m.run.name) : m.run?.wait ? t('ui_run_wait', m.run.wait) : t('ui_run_help'))),
        m.run ? null : button('', t('ui_run_go'), () => act('run', { id: m.id }), m.supplies >= m.room))),
    h('h2', {}, t('ui_upgrades')),
    list(m.upgrades).map((u) => h('div', { class: 'card' },
      h('div', { class: 'top' }, h('div', { class: 'name' }, t('up_' + u.name), h('small', {}, t(u.name === 'security' ? 'up_security_help' : own('up_' + u.name + '_help', m.kind)))),
        u.have ? h('span', { class: 'chip good' }, t('ui_have')) : mine ? sure('up' + u.name + m.id, '', money(u.price), t('ui_buy_sure', money(u.price)), () => act('upgrade', { id: m.id, name: u.name, price: u.price })) : h('span', { class: 'chip' }, money(u.price))))),
    mine ? [h('h2', {}, t('ui_partners')), h('div', { class: 'card' }, h('small', {}, t('ui_partners_help')), keysBox(m, d)),
      h('h2', {}, t('ui_leave_business')), h('div', { class: 'card' }, h('div', { class: 'top' }, h('div', { class: 'name' }, t('ui_sell'), h('small', {}, t('ui_sell_help', d.sellBack))),
        sure('sell' + m.id, '', money(m.sell), t('ui_sell_sure'), () => act('sell', { id: m.id, price: m.sell }), m.raid)))] : null,
  ]
}

function draw() {
  const d = S.data
  if (!d) return
  const close = t('ui_close')
  const kind = d.sale?.kind || list(d.labs)[0]?.kind || 'weed'
  const scroll = app.querySelector('.view')?.scrollTop || 0
  const cards = [d.raid ? raidCard(d) : null, list(d.labs).map((m) => labCard(m, d)), d.sale ? saleCard(d) : null]
  const nothing = !d.raid && !list(d.labs).length && !d.sale
  app.replaceChildren(
    h('div', { class: 'head' }, h('div', { class: 'logo' }, icon(kind === 'weed' ? 'leaf' : 'flask')), h('h1', {}, d.name), h('button', { class: 'x', title: close, 'aria-label': close, onclick: () => post('close') }, icon('close'))),
    h('div', { class: 'view' }, nothing ? h('p', { class: 'help' }, t('ui_nothing')) : cards))
  app.querySelector('.view').scrollTop = scroll
}

function drawHud() {
  hud.replaceChildren(...Object.values(huds).map((d) => {
    const fill = h('i')
    if (d.seconds) fill.style.animation = `fill ${d.seconds}s linear forwards`
    else fill.style.width = (d.percent ?? 0) + '%'
    return h('div', { class: 'box' }, h('b', {}, d.title), h('small', {}, d.text),
      d.label && d.percent !== undefined ? h('div', { class: 'fact' }, h('span', {}, d.label), h('b', {}, d.percent + '%')) : null,
      d.seconds || d.percent !== undefined ? h('div', { class: 'bar' }, fill) : null)
  }))
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'close') app.hidden = true
  if (data.action === 'open') {
    Object.assign(S, { labels: data.labels, data: data.data, people: null, confirm: null, busy: false })
    app.hidden = false
    draw()
    app.querySelector('.view').scrollTop = 0
  }
  if (data.action === 'hud') {
    if (data.data) huds[data.id] = data.data
    else delete huds[data.id]
    drawHud()
  }
})
window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !app.hidden) post('close') })
