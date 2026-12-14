extends RefCounted
## Phase 14: the library of sections the Endless mode is built from.
## Data: res://data/endless_chunks.json (made by tools/make_endless_chunks.py and checked by
## tools/validate_modes.py: every section can be beaten and starts and ends on safe floor).

const DATA_PATH := "res://data/endless_chunks.json"
const MAX_TIER := 5

static var _chunks: Array = []
static var _start: Dictionary = {}
static var _rest: Dictionary = {}
static var _loaded: bool = false


static func _load() -> void:
    if _loaded:
        return
    _loaded = true
    _chunks = []
    var parsed: Variant = null
    if FileAccess.file_exists(DATA_PATH):
        parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
    if parsed is Dictionary:
        var d: Dictionary = parsed
        var list: Variant = d.get("chunks", [])
        if list is Array:
            for c in list:
                if _valid(c):
                    _chunks.append(c)
        var s: Variant = d.get("start", null)
        if _valid(s):
            _start = s
        var r: Variant = d.get("rest", null)
        if _valid(r):
            _rest = r
    else:
        push_warning("EndlessChunks: %s is missing or invalid, using a flat fallback course" % DATA_PATH)
    if _start.is_empty():
        _start = _flat("start", 900.0)
    if _rest.is_empty():
        _rest = _flat("rest", 720.0)
        _rest["checkpoint"] = [360.0, 600.0]
    if _chunks.is_empty():
        _chunks.append(_flat("flat", 1000.0))


static func _valid(c: Variant) -> bool:
    if not (c is Dictionary):
        return false
    var d: Dictionary = c
    return d.has("id") and d.has("width") and d.get("blocks", null) is Array and float(d["width"]) >= 400.0


static func _flat(id: String, width: float) -> Dictionary:
    return {"id": id, "family": id, "tier": 0, "width": width, "blocks": [[0.0, 600.0, width, 500.0]],
            "spikes": [], "traps": [], "enemies": [], "signs": []}


static func start_chunk() -> Dictionary:
    _load()
    return _start


static func rest_chunk() -> Dictionary:
    _load()
    return _rest


static func count() -> int:
    _load()
    return _chunks.size()


static func all() -> Array:
    _load()
    return _chunks


## The hardest tier that may appear after `challenges` sections: one more tier every `ramp` sections.
@warning_ignore("integer_division")
static func tier_cap(challenges: int, ramp: int) -> int:
    return clampi(1 + challenges / maxi(ramp, 1), 1, MAX_TIER)


## Picks the next section. Sections of the newest tier are three times as likely, the same
## family never comes twice in a row and never the same section twice within `recent`.
static func pick(rng: RandomNumberGenerator, cap: int, recent: Array) -> Dictionary:
    _load()
    var pool: Array = []
    var weights: Array = []
    var total := 0.0
    for pass_index in 2:
        for c in _chunks:
            var d: Dictionary = c
            var tier := int(d.get("tier", 1))
            if tier > cap:
                continue
            if pass_index == 0 and (recent.has(str(d.get("id", ""))) or recent.has("family:" + str(d.get("family", "")))):
                continue
            var w := 3.0 if tier == cap else 1.0
            pool.append(d)
            weights.append(w)
            total += w
        if not pool.is_empty():
            break
    if pool.is_empty():
        return _chunks[0]
    var roll := rng.randf() * total
    for i in pool.size():
        roll -= float(weights[i])
        if roll <= 0.0:
            return pool[i]
    return pool[pool.size() - 1]
