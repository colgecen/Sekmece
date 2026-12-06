extends GutTest
## Test altyapısının çalıştığını kanıtlayan örnek test. Gerçek testler T-004'ten itibaren gelir.


func test_project_runs_without_motor_physics() -> void:
	# Fizik çekirdeği kendi yazımız: motor fiziği kapalı kalmalı (PHYSICS.md).
	assert_eq(ProjectSettings.get_setting("physics/2d/physics_engine"), "Dummy")
	assert_eq(ProjectSettings.get_setting("physics/3d/physics_engine"), "Dummy")


func test_float_is_64_bit() -> void:
	# Çekirdek 64-bit float'a dayanır: 2^24 + 1 yalnızca float64'te ayırt edilir.
	var big: float = 16777216.0
	assert_ne(big + 1.0, big, "float 64-bit olmalı")
