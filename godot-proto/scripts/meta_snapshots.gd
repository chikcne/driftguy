class_name MetaSnapshots
extends RefCounted

# Stores snapshots of meta progression (Profile + PlayerStats career totals)
# as separate .cfg files under user://meta_snapshots/, so developers can save
# and switch between different stages of play from the Dev Menu.

const DEFAULT_DIR := "user://meta_snapshots"
const FILE_EXT := ".cfg"
const META_SECTION := "snapshot"
const PROFILE_SECTION := Profile.SECTION
const STATS_SECTION := "all_time"
const MAX_SLUG_LENGTH := 48

# Override in tests/tools to isolate snapshot files from the player's folder.
static var snapshots_dir := ""


static func resolve_dir() -> String:
	return Profile.resolve_path(snapshots_dir, DEFAULT_DIR)


static func default_snapshot_name(profile: Profile) -> String:
	var biome_name := RunUi.biome_title(profile.furthest_unlocked_biome())
	return "%s · Driver #%d (%d K)" % [biome_name, profile.driver_number(), profile.knowledge]


static func save_snapshot(display_name: String, profile: Profile, stats: PlayerStats, overwrite_id: String = "") -> Dictionary:
	var dir := resolve_dir()
	if dir.is_empty():
		return {"ok": false, "error": "Snapshot directory is disabled in headless tool mode."}
	if profile == null:
		return {"ok": false, "error": "No active profile to snapshot."}
	var mk_err := DirAccess.make_dir_recursive_absolute(dir)
	if mk_err != OK and not DirAccess.dir_exists_absolute(dir):
		return {"ok": false, "error": "Could not create snapshots folder (err %d)." % mk_err}

	var clean_name := display_name.strip_edges()
	var id := ""
	if not overwrite_id.is_empty():
		if not _is_valid_id(overwrite_id):
			return {"ok": false, "error": "Invalid snapshot id."}
		id = overwrite_id
		if clean_name.is_empty():
			var existing := _read_summary(dir.path_join(id + FILE_EXT), id)
			clean_name = str(existing.get("name", id))
	else:
		if clean_name.is_empty():
			clean_name = default_snapshot_name(profile)
		id = _unique_id(dir, _slugify(clean_name))

	var now_str := Time.get_datetime_string_from_system(false, true)
	var now_unix := int(Time.get_unix_time_from_system())

	var cfg := ConfigFile.new()
	cfg.set_value(META_SECTION, "version", 1)
	cfg.set_value(META_SECTION, "name", clean_name)
	cfg.set_value(META_SECTION, "saved_at", now_str)
	cfg.set_value(META_SECTION, "saved_unix", now_unix)
	profile.write_to_config(cfg, PROFILE_SECTION)
	if stats != null:
		stats.write_to_config(cfg, STATS_SECTION)

	var path := dir.path_join(id + FILE_EXT)
	Profile.write_config(cfg, path)
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "Failed to write snapshot file %s." % (id + FILE_EXT)}

	return {
		"ok": true,
		"id": id,
		"name": clean_name,
		"filename": id + FILE_EXT,
		"path": path,
		"saved_at": now_str,
	}


static func list_snapshots() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var dir := resolve_dir()
	if dir.is_empty() or not DirAccess.dir_exists_absolute(dir):
		return results
	var da := DirAccess.open(dir)
	if da == null:
		return results
	da.list_dir_begin()
	while true:
		var fname := da.get_next()
		if fname.is_empty():
			break
		if da.current_is_dir() or not fname.ends_with(FILE_EXT):
			continue
		var id := fname.trim_suffix(FILE_EXT)
		if not _is_valid_id(id):
			continue
		var summary := _read_summary(dir.path_join(fname), id)
		if not summary.is_empty():
			results.append(summary)
	da.list_dir_end()
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ua := int(a.get("saved_unix", 0))
		var ub := int(b.get("saved_unix", 0))
		if ua != ub:
			return ua > ub
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	return results


