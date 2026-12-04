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

test("runtime and hours", () => {
  assert.equal(M.runtimeHours(60, 20), 3)
  assert.ok(Number.isNaN(M.runtimeHours(60, 0)))
  assert.equal(M.formatHours(2.75), "2h 45m")
  assert.equal(M.formatHours(0.5), "30m")
  assert.equal(M.formatHours(3), "3h")
  assert.equal(M.formatHours(NaN), "—")
})

test("clock and memory formats", () => {
  assert.equal(M.formatGhz(5158), "5.2 GHz")
  assert.equal(M.formatGhz(null), "—")
  assert.equal(M.formatMemory(512), "512 MB")
  assert.equal(M.formatMemory(15591), "15 GB")
  assert.equal(M.formatMemory(2048), "2.0 GB")
})

const budget = {
  modes: { Quiet: { epp: "Power", boost: false, custom: null }, Balanced: { boost: true }, Performance: { boost: true, custom: { NvTgp: 90 } } },
  cpu: { boost: true, ceiling_mhz: 5158, max_mhz: 5158, capped: false },
  battery: { now_wh: 30, full_wh: 60 },
  learned: { "draw.Quiet": 12, "draw.Performance": 30, cpu_base_mhz: 2000, "dgpu_cap.battery.Quiet": 45, "dgpu_cap.ac.Performance": 120 }
}

test("budget rows on battery", () => {
  const rows = M.budgetRows(budget, true)
  assert.deepEqual(rows.map(r => r.profile), ["Quiet", "Balanced", "Performance"])
  assert.equal(rows[0].cpuMhz, 2000)
  assert.equal(rows[1].cpuMhz, 5158)
  assert.equal(rows[0].hours, 5)
  assert.equal(rows[2].hours, 2)
  assert.ok(Number.isNaN(rows[1].draw))
  assert.equal(rows[0].dgpuCap, 45)
  assert.ok(Number.isNaN(rows[2].dgpuCap))
  assert.deepEqual(rows[2].custom, { NvTgp: 90 })
})

test("budget rows on AC use AC learning", () => {
  const rows = M.budgetRows(budget, false)
  assert.equal(rows[2].dgpuCap, 120)
  assert.ok(Number.isNaN(rows[0].dgpuCap))
})

test("capped ceiling limits boosted modes", () => {
  const capped = Object.assign({}, budget, { cpu: { boost: true, ceiling_mhz: 2000, max_mhz: 5158, capped: true } })
  assert.equal(M.budgetRows(capped, true)[2].cpuMhz, 2000)
})

test("dGPU battery cost", () => {
  const c = M.dgpuBatteryCost(30, 20, 5)
  assert.equal(c.share, 0.25)
  assert.equal(c.hours, 1.5)
  assert.equal(c.hoursWithout, 2)
  assert.equal(M.dgpuBatteryCost(30, 5, 6), null)
  assert.equal(M.dgpuBatteryCost(null, 20, 5), null)
})

test("learned ranges", () => {
  const l = { "range.ac.nv_tgp.min": 80, "range.ac.nv_tgp.max": 95 }
  assert.deepEqual(M.rangeOf(l, "ac", "nv_tgp"), { min: 80, max: 95 })
  assert.equal(M.rangeOf(l, "battery", "nv_tgp"), null)
})

if (failed) { console.log(failed + " failed"); process.exit(1) }
console.log("all passed")
