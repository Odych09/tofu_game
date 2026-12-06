@tool
class_name DialogueSpeaker
extends Resource


enum VoiceMode { BLIP, CLIP, NONE }
enum BlipWave { SQUARE, TRIANGLE, SINE, NOISE }
enum PortraitSide { LEFT, RIGHT, CENTER }

@export var id: String = ""
@export var display_name: String = "???"
@export var color: Color = Color(1.0, 0.698, 0.059)
@export_multiline var notes: String = ""

@export_group("Voice")
@export var voice_mode: VoiceMode = VoiceMode.BLIP
@export var blip_sounds: Array[AudioStream] = []
@export var blip_wave: BlipWave = BlipWave.SQUARE
@export_range(80.0, 1200.0) var blip_frequency: float = 330.0
@export_range(0.25, 3.0) var blip_pitch: float = 1.0
@export_range(0.0, 0.5) var blip_pitch_variance: float = 0.1
@export_range(1, 6) var blip_every: int = 2
@export_range(-30.0, 6.0) var blip_volume_db: float = -8.0

@export_group("Text")
@export_range(0.1, 4.0) var speed_multiplier: float = 1.0

@export_group("Portrait")
@export var portraits: Dictionary[String, Texture2D] = {}
@export var default_mood: String = "neutral"
@export var side: PortraitSide = PortraitSide.LEFT

@export_group("Stage & Bubble")
@export_range(0.3, 2.0, 0.01) var stage_scale: float = 1.0
@export var stage_offset: Vector2 = Vector2.ZERO
@export var bubble_offset: Vector2 = Vector2(0, -50)


func get_key() -> String:
	return (id if id != "" else display_name).strip_edges().to_lower()


func get_portrait(mood: String, talking: bool) -> Texture2D:
	var m := mood if mood != "" else default_mood
	if talking and portraits.has(m + "_talk"):
		return portraits[m + "_talk"]
	if portraits.has(m):
		return portraits[m]
	if portraits.has(default_mood):
		return portraits[default_mood]
	if not portraits.is_empty():
		return portraits.values()[0]
	return null


func has_portrait() -> bool:
	return not portraits.is_empty()

@warning_ignore("integer_division")
static func make_adhoc(speaker_name: String) -> DialogueSpeaker:
	var s := DialogueSpeaker.new()
	s.display_name = speaker_name
	var h: int = absi(speaker_name.hash())
	s.color = Color.from_hsv(float(h % 360) / 360.0, 0.42, 1.0)
	s.blip_frequency = 210.0 + float(h % 260)
	s.blip_wave = ((h / 7) % 3) as BlipWave
	return s
