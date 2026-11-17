extends Node3D
## Root of the generated hub dressing (see HubBuilder.gd). Builds once in _ready and flickers the
## torch lights without allocating per frame.

var _lights: Array[OmniLight3D] = []
var _bases := PackedFloat32Array()
var _t := 0.0


func _ready() -> void:
	var info := HubBuilder.build(self)
	_lights = info["lights"]
	_bases = info["bases"]


func _process(delta: float) -> void:
	_t += delta
	for i in range(_lights.size()):
		var phase := float(i) * 1.7
		var f := 1.0 + 0.07 * sin(_t * 7.3 + phase) + 0.04 * sin(_t * 13.1 + phase * 2.3)
		_lights[i].light_energy = _bases[i] * f
