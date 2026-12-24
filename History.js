.pragma library

// Advance the shared 30-slot history by exactly one observation cycle.
// Every wanted column gets an entry on every cycle, even when lmon could not
// answer (no_reply/no_sensor/blank). A null value is a gap in the chart: it
// keeps the time grid aligned instead of silently making old data look fresh.
function advance(prev, columns, wantedIds, limit) {
  prev = prev || ({})
  columns = columns || []
  limit = Math.max(1, Number(limit) || 30)
  var byId = ({})
  for (var i = 0; i < columns.length; i++) {
    var column = columns[i]
    if (!column) continue
    var columnId = String(column.id || "").toUpperCase()
    if (columnId) byId[columnId] = column
  }
  var seen = ({})
  var next = ({})
  for (var j = 0; j < wantedIds.length; j++) {
    var id = String(wantedIds[j] || "").toUpperCase()
    if (!id || seen[id]) continue
    seen[id] = true
    var samples = prev[id] ? prev[id].slice(0) : []
    var col = byId[id] || null
    var state = col ? String(col.state || "blank") : "blank"
    var value = col ? col.value : null
    var hasValue = col !== null
      && state !== "no_reply" && state !== "no_sensor" && state !== "blank"
      && value !== null && value !== undefined && isFinite(Number(value))
    samples.push(hasValue ? { v: Number(value), s: state } : { v: null, s: state })
    while (samples.length > limit) samples.shift()
    next[id] = samples
  }
  return next
}
