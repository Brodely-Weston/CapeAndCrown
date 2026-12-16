extends SceneTree
## Stage 1.59: the sea clock. Docked (and ashore) a game minute passes each real second; under way the clock runs
## Settings.sea_clock() times faster (8 by default), and the crew eats by the game clock -- days at sea, not real
## seconds. Also: the port screen's provisioning buttons and the date.
##   godot --headless -s tests/sea_clock_test.gd
func _initialize() -> void:
	await process_frame
	var G = root.get_node("Game")
	var S = root.get_node("Settings")
	var E = root.get_node("Economy")
	var problems: Array = []
	G.start_scenario("seville")
	await create_timer(0.2).timeout
	while G._travelling: await process_frame
	for i in 10: await process_frame
	var m = current_scene
	print("CLOCK setting %.0fx" % S.sea_clock())
	if not m.ship.docked: problems.append("not docked at the start")
	if absf(G.rate() - 1.0) > 0.001: problems.append("docked rate %.2f" % G.rate())
	m.port_screen._tabs.current_tab = 2
	m.port_screen._refresh()
	await process_frame
	var nb := 0
	for c in m.port_screen._prov.get_children():
		if c.is_queued_for_deletion(): continue
		if c is Button and String(c.text).begins_with("Provision"): nb += 1
	print("PROVISION buttons %d" % nb)
	if nb != 3: problems.append("provision buttons %d" % nb)
	# under way
	m.port_screen.visible = false
	m._on_set_sail()
	for i in 5: await process_frame
	if not G.at_sea: problems.append("at_sea false under way")
	var r0: float = G.rate()
	var t0: float = G.total_minutes()
	var f0: float = E.carried("food")
	var w0 := Time.get_ticks_msec()
	await create_timer(3.0).timeout
	var real := (Time.get_ticks_msec() - w0) / 1000.0
	var gm: float = G.total_minutes() - t0
	var ate: float = f0 - E.carried("food")
	var expect: float = float(E.daily_rations(m.ship.crew_mix).food) * gm / 1440.0
	print("UNDER WAY rate %.1f: %.2f real s -> %.1f game min (%.2f per s); food eaten %.4f (expected %.4f)" % [r0, real, gm, gm / real, ate, expect])
	if absf(r0 - S.sea_clock()) > 0.001: problems.append("rate under way %.2f" % r0)
	if gm / real < S.sea_clock() * 0.8 or gm / real > S.sea_clock() * 1.2: problems.append("clock ran %.2f per s" % (gm / real))
	if absf(ate - expect) > maxf(0.002, expect * 0.25): problems.append("ate %.4f, expected %.4f" % [ate, expect])
	print("DATE %s (day %d)" % [G.date_text(), G.day])
	var save_day: int = G.day
	G.day = 306
	if G.date_text() != "1 Jan": problems.append("day 306 is %s" % G.date_text())
	G.day = 0
	if G.date_text() != "1 Mar": problems.append("day 0 is %s" % G.date_text())
	G.day = save_day
	print("SEA CLOCK PROBLEMS %s" % [problems])
	quit()
