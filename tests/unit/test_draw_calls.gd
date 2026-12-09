extends GutTest
## Çizim tuzağı: küçük daireyi dolgulu ve kenar yumuşatmalı çizmek (`draw_circle(..., true, w,
## true)`) bu motor sürümünde dolguyu sönük bırakır; mermiler Faz 3'ten beri içi boş görünüyordu.
## Başsız modda piksel okunamadığından kaynak taranır. Dolgu düz, yumuşatma halkayla yapılır.


func _scripts(folder: String) -> Array[String]:
	var found: Array[String] = []
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".gd"):
			found.append(folder.path_join(name))
	for sub in DirAccess.get_directories_at(folder):
		found.append_array(_scripts(folder.path_join(sub)))
	return found


func test_no_filled_antialiased_circles_in_the_game() -> void:
	var offenders: Array[String] = []
	var pattern := RegEx.create_from_string(
		"draw_circle\\([^\\n]*,\\s*true\\s*,[^\\n]*,\\s*true\\s*\\)"
	)
	for folder in ["res://src/game", "res://src/ui"]:
		for path in _scripts(folder):
			var lines := FileAccess.get_file_as_string(path).split("\n")
			for i in lines.size():
				if pattern.search(lines[i]) != null:
					offenders.append("%s:%d" % [path, i + 1])
	assert_eq(offenders, [], "dolgulu ve kenar yumuşatmalı draw_circle")
