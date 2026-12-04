// Run with: node tests/model.test.js
// Model.js is a QML `.pragma library`; strip the pragma and load it as CommonJS.
const fs = require("fs")
const path = require("path")
const assert = require("assert/strict")

const source = fs.readFileSync(path.join(__dirname, "..", "Model.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
const module_ = { exports: {} }
new Function("module", source)(module_)
const M = module_.exports

let failed = 0
function test(name, fn) {
  try { fn(); console.log("ok   " + name) }
  catch (e) { failed++; console.log("FAIL " + name + "\n     " + e.message) }
}

test("profile levels", () => {
  assert.equal(M.profileLevel("Quiet"), 1)
  assert.equal(M.profileLevel("balanced"), 2)
  assert.equal(M.profileLevel("PERFORMANCE"), 3)
  assert.equal(M.profileLevel(""), 2)
})

test("glyphs are non-empty private-use characters", () => {
  for (const p of ["quiet", "balanced", "performance", "auto", "?"]) assert.ok(M.profileGlyph(p).length > 0)
  assert.equal(M.gpuGlyph("ultimate"), "\u{f08ae}")
  assert.equal(M.gpuGlyph("hybrid"), "")
})

test("hex normalisation", () => {
  assert.equal(M.normalizedHex("#88C0D0"), "88c0d0")
  assert.equal(M.normalizedHex(" ff0000 "), "ff0000")
  assert.equal(M.normalizedHex("fff"), "")
  assert.equal(M.normalizedHex(null), "")
})

test("hue round trip", () => {
  assert.equal(M.hueToHex(0), "ff0000")
  assert.equal(M.hueToHex(1 / 3), "00ff00")
  assert.equal(M.hueToHex(2 / 3), "0000ff")
  assert.equal(M.hueToHex(1), "ff0000")
  for (const h of [0.1, 0.25, 0.5, 0.8]) assert.ok(Math.abs(M.hexToHue(M.hueToHex(h)) - h) < 0.01)
  assert.equal(M.hexToHue("808080"), 0)
})

test("saturation separates accents from greys", () => {
  assert.equal(M.saturation("ffffff"), 0)
  assert.equal(M.saturation("ff0000"), 1)
  assert.ok(M.saturation("88c0d0") > 0.3)
})

test("firmware curve to percent", () => {
  const c = M.curveFromFirmware({ temp: [30, 40, 50, 60, 70, 80, 90, 100], pwm: [0, 25, 51, 76, 102, 153, 204, 255] })
  assert.equal(c.length, 8)
  assert.deepEqual(c[0], { temp: 30, percent: 0 })
  assert.deepEqual(c[7], { temp: 100, percent: 100 })
  assert.equal(c[2].percent, 20)
})

test("missing curve gets sane defaults", () => {
  const c = M.curveFromFirmware(null)
  assert.equal(c.length, 8)
  for (let i = 1; i < 8; i++) assert.ok(c[i].temp > c[i - 1].temp)
})

test("monotonic: dragged point pushes neighbours", () => {
  const base = M.curveFromFirmware({ temp: [30, 40, 50, 60, 70, 80, 90, 100], pwm: [0, 25, 51, 76, 102, 153, 204, 255] })
  base[3] = { temp: 85, percent: 90 }
  const out = M.enforceMonotonic(base, 3)
  assert.equal(out[3].temp, 85)
  assert.equal(out[3].percent, 90)
  for (let i = 1; i < 8; i++) {
    assert.ok(out[i].temp > out[i - 1].temp, "temps increase at " + i)
    assert.ok(out[i].percent >= out[i - 1].percent, "speeds never drop at " + i)
  }
})

test("monotonic: temperatures stay inside 20..100", () => {
  const pts = Array.from({ length: 8 }, () => ({ temp: 100, percent: 50 }))
  const out = M.enforceMonotonic(pts, 0)
  assert.equal(out[7].temp, 100)
  assert.ok(out[0].temp >= 20 && out[0].temp <= 93)
  for (let i = 1; i < 8; i++) assert.ok(out[i].temp > out[i - 1].temp)
})

test("curve argument format", () => {
  const arg = M.curveToArgument([{ temp: 30.4, percent: 9.6 }, { temp: 40, percent: 20 }])
  assert.equal(arg, "30c:10%,40c:20%")
})

test("formatters", () => {
  assert.equal(M.formatRpm(2340), "2.3k")
  assert.equal(M.formatRpm(0), "0")
  assert.equal(M.formatRpm(null), "—")
  assert.equal(M.formatTemp(47.6), "48°")
  assert.equal(M.formatTemp(undefined), "—")
  assert.equal(M.formatWatts(7.25), "7.3W")
  assert.equal(M.formatWatts(24.4), "24W")
})

test("machine title", () => {
  assert.equal(M.machineTitle("ROG Zephyrus G14"), "ZEPHYRUS G14")
  assert.equal(M.machineTitle(""), "G14")
})

test("auto refresh rate", () => {
  assert.equal(M.autoRefreshRate([120, 60], true), 60)
  assert.equal(M.autoRefreshRate([60, 120], false), 120)
  assert.equal(M.autoRefreshRate([], true), 0)
})

if (failed) { console.log(failed + " failed"); process.exit(1) }
console.log("all passed")
