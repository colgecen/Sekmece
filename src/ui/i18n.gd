class_name I18n
extends RefCounted
## Dil seçimi (SPEC §13): ayar "tr"/"en" ise o; "auto" ise sistem dili tr -> Türkçe,
## başka her şey (boş dahil) -> İngilizce.


static func resolve(setting: String, system_language: String) -> String:
	if setting == "tr" or setting == "en":
		return setting
	return "tr" if system_language.to_lower().left(2) == "tr" else "en"


static func apply(setting: String) -> void:
	TranslationServer.set_locale(resolve(setting, OS.get_locale_language()))
