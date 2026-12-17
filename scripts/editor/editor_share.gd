extends RefCounted
## Phase 16.7: sharing a level. The code is the level file, compressed and written as text, so it can be
## sent in any chat app. Online sharing (a list of levels from other players) needs a server and comes with Phase 17.
##
## Code format:  TMLVL1:<size of the json in bytes>:<base64 of the deflated json>

const CustomLevels = preload("res://scripts/modes/custom_levels.gd")
const Model = preload("res://scripts/editor/editor_model.gd")
const Store = preload("res://scripts/editor/editor_store.gd")

const PREFIX := "TMLVL1:"
const MAX_JSON_BYTES := 450000
const MAX_CODE_CHARS := 700000


static func make_code(data: Dictionary) -> String:
    var clean := Model.export_data(data)
    var bytes := JSON.stringify(clean).to_utf8_buffer()
    var packed := bytes.compress(FileAccess.COMPRESSION_DEFLATE)
    return PREFIX + str(bytes.size()) + ":" + Marshalls.raw_to_base64(packed)


## {"error": String, "data": Dictionary}. error is "" when the code holds a level that can be played.
static func parse_code(code: String) -> Dictionary:
    var fail := {"error": "", "data": {}}
    var text := code.strip_edges().replace("\n", "").replace("\r", "").replace(" ", "").replace("\t", "")
    if text.length() > MAX_CODE_CHARS or not text.begins_with(PREFIX):
        fail["error"] = Loc.t("This is not a TRAP MASTER level code.")
        return fail
    var parts := text.substr(PREFIX.length()).split(":")
    if parts.size() != 2 or not str(parts[0]).is_valid_int():
        fail["error"] = Loc.t("This is not a TRAP MASTER level code.")
        return fail
    var size := int(parts[0])
    if size <= 0 or size > MAX_JSON_BYTES:
        fail["error"] = Loc.t("The code is damaged or incomplete.")
        return fail
    var packed := Marshalls.base64_to_raw(str(parts[1]))
    if packed.is_empty():
        fail["error"] = Loc.t("The code is damaged or incomplete.")
        return fail
    var raw := packed.decompress(size, FileAccess.COMPRESSION_DEFLATE)
    if raw.size() != size:
        fail["error"] = Loc.t("The code is damaged or incomplete.")
        return fail
    var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
    if not (parsed is Dictionary):
        fail["error"] = Loc.t("The code is damaged or incomplete.")
        return fail
    var norm: Variant = Model.normalize((parsed as Dictionary).duplicate(true))
    var data: Dictionary = Model.export_data(Model.ensure_shape(norm as Dictionary))
    var found := CustomLevels.problems(data)
    if not found.is_empty():
        fail["error"] = Loc.t("The level in this code cannot be played: %s") % str(found[0])
        return fail
    return {"error": "", "data": data}


## Puts the level of a code into the list of custom levels. {"error": String, "key": String, "name": String}
static func import_code(code: String) -> Dictionary:
    var parsed := parse_code(code)
    if str(parsed["error"]) != "":
        return {"error": str(parsed["error"]), "key": "", "name": ""}
    var data: Dictionary = parsed["data"]
    var stem := Store.new_stem(str(data.get("name", "level")))
    var err := CustomLevels.save_user_level(stem, data)
    if err != "":
        return {"error": err, "key": "", "name": ""}
    return {"error": "", "key": "user:" + stem, "name": str(data.get("name", ""))}
