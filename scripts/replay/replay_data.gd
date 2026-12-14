extends RefCounted
## One recorded run (Phase 15.1). The player is sampled 30 times a second; every sample keeps the
## position (whole pixels), the animation, the facing and whether gravity was reversed.
## Playback interpolates between two samples, so a ghost moves smoothly at any frame rate.
##
## Reading and writing files is done by replay_store.gd. This class only holds the data.

const SAMPLE_DT := 1.0 / 30.0
const MAX_SAMPLES := 18000          # 10 minutes of play; a longer run stops recording
const MIN_SAMPLES := 4              # shorter runs are not worth keeping
const COORD_LIMIT := 16000          # positions are kept in 16 bits (offset by 16384 in the file)

# animation codes (stored in 4 bits)
const A_IDLE := 0
const A_RUN := 1
const A_JUMP := 2
const A_FALL := 3
const A_WALL := 4
const A_DASH := 5
const A_LAND := 6
const A_DEAD := 7
const ANIM_NAMES := ["idle", "run", "jump", "fall", "wall", "dash", "land", "death"]

const RESULT_FINISHED := 0          # the run reached the exit
const RESULT_DIED := 1              # the run ended with a death

const FLAG_LEFT := 16               # bit 4: facing left
const FLAG_FLIPPED := 32            # bit 5: gravity reversed

# header (also written to the file)
var level := 0
var fingerprint := 0                # hash of the level file; a changed level makes old runs useless
var result := RESULT_DIED
var cause := ""                     # what killed the player (RESULT_DIED)
var duration := 0.0                 # length of the recording in seconds
var time := 0.0                     # official level time (RESULT_FINISHED), same clock as the best time
var deaths := 0                     # deaths before this run (RESULT_FINISHED)
var created := 0                    # unix time
var character := ""
var skin := ""

# samples
var xs := PackedInt32Array()
var ys := PackedInt32Array()
var flags := PackedByteArray()


func count() -> int:
    return xs.size()


func is_valid() -> bool:
    return xs.size() >= MIN_SAMPLES and xs.size() == ys.size() and xs.size() == flags.size()


func is_full() -> bool:
    return xs.size() >= MAX_SAMPLES


## Length of the recorded movement in seconds.
func end_time() -> float:
    return maxf(0.0, float(xs.size() - 1) * SAMPLE_DT)


func add_sample(pos: Vector2, anim: int, facing: int, flipped: bool) -> void:
    if is_full():
        return
    var f := clampi(anim, 0, 15)
    if facing < 0:
        f |= FLAG_LEFT
    if flipped:
        f |= FLAG_FLIPPED
    xs.append(clampi(roundi(pos.x), -COORD_LIMIT, COORD_LIMIT))
    ys.append(clampi(roundi(pos.y), -COORD_LIMIT, COORD_LIMIT))
    flags.append(f)


## Position, animation, facing and gravity at time t (seconds from the start of the run).
## Before the start the first sample is returned, after the end the last one.
func pose_at(t: float) -> Dictionary:
    var n := xs.size()
    if n == 0:
        return {"pos": Vector2(0.0, 0.0), "anim": A_IDLE, "facing": 1, "flipped": false}
    var f := clampf(t / SAMPLE_DT, 0.0, float(n - 1))
    var i := mini(int(f), n - 1)
    var j := mini(i + 1, n - 1)
    var k := f - float(i)
    var a := Vector2(float(xs[i]), float(ys[i]))
    var b := Vector2(float(xs[j]), float(ys[j]))
    var fl: int = flags[i]
    # a jump of more than 300 px between two samples is a teleport: do not slide through the level
    var pos := a if a.distance_to(b) > 300.0 else a.lerp(b, k)
    return {
        "pos": pos,
        "anim": fl & 15,
        "facing": -1 if (fl & FLAG_LEFT) != 0 else 1,
        "flipped": (fl & FLAG_FLIPPED) != 0,
    }


## Last recorded position (where the run ended).
func end_position() -> Vector2:
    if xs.is_empty():
        return Vector2.ZERO
    var i := xs.size() - 1
    return Vector2(float(xs[i]), float(ys[i]))


func checksum() -> int:
    var sum := 17
    for i in xs.size():
        sum = (sum * 31 + xs[i] + ys[i] * 7 + int(flags[i])) & 0x7FFFFFFF
    return sum


## True when both objects are the same recorded run (used to avoid drawing a ghost twice).
func same_run_as(other) -> bool:
    if other == null:
        return false
    return created == other.created and xs.size() == other.xs.size() and absf(duration - other.duration) < 0.01
