class_name GameRules
extends RefCounted
## Reine Rechenregeln für Combo, Belohnung und Sterne. Ohne Szene testbar.


static func combo_for(active_time: float, rewards_cfg: Dictionary) -> int:
	var step := maxf(0.01, float(rewards_cfg.get("combo_step", 1.6)))
	var combo_max := maxi(1, int(rewards_cfg.get("combo_max", 5)))
	return clampi(1 + int(floor(active_time / step)), 1, combo_max)


static func calculate_payout(planet: Dictionary, summary: Dictionary, rewards_cfg: Dictionary, first_clear: bool) -> Dictionary:
	var base := float(planet.get("reward", 100))
	var factor := 1.0

	var elapsed := float(summary.get("elapsed_time", 0.0))
	var par_time := float(planet.get("par_time", 90.0))
	var time_bonus: bool = elapsed <= par_time
	if time_bonus:
		factor += float(rewards_cfg.get("time_bonus_pct", 0.2))

	var brands_active := int(summary.get("brands_active", 0))
	var clean_bonus: bool = brands_active == 0
	if clean_bonus:
		factor += float(rewards_cfg.get("clean_bonus_pct", 0.15))

	var clouds_hit := int(summary.get("clouds_hit", 0))
	var no_cloud_bonus: bool = clouds_hit == 0
	if no_cloud_bonus:
		factor += float(rewards_cfg.get("no_cloud_bonus_pct", 0.1))

	var combo_max := maxi(1, int(rewards_cfg.get("combo_max", 5)))
	var combo := clampi(int(summary.get("max_combo", 1)), 1, combo_max)
	var combo_ratio := float(combo - 1) / float(maxi(1, combo_max - 1))
	factor += float(rewards_cfg.get("combo_bonus_pct", 0.15)) * combo_ratio

	if not first_clear:
		factor *= float(rewards_cfg.get("replay_factor", 0.45))

	var total := int(round(base * factor))

	var stars := 1
	var star2_max_brands := int(rewards_cfg.get("star2_max_brands", 1))
	var star3_max_brands := int(rewards_cfg.get("star3_max_brands", 0))
	var star3_max_cloud_hits := int(rewards_cfg.get("star3_max_cloud_hits", 0))
	if brands_active <= star2_max_brands:
		stars = 2
	if brands_active <= star3_max_brands and clouds_hit <= star3_max_cloud_hits:
		stars = 3
	stars = clampi(stars, 1, int(rewards_cfg.get("max_stars", 3)))

	return {
		"base": int(round(base)),
		"factor": factor,
		"total": total,
		"stars": stars,
		"time_bonus": time_bonus,
		"clean_bonus": clean_bonus,
		"no_cloud_bonus": no_cloud_bonus,
		"combo_bonus": combo_ratio > 0.0,
		"combo_ratio": combo_ratio,
		"replay": not first_clear
	}
