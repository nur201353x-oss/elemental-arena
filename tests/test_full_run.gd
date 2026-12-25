extends SceneTree
## Automated full-run test for Elemental Arena.
## Plays the whole game through the normal control actions (move_*, attack,
## dodge, skill, burst, sprint): checks the core mechanics, then a closed-loop
## bot clears all waves and beats the boss. Run:
##   godot --headless --path . --fixed-fps 60 --script tests/test_full_run.gd
## Exit code 0 = all checks passed.

const MAX_FRAMES := 60 * 60 * 6   # 6 minutes of game time at 60 fps

var game: Node = null
var frame := 0
var fails := 0
var stage := 0
var stage_frame := 0
var x0 := 0.0
var stamina_before := 0.0
var _held: Dictionary = {}
var _down: Dictionary = {}
var _last_attack_tap := -100
var _last_dodge_tap := -100
var _last_skill_tap := -100
var _last_burst_tap := -100

# observations
var _saw_iframes := false
var _saw_frozen_enemy := false
var _saw_boss_shield := false
var _saw_core_exposed := false
var _saw_enemy_telegraph := false
var _saw_boss_telegraph := false
var _kinds_seen: Array[bool] = [false, false, false]
var _max_alive := 0
var _min_hp := 999.0
var _done := false
var _debug := OS.has_environment("EA_DEBUG")
var _dbg_danger := 0
var _dbg_mv := Vector3.ZERO
var _dbg_tdist := 0.0
var _dbg_target := false
var _dbg_skills := 0
var _dbg_wave := -1

var _force_low := OS.has_environment("EA_LOW")
var _paused_time := 0.0

func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/main.tscn")
	game = ps.instantiate()
	root.add_child(game)
	print("TEST: Elemental Arena full run (%s quality)" % ("LOW" if _force_low else "HIGH"))

func _check(cond: bool, name: String, detail: String = "") -> void:
	var suffix := "" if detail == "" else "  [" + detail + "]"
	if cond:
		print("ASSERT PASS: " + name + suffix)
	else:
		fails += 1
		print("ASSERT FAIL: " + name + suffix)

func _hold(action: String, frames: int) -> void:
	if _held.get(action, 0) > 0:
		return
	_held[action] = frames
	Input.action_press(action)

func _key(action: String, on: bool) -> void:
	if _down.get(action, false) == on:
		return
	_down[action] = on
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)

func _release_all() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "sprint", "attack", "dodge", "skill", "burst", "pause", "restart"]:
		if _down.get(a, false) or _held.get(a, 0) > 0:
			Input.action_release(a)
		_down[a] = false
		_held[a] = 0

func _tick_holds() -> void:
	for a in ["attack", "dodge", "skill", "burst", "pause", "restart", "toggle_quality", "toggle_fps"]:
		var h: int = _held.get(a, 0)
		if h > 0:
			h -= 1
			_held[a] = h
			if h == 0:
				Input.action_release(a)

func _move_keys(v: Vector3) -> void:
	_key("move_right", v.x > 0.38)
	_key("move_left", v.x < -0.38)
	_key("move_down", v.z > 0.38)
	_key("move_up", v.z < -0.38)

func _finish() -> void:
	if _done:
		return
	_done = true
	_release_all()
	var s = game.stats
	print("TEST: frames=%d  game_time=%.1fs  rank=%s  hp=%.0f  kills=%d  hits=%d  damage_taken=%.0f" % [frame, game.run_time, game.result_rank, game.hero.hp, s.kills, s.hits_landed, s.damage_taken])
	print("TEST: reactions melt=%d vaporize=%d freeze=%d overload=%d superconduct=%d shock=%d  total=%d" % [s.reactions[1], s.reactions[2], s.reactions[3], s.reactions[4], s.reactions[5], s.reactions[6], s.reaction_total])
	print("TEST: skills=%d bursts=%d dodges=%d core_hits=%d phases_seen=%d max_combo_step=%d" % [s.skills_used, s.bursts_used, s.dodges, s.core_hits, s.phases_seen, s.max_combo_step])
	print("TEST: result=%s" % ("PASS" if fails == 0 else "FAIL (%d failed checks)" % fails))
	quit(1 if fails > 0 else 0)

