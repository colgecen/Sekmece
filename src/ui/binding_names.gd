class_name BindingNames
extends RefCounted
## Atamanın ekranda görünen adı.


static func of(id: int) -> String:
	match Binding.kind(id):
		Binding.KIND_KEY:
			var parts := Binding.to_text(id).split(":")
			if parts.size() < 3:
				return parts[1]
			var side := "bind.right" if parts[2] == "right" else "bind.left"
			return "%s (%s)" % [parts[1], TranslationServer.translate(side)]
		Binding.KIND_MOUSE:
			return TranslationServer.translate("bind.mouse") % (id & 0xFFFF)
		Binding.KIND_PAD_BUTTON:
			var text := Binding.to_text(id).get_slice(":", 2).substr(1)
			return (
				TranslationServer.translate("bind.pad_button") % [Binding.device_of(id) + 1, text]
			)
		Binding.KIND_PAD_AXIS:
			var axis := Binding.to_text(id).get_slice(":", 2).substr(1)
			return TranslationServer.translate("bind.pad_axis") % [Binding.device_of(id) + 1, axis]
	return TranslationServer.translate("bind.empty")
