extends Node
func _init() -> void:
	if not OS.has_feature("template"):
		return
	var path := OS.get_executable_path().get_base_dir().path_join("HBS2-data.pck")
	if not ProjectSettings.load_resource_pack(path):
		OS.alert("HBS2-data.pck is missing.\nDownload it from the release page and put it next to HBS2.exe.", "HBS2")
		OS.kill(OS.get_process_id())
