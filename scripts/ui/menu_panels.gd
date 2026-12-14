extends RefCounted
## Settings, Statistics and Backup screens of the main menu (Phase 12).
## `menu` is the main menu node. It provides _open_modal(title, width, close_text, max_height)
## and _wrapped(text, size, color). Every text here is a key of data/lang/bn.json.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ReplayPanel = preload("res://scripts/replay/replay_panel.gd")

## Set before the menu scene is reloaded (language, colour mode): the menu then opens Settings again.
static var reopen_settings := false
static var _load_notice_shown := false


# ------------------------------------------------------------------ small builders
static func _heading(text: String) -> Label:
    var l := UIKit.label(text, 18, UIKit.C_GOLD)
    l.custom_minimum_size = Vector2(0, 30)
    l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
    return l


static func _toggle_row(parent: Control, text: String, value: bool, on_change: Callable, size: int = 24) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 14)
    var l := UIKit.label(text, size)
    l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    row.add_child(l)
    var t := UIKit.button("ON" if value else "OFF", "ToggleButton", Vector2(130, 56), 22)
    t.toggle_mode = true
    t.button_pressed = value
    t.toggled.connect(func(is_on: bool) -> void:
        t.text = "ON" if is_on else "OFF"
        on_change.call(is_on)
    )
    row.add_child(t)
    parent.add_child(row)


## Row of buttons where exactly one is selected. on_pick(index) runs when one is tapped.
static func _segment_row(parent: Control, labels: Array, current: int, on_pick: Callable) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    var buttons: Array = []
    for i in labels.size():
        var b := UIKit.button(str(labels[i]), "PrimaryButton" if i == current else "", Vector2(0, 58), 24)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        buttons.append(b)
        row.add_child(b)
    for i in buttons.size():
        (buttons[i] as Button).pressed.connect(func() -> void:
            for j in buttons.size():
                (buttons[j] as Button).theme_type_variation = "PrimaryButton" if j == i else ""
            on_pick.call(i)
        )
    parent.add_child(row)


## A button that needs a second tap within 3 seconds (for things that cannot be undone easily).
## on_arm (optional) runs on the first tap and returns false to stop (for example a bad code).
static func arm_button(btn: Button, idle_text: String, on_confirm: Callable, on_arm: Callable = Callable()) -> void:
    var state: Array = [false]
    btn.pressed.connect(func() -> void:
        if not state[0]:
            if on_arm.is_valid() and not bool(on_arm.call()):
                return
            state[0] = true
            btn.text = "TAP AGAIN TO CONFIRM"
            btn.get_tree().create_timer(3.0).timeout.connect(func() -> void:
                state[0] = false
                if is_instance_valid(btn):
                    btn.text = idle_text
            )
        else:
            state[0] = false
            btn.text = idle_text
            on_confirm.call()
    )


static func _reload_menu(reopen: bool) -> void:
    reopen_settings = reopen
    UIKit.reset_theme()
    SceneManager.change_scene(SceneManager.MAIN_MENU)


