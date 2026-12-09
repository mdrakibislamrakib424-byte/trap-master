extends Node
## Music and UI feedback (click sound + vibration). Respects the saved settings.

const MUSIC_MENU := "res://assets/audio/menu_music.wav"
const SFX_CLICK := "res://assets/audio/click.wav"

var _music: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var _click_stream: AudioStream = null
var _wanted_music: String = ""


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _music = AudioStreamPlayer.new()
    _music.volume_db = -13.0
    _music.finished.connect(_on_music_finished)
    add_child(_music)
    _sfx = AudioStreamPlayer.new()
    _sfx.volume_db = -8.0
    add_child(_sfx)
    _click_stream = load(SFX_CLICK) as AudioStream


func play_music(path: String) -> void:
    _wanted_music = path
    if not GameData.music_on:
        return
    if _music.playing and _music.stream != null and _music.stream.resource_path == path:
        return
    var stream := load(path) as AudioStream
    if stream == null:
        push_warning("Music file could not be loaded: %s" % path)
        return
    if stream is AudioStreamWAV:
        var wav := stream as AudioStreamWAV
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin = 0
        wav.loop_end = int(wav.data.size() / 2.0)
    _music.stream = stream
    _music.play()


func stop_music() -> void:
    _wanted_music = ""
    _music.stop()


func apply_settings() -> void:
    if GameData.music_on:
        if _wanted_music != "" and not _music.playing:
            play_music(_wanted_music)
    else:
        _music.stop()


func feedback() -> void:
    if GameData.sound_on and _click_stream != null:
        _sfx.stream = _click_stream
        _sfx.play()
    if GameData.vibration_on:
        Input.vibrate_handheld(25)


func _on_music_finished() -> void:
    if GameData.music_on and _wanted_music != "":
        _music.play()