func _process(delta: float) -> bool:
	frame += 1
	if _done:
		return false
	if game == null or game.hero == null:
		return false
	if frame > MAX_FRAMES:
		_check(false, "run finished inside %d frames" % MAX_FRAMES, "state=%d wave=%d boss_hp=%.0f" % [game.state, game.wave_index + 1, game.boss.hp])
		_finish()
		return false
	_tick_holds()

	match stage:
		0:  # boot
			if game.state == 0 and frame >= 6:
				_check(true, "title screen is shown at boot")
				if _force_low and game.quality_high:
					_hold("toggle_quality", 3)   # Q key switches quality
					stage_frame = frame
					stage = 20
					return false
				_hold("attack", 3)   # normal control: attack starts the run
				stage = 1
				stage_frame = frame
		20:  # low quality switch
			if frame - stage_frame >= 8:
				_check(not game.quality_high, "quality toggle switches to LOW")
				_hold("attack", 3)
				stage = 1
				stage_frame = frame
		1:  # started
			if frame - stage_frame >= 6:
				_check(game.state == 1, "attack action starts the run", "state=%d" % game.state)
				x0 = game.hero.position.x
				_key("move_right", true)
				stage = 2
				stage_frame = frame
		2:  # move
			if frame - stage_frame >= 30:
				_key("move_right", false)
				_check(game.hero.position.x - x0 > 1.2, "move_right moves the hero", "dx=%.2f" % (game.hero.position.x - x0))
				_key("move_right", true)
				_key("sprint", true)
				stamina_before = game.hero.stamina
				stage = 3
				stage_frame = frame
		3:  # sprint
			if frame - stage_frame >= 12:
				_saw_iframes = _saw_iframes or (game.hero.state == Hero.HS.DODGE and game.hero.invinci > 0.0)
				if frame - stage_frame >= 36:
					_key("sprint", false)
					_check(game.hero.stamina < stamina_before - 3.0, "sprint spends stamina", "%.1f -> %.1f" % [stamina_before, game.hero.stamina])
					_key("move_left", true)
					_key("move_right", false)
					stamina_before = game.hero.stamina
					_hold("dodge", 3)
					stage = 4
					stage_frame = frame
		4:  # dodge roll
			_saw_iframes = _saw_iframes or (game.hero.state == Hero.HS.DODGE and game.hero.invinci > 0.0)
			if frame - stage_frame >= 8:
				_check(_saw_iframes, "dodge roll gives a short invincibility window")
				_check(stamina_before - game.hero.stamina >= 20.0, "dodge roll spends stamina", "%.1f -> %.1f" % [stamina_before, game.hero.stamina])
				_key("move_left", false)
				stage = 5
				stage_frame = frame
			elif game.hero.state == Hero.HS.DODGE and frame - stage_frame >= 4:
				_check(_saw_iframes, "dodge roll gives a short invincibility window")
				_check(stamina_before - game.hero.stamina >= 20.0, "dodge roll spends stamina", "%.1f -> %.1f" % [stamina_before, game.hero.stamina])
				_key("move_left", false)
				stage = 5
				stage_frame = frame
		5:  # wait for idle, then skill
			if game.hero.state == Hero.HS.IDLE and frame - stage_frame >= 30:
				_hold("skill", 3)
				stage = 6
				stage_frame = frame
		6:
			if frame - stage_frame >= 14:
				_check(game.stats.skills_used == 1, "skill action casts the elemental skill", "used=%d" % game.stats.skills_used)
				_check(game.hero.skill_cd > 0.0, "skill goes on cooldown", "cd=%.1f" % game.hero.skill_cd)
				_check(game.hero.skill_elem == Elem.WATER, "skill element cycles to the next element", "next=%s" % Elem.NAMES[game.hero.skill_elem])
				stage = 7
		7:  # play the whole run with the normal controls
			if game.state == 1:
				_bot()
				_observe()
			elif game.state == 3 or game.state == 4:
				_release_all()
				_check(game.state == 3, "full run is won (waves cleared + boss beaten)", "state=%d wave=%d time=%.1fs" % [game.state, game.wave_index + 1, game.run_time])
				_check_minor()
				_hold("restart", 3)   # R key: restart from the result screen
				stage = 8
				stage_frame = frame
		8:  # restart
			if frame - stage_frame >= 12:
				_check(game.state == 1 and game.stats.kills == 0 and game.hero.hp == Hero.MAX_HP and game.run_time < 1.0, "restart action starts a fresh run", "state=%d kills=%d hp=%.0f t=%.2f" % [game.state, game.stats.kills, game.hero.hp, game.run_time])
				_hold("pause", 3)
				stage = 9
				stage_frame = frame
		9:  # pause
			if frame - stage_frame >= 10:
				_paused_time = game.run_time
				_check(game.state == 2, "pause action pauses the run", "state=%d" % game.state)
				if frame - stage_frame >= 22:
					_check(is_equal_approx(game.run_time, _paused_time), "timer is frozen while paused")
					_hold("pause", 3)
					stage = 10
					stage_frame = frame
		10:  # resume
			if _debug and frame - stage_frame < 12:
				print("DBG resume f=%d off=%d state=%d pause_down=%s held=%s touch=%s" % [frame, frame - stage_frame, game.state, str(Input.is_action_pressed("pause")), str(_held.get("pause", -1)), str(game.hud.touch_pause)])
			if frame - stage_frame >= 10:
				_check(game.state == 1, "pause action resumes the run", "state=%d" % game.state)
				_finish()
	return false