# ------------------------------------------------------------------ settings
static func settings(menu) -> void:
    var c: VBoxContainer = menu._open_modal("SETTINGS", 820.0, "CLOSE", 440.0)
    c.add_theme_constant_override("separation", 8)

    c.add_child(_heading("AUDIO"))
    c.add_child(UIKit.volume_row("Music", GameData.music_volume, GameData.music_on,
            AudioManager.set_music_volume, _commit_music, _set_music, 56.0, 24))
    c.add_child(UIKit.volume_row("Sound", GameData.sfx_volume, GameData.sound_on,
            AudioManager.set_sfx_volume, _commit_sfx, _set_sound, 56.0, 24))
    _toggle_row(c, "Vibration", GameData.vibration_on, _set_vibration)

    c.add_child(_heading("LANGUAGE"))
    var codes: Array = Loc.LANGUAGES.keys()
    var names: Array = []
    for code in codes:
        names.append(str(Loc.LANGUAGES[code]))
    _segment_row(c, names, codes.find(GameData.language), func(i: int) -> void:
        _set_language(str(codes[i]))
    )

    c.add_child(_heading("GRAPHICS"))
    _segment_row(c, ["LOW", "MEDIUM", "HIGH"], GameData.quality, _set_quality)
    c.add_child(menu._wrapped("LOW is best for old phones. MEDIUM adds scenery and weather. HIGH adds lights and shadows. Applies from the next level.", 18, UIKit.C_MUTED))
    if not GameData.is_phone():
        _toggle_row(c, "Fullscreen", GameData.fullscreen, _set_fullscreen)

    c.add_child(_heading("ACCESSIBILITY"))
    _toggle_row(c, "Reduce screen shake", GameData.reduce_shake, _set_reduce_shake)
    _toggle_row(c, "Reduce screen flashes", GameData.reduce_flash, _set_reduce_flash)
    _toggle_row(c, "Colour-friendly mode (orange = danger, blue = good)", GameData.color_friendly, _set_color_friendly)

    c.add_child(_heading("GHOSTS AND REPLAYS"))
    _segment_row(c, GameData.GHOST_NAMES, GameData.ghost_mode, _set_ghost_mode)
    c.add_child(menu._wrapped("A ghost replays your best run or your last attempt next to you. Applies from the next level.", 18, UIKit.C_MUTED))
    _toggle_row(c, "Show skulls where you died", GameData.death_marks, _set_death_marks)
    _toggle_row(c, "Show time difference to your best run", GameData.live_compare, _set_live_compare)
    var replays_btn := UIKit.button("REPLAYS AND RECORDS", "", Vector2(0, 60), 24)
    replays_btn.pressed.connect(func() -> void: replays_screen(menu))
    c.add_child(replays_btn)

    c.add_child(_heading("CONTROLS AND HELP"))
    var customize := UIKit.button("CUSTOMIZE CONTROLS", "", Vector2(0, 60), 24)
    customize.pressed.connect(_customize_controls)
    c.add_child(customize)
    var tutorial := UIKit.button("PLAY TUTORIAL", "", Vector2(0, 60), 24)
    tutorial.pressed.connect(func() -> void: SceneManager.change_scene(SceneManager.TUTORIAL))
    c.add_child(tutorial)

    c.add_child(_heading("SAVED DATA"))
    var backup_btn := UIKit.button("BACKUP AND RESTORE", "", Vector2(0, 60), 24)
    backup_btn.pressed.connect(func() -> void: backup(menu))
    c.add_child(backup_btn)
    var reset := UIKit.button("RESET PROGRESS", "DangerButton", Vector2(0, 60), 24)
    arm_button(reset, "RESET PROGRESS", func() -> void:
        GameData.reset_progress()
        _reload_menu(false)
    )
    c.add_child(reset)


static func _commit_music() -> void:
    GameData.save_data()


static func _commit_sfx() -> void:
    GameData.save_data()
    AudioManager.preview_sfx()


static func _set_music(v: bool) -> void:
    GameData.music_on = v
    GameData.save_data()
    AudioManager.apply_settings()


static func _set_sound(v: bool) -> void:
    GameData.sound_on = v
    GameData.save_data()
    AudioManager.apply_settings()


static func _set_vibration(v: bool) -> void:
    GameData.vibration_on = v
    GameData.save_data()


static func _set_language(code: String) -> void:
    if code == GameData.language:
        return
    Loc.apply(code)
    GameData.save_data()
    _reload_menu(true)          # the screens are built again in the new language


static func _set_quality(index: int) -> void:
    GameData.quality = clampi(index, GameData.QUALITY_LOW, GameData.QUALITY_HIGH)
    GameData.save_data()


static func _set_fullscreen(v: bool) -> void:
    GameData.fullscreen = v
    GameData.apply_display()
    GameData.save_data()


static func _set_reduce_shake(v: bool) -> void:
    GameData.reduce_shake = v
    GameData.save_data()


static func _set_reduce_flash(v: bool) -> void:
    GameData.reduce_flash = v
    GameData.save_data()


