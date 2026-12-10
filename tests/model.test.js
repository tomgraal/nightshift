// node tests/model.test.js
const assert = require("assert")
const M = require("../Model.js")

assert.strictEqual(M.parseTime("21:30", 0), 1290)
assert.strictEqual(M.parseTime("7:05", 0), 425)
assert.strictEqual(M.parseTime("24:00", -1), -1)
assert.strictEqual(M.parseTime("<b>", -1), -1)
assert.strictEqual(M.formatTime(1290), "21:30")
assert.strictEqual(M.formatTime(-15), "23:45")
assert.strictEqual(M.formatTime(1440 + 5), "00:05")
assert.strictEqual(M.clampTemperature(3949), 3900)
assert.strictEqual(M.clampTemperature(9000), 5500)
assert.strictEqual(M.clampTemperature("x"), 4000)
assert.strictEqual(M.normalizedMode("rm -rf"), "manual")

const table = "# comment\nFR,MC\t+4852+00220\tEurope/Paris\nAU\t-3352+15113\tAustralia/Sydney\nAR\t-3436-05827\tAmerica/Argentina/Buenos_Aires\n"
const paris = M.coordinatesForZone(table, "Europe/Paris")
assert.ok(Math.abs(paris.lat - 48.8667) < 0.001 && Math.abs(paris.lon - 2.3333) < 0.001)
assert.ok(M.coordinatesForZone(table, "Australia/Sydney").lat < 0)
assert.ok(M.coordinatesForZone(table, "America/Argentina/Buenos_Aires").lon < 0)
assert.strictEqual(M.coordinatesForZone(table, "Mars/Olympus"), null)
assert.strictEqual(M.placeName("America/Argentina/Buenos_Aires"), "Buenos Aires")

// Paris, 10 December (UTC+1): sunrise 08:31, sunset 16:53.
const winter = M.sunTimes(2026, 11, 10, paris.lat, paris.lon, 60)
assert.ok(Math.abs(winter.sunrise - (8 * 60 + 31)) <= 3, M.formatTime(winter.sunrise))
assert.ok(Math.abs(winter.sunset - (16 * 60 + 53)) <= 3, M.formatTime(winter.sunset))
// Paris, 21 June (UTC+2): sunrise 05:47, sunset 21:58.
const summer = M.sunTimes(2026, 5, 21, paris.lat, paris.lon, 120)
assert.ok(Math.abs(summer.sunrise - (5 * 60 + 47)) <= 3, M.formatTime(summer.sunrise))
assert.ok(Math.abs(summer.sunset - (21 * 60 + 58)) <= 3, M.formatTime(summer.sunset))
// Tromsø in December: the sun doesn't rise.
assert.strictEqual(M.sunTimes(2026, 11, 10, 69.65, 18.96, 60).polar, "night")

const evening = M.nightWindow("schedule", "21:00", "07:00", null)
assert.deepStrictEqual(evening, { start: 1260, end: 420 })
assert.ok(M.isNight(evening, 23 * 60) && M.isNight(evening, 60) && !M.isNight(evening, 12 * 60))
assert.ok(M.isNight({ start: 60, end: 120 }, 90) && !M.isNight({ start: 60, end: 120 }, 150))
assert.strictEqual(M.nightWindow("schedule", "21:00", "21:00", null), null)
assert.strictEqual(M.nightWindow("manual", "21:00", "07:00", null), null)
assert.deepStrictEqual(M.nightWindow("sun", "", "", winter), { start: winter.sunset, end: winter.sunrise })
assert.strictEqual(M.nightWindow("sun", "", "", { polar: "night" }), null)

const conf = M.hyprsunsetConfig(evening, 3950)
assert.ok(conf.startsWith(M.MARKER))
assert.ok(conf.indexOf("time = 07:00\n    identity = true") > 0)
assert.ok(conf.indexOf("time = 21:00\n    temperature = 4000") > conf.indexOf("07:00"))
assert.ok(M.hyprsunsetConfig(null, 4000).indexOf("temperature") < 0)

console.log("ok")