func _observe() -> void:
	var g = game
	if _debug and g.stats.skills_used != _dbg_skills:
		_dbg_skills = g.stats.skills_used
		print("DBG skill#%d f=%d boss=%s phase=%d boss_hp=%.0f boss_elem=%s tgt=%s" % [_dbg_skills, frame, str(g.boss_active), g.boss.phase, g.boss.hp, "/" if not g.boss_active else Elem.NAMES[g.boss.applied_element], "boss" if g.enemies.is_empty() else "enemies(%d)" % g.enemies.size()])
	if _debug and g.wave_index != _dbg_wave and g.state == 1:
		_dbg_wave = g.wave_index
		var s3 := "DBG wave %d comp:" % g.wave_index
		for k in g.wave_queue:
			s3 += " " + Enemy.KIND_NAMES[k].substr(0, 5)
		print(s3)
	if _debug and g.hero.skill_elem == Elem.FIRE and g.hero.skill_cd <= 0.02 and not g.boss_active and frame % 20 == 0 and frame > 1300:
		var s2 := "DBG fire-ready f=%d hero=(%.1f,%.1f):" % [frame, g.hero.position.x, g.hero.position.z]
		for e in g.enemies:
			if e.alive:
				var ddx: float = e.position.x - g.hero.position.x
				var ddz: float = e.position.z - g.hero.position.z
				s2 += " [%s el=%s d=%.1f st=%d]" % [Enemy.KIND_NAMES[e.kind].substr(0, 5), Elem.NAMES[e.applied_element], sqrt(ddx * ddx + ddz * ddz) - e.radius, e.state]
		print(s2)
	var alive := 0
	for e in g.enemies:
		if e.alive:
			alive += 1
			_kinds_seen[e.kind] = true
			if e.frozen_time > 0.0:
				_saw_frozen_enemy = true
			if e.state == Enemy.ES.TELEGRAPH:
				_saw_enemy_telegraph = true
	if alive > _max_alive:
		_max_alive = alive
	if g.hero.hp < _min_hp:
		_min_hp = g.hero.hp
	if g.boss_active and g.boss.alive:
		if g.boss.state == Boss.BS.EXPOSED:
			_saw_core_exposed = true
		elif g.boss.shield and g.boss.phase >= 2:
			_saw_boss_shield = true
		if g.boss.state == Boss.BS.TELEGRAPH or g.boss.state == Boss.BS.TRANSITION:
			_saw_boss_telegraph = true
		if _debug and frame % 60 == 0:
			print("DBG f=%d hp=%.0f ph=%d st=%d shield=%s since=%d cd=%.2f hero=%d hpos=(%.1f,%.1f) bpos=(%.1f,%.1f) stam=%.0f danger=%d mv=(%.1f,%.1f) tdist=%.1f tgt=%s move=%d" % [frame, g.boss.hp, g.boss.phase, g.boss.state, str(g.boss.shield), g.boss.attacks_since_core, g.boss.cooldown, g.hero.state, g.hero.position.x, g.hero.position.z, g.boss.position.x, g.boss.position.z, g.hero.stamina, _dbg_danger, _dbg_mv.x, _dbg_mv.z, _dbg_tdist, str(_dbg_target), g.boss.pending_move])
		if _debug and g.boss.state == Boss.BS.EXPOSED and frame % 15 == 0:
			print("DBG exposed f=%d exp_t=%.2f hp=%.0f hero=%d skill_cd=%.2f skill_el=%s hero_pos=(%.1f,%.1f) tdist=%.2f danger=%d boss_el=%s burst=%.0f" % [frame, g.boss.state_t, g.boss.hp, g.hero.state, g.hero.skill_cd, Elem.NAMES[g.hero.skill_elem], g.hero.position.x, g.hero.position.z, _dbg_tdist, _dbg_danger, Elem.NAMES[g.boss.applied_element], g.hero.burst])

