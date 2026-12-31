extends Node
## Ads (Phase 18).
##  - interstitial: after every finished level and at most once every 5 minutes (checked when the player dies)
##  - rewarded: after every 5 deaths in a level the player must watch an ad to go on; if not, the level stays
##    locked until an ad has been watched (GameData.ad_lock_level)
## Real Google AdMob needs its plugin and YOUR ad ids (data/ads_config.json). Until then every ad is a clearly
## labelled TEST AD of a few seconds, so the whole flow can be played and tested. To go live, only
## _show_ad() has to call the plugin; everything else stays the same.

const UIKit = preload("res://scripts/ui/ui_kit.gd")

const CONFIG_PATH := "res://data/ads_config.json"

var enabled := true
var deaths_for_rewarded := 5
var interstitial_every := 300.0
var test_seconds := 5
var price_text := "250 BDT"
var test_purchase := true          # test builds only: the BUY button just switches the plan on. Set false for a release.
var _last_ad_ms := 0
var _busy := false


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    if FileAccess.file_exists(CONFIG_PATH):
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
        if parsed is Dictionary:
            var cfg: Dictionary = parsed
            enabled = bool(cfg.get("enabled", true))
            deaths_for_rewarded = maxi(1, int(cfg.get("deaths_for_rewarded", 5)))
            interstitial_every = maxf(30.0, float(cfg.get("interstitial_every_seconds", 300)))
            test_seconds = clampi(int(cfg.get("test_ad_seconds", 5)), 1, 30)
            price_text = str(cfg.get("price_text", "250 BDT"))
            test_purchase = bool(cfg.get("test_purchase", true))
    if DisplayServer.get_name() == "headless":
        enabled = false                      # build checks and smoke tests never wait for an ad
    _last_ad_ms = Time.get_ticks_msec()


## True when 5 minutes have passed since the last ad of any kind.
func interstitial_due() -> bool:
    return enabled and not GameData.premium and not _busy and float(Time.get_ticks_msec() - _last_ad_ms) / 1000.0 >= interstitial_every


## The "no ads" plan. A real purchase needs Google Play Billing (plugin + Play Console product "no_ads");
## until then it only works while test_purchase is true in data/ads_config.json. Returns true when the plan is on.
func buy_no_ads() -> bool:
    if test_purchase:
        GameData.set_premium(true)
    return GameData.premium


## A full-screen ad, then done.call().
func show_interstitial(done: Callable) -> void:
    if not enabled or _busy:
        done.call()
        return
    _show_ad(false, func(_ok: bool) -> void: done.call())


## Asks the player to watch an ad. done.call(true) after the ad, done.call(false) when the player says no.
func ask_rewarded(title: String, text: String, done: Callable) -> void:
    if not enabled or _busy:
        done.call(true)
        return
    _busy = true
    var layer := _new_layer()
    var host := _host(layer)
    var d: Dictionary = UIKit.make_modal(host, title, 760.0, Loc.t("NOT NOW"), func() -> void:
        layer.queue_free()
        _busy = false
        done.call(false)
    )
    var c: VBoxContainer = d["content"]
    c.add_child(UIKit.label(text, 28, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
    var watch := UIKit.button(Loc.t("WATCH AD"), "PrimaryButton", Vector2(0, 80), 32)
    watch.pressed.connect(func() -> void:
        layer.queue_free()
        _busy = false
        _show_ad(true, done)
    )
    c.add_child(watch)


## The place where a real ad SDK is called. The test version shows a short labelled panel.
func _show_ad(rewarded: bool, done: Callable) -> void:
    _busy = true
    var paused_before := get_tree().paused
    get_tree().paused = true
    var layer := _new_layer()
    var host := _host(layer)
    var d: Dictionary = UIKit.make_modal(host, Loc.t("TEST AD"), 760.0, "", func() -> void: pass)
    var box: Node = (d["root"] as Control).get_child(1).get_child(0).get_child(0)     # centre > panel > column
    (box.get_child(box.get_child_count() - 1) as Control).visible = false              # no close button: the ad must end
    var c: VBoxContainer = d["content"]
    var info := UIKit.label(Loc.t("A real ad will play here."), 28, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    c.add_child(info)
    var count := UIKit.label("", 52, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
    c.add_child(count)
    var go := UIKit.button(Loc.t("CONTINUE"), "PrimaryButton", Vector2(0, 80), 32)
    go.visible = false
    c.add_child(go)
    var finish := func() -> void:
        layer.queue_free()
        get_tree().paused = paused_before
        _busy = false
        _last_ad_ms = Time.get_ticks_msec()
        done.call(true)
    go.pressed.connect(finish)
    var left := [test_seconds]
    count.text = str(left[0])
    var tick := Timer.new()
    tick.wait_time = 1.0
    tick.process_mode = Node.PROCESS_MODE_ALWAYS
    layer.add_child(tick)
    tick.timeout.connect(func() -> void:
        left[0] -= 1
        if left[0] <= 0:
            tick.stop()
            count.text = ""
            go.visible = true
        else:
            count.text = str(left[0])
    )
    tick.start()


func _new_layer() -> CanvasLayer:
    var layer := CanvasLayer.new()
    layer.layer = 100
    layer.process_mode = Node.PROCESS_MODE_ALWAYS
    get_tree().root.add_child(layer)
    return layer


func _host(layer: CanvasLayer) -> Control:
    var host := Control.new()
    host.theme = UIKit.get_theme()
    host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    host.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(host)
    return host