static func load_snapshot(id: String, profile: Profile, stats: PlayerStats) -> Dictionary:
	var dir := resolve_dir()
	if dir.is_empty() or not _is_valid_id(id):
		return {"ok": false, "error": "Invalid snapshot id."}
	if profile == null:
		return {"ok": false, "error": "No active profile to load into."}
	var path := dir.path_join(id + FILE_EXT)
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "Snapshot file not found: %s" % (id + FILE_EXT)}
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return {"ok": false, "error": "Could not parse snapshot file: %s" % (id + FILE_EXT)}

	profile.read_from_config(cfg, PROFILE_SECTION)
	profile.save_profile()
	if stats != null:
		stats.reset_all_time()
		if cfg.has_section(STATS_SECTION):
			stats.read_from_config(cfg, STATS_SECTION)
		stats.save_stats()
	RunState.clear_save()

	var display_name := str(cfg.get_value(META_SECTION, "name", id))
	return {
		"ok": true,
		"id": id,
		"name": display_name,
		"filename": id + FILE_EXT,
	}


static func delete_snapshot(id: String) -> Dictionary:
	var dir := resolve_dir()
	if dir.is_empty() or not _is_valid_id(id):
		return {"ok": false, "error": "Invalid snapshot id."}
	var path := dir.path_join(id + FILE_EXT)
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "Snapshot not found."}
	var err := DirAccess.remove_absolute(path)
	if err != OK:
		return {"ok": false, "error": "Failed to delete snapshot (err %d)." % err}
	return {"ok": true, "id": id, "filename": id + FILE_EXT}


static func _read_summary(path: String, id: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return {}
	var tmp := Profile.new()
	tmp.read_from_config(cfg, PROFILE_SECTION)
	return {
		"id": id,
		"filename": id + FILE_EXT,
		"path": path,
		"name": str(cfg.get_value(META_SECTION, "name", id)),
		"saved_at": str(cfg.get_value(META_SECTION, "saved_at", "")),
		"saved_unix": int(cfg.get_value(META_SECTION, "saved_unix", 0)),
		"knowledge": tmp.knowledge,
		"knowledge_tiers": tmp.total_knowledge_tiers(),
		"unlocked_count": tmp.unlocked_outposts.size(),
		"furthest_biome": tmp.furthest_unlocked_biome(),
		"runs_ended": tmp.runs_ended,
		"driver_number": tmp.driver_number(),
		"dialogue_keepers": tmp.dialogue.size(),
	}


static func _slugify(text: String) -> String:
	var lower := text.to_lower()
	var out := ""
	var last_sep := true
	for i in lower.length():
		var code := lower.unicode_at(i)
		var is_alnum := (code >= 97 and code <= 122) or (code >= 48 and code <= 57)
		if is_alnum:
			out += char(code)
			last_sep = false
		elif not last_sep:
			out += "_"
			last_sep = true
	out = out.strip_edges().trim_prefix("_").trim_suffix("_")
	if out.length() > MAX_SLUG_LENGTH:
		out = out.substr(0, MAX_SLUG_LENGTH).trim_suffix("_")
	return out if not out.is_empty() else "snapshot"


static func _unique_id(dir: String, base_slug: String) -> String:
	var candidate := base_slug
	var suffix := 2
	while FileAccess.file_exists(dir.path_join(candidate + FILE_EXT)):
		candidate = "%s_%d" % [base_slug, suffix]
		suffix += 1
	return candidate


static func _is_valid_id(id: String) -> bool:
	if id.is_empty() or id.length() > MAX_SLUG_LENGTH + 16:
		return false
	for i in id.length():
		var code := id.unicode_at(i)
		var ok := (code >= 97 and code <= 122) or (code >= 48 and code <= 57) or code == 95 or code == 45
		if not ok:
			return false
	return true
