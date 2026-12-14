extends Node
## Sound manager (Phase 11). Autoload "AudioManager".
##
## Buses (created in code, no .tres needed):  Master <- MusicFX <- Music,  Master <- SFX.
##   - Music / SFX have their own volume (settings sliders) and their own ON/OFF switch.
##   - MusicFX carries the pause "muffle" filter and the short volume dips ("ducking").
## Music: two players cross-fade, so changing track never cuts hard. Playing the track that is
## already playing does nothing (restarting a level keeps the music going).
## Sound effects: a fixed pool of voices, a per-sound minimum gap (no machine-gun spam), a small
## random pitch change (steps and jumps do not sound identical) and a per-sound loudness table.
## Names are the file names in assets/audio/sfx/ without ".wav". Unknown names are ignored with
## one warning, so check with:  python3 tools/validate_audio.py

const MUSIC_MENU := "res://assets/audio/menu_music.wav"
const SFX_CLICK := "res://assets/audio/click.wav"
const SFX_DIR := "res://assets/audio/sfx/"

const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
const BUS_FX := "MusicFX"

const SFX_VOICES := 12
const MUSIC_FADE := 0.8
const MUSIC_BASE_DB := -13.0
const SFX_BASE_DB := -8.0
const SILENT_DB := -60.0
const MUFFLE_DB := -4.0
const MUFFLE_CUTOFF_HZ := 1100.0

## Per-sound mix: "db" = gain on top of SFX_BASE_DB, "gap" = minimum seconds between two plays,
## "pitch" = random pitch spread (0.05 = plus or minus 5 percent).
const MIX := {
    "click": {"db": 0.0, "gap": 0.02, "pitch": 0.0},
    "ui_tick": {"db": -4.0, "gap": 0.03, "pitch": 0.0},
    "jump": {"db": -3.0, "gap": 0.06, "pitch": 0.05},
    "double_jump": {"db": -3.0, "gap": 0.08, "pitch": 0.04},
    "wall_jump": {"db": -3.0, "gap": 0.08, "pitch": 0.04},
    "land": {"db": -5.0, "gap": 0.08, "pitch": 0.08},
    "land_hard": {"db": -2.0, "gap": 0.12, "pitch": 0.05},
    "step": {"db": -9.0, "gap": 0.12, "pitch": 0.12},
    "dash": {"db": -4.0, "gap": 0.15, "pitch": 0.03},
    "splash": {"db": -3.0, "gap": 0.25, "pitch": 0.06},
    "respawn": {"db": -2.0, "gap": 0.2, "pitch": 0.0},
    "spike": {"db": 0.0, "gap": 0.05, "pitch": 0.05},
    "thud": {"db": 0.0, "gap": 0.06, "pitch": 0.06},
    "saw": {"db": -3.0, "gap": 0.15, "pitch": 0.03},
    "laser": {"db": -3.0, "gap": 0.1, "pitch": 0.03},
    "zap": {"db": -2.0, "gap": 0.1, "pitch": 0.05},
    "whoosh": {"db": -2.0, "gap": 0.1, "pitch": 0.05},
    "enemy_shot": {"db": -3.0, "gap": 0.1, "pitch": 0.05},
    "boss_intro": {"db": 0.0, "gap": 1.0, "pitch": 0.0},
    "boss_roar": {"db": 0.0, "gap": 0.5, "pitch": 0.0},
    "boss_hit": {"db": 0.0, "gap": 0.2, "pitch": 0.03},
    "boss_defeat": {"db": 1.0, "gap": 1.0, "pitch": 0.0},
    "victory": {"db": -2.0, "gap": 1.0, "pitch": 0.0},
    "level_complete": {"db": -2.0, "gap": 1.0, "pitch": 0.0},
}
const DEFAULT_MIX := {"db": 0.0, "gap": 0.03, "pitch": 0.0}

## Loaded at start, so the first jump or landing never stutters on a slow phone.
const PRELOAD := [
    "jump", "double_jump", "wall_jump", "land", "land_hard", "step", "dash", "spike", "thud",
    "death_bonk", "death_pop", "death_squeak", "death_boing", "death_wah", "death_fall",
    "respawn", "checkpoint", "ui_tick",
]

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active: AudioStreamPlayer
var _music_tween: Tween = null
var _duck_tween: Tween = null
var _wanted_music := ""
var _playing_path := ""
var _music_cache := {}

var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _sfx_cache := {}
var _warned := {}
var _last_play := {}
var _click_stream: AudioStream = null

var _duck_db := 0.0
var _muffled := false


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _setup_buses()
    _music_a = _make_music_player()
    _music_b = _make_music_player()
    _active = _music_a
    for i in SFX_VOICES:
        var v := AudioStreamPlayer.new()
        v.bus = BUS_SFX
        add_child(v)
        _voices.append(v)
    if ResourceLoader.exists(SFX_CLICK):
        _click_stream = load(SFX_CLICK) as AudioStream
    for sfx_name in PRELOAD:
        _get_sfx(str(sfx_name))
    apply_settings()


