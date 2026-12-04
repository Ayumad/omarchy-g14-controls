.pragma library

// Pure helpers shared by the bar widget and the panel. No QML types here, so
// tests/model.test.js can load this file in Node and check it directly.

var PROFILES = ["Quiet", "Balanced", "Performance"]
var GPU_MODES = ["integrated", "hybrid", "ultimate"]
var KEYBOARD_LEVELS = ["off", "low", "med", "high"]
var SPEEDS = ["low", "med", "high"]
var SLASH_MODES = [
  "Static", "Bounce", "Slash", "Loading", "BitStream", "Transmission",
  "Flow", "Flux", "Phantom", "Spectrum", "Hazard", "Interfacing",
  "Ramp", "GameOver", "Start", "Buzzer"
]

// Effects that take a colour, a second colour, or a speed.
var AURA_USES_COLOR = { "static": true, "breathe": true, "pulse": true, "stars": true, "highlight": true, "laser": true, "ripple": true, "comet": true, "flash": true }
var AURA_USES_COLOR2 = { "breathe": true, "stars": true }
var AURA_USES_SPEED = { "breathe": true, "rainbow-cycle": true, "rainbow-wave": true, "stars": true, "rain": true, "highlight": true, "laser": true, "ripple": true, "comet": true, "flash": true }

function profileGlyph(name) {
  switch (String(name || "").toLowerCase()) {
    case "quiet": return "\u{f032a}"
    case "balanced": return "\u{f029a}"
    case "performance": return "\u{f04c5}"
    case "auto": return "\u{f18f2}"
    default: return "\u{f029a}"
  }
}

// 1, 2 or 3: how "hot" a profile runs. Drives the Slash meter and the marks
// under the Auto glyph.
function profileLevel(name) {
  switch (String(name || "").toLowerCase()) {
    case "quiet": return 1
    case "performance": return 3
    default: return 2
  }
}

function gpuGlyph(mode) {
  return String(mode || "").toLowerCase() === "ultimate" ? "\u{f08ae}" : "\uf2db"
}

function clamp(value, low, high) {
  return Math.max(low, Math.min(high, value))
}

