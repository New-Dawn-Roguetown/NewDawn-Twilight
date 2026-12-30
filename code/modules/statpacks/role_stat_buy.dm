// The character slot owns the builds. The preference editor never grants a job.
/datum/preferences
	var/list/role_stat_builds = list()

/mob/living/carbon/human
	/// Snapshot taken before the lobby client is transferred (also for late joins).
	var/list/role_stat_deltas

/datum/job
	/// Override the department's starting pool on individual jobs. Zero disables point buy.
	var/role_stat_points

/datum/job/proc/role_stat_budget()
	// TAT roles have a separate purchase system, and transformation roles reset their stats.
	if(antag_job || department_flag == ANTAGONIST || !title)
		return 0
	for(var/tag in advclass_cat_rolls)
		if(tag in list(CTAG_TOWNER, CTAG_TRADER, CTAG_ADVENTURER, CTAG_COURTAGENT, CTAG_WRETCH))
			return 0
	if(!isnull(role_stat_points))
		return role_stat_points
	switch(department_flag)
		if(GARRISON, RETINUE)
			return 30
		if(NOBLEMEN, INQUISITION, CHURCHMEN)
			return 27
		if(PEASANTS)
			return 21
	return 24

#define ROLE_STAT_BASE 10
#define ROLE_STAT_MIN 4
#define ROLE_STAT_MAX 15
#define ROLE_STAT_BREAK 13

/// Cumulative cost, relative to the initial ten. Both purchasing and selling use this curve.
/proc/role_stat_cost(value)
	return value - ROLE_STAT_BASE + max(0, value - ROLE_STAT_BREAK)

/// Return a fresh, canonical build. Never trust points, race, or computed totals from TGUI/savefiles.
/proc/validate_role_stats(list/build, budget)
	if(!islist(build) || length(build) != 3 || !isnum(budget) || budget <= 0)
		return null
	var/values = build["values"]
	var/major = build["major"]
	var/minor = build["minor"]
	var/list/keys = MOBSTATS
	if(!islist(values) || length(values) != length(keys))
		return null
	if(!istext(major) || !istext(minor) || !(major in keys) || !(minor in keys) || major == minor)
		return null

	var/list/clean = list()
	var/spent = 0
	for(var/stat in keys)
		var/value = values[stat]
		if(!isnum(value) || !(value >= ROLE_STAT_MIN && value <= ROLE_STAT_MAX) || round(value) != value)
			return null
		spent += role_stat_cost(value)
		clean[stat] = value
	if(spent > budget)
		return null
	return list("values" = clean, "major" = major, "minor" = minor)

/// Only bought points are refundable. The normal spawn pipeline applies species and age once.
/proc/role_stat_deltas(list/build, budget)
	var/list/clean = validate_role_stats(build, budget)
	if(!clean)
		return null
	var/list/deltas = clean["values"]
	for(var/stat in deltas)
		deltas[stat] -= ROLE_STAT_BASE
	deltas[clean["major"]] += 2
	deltas[clean["minor"]] += 1
	return deltas

/// Point-buy racial adjustments are independent of the refundable base and legacy statpacks.
/datum/species/proc/role_stat_race_bonus()
	return race_bonus

/datum/species/elf/wood/role_stat_race_bonus()
	return list(STATKEY_SPD = 1, STATKEY_INT = 1, STATKEY_PER = 1, STATKEY_STR = -1, STATKEY_CON = -1)

/datum/preferences/proc/role_stat_ui()
	var/list/rows = list()
	var/list/labels = list(
		STATKEY_STR = "Сила", STATKEY_PER = "Восприятие", STATKEY_INT = "Интеллект",
		STATKEY_CON = "Телосложение", STATKEY_WIL = "Сила воли", STATKEY_SPD = "Скорость", STATKEY_LCK = "Удача",
	)
	var/list/age_changes = role_age_modifiers(age)
	var/list/ancestry = pref_species.role_stat_race_bonus()
	for(var/stat in MOBSTATS)
		rows += list(list(
			"key" = stat,
			"label" = labels[stat],
			"race" = ancestry[stat] || 0,
			"age" = age_changes[stat] || 0,
		))
	return list(
		"slot" = loaded_slot,
		"species" = pref_species.sub_name || pref_species.name,
		"stats" = rows,
		"base" = ROLE_STAT_BASE,
		"min" = ROLE_STAT_MIN,
		"max" = ROLE_STAT_MAX,
		"threshold" = ROLE_STAT_BREAK,
	)

/datum/preferences/proc/set_role_stats(list/params, mob/user)
	if(SSticker.job_change_locked || parent != user.client || params["slot"] != loaded_slot)
		return
	if(savefile_write_locked || loaded_slot != default_slot)
		return
	var/title = params["job"]
	if(!istext(title))
		return
	var/datum/job/job = SSjob.GetJob(title)
	if(!job || job.title != title || (job_characters[title] && job_characters[title] != loaded_slot))
		return
	var/budget = job.role_stat_budget()
	if(budget <= 0)
		return
	if(params["clear"] == TRUE)
		role_stat_builds -= title
	else
		var/list/clean = validate_role_stats(params["build"], budget)
		if(!clean)
			to_chat(user, span_warning("Проверьте очки и две разные специализации."))
			return
		role_stat_builds[title] = clean
	save_character()
	verbose_pref_log_notification(user, "notice", "Характеристики для [title] обновлены.")

#undef ROLE_STAT_BASE
#undef ROLE_STAT_MIN
#undef ROLE_STAT_MAX
#undef ROLE_STAT_BREAK