func _setup_buses() -> void:
    for bus_name in [BUS_FX, BUS_MUSIC, BUS_SFX]:
        if AudioServer.get_bus_index(bus_name) == -1:
            AudioServer.add_bus()
            AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
    AudioServer.set_bus_send(AudioServer.get_bus_index(BUS_FX), "Master")
    AudioServer.set_bus_send(AudioServer.get_bus_index(BUS_MUSIC), BUS_FX)
    AudioServer.set_bus_send(AudioServer.get_bus_index(BUS_SFX), "Master")
    var fx := AudioServer.get_bus_index(BUS_FX)
    if AudioServer.get_bus_effect_count(fx) == 0:
        var lowpass := AudioEffectLowPassFilter.new()
        lowpass.cutoff_hz = MUFFLE_CUTOFF_HZ
        AudioServer.add_bus_effect(fx, lowpass)
    AudioServer.set_bus_effect_enabled(fx, 0, false)


func _make_music_player() -> AudioStreamPlayer:
    var p := AudioStreamPlayer.new()
    p.bus = BUS_MUSIC
    p.volume_db = MUSIC_BASE_DB
    p.finished.connect(_on_music_finished.bind(p))
    add_child(p)
    return p


func _process(_delta: float) -> void:
    # The muffle only makes sense while the game is really paused. This also covers leaving
    # the pause menu through "quit" or "controls", which never call set_muffled(false).
    if _muffled and not get_tree().paused:
        set_muffled(false)


func _notification(what: int) -> void:
    match what:
        NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
            AudioServer.set_bus_mute(0, true)
        NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
            AudioServer.set_bus_mute(0, false)


# ------------------------------------------------------------------ settings and volume
func apply_settings() -> void:
    _apply_volumes()
    if not GameData.music_on:
        _kill_music_tween()
        _music_a.stop()
        _music_b.stop()
        _playing_path = ""
    elif _wanted_music != "" and _playing_path != _wanted_music:
        play_music(_wanted_music)


func set_music_volume(value: float) -> void:
    GameData.music_volume = clampf(value, 0.0, 1.0)
    _apply_volumes()


func set_sfx_volume(value: float) -> void:
    GameData.sfx_volume = clampf(value, 0.0, 1.0)
    _apply_volumes()


func _apply_volumes() -> void:
    _set_bus_linear(BUS_MUSIC, GameData.music_volume)
    _set_bus_linear(BUS_SFX, GameData.sfx_volume)


func _set_bus_linear(bus_name: String, linear: float) -> void:
    var idx := AudioServer.get_bus_index(bus_name)
    if idx == -1:
        return
    var silent := linear < 0.001
    AudioServer.set_bus_volume_db(idx, SILENT_DB if silent else linear_to_db(linear))
    AudioServer.set_bus_mute(idx, silent or (bus_name == BUS_SFX and not GameData.sound_on))


## Pause menu: the music gets duller and a little quieter. Cleared automatically on unpause.
func set_muffled(on: bool) -> void:
    _muffled = on
    AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(BUS_FX), 0, on)
    _update_fx_volume()


## Dips the music for a moment (victory jingle, boss defeat) and brings it back smoothly.
func duck_music(hold: float, depth_db: float = -12.0) -> void:
    if _duck_tween != null and _duck_tween.is_valid():
        _duck_tween.kill()
    _duck_tween = create_tween()
    _duck_tween.tween_method(_set_duck_db, _duck_db, depth_db, 0.12)
    _duck_tween.tween_interval(maxf(hold, 0.0))
    _duck_tween.tween_method(_set_duck_db, depth_db, 0.0, 0.9)


func _set_duck_db(value: float) -> void:
    _duck_db = value
    _update_fx_volume()


func _update_fx_volume() -> void:
    var idx := AudioServer.get_bus_index(BUS_FX)
    AudioServer.set_bus_volume_db(idx, _duck_db + (MUFFLE_DB if _muffled else 0.0))


# ------------------------------------------------------------------ music
func current_music() -> String:
    return _wanted_music


func play_music(path: String, fade: float = MUSIC_FADE) -> void:
    _wanted_music = path
    if path == "" or not GameData.music_on:
        return
    if _playing_path == path and _active.playing:
        return
    var stream := _load_music(path)
    if stream == null:
        return
    var outgoing := _active
    var incoming := _music_b if _active == _music_a else _music_a
    _kill_music_tween()
    incoming.stream = stream
    incoming.volume_db = SILENT_DB if fade > 0.0 else MUSIC_BASE_DB
    incoming.play()
    _active = incoming
    _playing_path = path
    if fade <= 0.0:
        outgoing.stop()
        return
    _music_tween = create_tween().set_parallel(true)
    _music_tween.tween_property(incoming, "volume_db", MUSIC_BASE_DB, fade)
    if outgoing.playing:
        _music_tween.tween_property(outgoing, "volume_db", SILENT_DB, fade)
    _music_tween.chain().tween_callback(_finish_crossfade.bind(outgoing))


