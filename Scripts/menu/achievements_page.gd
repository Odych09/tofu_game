extends TvPage

const ROW_SCENE := preload("res://Scenes/menu/parts/achievement_row.tscn")

@onready var row_list: VBoxContainer = %RowList
@onready var count_label: Label = %CountLabel

var first_row: AchievementRow


func refresh() -> void:
	for child in row_list.get_children():
		child.free()
	first_row = null
	for data in Achievements.all_achievements():
		var row := ROW_SCENE.instantiate() as AchievementRow
		row_list.add_child(row)
		row.setup(data, Achievements.is_unlocked(data.id))
		if first_row == null:
			first_row = row
	count_label.text = "%d / %d UNLOCKED" % [Achievements.unlocked_count(), Achievements.total_count()]


func focus_first() -> void:
	if first_row:
		first_row.grab_focus()
