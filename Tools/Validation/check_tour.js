// Exercise navigation without claiming browser rendering or device input coverage.
const fs = require('node:fs')
const path = require('node:path')
const vm = require('node:vm')
const assert = require('node:assert/strict')
const root = path.resolve(__dirname, '../../Validation/ScreenTour')
const read = file => fs.readFileSync(path.join(root, file), 'utf8')
class Element {
  constructor() { this.children = []; this.style = {} }
  add(child) { this.children.push(child) }
  append(...children) { this.children.push(...children) }
  replaceChildren(...children) { this.children = children }
  prepend(child) { this.children.unshift(child) }
  setAttribute(name, value) { this[name] = value }
  querySelector() { return null }
  focus() {}
}
const elements = new Map([...read('index.html').matchAll(/ id="([^"]+)"/g)].map(m=>[m[1], new Element()]))
const el = id => elements.get(id)
const context = {
  document: { getElementById: el, createElement: ()=>new Element(), addEventListener() {} },
  location: { hash: '', replace(s) { this.hash = s } },
  Image: Element, Option: Element
}
vm.runInNewContext(read('screens.js')+'\n'+read('tour.js'),context)
const seen = new Set()
for (const row of el('rows').children) {
  for (const cell of row.children.slice(1)) {
    const [link] = cell.children
    if (!link) continue
    link.onclick({preventDefault(){}})
    const image = el('panels').children[0].children[1].href
    assert(fs.existsSync(path.join(root, image)), image)
    assert(!seen.has(image), image)
    seen.add(image)
    const selected = el('jump').value
    el('next').onclick()
    el('prev').onclick()
    assert.equal(el('jump').value, selected)
  }
}
assert.equal(seen.size, fs.readdirSync(path.join(root, 'shots')).filter(f=>f.endsWith('.jpg')).length)
for (const pair of el('pairs').children) {
  pair.onclick()
  assert.equal(el('panels').children.length, 2)
  for (const panel of el('panels').children) assert(seen.has(panel.children[1].href), pair.textContent)
}
console.log(seen.size, 'matrix links and navigation round trips,', el('pairs').children.length, 'comparison shortcuts')
