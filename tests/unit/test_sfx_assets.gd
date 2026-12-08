extends GutTest
## T-092: üretilen ses efektleri (tools/gen_sfx.py): var, duyulur, kırpılmamış, tıklamasız.

## Ad -> süre (sn).
const SOUNDS := {
	"fire": 0.14,
	"bounce": 0.05,
	"explosion": 0.7,
	"pickup": 0.23,
	"menu": 0.045,
	"laser": 0.32,
}
const HEADER := 44


func _samples(name: String) -> PackedInt32Array:
	var bytes := FileAccess.get_file_as_bytes("res://assets/audio/%s.wav" % name)
	var values := PackedInt32Array()
	for at in range(HEADER, bytes.size() - 1, 2):
		values.append(bytes.decode_s16(at))
	return values


func test_every_sound_loads_with_its_length() -> void:
	for name: String in SOUNDS:
		var stream: AudioStreamWAV = load("res://assets/audio/%s.wav" % name)
		assert_not_null(stream, name)
		assert_almost_eq(stream.get_length(), SOUNDS[name], 0.005, name)
		assert_eq(stream.mix_rate, 44100, name)
		assert_false(stream.stereo, name)


func test_sounds_are_audible_unclipped_and_start_and_end_at_silence() -> void:
	for name: String in SOUNDS:
		var values := _samples(name)
		assert_gt(values.size(), 1000, name)
		var peak := 0
		for value in values:
			peak = maxi(peak, absi(value))
		assert_between(peak, 8000, 28000, "%s tepe" % name)
		assert_lt(absi(values[0]), 200, "%s baş" % name)
		assert_lt(absi(values[values.size() - 1]), 200, "%s son" % name)


func test_sounds_are_all_different() -> void:
	var seen := {}
	for name: String in SOUNDS:
		seen[hash(_samples(name))] = true
	assert_eq(seen.size(), SOUNDS.size())