func _check_minor() -> void:
	var g = game
	var s = g.stats
	_check(s.max_combo_step == 3, "4-hit light combo lands", "max step=%d" % (s.max_combo_step + 1))
	_check(s.reactions[Elem.RXN_MELT] > 0, "reaction: melt", "n=%d" % s.reactions[Elem.RXN_MELT])
	_check(s.reactions[Elem.RXN_VAPORIZE] > 0, "reaction: vaporize", "n=%d" % s.reactions[Elem.RXN_VAPORIZE])
	_check(s.reactions[Elem.RXN_FREEZE] > 0, "reaction: freeze", "n=%d" % s.reactions[Elem.RXN_FREEZE])
	_check(s.reactions[Elem.RXN_OVERLOAD] > 0, "reaction: overload", "n=%d" % s.reactions[Elem.RXN_OVERLOAD])
	_check(s.reactions[Elem.RXN_SUPERCONDUCT] > 0, "reaction: superconduct", "n=%d" % s.reactions[Elem.RXN_SUPERCONDUCT])
	_check(s.reactions[Elem.RXN_SHOCK] > 0, "reaction: shock", "n=%d" % s.reactions[Elem.RXN_SHOCK])
	_check(_saw_frozen_enemy, "freeze stops an enemy")
	_check(s.bursts_used > 0, "burst is charged by hits and used", "used=%d" % s.bursts_used)
	_check(s.skills_used >= 4, "skill is reused after cooldown", "used=%d" % s.skills_used)
	_check(_kinds_seen[Enemy.SLIME] and _kinds_seen[Enemy.WISP] and _kinds_seen[Enemy.IMP], "all 3 enemy types appear")
	_check(_saw_enemy_telegraph, "enemies telegraph their attacks")
	_check(s.max_wave_reached == 3, "all 3 waves are played", "reached=%d" % s.max_wave_reached)
	_check(_saw_boss_telegraph, "boss telegraphs its attacks")
	_check(_saw_boss_shield, "boss raises its shield in phase 2+")
	_check(_saw_core_exposed, "boss opens its weak core")
	_check(s.core_hits > 0, "hits land on the exposed core", "n=%d" % s.core_hits)
	_check(s.phases_seen == 3, "boss reaches phase 3", "phases=%d" % s.phases_seen)
	_check(s.boss_defeated, "boss is defeated")
	_check(_max_alive <= g.enemy_cap(), "active enemies stay under the cap", "max=%d cap=%d" % [_max_alive, g.enemy_cap()])
	_check(g.hero.hp > 0.0, "hero survives", "hp=%.0f min=%.0f" % [g.hero.hp, _min_hp])
	_check(g.result_rank == "S" or g.result_rank == "A" or g.result_rank == "B", "clear rank is shown", "rank=%s time=%s" % [g.result_rank, g.time_text()])