static func _set_color_friendly(v: bool) -> void:
    GameData.color_friendly = v
    GameData.save_data()
    _reload_menu(true)          # buttons get their new colours


static func _set_ghost_mode(index: int) -> void:
    GameData.ghost_mode = clampi(index, GameData.GHOST_OFF, GameData.GHOST_BOTH)
    GameData.save_data()


static func _set_death_marks(v: bool) -> void:
    GameData.death_marks = v
    GameData.save_data()


static func _set_live_compare(v: bool) -> void:
    GameData.live_compare = v
    GameData.save_data()


## Phase 15: list of saved runs (best run and last attempt of every level).
static func replays_screen(menu) -> void:
    var c: VBoxContainer = menu._open_modal("REPLAYS AND RECORDS", 900.0, "CLOSE", 440.0)
    ReplayPanel.fill(c, SceneManager.MAIN_MENU)


static func _customize_controls() -> void:
    GameData.controls_return_scene = SceneManager.MAIN_MENU
    SceneManager.change_scene(SceneManager.CONTROLS_EDITOR)


# ------------------------------------------------------------------ statistics
static func statistics(menu) -> void:
    var c: VBoxContainer = menu._open_modal("STATISTICS", 880.0, "CLOSE", 440.0)
    c.add_theme_constant_override("separation", 10)

    var fastest := GameData.fastest_level()
    var fastest_text := "-"
    if not fastest.is_empty():
        fastest_text = "%s  %s" % [Loc.t("Level %d") % int(fastest[0]), GameData.format_time(float(fastest[1]))]
    var world_name := str(GameData.get_world(GameData.current_world).get("name", "-"))
    var last_text := "-"
    if GameData.last_level > 0:
        last_text = Loc.t("Level %d") % GameData.last_level

    var grid := GridContainer.new()
    grid.columns = 3
    grid.add_theme_constant_override("h_separation", 10)
    grid.add_theme_constant_override("v_separation", 10)
    grid.add_child(UIKit.stat_tile("Play Time", GameData.format_duration(GameData.play_seconds)))
    grid.add_child(UIKit.stat_tile("Completed Levels", "%d / %d" % [GameData.completed_levels.size(), GameData.TOTAL_LEVELS]))
    grid.add_child(UIKit.stat_tile("Total Deaths", str(GameData.total_deaths)))
    grid.add_child(UIKit.stat_tile("Jumps", str(GameData.jump_count)))
    grid.add_child(UIKit.stat_tile("Dashes", str(GameData.dash_count)))
    grid.add_child(UIKit.stat_tile("Trap Escapes", str(GameData.trap_escapes)))
    grid.add_child(UIKit.stat_tile("Best Streak", str(GameData.best_streak)))
    grid.add_child(UIKit.stat_tile("Current Streak", str(GameData.current_streak)))
    grid.add_child(UIKit.stat_tile("Flawless Levels", str(GameData.flawless_levels)))
    grid.add_child(UIKit.stat_tile("Fastest Level", fastest_text, 24))
    grid.add_child(UIKit.stat_tile("Stars Found", str(GameData.secrets_found.size())))
    grid.add_child(UIKit.stat_tile("Coins", str(GameData.coins)))
    grid.add_child(UIKit.stat_tile("XP", str(GameData.xp)))
    var rewards: Node = menu.get_node_or_null("/root/Phase13")
    if rewards != null:
        var lv: int = int(rewards.call("level_for_xp", GameData.xp))
        grid.add_child(UIKit.stat_tile("Player Level", "%d  %s" % [lv, Loc.t(str(rewards.call("rank_title", lv)))], 24))
        grid.add_child(UIKit.stat_tile("Achievements", "%d / %d" % [int(rewards.call("unlocked_count")), (rewards.call("achievements") as Array).size()]))
    grid.add_child(UIKit.stat_tile("Current World", world_name, 24))
    grid.add_child(UIKit.stat_tile("Last Played", last_text))
    var records: Variant = load("res://scripts/modes/mode_records.gd") if ResourceLoader.exists("res://scripts/modes/mode_records.gd") else null
    if records != null:                                      # Phase 14: game mode records
        var endless: Dictionary = records.endless_stats()
        var rush: Dictionary = records.boss_rush_stats()
        grid.add_child(UIKit.stat_tile("Endless Best", "%d m" % int(endless.get("best_distance", 0))))
        grid.add_child(UIKit.stat_tile("Boss Rush Best", "%d / 5" % int(rush.get("best_cleared", 0))))
        grid.add_child(UIKit.stat_tile("Speedruns", str(int(records.speedrun_level_count()) + int(records.speedrun_world_count()))))
    c.add_child(grid)
    c.add_child(menu._wrapped("Best streak = most levels in a row finished without dying.", 18, UIKit.C_MUTED))

    c.add_child(_heading("WORLD PROGRESS"))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    for w in GameData.worlds:
        var id := int((w as Dictionary)["id"])
        row.add_child(UIKit.stat_tile(Loc.t("World %d") % id, "%d / %d" % [GameData.completed_in_world(id), GameData.LEVELS_PER_WORLD], 26))
    c.add_child(row)

    c.add_child(_heading("BEST TIMES"))
    var times := GridContainer.new()
    times.columns = 4
    times.add_theme_constant_override("h_separation", 8)
    times.add_theme_constant_override("v_separation", 8)
    var any := false
    for n in GameData.completed_levels:
        var secs := GameData.get_best_time(int(n))
        if secs > 0.0:
            any = true
            times.add_child(UIKit.stat_tile(Loc.t("Level %d") % int(n), GameData.format_time(secs), 24))
    if any:
        c.add_child(times)
    else:
        c.add_child(menu._wrapped("Finish a level to set your first best time.", 20, UIKit.C_MUTED))

    var replays_btn := UIKit.button("REPLAYS AND RECORDS", "", Vector2(0, 60), 24)
    replays_btn.pressed.connect(func() -> void: replays_screen(menu))
    c.add_child(replays_btn)


