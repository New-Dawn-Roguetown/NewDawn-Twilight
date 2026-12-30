/datum/unit_test/role_stat_buy/Run()
	var/list/values = list()
	for(var/stat in MOBSTATS)
		values[stat] = 10
	var/list/build = list("values" = values, "major" = STATKEY_STR, "minor" = STATKEY_CON)
	TEST_ASSERT_EQUAL(role_stat_cost(4), -6, "Selling to the floor should refund six")
	TEST_ASSERT_EQUAL(role_stat_cost(13), 3, "13 is still a one-point purchase")
	TEST_ASSERT_EQUAL(role_stat_cost(14), 5, "14 should cost two more")
	TEST_ASSERT_EQUAL(role_stat_cost(15), 7, "15 should cost seven in total")
	var/datum/job/guard = SSjob.GetJobType(/datum/job/roguetown/manorguard)
	TEST_ASSERT_EQUAL(guard.role_stat_budget(), 30, "Check the garrison point budget")
	var/list/deltas = role_stat_deltas(build, guard.role_stat_budget())
	var/savefile/temp = new
	var/list/roles = list()
	roles[guard.title] = build
	temp["character1/role_stat_builds"] << roles
	var/list/restored
	temp["character1/role_stat_builds"] >> restored
	TEST_ASSERT_NOTNULL(validate_role_stats(restored[guard.title], 30), "Savefile lost the role allocation")
	TEST_ASSERT_NULL(restored["Other role"], "Shared allocation across roles")
	var/list/other_slot
	temp["character2/role_stat_builds"] >> other_slot
	TEST_ASSERT_NULL(other_slot, "Shared allocation across slots")
	var/datum/species/elf/wood/elf = new
	var/list/ancestry = elf.role_stat_race_bonus()
	TEST_ASSERT_EQUAL(ancestry[STATKEY_STR] + deltas[STATKEY_STR], 1, "The racial penalty follows the free bonus")
	TEST_ASSERT_EQUAL(ancestry[STATKEY_INT], 1, "Missing racial intelligence")
	TEST_ASSERT_EQUAL(ancestry[STATKEY_PER], 1, "Missing racial perception")
	TEST_ASSERT_EQUAL(ancestry[STATKEY_SPD], 1, "Missing racial speed")
	TEST_ASSERT_EQUAL(ancestry[STATKEY_CON], -1, "Missing racial constitution penalty")
	qdel(elf)
	TEST_ASSERT_EQUAL(deltas[STATKEY_STR], 2, "Major bonus missing")
	TEST_ASSERT_EQUAL(deltas[STATKEY_CON], 1, "Minor bonus missing")
	TEST_ASSERT_EQUAL(values[STATKEY_STR], 10, "Spawn changed the saved allocation")
	values[STATKEY_STR] = 14
	TEST_ASSERT_NULL(validate_role_stats(build, 4), "A costly step cannot overdraw the budget")
	values[STATKEY_SPD] = 9
	TEST_ASSERT_NOTNULL(validate_role_stats(build, 4), "Selling a point should fund the purchase")
	for(var/invalid in list(3, 16, 10.5, "10", null))
		values[STATKEY_STR] = invalid
		TEST_ASSERT_NULL(validate_role_stats(build, 30), "Bad stat accepted")
	values[STATKEY_STR] = 10
	build["minor"] = STATKEY_STR
	TEST_ASSERT_NULL(validate_role_stats(build, 30), "Bonuses stacked")
	build["minor"] = "invalid"
	TEST_ASSERT_NULL(validate_role_stats(build, 30), "Forged specialization")
	build["minor"] = STATKEY_SPD
	values -= STATKEY_CON
	TEST_ASSERT_NULL(validate_role_stats(build, 30), "Incomplete build accepted")
	values[STATKEY_CON] = 10
	for(var/key in MOBSTATS)
		values[key] = 15
	TEST_ASSERT_NULL(role_stat_deltas(build, 30), "Overspending at spawn")
