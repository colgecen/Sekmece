class_name JsonFile
extends RefCounted
## Küçük JSON kayıt dosyaları: atomik yazma ve güvenli okuma (ARCHITECTURE §4).


## Okunacak dosyayı döner: asıl dosya, yoksa yarıda kalmış yazmanın .tmp'si; hiçbiri yoksa "".
static func source(path: String) -> String:
	if FileAccess.file_exists(path):
		return path
	return path + ".tmp" if FileAccess.file_exists(path + ".tmp") else ""


## Ayrıştırılamıyorsa null (hata basmadan).
static func parse(file_path: String) -> Variant:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK:
		return null
	return json.data


## Önce .tmp'ye yazar, sonra asıl dosyanın yerine koyar.
static func write(path: String, data: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "  "))
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return write_error
	return DirAccess.rename_absolute(temporary, path)