# ------------------------------------------------------------------ backup + restore
static func _local_info_text() -> String:
    var info := GameData.local_backup_info()
    if info.is_empty():
        return Loc.t("There is no backup on this phone yet.")
    return Loc.t("Backup from %s:  %d levels, %d coins, %s played") % [
        GameData.format_unix(int(info["saved_unix"])), int(info["levels"]), int(info["coins"]),
        GameData.format_duration(float(info["play_seconds"]))]


static func backup(menu) -> void:
    var c: VBoxContainer = menu._open_modal("BACKUP AND RESTORE", 820.0, "CLOSE", 440.0)
    c.add_child(menu._wrapped("Your progress is saved on this phone automatically. A backup lets you undo a mistake or move your progress to a new phone.", 20, UIKit.C_MUTED))
    var status: Label = menu._wrapped("", 22, UIKit.C_GOLD)
    c.add_child(status)

    c.add_child(_heading("ON THIS PHONE"))
    var info_label: Label = menu._wrapped(_local_info_text(), 20, UIKit.C_TEXT)
    c.add_child(info_label)
    var save_btn := UIKit.button("SAVE BACKUP NOW", "", Vector2(0, 60), 24)
    save_btn.pressed.connect(func() -> void:
        if GameData.create_local_backup():
            info_label.text = _local_info_text()
            status.text = Loc.t("Backup saved.")
        else:
            status.text = Loc.t("Could not write the backup.")
    )
    c.add_child(save_btn)
    var restore_btn := UIKit.button("RESTORE THIS PHONE BACKUP", "", Vector2(0, 60), 24)
    var do_restore_local := func() -> void:
        if GameData.restore_local_backup():
            _reload_menu(false)
        else:
            status.text = Loc.t("There is no backup on this phone yet.")
    var check_local := func() -> bool:
        if GameData.local_backup_info().is_empty():
            status.text = Loc.t("There is no backup on this phone yet.")
            return false
        status.text = Loc.t("Tap again to replace your progress with this backup.")
        return true
    arm_button(restore_btn, "RESTORE THIS PHONE BACKUP", do_restore_local, check_local)
    c.add_child(restore_btn)

    c.add_child(_heading("MOVE TO ANOTHER PHONE"))
    c.add_child(menu._wrapped("Copy the backup code, keep it somewhere safe (notes, e-mail, chat). On the new phone, copy the code again and restore it here.", 20, UIKit.C_MUTED))
    var copy_btn := UIKit.button("COPY BACKUP CODE", "", Vector2(0, 60), 24)
    copy_btn.pressed.connect(func() -> void:
        DisplayServer.clipboard_set(GameData.make_backup_code())
        status.text = Loc.t("Backup code copied. Paste it somewhere safe.")
    )
    c.add_child(copy_btn)
    var code_btn := UIKit.button("RESTORE FROM COPIED CODE", "", Vector2(0, 60), 24)
    var do_restore_code := func() -> void:
        var done: Dictionary = GameData.restore_from_code(DisplayServer.clipboard_get(), true)
        if bool(done["ok"]):
            _reload_menu(false)
        else:
            status.text = Loc.t(str(done["error"]))
    var check_code := func() -> bool:
        var check: Dictionary = GameData.restore_from_code(DisplayServer.clipboard_get(), false)
        if not bool(check["ok"]):
            status.text = Loc.t(str(check["error"]))
            return false
        var inf: Dictionary = check["info"]
        status.text = Loc.t("Code found: %d levels, %d coins. Tap again to replace your progress.") % [int(inf["levels"]), int(inf["coins"])]
        return true
    arm_button(code_btn, "RESTORE FROM COPIED CODE", do_restore_code, check_code)
    c.add_child(code_btn)

    var safety := GameData.safety_backup_info()
    if not safety.is_empty():
        c.add_child(_heading("UNDO"))
        c.add_child(menu._wrapped(Loc.t("Safety copy from %s:  %d levels, %d coins. It is made automatically before a reset or a restore.") % [
            GameData.format_unix(int(safety["saved_unix"])), int(safety["levels"]), int(safety["coins"])], 20, UIKit.C_MUTED))
        var undo_btn := UIKit.button("RESTORE SAFETY COPY", "", Vector2(0, 60), 24)
        arm_button(undo_btn, "RESTORE SAFETY COPY", func() -> void:
            if GameData.restore_safety_backup():
                _reload_menu(false)
        )
        c.add_child(undo_btn)