func stop_music(fade: float = 0.6) -> void:
    _wanted_music = ""
    _playing_path = ""
    _kill_music_tween()
    if fade <= 0.0 or not (_music_a.playing or _music_b.playing):
        _music_a.stop()
        _music_b.stop()
        return
    _music_tween = create_tween().set_parallel(true)
    if _music_a.playing:
        _music_tween.tween_property(_music_a, "volume_db", SILENT_DB, fade)
    if _music_b.playing:
        _music_tween.tween_property(_music_b, "volume_db", SILENT_DB, fade)
    _music_tween.chain().tween_callback(_stop_both)


func _finish_crossfade(outgoing: AudioStreamPlayer) -> void:
    if outgoing != _active:
        outgoing.stop()


func _stop_both() -> void:
    _music_a.stop()
    _music_b.stop()


func _kill_music_tween() -> void:
    if _music_tween != null and _music_tween.is_valid():
        _music_tween.kill()
    _music_tween = null


func _load_music(path: String) -> AudioStream:
    var cached: AudioStream = _music_cache.get(path, null)
    if cached != null:
        return cached
    if not ResourceLoader.exists(path):
        push_warning("Music file not found: %s" % path)
        return null
    var stream := load(path) as AudioStream
    if stream == null:
        push_warning("Music file could not be loaded: %s" % path)
        return null
    _enable_loop(stream)
    _music_cache[path] = stream
    return stream


static func _enable_loop(stream: AudioStream) -> void:
    if stream is AudioStreamWAV:
        var wav := stream as AudioStreamWAV
        var frame_bytes := 1.0
        if wav.format != AudioStreamWAV.FORMAT_8_BITS:
            frame_bytes = 2.0
        if wav.stereo:
            frame_bytes *= 2.0
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin = 0
        wav.loop_end = int(wav.data.size() / frame_bytes)
    elif stream is AudioStreamOggVorbis:
        (stream as AudioStreamOggVorbis).loop = true
    elif stream is AudioStreamMP3:
        (stream as AudioStreamMP3).loop = true


func _on_music_finished(player: AudioStreamPlayer) -> void:
    # Only needed for a stream that could not loop by itself.
    if player == _active and GameData.music_on and _wanted_music != "":
        player.play()


# ------------------------------------------------------------------ sound effects
## UI tap: click sound (follows the Sound setting) and a short vibration (follows Vibration).
func feedback() -> void:
    if _click_stream != null and GameData.sound_on:
        _play("click", _click_stream, 0.0)
    if GameData.vibration_on:
        Input.vibrate_handheld(25)


## Plays assets/audio/sfx/<name>.wav. extra_db lowers or raises this one play (for example a
## sound that is far away from the player).
func play_sfx(sfx_name: String, extra_db: float = 0.0) -> void:
    if sfx_name == "" or not GameData.sound_on:
        return
    var stream := _get_sfx(sfx_name)
    if stream == null:
        return
    _play(sfx_name, stream, extra_db)


## Short "this was changed" sound for the settings sliders.
func preview_sfx() -> void:
    play_sfx("jump")


func _get_sfx(sfx_name: String) -> AudioStream:
    if _sfx_cache.has(sfx_name):
        return _sfx_cache[sfx_name] as AudioStream
    var path := SFX_DIR + sfx_name + ".wav"
    var stream: AudioStream = null
    if ResourceLoader.exists(path):
        stream = load(path) as AudioStream
    if stream == null and not _warned.has(sfx_name):
        _warned[sfx_name] = true
        push_warning("Sound effect not found: %s" % sfx_name)
    _sfx_cache[sfx_name] = stream
    return stream


func _play(sfx_name: String, stream: AudioStream, extra_db: float) -> void:
    var m: Dictionary = MIX.get(sfx_name, DEFAULT_MIX)
    var now := Time.get_ticks_msec()
    var gap_ms := int(float(m.get("gap", 0.03)) * 1000.0)
    if _last_play.has(sfx_name) and now - int(_last_play[sfx_name]) < gap_ms:
        return
    _last_play[sfx_name] = now
    var voice := _acquire_voice()
    voice.stream = stream
    voice.volume_db = SFX_BASE_DB + float(m.get("db", 0.0)) + extra_db
    var spread := float(m.get("pitch", 0.0))
    voice.pitch_scale = 1.0
    if spread > 0.0:
        voice.pitch_scale = 1.0 + (randf() * 2.0 - 1.0) * spread
    voice.play()


func _acquire_voice() -> AudioStreamPlayer:
    for v in _voices:
        if not v.playing:
            return v
    var stolen := _voices[_next_voice]
    _next_voice = (_next_voice + 1) % _voices.size()
    return stolen
