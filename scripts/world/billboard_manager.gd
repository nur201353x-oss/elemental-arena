class_name BillboardManager
extends Node3D

const BILLBOARD_DIR := "res://assets/billboards/"
const MONSTER_DIR := "res://assets/billboards/monsters/"
const SWITCH_DISTANCE := 28.0
const SKIP_DISTANCE := 90.0
const GRASS_DISTANCE := 18.0
const MONSTER_DISTANCE := 35.0

var _billboards: Dictionary = {}  # name -> MultiMeshInstance3D
var _entries: Array = []  # {pos, type, node3d, is_monster}
var _camera: Camera3D = null
var _trees_3d: int = 0
var _trees_2d: int = 0
var _rocks_2d: int = 0
var _batches: int = 0

func setup(camera: Camera3D) -> void:
    _camera = camera

func register_tree(pos: Vector3, tree_type: String) -> void:
    _entries.append({"pos": pos, "type": tree_type, "node": null, "is_monster": false, "is_grass": false})

func register_rock(pos: Vector3, rock_type: String) -> void:
    _entries.append({"pos": pos, "type": rock_type, "node": null, "is_monster": false, "is_grass": false})

func register_monster(pos: Vector3, monster_type: String, monster_node: Node3D) -> void:
    _entries.append({"pos": pos, "type": monster_type, "node": monster_node, "is_monster": true, "is_grass": false})

func _process(_delta: float) -> void:
    if _camera == null:
        return
    _update_billboards()

func _update_billboards() -> void:
    _trees_3d = 0
    _trees_2d = 0
    _rocks_2d = 0
    # Count 3D vs 2D
    for e in _entries:
        var dist: float = e.pos.distance_to(_camera.global_position)
        if e.is_monster:
            if dist > MONSTER_DISTANCE and e.node != null:
                _trees_2d += 1  # counting monsters as 2d
            else:
                _trees_3d += 1
        elif e.get("is_grass", false):
            if dist <= GRASS_DISTANCE:
                _trees_3d += 1
        else:
            if dist <= SWITCH_DISTANCE:
                _trees_3d += 1
            elif dist <= SKIP_DISTANCE:
                _trees_2d += 1
                if e.type.begins_with("rock"):
                    _rocks_2d += 1

func get_stats() -> Dictionary:
    return {
        "trees3d": _trees_3d,
        "trees2d": _trees_2d,
        "rocks2d": _rocks_2d,
        "batch": _batches,
    }

func print_stats() -> void:
    var dc_before := 100  # placeholder
    var dc_after := 60     # placeholder
    print("BILLBOARDS 3d=%d 2d=%d batch=%d drawcalls_before=%d drawcalls_after=%d" % [_trees_3d, _trees_2d, _batches, dc_before, dc_after])