function normalizedHex(raw) {
  var value = String(raw || "").trim().replace(/^#/, "")
  return /^[0-9a-fA-F]{6}$/.test(value) ? value.toLowerCase() : ""
}

// HSV with full saturation and value: what an RGB keyboard can actually show.
function hueToHex(hue) {
  var h = ((Number(hue) % 1) + 1) % 1 * 6
  var i = Math.floor(h)
  var f = h - i
  var q = 1 - f
  var rgb = [[1, f, 0], [q, 1, 0], [0, 1, f], [0, q, 1], [f, 0, 1], [1, 0, q]][i % 6]
  return rgb.map(function(c) {
    var s = Math.round(c * 255).toString(16)
    return s.length === 1 ? "0" + s : s
  }).join("")
}

function hexToHue(raw) {
  var hex = normalizedHex(raw)
  if (!hex) return 0
  var r = parseInt(hex.slice(0, 2), 16) / 255
  var g = parseInt(hex.slice(2, 4), 16) / 255
  var b = parseInt(hex.slice(4, 6), 16) / 255
  var max = Math.max(r, g, b), min = Math.min(r, g, b), d = max - min
  if (d === 0) return 0
  var h
  if (max === r) h = ((g - b) / d) % 6
  else if (max === g) h = (b - r) / d + 2
  else h = (r - g) / d + 4
  h /= 6
  return h < 0 ? h + 1 : h
}

// Saturation of a colour: near-grey colours (most theme foregrounds) look
// washed out on an RGB keyboard, so "match theme" prefers the accent.
function saturation(raw) {
  var hex = normalizedHex(raw)
  if (!hex) return 0
  var r = parseInt(hex.slice(0, 2), 16), g = parseInt(hex.slice(2, 4), 16), b = parseInt(hex.slice(4, 6), 16)
  var max = Math.max(r, g, b), min = Math.min(r, g, b)
  return max === 0 ? 0 : (max - min) / max
}

// Fan curves arrive as eight PWM (0-255) / temperature pairs. The editor works
// in percent and degrees, kept within what the firmware accepts.
function curveFromFirmware(fan) {
  var points = []
  var temps = (fan && fan.temp) || []
  var pwm = (fan && fan.pwm) || []
  for (var i = 0; i < 8; i++) {
    var t = Number(temps[i])
    var p = Number(pwm[i])
    if (!isFinite(t)) t = 30 + i * 10
    if (!isFinite(p)) p = 0
    points.push({ temp: clamp(Math.round(t), 20, 100), percent: clamp(Math.round(p * 100 / 255), 0, 100) })
  }
  return enforceMonotonic(points, -1)
}

// Temperatures and speeds must never decrease along the curve. `moved` is the
// index the user is dragging: neighbours give way to it rather than it to them.
function enforceMonotonic(points, moved) {
  var out = points.map(function(p) { return { temp: p.temp, percent: p.percent } })
  var i
  if (moved >= 0) {
    for (i = moved + 1; i < out.length; i++) {
      out[i].temp = Math.max(out[i].temp, out[i - 1].temp + 1)
      out[i].percent = Math.max(out[i].percent, out[i - 1].percent)
    }
    for (i = moved - 1; i >= 0; i--) {
      out[i].temp = Math.min(out[i].temp, out[i + 1].temp - 1)
      out[i].percent = Math.min(out[i].percent, out[i + 1].percent)
    }
  } else {
    for (i = 1; i < out.length; i++) {
      out[i].temp = Math.max(out[i].temp, out[i - 1].temp + 1)
      out[i].percent = Math.max(out[i].percent, out[i - 1].percent)
    }
  }
  for (i = 0; i < out.length; i++) {
    out[i].temp = clamp(out[i].temp, 20 + i, 100 - (out.length - 1 - i))
    out[i].percent = clamp(out[i].percent, 0, 100)
  }
  return out
}

function curveToArgument(points) {
  return points.map(function(p) { return Math.round(p.temp) + "c:" + Math.round(p.percent) + "%" }).join(",")
}

function limitUnit(name) {
  return name === "nv_temp_target" ? "°C" : "W"
}

function formatRpm(value) {
  var n = Number(value)
  if (!isFinite(n) || value === null) return "—"
  if (n <= 0) return "0"
  return n >= 1000 ? (n / 1000).toFixed(1) + "k" : String(Math.round(n))
}

function formatTemp(value) {
  var n = Number(value)
  return (value === null || value === undefined || !isFinite(n)) ? "—" : Math.round(n) + "°"
}

function formatWatts(value) {
  var n = Number(value)
  return (value === null || value === undefined || !isFinite(n)) ? "—" : (n < 10 ? n.toFixed(1) : Math.round(n)) + "W"
}

// The family name without the "ROG " prefix, for the panel title.
function machineTitle(model) {
  var name = String(model || "").replace(/^ROG\s+/i, "").trim()
  return (name || "G14").toUpperCase()
}

// Refresh rate the auto policy wants for a power source.
function autoRefreshRate(rates, onBattery) {
  if (!rates || rates.length === 0) return 0
  var sorted = rates.slice().sort(function(a, b) { return a - b })
  return onBattery ? sorted[0] : sorted[sorted.length - 1]
}

if (typeof module !== "undefined") module.exports = {
  PROFILES: PROFILES, GPU_MODES: GPU_MODES, profileGlyph: profileGlyph, profileLevel: profileLevel,
  gpuGlyph: gpuGlyph, normalizedHex: normalizedHex, hueToHex: hueToHex, hexToHue: hexToHue,
  saturation: saturation, curveFromFirmware: curveFromFirmware, enforceMonotonic: enforceMonotonic,
  curveToArgument: curveToArgument, formatRpm: formatRpm, formatTemp: formatTemp,
  formatWatts: formatWatts, machineTitle: machineTitle, autoRefreshRate: autoRefreshRate
}
