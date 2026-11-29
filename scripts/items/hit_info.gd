## HitInfo: a little "package" describing one hit.
##
## WHY a class instead of passing 5 arguments?
## The player builds one of these and hands it to whatever it hit
## (tree, rock, enemy later...). If we later add "element" or "knockback",
## we add a field here and nothing else has to change its function signature.
class_name HitInfo
extends RefCounted

var damage: float = 0.0
var is_crit: bool = false
## True when the player released the charge inside the "perfect" window.
var is_perfect: bool = false
## 0..1, how charged the attack was.
var charge: float = 0.0
## -1 = hit came from the right going left, +1 = going right.
var direction: float = 1.0
## Tool used (&"" = bare hands).
var tool_type: StringName = &""
## Who hit (so the target can find positions etc).
var source: Node2D