# ------------------------------------------------------------------ bot

## Smart skill use with normal controls: do not waste an element on the same element,
## and save the fire skill for the reaction the run still needs (melt / overload).
## Nearest alive enemy within `max_d` whose applied element reacts with `el` (0 = any reacting).
func _nearest_react_target(g, hp: Vector3, el: int, want_applied: int, max_d: float):
	var best = null
	var best_d: float = max_d * max_d
	for e in g.enemies:
		if not e.alive:
			continue
		var ap: int = e.applied_element
		if want_applied != Elem.NONE:
			if ap != want_applied:
				continue
		elif Elem.react(el, ap) == 0:
			continue
		var dx: float = e.position.x - hp.x
		var dz: float = e.position.z - hp.z
		var d2: float = dx * dx + dz * dz
		if d2 < best_d:
			best_d = d2
			best = e
	return best

## Target the ready skill should walk to: first the reaction the run still needs
## (fire on a Volt Imp = overload, fire on a Cryo Wisp = melt), else any enemy the
## skill element reacts with.
func _preferred_skill_target(g, hp: Vector3, el: int):
	if el == Elem.FIRE:
		var s = g.stats
		var need_melt: bool = s.reactions[Elem.RXN_MELT] == 0
		var need_over: bool = s.reactions[Elem.RXN_OVERLOAD] == 0
		if need_melt or need_over:
			# Walk to the nearest Cryo Wisp / Volt Imp that still gives a missing reaction.
			var best = null
			var best_d := 900.0
			for e in g.enemies:
				if not e.alive:
					continue
				var ap: int = e.applied_element
				if not ((need_melt and ap == Elem.ICE) or (need_over and ap == Elem.LIGHTNING)):
					continue
				var dx: float = e.position.x - hp.x
				var dz: float = e.position.z - hp.z
				var d2: float = dx * dx + dz * dz
				if d2 < best_d:
					best_d = d2
					best = e
			if best != null:
				return best
			if _elem_waiting(g, Elem.ICE, null) or _elem_waiting(g, Elem.LIGHTNING, null):
				return null
	return _nearest_react_target(g, hp, el, Elem.NONE, 9.0)

func _elem_in_skill_range(g, pos: Vector3, elem: int) -> bool:
	for e in g.enemies:
		if not e.alive or e.applied_element != elem:
			continue
		var dx: float = e.position.x - pos.x
		var dz: float = e.position.z - pos.z
		var d: float = sqrt(dx * dx + dz * dz) - e.radius
		if d <= 3.3:
			return true
	return false

func _should_cast_skill(g, hero: Hero, target: Node, tdist: float) -> bool:
	if tdist > 3.5:
		return false
	var el: int = hero.skill_elem
	if target.is_boss:
		return target.applied_element != el
	var te: int = target.applied_element
	if te == Elem.NONE:
		return true
	if el == Elem.FIRE:
		var s = g.stats
		var need_melt: bool = s.reactions[Elem.RXN_MELT] == 0
		var need_over: bool = s.reactions[Elem.RXN_OVERLOAD] == 0
		if te == Elem.ICE and need_melt:
			return true
		if te == Elem.LIGHTNING and need_over:
			return true
		# A missing reaction target is still around: save fire until it is in the cone.
		if (need_melt and _elem_waiting(g, Elem.ICE, target)) or (need_over and _elem_waiting(g, Elem.LIGHTNING, target)):
			if need_melt and _elem_in_skill_range(g, hero.position, Elem.ICE):
				return true
			if need_over and _elem_in_skill_range(g, hero.position, Elem.LIGHTNING):
				return true
			return false
	if te == el or Elem.react(el, te) == 0:
		# Same element wastes the skill: hold only while a reacting target is near.
		return _nearest_react_target(g, hero.position, el, Elem.NONE, 9.0) == null
	return true

func _elem_waiting(g, elem: int, exclude) -> bool:
	for e in g.enemies:
		if e.alive and e != exclude and e.innate == elem:
			return true
	if not g.boss_active:
		for i in range(g.wave_head, g.wave_queue.size()):
			if Enemy.KIND_ELEM[g.wave_queue[i]] == elem:
				return true
	return false

