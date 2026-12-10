// The night light's schedule: times of day, where the sun sets and rises for
// a time zone, and the hyprsunset.conf that carries it all out.

var MARKER = "# Written by the Night Shift widget (vifluche.nightshift): change it from the bar."
var MIN_TEMPERATURE = 2500
var MAX_TEMPERATURE = 5500
var DEFAULT_TEMPERATURE = 4000

// "21:30" -> 1290 minutes past midnight, or the fallback.
function parseTime(text, fallback) {
  var match = /^(\d{1,2}):(\d{2})$/.exec(String(text === undefined || text === null ? "" : text).trim())
  if (!match) return fallback
  var hours = Number(match[1])
  var minutes = Number(match[2])
  if (hours > 23 || minutes > 59) return fallback
  return hours * 60 + minutes
}

function formatTime(minutes) {
  var m = ((Math.round(minutes) % 1440) + 1440) % 1440
  var h = Math.floor(m / 60)
  var mm = m % 60
  return (h < 10 ? "0" : "") + h + ":" + (mm < 10 ? "0" : "") + mm
}

function clampTemperature(value) {
  var n = Math.round(Number(value) / 100) * 100
  if (!isFinite(n)) return DEFAULT_TEMPERATURE
  return Math.max(MIN_TEMPERATURE, Math.min(MAX_TEMPERATURE, n))
}

function normalizedMode(mode) {
  return mode === "schedule" || mode === "sun" ? mode : "manual"
}

// ISO 6709 as in zone1970.tab: +4852+00220 or -332512+1511100.
function parseCoordinates(text) {
  var match = /^([+-])(\d{2})(\d{2})(\d{2})?([+-])(\d{3})(\d{2})(\d{2})?$/.exec(String(text))
  if (!match) return null
  var lat = Number(match[2]) + Number(match[3]) / 60 + Number(match[4] || 0) / 3600
  var lon = Number(match[6]) + Number(match[7]) / 60 + Number(match[8] || 0) / 3600
  return { lat: match[1] === "-" ? -lat : lat, lon: match[5] === "-" ? -lon : lon }
}

// The place a time zone is named after, from the tz database's zone table.
function coordinatesForZone(table, zone) {
  if (!zone) return null
  var lines = String(table || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    if (lines[i].charAt(0) === "#") continue
    var fields = lines[i].split("\t")
    if (fields.length >= 3 && fields[2] === zone) return parseCoordinates(fields[1])
  }
  return null
}

// "America/Argentina/Buenos_Aires" -> "Buenos Aires"
function placeName(zone) {
  var parts = String(zone || "").split("/")
  return parts[parts.length - 1].replace(/_/g, " ")
}

function dayOfYear(year, month, day) {
  return Math.round((Date.UTC(year, month, day) - Date.UTC(year, 0, 0)) / 86400000)
}

// Sunrise and sunset on that local day, in minutes past local midnight
// (NOAA's approximation, within a minute or two). offsetMinutes is the
// local time's offset east of UTC. polar is "day" or "night" when the sun
// doesn't set or doesn't rise.
function sunTimes(year, month, day, lat, lon, offsetMinutes) {
  var rad = Math.PI / 180
  var g = 2 * Math.PI / 365 * (dayOfYear(year, month, day) - 1)
  var eqtime = 229.18 * (0.000075 + 0.001868 * Math.cos(g) - 0.032077 * Math.sin(g)
                         - 0.014615 * Math.cos(2 * g) - 0.040849 * Math.sin(2 * g))
  var decl = 0.006918 - 0.399912 * Math.cos(g) + 0.070257 * Math.sin(g) - 0.006758 * Math.cos(2 * g)
             + 0.000907 * Math.sin(2 * g) - 0.002697 * Math.cos(3 * g) + 0.00148 * Math.sin(3 * g)
  var cosH = Math.cos(90.833 * rad) / (Math.cos(lat * rad) * Math.cos(decl)) - Math.tan(lat * rad) * Math.tan(decl)
  if (cosH > 1) return { polar: "night", sunrise: null, sunset: null }
  if (cosH < -1) return { polar: "day", sunrise: null, sunset: null }
  var ha = Math.acos(cosH) / rad
  var wrap = function(m) { return ((Math.round(m) % 1440) + 1440) % 1440 }
  return {
    polar: null,
    sunrise: wrap(720 - 4 * (lon + ha) - eqtime + offsetMinutes),
    sunset: wrap(720 - 4 * (lon - ha) - eqtime + offsetMinutes)
  }
}

// When the night light starts and ends today, or null when it doesn't come
// on by itself (manual, a place unknown, a sun that doesn't set).
function nightWindow(mode, startText, endText, sun) {
  mode = normalizedMode(mode)
  if (mode === "schedule") {
    var start = parseTime(startText, 21 * 60)
    var end = parseTime(endText, 7 * 60)
    return start === end ? null : { start: start, end: end }
  }
  if (mode === "sun") {
    if (!sun || sun.polar || sun.sunset === null) return null
    return { start: sun.sunset, end: sun.sunrise }
  }
  return null
}

function isNight(window, minutes) {
  if (!window) return false
  return window.start < window.end
    ? minutes >= window.start && minutes < window.end
    : minutes >= window.start || minutes < window.end
}

// hyprsunset switches by itself at each profile's time, and on start takes
// the one in effect: identity (no tint) by day, the temperature by night.
function hyprsunsetConfig(window, temperature) {
  var profiles = [{ time: window ? window.end : 7 * 60, body: "    identity = true" }]
  if (window)
    profiles.push({ time: window.start, body: "    temperature = " + clampTemperature(temperature) })
  profiles.sort(function(a, b) { return a.time - b.time })
  var out = [MARKER, ""]
  for (var i = 0; i < profiles.length; i++)
    out.push("profile {", "    time = " + formatTime(profiles[i].time), profiles[i].body, "}", "")
  return out.join("\n")
}

if (typeof module !== "undefined") {
  module.exports = {
    MARKER: MARKER, parseTime: parseTime, formatTime: formatTime, clampTemperature: clampTemperature,
    normalizedMode: normalizedMode, parseCoordinates: parseCoordinates, coordinatesForZone: coordinatesForZone,
    placeName: placeName, sunTimes: sunTimes, nightWindow: nightWindow, isNight: isNight,
    hyprsunsetConfig: hyprsunsetConfig
  }
}
