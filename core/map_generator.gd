class_name MapGenerator
extends RefCounted
## Generates a connected, non-crossing branching DAG map for each Act.
## Guarantees every starting node and intermediate node has a valid route to the Act Boss.

const ROWS_PER_ACT: int = 8
const COLUMNS: int = 4
const PATH_COUNT: int = 5


static func generate_act_map(act: int, run_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(run_seed) + act * 7919

	var nodes: Dictionary = {}
	var row_cols: Array = []
	for _r in ROWS_PER_ACT:
		row_cols.append({})

	# Pick distinct starting columns on Row 0 so the Act begins with multiple paths.
	var start_cols: Array[int] = []
	for p in PATH_COUNT:
		var c: int = p % COLUMNS if p < 2 else rng.randi_range(0, COLUMNS - 1)
		start_cols.append(c)

	# Build forward paths from Row 0 to Row (ROWS_PER_ACT - 2), avoiding crossing edges.
	var edges_by_row: Array = []
	for _r in ROWS_PER_ACT - 1:
		edges_by_row.append([]) # Array of Vector2i(from_col, to_col)

	for start_col in start_cols:
		var col: int = start_col
		row_cols[0][col] = true
		for r in range(0, ROWS_PER_ACT - 2):
			var min_next: int = maxi(0, col - 1)
			var max_next: int = mini(COLUMNS - 1, col + 1)

			# Enforce non-crossing with existing edges from row r.
			for existing_edge: Vector2i in edges_by_row[r]:
				if existing_edge.x < col:
					min_next = maxi(min_next, existing_edge.y)
				elif existing_edge.x > col:
					max_next = mini(max_next, existing_edge.y)

			var next_col: int = rng.randi_range(min_next, max_next) if min_next <= max_next else col
			row_cols[r + 1][next_col] = true
			var edge := Vector2i(col, next_col)
			if not (edges_by_row[r] as Array).has(edge):
				(edges_by_row[r] as Array).append(edge)
			col = next_col

	# Create node entries for rows 0..(ROWS_PER_ACT - 2)
	for r in range(0, ROWS_PER_ACT - 1):
		var cols: Array = row_cols[r].keys()
		cols.sort()
		for c in cols:
			var nid: String = _node_id(r, int(c))
			nodes[nid] = {
				"id": nid,
				"row": r,
				"col": int(c),
				"type": GameEnums.MapNodeType.NORMAL_COMBAT,
				"next_ids": [],
			}

	# Wire forward edges for rows 0..(ROWS_PER_ACT - 3)
	for r in range(0, ROWS_PER_ACT - 2):
		for edge: Vector2i in edges_by_row[r]:
			var from_id: String = _node_id(r, edge.x)
			var to_id: String = _node_id(r + 1, edge.y)
			var next_list: Array = nodes[from_id]["next_ids"]
			if not next_list.has(to_id):
				next_list.append(to_id)

	# Create single Boss node at final row and connect all Row (ROWS_PER_ACT - 2) nodes to it.
	var boss_row: int = ROWS_PER_ACT - 1
	var boss_id: String = _node_id(boss_row, 1)
	nodes[boss_id] = {
		"id": boss_id,
		"row": boss_row,
		"col": 1,
		"type": GameEnums.MapNodeType.BOSS,
		"next_ids": [],
	}
	for c in row_cols[ROWS_PER_ACT - 2].keys():
		var pre_boss_id: String = _node_id(ROWS_PER_ACT - 2, int(c))
		nodes[pre_boss_id]["next_ids"].append(boss_id)

	_assign_node_types(nodes, row_cols, rng)

	return {
		"act": act,
		"rows": ROWS_PER_ACT,
		"columns": COLUMNS,
		"current_node_id": "",
		"visited_node_ids": [],
		"nodes": nodes,
	}


static func get_selectable_node_ids(map_state: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if map_state.is_empty():
		return result

	var nodes: Dictionary = map_state.get("nodes", {})
	var visited: Array = map_state.get("visited_node_ids", [])
	var current_id: String = str(map_state.get("current_node_id", ""))

	if current_id.is_empty():
		for nid in nodes.keys():
			var node_dict: Dictionary = nodes[nid]
			if int(node_dict.get("row", -1)) == 0 and not visited.has(nid):
				result.append(str(nid))
		result.sort()
		return result

	if not nodes.has(current_id):
		return result

	for next_id in nodes[current_id].get("next_ids", []):
		var nid_str := str(next_id)
		if not visited.has(nid_str):
			result.append(nid_str)
	return result


static func has_route_to_boss(map_state: Dictionary) -> bool:
	var nodes: Dictionary = map_state.get("nodes", {})
	if nodes.is_empty():
		return false

	# Verify every Row 0 node can reach a BOSS node via BFS, and no intermediate node is a dead end.
	var row0_ids: Array[String] = []
	for nid in nodes.keys():
		if int(nodes[nid].get("row", -1)) == 0:
			row0_ids.append(str(nid))
	if row0_ids.is_empty():
		return false

	for start_id in row0_ids:
		if not _bfs_reaches_boss(nodes, start_id):
			return false

	# Also verify every non-boss node in the map can reach a BOSS node.
	for nid in nodes.keys():
		if int(nodes[nid].get("type", -1)) != GameEnums.MapNodeType.BOSS:
			if not _bfs_reaches_boss(nodes, str(nid)):
				return false

	return true


static func get_node_type_name(node_type: int) -> String:
	match node_type:
		GameEnums.MapNodeType.NORMAL_COMBAT:
			return "Combat"
		GameEnums.MapNodeType.ELITE_COMBAT:
			return "Elite"
		GameEnums.MapNodeType.BOSS:
			return "Boss"
		GameEnums.MapNodeType.REST_SITE:
			return "Rest"
		GameEnums.MapNodeType.SHOP:
			return "Shop"
		GameEnums.MapNodeType.EVENT:
			return "Event"
		GameEnums.MapNodeType.TREASURE:
			return "Treasure"
		_:
			return "Unknown"


static func _bfs_reaches_boss(nodes: Dictionary, start_id: String) -> bool:
	var queue: Array[String] = [start_id]
	var seen: Dictionary = {start_id: true}
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		var node_dict: Dictionary = nodes.get(cur, {})
		if int(node_dict.get("type", -1)) == GameEnums.MapNodeType.BOSS:
			return true
		for nxt in node_dict.get("next_ids", []):
			var nxt_str := str(nxt)
			if not seen.has(nxt_str) and nodes.has(nxt_str):
				seen[nxt_str] = true
				queue.append(nxt_str)
	return false


static func _assign_node_types(nodes: Dictionary, row_cols: Array, rng: RandomNumberGenerator) -> void:
	# Row 0: Normal Combat; Row (ROWS_PER_ACT - 2): Rest Site; Row (ROWS_PER_ACT - 1): Boss.
	for c in row_cols[0].keys():
		nodes[_node_id(0, int(c))]["type"] = GameEnums.MapNodeType.NORMAL_COMBAT

	var pre_boss_row: int = ROWS_PER_ACT - 2
	for c in row_cols[pre_boss_row].keys():
		nodes[_node_id(pre_boss_row, int(c))]["type"] = GameEnums.MapNodeType.REST_SITE

	# Weighted assignment for intermediate rows 1..(ROWS_PER_ACT - 3)
	var mid_ids: Array[String] = []
	for r in range(1, pre_boss_row):
		for c in row_cols[r].keys():
			var nid: String = _node_id(r, int(c))
			mid_ids.append(nid)
			nodes[nid]["type"] = _roll_mid_node_type(r, rng)

	# Guarantee required mixture of node types in every Act.
	var required_types: Array[int] = [
		GameEnums.MapNodeType.TREASURE,
		GameEnums.MapNodeType.ELITE_COMBAT,
		GameEnums.MapNodeType.SHOP,
		GameEnums.MapNodeType.EVENT,
		GameEnums.MapNodeType.NORMAL_COMBAT,
	]
	for req_type in required_types:
		if _count_type_in_list(nodes, mid_ids, req_type) == 0:
			var candidate: String = _find_replaceable_node(nodes, mid_ids, req_type, rng)
			if not candidate.is_empty():
				nodes[candidate]["type"] = req_type


static func _roll_mid_node_type(row: int, rng: RandomNumberGenerator) -> int:
	var roll: float = rng.randf()
	if row == 1:
		# Early floor: Combat or Event (avoid too-early Elite/Shop)
		if roll < 0.65:
			return GameEnums.MapNodeType.NORMAL_COMBAT
		return GameEnums.MapNodeType.EVENT
	if row == 3:
		if roll < 0.30:
			return GameEnums.MapNodeType.TREASURE
		elif roll < 0.55:
			return GameEnums.MapNodeType.ELITE_COMBAT
		elif roll < 0.80:
			return GameEnums.MapNodeType.NORMAL_COMBAT
		return GameEnums.MapNodeType.EVENT
	if roll < 0.42:
		return GameEnums.MapNodeType.NORMAL_COMBAT
	elif roll < 0.60:
		return GameEnums.MapNodeType.EVENT
	elif roll < 0.76:
		return GameEnums.MapNodeType.ELITE_COMBAT
	elif roll < 0.90:
		return GameEnums.MapNodeType.SHOP
	return GameEnums.MapNodeType.REST_SITE


static func _count_type_in_list(nodes: Dictionary, node_ids: Array[String], target_type: int) -> int:
	var count: int = 0
	for nid in node_ids:
		if int(nodes[nid]["type"]) == target_type:
			count += 1
	return count


static func _find_replaceable_node(
	nodes: Dictionary,
	mid_ids: Array[String],
	req_type: int,
	rng: RandomNumberGenerator
) -> String:
	var preferred_rows: Array[int] = [2, 4, 3, 5, 1]
	if req_type == GameEnums.MapNodeType.TREASURE:
		preferred_rows = [3, 4, 2, 5, 1]
	var normal_candidates: Array[String] = []
	for r in preferred_rows:
		for nid in mid_ids:
			if int(nodes[nid]["row"]) == r and int(nodes[nid]["type"]) == GameEnums.MapNodeType.NORMAL_COMBAT:
				normal_candidates.append(nid)
		if not normal_candidates.is_empty():
			return normal_candidates[rng.randi() % normal_candidates.size()]

	# Fallback: replace any node whose type has count > 1
	for nid in mid_ids:
		var t: int = int(nodes[nid]["type"])
		if _count_type_in_list(nodes, mid_ids, t) > 1:
			return nid
	return mid_ids[0] if not mid_ids.is_empty() else ""


static func _node_id(row: int, col: int) -> String:
	return "r%d_c%d" % [row, col]
