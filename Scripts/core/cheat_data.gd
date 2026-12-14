class_name CheatData
extends Resource

enum Kind { TOGGLE, ONE_SHOT }

@export var id := &"new_cheat"
@export var code := "code"
@export var title := "NEW CHEAT"
@export_multiline var description := ""
@export var hint := ""
@export var kind := Kind.TOGGLE
@export var blocks_records := false
