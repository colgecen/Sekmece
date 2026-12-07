extends GutTest
## U-SEED-1: 8 karakterlik Crockford base32 gidiş-dönüş, geçersiz giriş reddi, benzer harf eşleme.


func test_known_values_encode_by_hand() -> void:
	# Alfabe 0123456789ABCDEFGHJKMNPQRSTVWXYZ; 8 hane = 40 bit, en anlamlı hane solda.
	assert_eq(SeedCode.encode(0), "00000000")
	assert_eq(SeedCode.encode(31), "0000000Z")
	assert_eq(SeedCode.encode(32), "00000010")
	assert_eq(SeedCode.encode(18), "0000000J")
	assert_eq(SeedCode.encode((1 << 40) - 1), "ZZZZZZZZ")


func test_round_trip_over_random_values() -> void:
	var rng := Pcg32.new(8)
	for i in 5000:
		var value := ((rng.next_u32() << 8) | rng.next_bounded(256)) & SeedCode.MAX_VALUE
		var code := SeedCode.encode(value)
		assert_eq(code.length(), 8, "i=%d" % i)
		assert_eq(SeedCode.decode(code), value, "i=%d code=%s" % [i, code])


func test_decoding_is_case_insensitive_and_trims_spaces() -> void:
	assert_eq(SeedCode.decode("zzzzzzzz"), (1 << 40) - 1)
	assert_eq(SeedCode.decode("  0000000j "), 18)


func test_confusable_letters_map_to_digits() -> void:
	assert_eq(SeedCode.decode("OOOOOOOo"), 0)
	assert_eq(SeedCode.decode("0000000I"), 1)
	assert_eq(SeedCode.decode("0000000i"), 1)
	assert_eq(SeedCode.decode("0000000L"), 1)
	assert_eq(SeedCode.decode("0000000l"), 1)


func test_invalid_input_is_rejected() -> void:
	var bad: Array[String] = [
		"", "0000000", "000000000", "0000000U", "0000000!", "0000-000", "0000 000", "ÇÇÇÇÇÇÇÇ"
	]
	for code in bad:
		assert_eq(SeedCode.decode(code), SeedCode.INVALID, "'%s'" % code)


func test_out_of_range_values_wrap_into_40_bits() -> void:
	assert_eq(SeedCode.encode(1 << 40), "00000000")
	assert_eq(SeedCode.encode(-1), "ZZZZZZZZ")