func _bot() -> void:
	var g = game
	var hero: Hero = g.hero
	var hp: Vector3 = hero.position
	var danger := 0          # 0 safe, 1 move away, 2 dodge now
	var evade := Vector3.ZERO

	# ---- enemy threats ----
	for e in g.enemies:
		if not e.alive:
			continue
		var dx: float = hp.x - e.position.x
		var dz: float = hp.z - e.position.z
		var d: float = sqrt(dx * dx + dz * dz)
		if e.kind == Enemy.SLIME:
			if e.state == Enemy.ES.TELEGRAPH or (e.state == Enemy.ES.ATTACK and not e.hit_hero_done):
				if d < Enemy.SLIME_AOE + 0.6:
					danger = maxi(danger, 1)
					evade += Vector3(dx, 0.0, dz) if d > 0.05 else Vector3(1.0, 0.0, 0.0)
					if e.state == Enemy.ES.TELEGRAPH and e.state_t > Enemy.KIND_TELE[0] - 0.2 and d < Enemy.SLIME_AOE + 0.1:
						danger = 2
		elif e.kind == Enemy.WISP:
			if e.state == Enemy.ES.TELEGRAPH:
				var rx: float = hp.x - e.position.x
				var rz: float = hp.z - e.position.z
				var along: float = rx * e.attack_dir.x + rz * e.attack_dir.z
				var perp_s: float = rx * e.attack_dir.z - rz * e.attack_dir.x
				if along > -0.3 and along < Enemy.WISP_SHARD_LEN and absf(perp_s) < 1.5:
					danger = maxi(danger, 1)
					evade += Vector3(e.attack_dir.z, 0.0, -e.attack_dir.x) * (1.0 if perp_s >= 0.0 else -1.0)
					if e.state_t > Enemy.KIND_TELE[1] - 0.18 and absf(perp_s) < 1.1:
						danger = 2
		elif e.kind == Enemy.IMP:
			if e.state == Enemy.ES.TELEGRAPH:
				var rx2: float = hp.x - e.position.x
				var rz2: float = hp.z - e.position.z
				var along2: float = rx2 * e.attack_dir.x + rz2 * e.attack_dir.z
				var perp2: float = rx2 * e.attack_dir.z - rz2 * e.attack_dir.x
				if along2 > -0.5 and along2 < Enemy.IMP_DASH_LEN + 1.5 and absf(perp2) < 2.4:
					danger = maxi(danger, 1)
					evade += Vector3(e.attack_dir.z, 0.0, -e.attack_dir.x) * (1.0 if perp2 >= 0.0 else -1.0)
					if e.state_t > Enemy.KIND_TELE[2] - 0.18 and absf(perp2) < 1.9:
						danger = 2
			elif e.state == Enemy.ES.ATTACK and not e.hit_hero_done and d < 3.4:
				danger = maxi(danger, 2)
				var side: float = (hp.x - e.position.x) * e.attack_dir.z - (hp.z - e.position.z) * e.attack_dir.x
				evade += Vector3(e.attack_dir.z, 0.0, -e.attack_dir.x) * (1.0 if side >= 0.0 else -1.0)

	# ---- boss threats ----
	if g.boss_active and g.boss.alive:
		var b: Boss = g.boss
		var bx: float = hp.x - b.position.x
		var bz: float = hp.z - b.position.z
		var bd: float = sqrt(bx * bx + bz * bz)
		var bdir := Vector3(bx, 0.0, bz) / maxf(bd, 0.05)
		if b.state == Boss.BS.TELEGRAPH or b.state == Boss.BS.TRANSITION:
			var remain: float = b.tele_time - b.state_t
			match b.pending_move:
				Boss.M_SLAM:
					var sx: float = hp.x - b.slam_center.x
					var sz: float = hp.z - b.slam_center.z
					var sd: float = sqrt(sx * sx + sz * sz)
					if sd < Boss.SLAM_R + 0.9:
						danger = maxi(danger, 1)
						evade += (Vector3(sx, 0.0, sz) / maxf(sd, 0.05)) if sd > 0.4 else bdir
						if remain < 0.24 and sd < Boss.SLAM_R + 0.2:
							danger = 2
				Boss.M_COMET:
					for i in b.comet_count:
						var p: Vector3 = b.comet_pts[i]
						var cx: float = hp.x - p.x
						var cz: float = hp.z - p.z
						var cd: float = sqrt(cx * cx + cz * cz)
						if cd < Boss.COMET_R + 0.7:
							danger = maxi(danger, 1)
							evade += Vector3(cx, 0.0, cz) / maxf(cd, 0.05)
							if remain < 0.26 and cd < Boss.COMET_R:
								danger = 2
				Boss.M_DASH:
					var rx3: float = hp.x - b.position.x
					var rz3: float = hp.z - b.position.z
					var along3: float = rx3 * b.attack_dir.x + rz3 * b.attack_dir.z
					var perp3: float = rx3 * b.attack_dir.z - rz3 * b.attack_dir.x
					if along3 > -0.6 and along3 < Boss.DASH_LEN + 1.8 and absf(perp3) < Boss.DASH_WIDTH * 0.5 + 1.4:
						danger = maxi(danger, 1)
						evade += Vector3(b.attack_dir.z, 0.0, -b.attack_dir.x) * (1.0 if perp3 >= 0.0 else -1.0)
						if remain < 0.22:
							danger = 2
				Boss.M_SHOCK:
					if bd < Boss.SHOCK_R + 1.0:
						danger = maxi(danger, 1)
						evade += bdir
						if remain < 0.42 and bd < Boss.SHOCK_R + 0.4:
							danger = 2
				Boss.M_FAN:
					var n: int = Boss.FAN_COUNTS[b.phase - 1]
					for i in n:
						var d3: Vector3 = b.fan_dirs[i]
						var rx4: float = hp.x - b.position.x
						var rz4: float = hp.z - b.position.z
						var along4: float = rx4 * d3.x + rz4 * d3.z
						var perp4: float = rx4 * d3.z - rz4 * d3.x
						if along4 > 0.0 and along4 < Boss.FAN_LEN and absf(perp4) < Boss.FAN_WIDTH * 0.5 + 1.3:
							danger = maxi(danger, 1)
							evade += Vector3(d3.z, 0.0, -d3.x) * (1.0 if perp4 >= 0.0 else -1.0)
							if remain < 0.3:
								danger = 2
				Boss.M_NOVA:
					if bd < Boss.NOVA_R + 0.9:
						danger = maxi(danger, 1)
						evade += bdir
						if remain < 0.26 and bd < Boss.NOVA_R + 0.2:
							danger = 2
		elif b.state == Boss.BS.RING:
			if bd < Boss.SHOCK_R + 0.6 and bd > b.ring_r and bd - b.ring_r < 2.6:
				danger = maxi(danger, 2)
				evade += bdir
		elif b.state == Boss.BS.DASH:
			if bd < 4.4:
				danger = maxi(danger, 2)
				evade += Vector3(-b.attack_dir.z, 0.0, b.attack_dir.x) * (1.0 if (bx * -b.attack_dir.z + bz * b.attack_dir.x) >= 0.0 else -1.0)

	# ---- projectiles ----
	var fx: FxPool = g.fx
	for i in FxPool.MAX_PROJ:
		if fx._proj_on[i] == 1:
			var pp: Vector3 = fx._proj_pos[i]
			var pv: Vector3 = fx._proj_vel[i]
			var vlen: float = sqrt(pv.x * pv.x + pv.z * pv.z)
			if vlen < 0.01:
				continue
			var px: float = pv.x / vlen
			var pz2: float = pv.z / vlen
			var rx5: float = hp.x - pp.x
			var rz5: float = hp.z - pp.z
			var along5: float = rx5 * px + rz5 * pz2
			var perp5: float = rx5 * pz2 - rz5 * px
			if along5 > 0.0 and along5 < 7.5 and absf(perp5) < 2.1:
				danger = maxi(danger, 1)
				evade += Vector3(pz2, 0.0, -px) * (1.0 if perp5 >= 0.0 else -1.0)
				if along5 < 3.2 and danger < 2:
					danger = 2

	# ---- pick target ----
	var target: Node = null
	var tdist := 100000.0
	var tpos := Vector3.ZERO
	for e in g.enemies:
		if not e.alive:
			continue
		var ex: float = e.position.x - hp.x
		var ez: float = e.position.z - hp.z
		var d4: float = sqrt(ex * ex + ez * ez) - e.radius
		if d4 < tdist:
			tdist = d4
			target = e
			tpos = e.position
	if target == null and g.boss_active and g.boss.alive:
		var b2: Boss = g.boss
		target = b2
		tpos = b2.position
		tdist = sqrt((tpos.x - hp.x) * (tpos.x - hp.x) + (tpos.z - hp.z) * (tpos.z - hp.z)) - b2.radius
	# A ready skill walks to the enemy that gives the best reaction (like a player would).
	if target != null and not target.is_boss and hero.skill_cd <= 0.02:
		var pref = _preferred_skill_target(g, hp, hero.skill_elem)
		if pref != null:
			target = pref
			tpos = pref.position
			tdist = sqrt((tpos.x - hp.x) * (tpos.x - hp.x) + (tpos.z - hp.z) * (tpos.z - hp.z)) - pref.radius

	var mv := Vector3.ZERO
	var want_attack := false
	var want_skill := false
	var want_burst := false
	var sprint := false

	var can_dodge: bool = hero.stamina >= Hero.DODGE_COST and hero.state != Hero.HS.DODGE and hero.state != Hero.HS.BURST and hero.is_alive()
	var immune: bool = target != null and target.is_boss and target.is_immune()
	var dodging := danger >= 2 and can_dodge and frame - _last_dodge_tap >= 8

	if dodging:
		mv = evade
		_last_dodge_tap = frame
		_hold("dodge", 3)
	elif target != null:
		var dir: Vector3 = Vector3(tpos.x - hp.x, 0.0, tpos.z - hp.z)
		dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.ZERO
		if immune:
			# Boss is shielded: stay close, wait for the core window.
			if danger >= 1 and evade.length_squared() > 0.0001:
				mv = evade
			elif tdist > 2.4:
				mv = dir
			elif tdist < 1.4:
				mv = -dir
		else:
			# Offence: stay in melee range and keep attacking, even while sidestepping.
			if tdist > 0.35:
				mv = dir
				sprint = tdist > 9.0 and hero.stamina > 60.0
			elif danger >= 1 and evade.length_squared() > 0.0001:
				mv = evade
			if danger < 2 and hero.state != Hero.HS.DODGE:
				if tdist <= 3.5 and hero.skill_cd <= 0.02 and frame - _last_skill_tap >= 8:
					want_skill = _should_cast_skill(g, hero, target, tdist)
				if tdist <= 1.75 and frame - _last_attack_tap >= 4:
					want_attack = true
				if hero.burst >= Hero.BURST_COST and tdist <= Hero.BURST_RADIUS - 1.5 and frame - _last_burst_tap >= 10:
					# Burst uses the current skill element: do not waste it on the same element,
					# and let a ready skill go first so burst can react with it.
					if target.applied_element != hero.skill_elem and not (want_skill and hero.skill_cd <= 0.02):
						want_burst = true
	else:
		# Nothing to fight yet: drift toward the centre.
		if hp.length() > 3.0:
			mv = Vector3(-hp.x, 0.0, -hp.z).normalized()
		if danger >= 1 and evade.length_squared() > 0.0001:
			mv = evade
	if danger >= 1 and mv.length_squared() < 0.0001 and evade.length_squared() > 0.0001:
		mv = evade

	if mv.length_squared() > 0.0001:
		mv = mv.normalized()
	_dbg_danger = danger
	_dbg_mv = mv
	_dbg_tdist = tdist
	_dbg_target = target != null
	_move_keys(mv)
	_key("sprint", sprint)
	if want_attack:
		_last_attack_tap = frame
		_hold("attack", 3)
	if want_skill:
		_last_skill_tap = frame
		_hold("skill", 3)
	if want_burst:
		_last_burst_tap = frame
		_hold("burst", 3)
