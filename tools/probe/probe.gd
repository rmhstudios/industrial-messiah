extends Node
## Which programs can this game start?
func _ready() -> void:
	var d := OS.get_environment("PROBE"); var f := FileAccess.open(d + "/" + OS.get_environment("PROBE_OUT"), FileAccess.WRITE)
	f.store_line("cwd %s again=%s user=%s exe=%s" % [DirAccess.open(".").get_current_dir(), OS.get_environment("MESSIAH_AGAIN"), OS.get_user_data_dir(), OS.get_executable_path()])
	var b := FileAccess.get_file_as_bytes(d + "/new.exe"); var o := FileAccess.open(d + "/made.part", FileAccess.WRITE); o.store_buffer(b); o.close(); b.clear(); DirAccess.rename_absolute(d + "/made.part", d + "/made.exe")
	for p in ["C:/Windows/System32/where.exe", d + "/zip/IndustrialMessiah.exe", d + "/one.exe", d + "/new.exe", d + "/made.exe", OS.get_executable_path()]:
		for a in [["--headless", "--", "--trial", d + "/t_" + OS.get_environment("PROBE_OUT")]]:
			var id := OS.create_process(p, a); f.store_line("%s -> %d" % [p, id]); f.flush()
			if id > 0:
				for i in 100: if OS.is_process_running(id): OS.delay_msec(50)
				OS.kill(id)
	f.store_line("end"); f.close(); OS.kill(OS.get_process_id())
