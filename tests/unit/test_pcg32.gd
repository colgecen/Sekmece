extends GutTest
## U-RNG-1 ve U-RNG-2 (docs/TESTING.md) ile çekirdekte global rastgelelik yasağı.

const FORBIDDEN_CALLS: Array[String] = [
	"randf",
	"randi",
	"randf_range",
	"randi_range",
	"randfn",
	"randomize",
	"rand_from_seed",
	"RandomNumberGenerator",
]


func test_matches_reference_vector() -> void:
	# O'Neill'in pcg32-demo çıktısı (initstate=42, initseq=54): bağımsız beklenen değer.
	var rng := Pcg32.new(42, 54)
	var expected: Array[int] = [
		0xA15C02B7, 0x7B47F409, 0xBA1D3330, 0x83D2F293, 0xBFA4784B, 0xCBED606E
	]
	for i in expected.size():
		assert_eq(rng.next_u32(), expected[i], "çıktı #%d" % i)


func test_same_seed_gives_same_sequence() -> void:
	var a := Pcg32.new(12345)
	var b := Pcg32.new(12345)
	for i in 1000:
		assert_eq(a.next_u32(), b.next_u32(), "i=%d" % i)


func test_different_seed_gives_different_sequence() -> void:
	var a := Pcg32.new(12345)
	var b := Pcg32.new(12346)
	var same := 0
	for i in 1000:
		if a.next_u32() == b.next_u32():
			same += 1
	# Bağımsız 32-bit çıktıların 1000'de birden fazla tesadüfen eşit olması olasılık dışıdır.
	assert_lt(same, 3, "farklı tohumlar neredeyse hiç eşleşmemeli")


func test_different_stream_gives_different_sequence() -> void:
	var a := Pcg32.new(7, 1)
	var b := Pcg32.new(7, 2)
	var same := 0
	for i in 1000:
		if a.next_u32() == b.next_u32():
			same += 1
	assert_lt(same, 3)


func test_output_is_32_bit_unsigned() -> void:
	var rng := Pcg32.new(99)
	for i in 10000:
		var v := rng.next_u32()
		assert_true(v >= 0 and v <= 0xFFFFFFFF, "i=%d v=%d" % [i, v])


func test_distribution_is_uniform_over_16_buckets() -> void:
	# U-RNG-2: 1e6 örnek, her kova beklenenin ±%1'i içinde (tohum sabit, sonuç kesin).
	var rng := Pcg32.new(2024)
	var buckets := PackedInt32Array()
	buckets.resize(16)
	var n := 1000000
	for i in n:
		buckets[rng.next_u32() >> 28] += 1
	var expected := n / 16.0
	for b in 16:
		var ratio := buckets[b] / expected
		assert_almost_eq(ratio, 1.0, 0.01, "kova %d: %d" % [b, buckets[b]])


func test_next_float_is_in_unit_interval_with_mean_half() -> void:
	var rng := Pcg32.new(5)
	var sum := 0.0
	var n := 100000
	for i in n:
		var f := rng.next_float()
		assert_true(f >= 0.0 and f < 1.0, "i=%d f=%f" % [i, f])
		sum += f
	# Ortalamanın standart sapması ~0.29/sqrt(1e5) ≈ 0.0009; 0.005 geniş ama anlamlı.
	assert_almost_eq(sum / n, 0.5, 0.005)


func test_next_bounded_stays_in_range_and_hits_every_value() -> void:
	var rng := Pcg32.new(77)
	var seen := PackedInt32Array()
	seen.resize(7)
	for i in 7000:
		var v := rng.next_bounded(7)
		assert_true(v >= 0 and v < 7, "i=%d v=%d" % [i, v])
		seen[v] += 1
	for v in 7:
		assert_gt(seen[v], 800, "değer %d yeterince çıkmalı" % v)


func test_next_bounded_one_is_always_zero() -> void:
	var rng := Pcg32.new(1)
	for i in 100:
		assert_eq(rng.next_bounded(1), 0)


func test_state_accessors_allow_hashing_without_advancing() -> void:
	var a := Pcg32.new(3)
	var s0 := a.get_state()
	assert_eq(a.get_state(), s0, "okumak durumu değiştirmemeli")
	a.next_u32()
	assert_ne(a.get_state(), s0, "üretmek durumu ilerletmeli")


func test_core_does_not_use_global_randomness() -> void:
	# Determinizm kuralı: src/core ve src/bots global rastgelelik çağıramaz (PHYSICS §1).
	var offenders: Array[String] = []
	for dir_path in ["res://src/core", "res://src/bots"]:
		_scan_dir(dir_path, offenders)
	assert_eq(offenders, [], "global rastgelelik kullanımı: %s" % [offenders])


func _scan_dir(path: String, offenders: Array[String]) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_scan_dir(path.path_join(sub), offenders)
	for file in dir.get_files():
		if not file.ends_with(".gd"):
			continue
		var full := path.path_join(file)
		var lines := FileAccess.get_file_as_string(full).split("\n")
		for line_no in lines.size():
			var code := lines[line_no].split("#")[0]
			for call in FORBIDDEN_CALLS:
				if _has_word(code, call):
					offenders.append("%s:%d (%s)" % [full, line_no + 1, call])


func _has_word(text: String, word: String) -> bool:
	var re := RegEx.new()
	re.compile("\\b" + word + "\\b")
	return re.search(text) != null
