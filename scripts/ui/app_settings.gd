## AppSettings: volume and mute, saved between runs.
##
## Same file as the control scheme (user://settings.cfg, see controls.gd), just
## its own [audio] section, so all the player's settings live in one place.
## Fullscreen and vsync aren't saved here: they are live toggles on the window
## (GameState owns fullscreen; F still toggles it).
##
## Used through `preload` like Controls, so no editor rescan is needed.
extends RefCounted

const SETTINGS_PATH := "user://settings.cfg"

static var volume := 1.0
static var muted := false


## Called once at startup (GameState._ready).
static func load_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		volume = cfg.get_value("audio", "volume", 1.0)
		muted = cfg.get_value("audio", "muted", false)
	_apply()


static func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	_apply()
	_save()


static func set_muted(on: bool) -> void:
	muted = on
	_apply()
	_save()


static func _apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, muted)


static func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)   # keep the control scheme already in the file
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("audio", "muted", muted)
	cfg.save(SETTINGS_PATH)
