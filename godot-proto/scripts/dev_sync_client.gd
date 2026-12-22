class_name DevSyncClient
extends Node

# Tailscale HTTPS sync client for pushing/pulling DevTuning + SmokeMixtures
# overrides directly to/from a dev machine running dev_sync_server.py.

signal sync_completed(action: String, ok: bool, message: String, data: Dictionary)

const CONFIG_PATH := "user://dev_sync.cfg"
const DEFAULT_URL := "https://justins-macbook-air.tailb5e525.ts.net/dev-sync"

var _http: HTTPRequest
var _url := DEFAULT_URL
var _busy := false
var _pending_action := ""


func _ready() -> void:
	_load_config()
	_http = HTTPRequest.new()
	_http.timeout = 12.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


func get_url() -> String:
	return _url


func set_url(raw_url: String) -> void:
	var cleaned := raw_url.strip_edges()
	while cleaned.ends_with("/"):
		cleaned = cleaned.left(cleaned.length() - 1)
	_url = cleaned if cleaned != "" else DEFAULT_URL
	_save_config()


func is_busy() -> bool:
	return _busy


func test_connection() -> void:
	if _busy:
		return
	_busy = true
	_pending_action = "test"
	var endpoint := _url + "/health"
	var err := _http.request(endpoint, ["Accept: application/json"], HTTPClient.METHOD_GET)
	if err != OK:
		_finish("test", false, "Request error: %s" % error_string(err), {})


func push_to_dev(include_smoke_mixes: bool = true) -> void:
	if _busy:
		return
	DevTuning.ensure_init()
	SmokeMixtures.ensure_init()
	_busy = true
	_pending_action = "push"
	var payload := {
		"device": "%s (%s)" % [OS.get_name(), OS.get_model_name()],
		"tuning": DevTuning.to_export_dict(true),
	}
	if include_smoke_mixes:
		payload["smoke_mixes"] = SmokeMixtures.export_overrides_dict()
	var body := JSON.stringify(payload)
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
	])
	var endpoint := _url + "/sync"
	var err := _http.request(endpoint, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		_finish("push", false, "Request error: %s" % error_string(err), {})


func pull_from_dev() -> void:
	if _busy:
		return
	_busy = true
	_pending_action = "pull"
	var endpoint := _url + "/state"
	var err := _http.request(endpoint, ["Accept: application/json"], HTTPClient.METHOD_GET)
	if err != OK:
		_finish("pull", false, "Request error: %s" % error_string(err), {})


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var action := _pending_action
	if result != HTTPRequest.RESULT_SUCCESS:
		_finish(action, false, "Network error (%d) — check Tailscale & server" % result, {})
		return
	var text := body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	var data: Dictionary = parsed if parsed is Dictionary else {}
	if response_code < 200 or response_code >= 300 or not bool(data.get("ok", false)):
		var err_msg := str(data.get("error", "HTTP %d" % response_code))
		_finish(action, false, err_msg, data)
		return
	match action:
		"test":
			var msg := "Connected to %s (%s @ %s)" % [
				str(data.get("repo", "dev")),
				str(data.get("branch", "?")),
				str(data.get("head", "?")),
			]
			_finish(action, true, msg, data)
		"push":
			var t_cnt := int(data.get("tuning_count", 0))
			var m_cnt := int(data.get("mixes_count", 0))
			var msg := "Exported %d params & %d mixes to %s @ %s" % [
				t_cnt, m_cnt, str(data.get("branch", "?")), str(data.get("head", "?")),
			]
			_finish(action, true, msg, data)
		"pull":
			var applied_t := 0
			var applied_m := 0
			if data.get("tuning") is Dictionary:
				applied_t = DevTuning.apply_dict(data["tuning"], true)
			if data.get("smoke_mixes") is Dictionary:
				applied_m = SmokeMixtures.import_overrides_dict(data["smoke_mixes"], true)
			var msg := "Pulled %d params & %d mixes from %s @ %s" % [
				applied_t, applied_m, str(data.get("branch", "?")), str(data.get("head", "?")),
			]
			_finish(action, true, msg, data)
		_:
			_finish(action, true, "OK", data)


func _finish(action: String, ok: bool, message: String, data: Dictionary) -> void:
	_busy = false
	_pending_action = ""
	sync_completed.emit(action, ok, message, data)


func _load_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		var saved := str(cfg.get_value("sync", "url", DEFAULT_URL)).strip_edges()
		if saved != "":
			_url = saved


func _save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("sync", "url", _url)
	cfg.save(CONFIG_PATH)