# ------------------------------------------------------------------ first run + load notice
## Shown when Play is pressed for the very first time.
static func tutorial_prompt(menu) -> void:
    var c: VBoxContainer = menu._open_modal("NEW HERE?", 740.0, "CLOSE")
    c.add_child(menu._wrapped("A short practice course teaches running, jumping, double jump, wall jump and dash. It takes about two minutes.", 24, UIKit.C_TEXT))
    var yes := UIKit.button("PLAY TUTORIAL", "PrimaryButton", Vector2(0, 68), 26)
    yes.pressed.connect(func() -> void: SceneManager.change_scene(SceneManager.TUTORIAL))
    c.add_child(yes)
    var skip := UIKit.button("SKIP, START THE GAME", "", Vector2(0, 64), 24)
    skip.pressed.connect(func() -> void:
        GameData.tutorial_done = true
        GameData.save_data()
        SceneManager.play_level(GameData.highest_unlocked_level())
    )
    c.add_child(skip)


## Tells the player once per launch if the save had to be repaired.
static func show_load_notice(menu) -> void:
    if _load_notice_shown:
        return
    _load_notice_shown = true
    if GameData.load_status == "restored":
        var c: VBoxContainer = menu._open_modal("SAVE REPAIRED", 740.0, "OK")
        c.add_child(menu._wrapped("Your save file was damaged. It was restored from the last good copy, so you may have lost your most recent progress.", 22, UIKit.C_TEXT))
    elif GameData.load_status == "damaged":
        var c2: VBoxContainer = menu._open_modal("SAVE DAMAGED", 740.0, "OK")
        c2.add_child(menu._wrapped("Your save file was damaged and could not be repaired, so a new game was started. If you made a backup, you can restore it in Settings.", 22, UIKit.C_TEXT))
