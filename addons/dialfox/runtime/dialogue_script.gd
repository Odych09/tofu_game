@tool
class_name DialogueScript
extends Resource

@export_multiline var text: String = ""
@export var speakers: Array[DialogueSpeaker] = []
@export var style: DialogueTheme
