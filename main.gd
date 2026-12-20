
extends Control

const SAVE_PATH = "user://dog_clicker_save.cfg"
const ACCESSORY_FOLDER = "res://assets/accessories/"

var coins: int = 0
var click_power: int = 1
var upgrade_cost: int = 25

var dog_level: int = 1
var dog_xp: int = 0
var level_label: Label
var xp_bar: ProgressBar
var xp_label: Label

var dog_stage: Control
var evolution_aura: Panel
var evolution_label: Label
var current_evolution: int = 0

var balance_label: Label
var power_label: Label
var upgrade_button: Button
var dog_button: TextureButton
var shop_items_container: VBoxContainer
var shop_status: Label
var stands_grid: GridContainer
var shop_panel: PanelContainer
var shop_toggle_button: Button
var game_font: Font

var daily_reward_button: Button
var passive_upgrade_button: Button
var passive_income_label: Label
var passive_timer: Timer
var passive_save_counter: int = 0
var passive_level: int = 0
var daily_streak: int = 0
var last_daily_claim_day: int = -1
var last_seen_unix: int = 0
var offline_earnings_message: String = ""

var achievements_button: Button
var achievements_panel: PanelContainer
var achievements_list: VBoxContainer
var achievement_popup: PanelContainer
var achievement_popup_title: Label
var achievement_popup_description: Label
var achievement_popup_timer: Timer
var achievement_popup_queue: Array[Dictionary] = []
var achievement_popup_busy: bool = false

var total_clicks: int = 0
var unlocked_achievements: Array[String] = []
var claimed_achievements: Array[String] = []

var achievements: Array[Dictionary] = [
	{"id": "first_click", "name": "Первый лайк", "description": "Нажми на собаку 1 раз", "type": "clicks", "target": 1, "reward": 50},
	{"id": "dog_friend", "name": "Любитель собак", "description": "Нажми на собаку 100 раз", "type": "clicks", "target": 100, "reward": 100},
	{"id": "rich", "name": "Богач", "description": "Накопи 1 000 монет одновременно", "type": "coins", "target": 1000, "reward": 200},
	{"id": "loyal_friend", "name": "Верный друг", "description": "Нажми на собаку 1 000 раз", "type": "clicks", "target": 1000, "reward": 500},
	{"id": "legend", "name": "Легенда", "description": "Достигни 10 уровня собаки", "type": "level", "target": 10, "reward": 1000}
]

var owned_accessories: Array[String] = []
var equipped_accessories: Dictionary = {
	"head": "",
	"eyes": "",
	"neck": "",
	"body": ""
}

var accessories: Array[Dictionary] = [
	{"id": "crown", "name": "Золотая корона", "emoji": "👑", "price": 100, "file": "crown.png", "slot": "head"},
	{"id": "glasses", "name": "Солнцезащитные очки", "emoji": "🕶️", "price": 250, "file": "sunglasses.png", "slot": "eyes"},
	{"id": "bandana", "name": "Красная бандана", "emoji": "🔴", "price": 500, "file": "bandana.png", "slot": "neck"},
	{"id": "chain", "name": "Золотая цепочка", "emoji": "📿", "price": 1000, "file": "gold_chain.png", "slot": "neck"},
	{"id": "spiked_collar", "name": "Ошейник с шипами", "emoji": "🐾", "price": 1500, "file": "spiked_collar.png", "slot": "neck"},
	{"id": "hoodie", "name": "Чёрная худи", "emoji": "🧥", "price": 2500, "file": "hoodie.png", "slot": "body"}
]

var casino_button: Button
var casino_panel: PanelContainer
var casino_balance_label: Label
var casino_bet_label: Label
var casino_result_label: Label
var casino_free_spins_label: Label
var casino_spin_button: Button
var casino_reels: Array[Label] = []
var casino_timer: Timer

var casino_bets: Array[int] = [100, 500, 1000, 5000]
var casino_bet_index: int = 0
var casino_free_spins: int = 0
var casino_spinning: bool = false
var casino_spin_ticks: int = 0

const CASINO_SYMBOLS: Array[String] = [
	"🐾", "🦴", "🐶", "🏠", "🕶️", "👑", "⭐", "💎"
]
const CASINO_SCATTER = "⭐"
const CASINO_WILD = "💎"


func _ready() -> void:
	randomize()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1920, 1080))

	load_game()

	if ResourceLoader.exists("res://assets/Nunito-Bold.ttf"):
		game_font = load("res://assets/Nunito-Bold.ttf")

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	create_background()
	create_game_interface()
	create_achievement_interface()
	create_casino_interface()

	refresh_everything()
	update_evolution(true)
	check_achievements()

	if offline_earnings_message != "":
		shop_status.text = offline_earnings_message

	passive_timer = Timer.new()
	passive_timer.wait_time = 1.0
	passive_timer.timeout.connect(_on_passive_timer_timeout)
	add_child(passive_timer)
	passive_timer.start()

	casino_timer = Timer.new()
	casino_timer.wait_time = 0.12
	casino_timer.timeout.connect(_on_casino_timer_timeout)
	add_child(casino_timer)


func create_background() -> void:
	var background := TextureRect.new()

	if ResourceLoader.exists("res://assets/backyard.png"):
		background.texture = load("res://assets/backyard.png")
	else:
		push_error("Не найден assets/backyard.png")

	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)


func create_game_interface() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var main_layout := HBoxContainer.new()
	main_layout.add_theme_constant_override("separation", 26)
	center.add_child(main_layout)

	create_dog_panel(main_layout)
	create_shop_panel(main_layout)
	create_shop_toggle_button()


func create_dog_panel(parent: Node) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 930)
	panel.add_theme_stylebox_override("panel", make_panel_style())
	parent.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 7)
	panel.add_child(layout)

	var title := make_label("DOG CLICKER", 40, "#344C36")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(title)

	balance_label = make_label("🪙  0", 30, "#B88925")
	balance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(balance_label)

	level_label = make_label("⭐ УРОВЕНЬ 1", 21, "#B88925")
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(level_label)

	xp_bar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(430, 20)
	xp_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	xp_bar.min_value = 0
	xp_bar.max_value = 50
	xp_bar.value = 0
	xp_bar.show_percentage = false
	layout.add_child(xp_bar)

	xp_label = make_label("Опыт: 0 / 50 XP", 14, "#60745F")
	xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(xp_label)

	dog_stage = Control.new()
	dog_stage.custom_minimum_size = Vector2(560, 265)
	dog_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(dog_stage)

	evolution_aura = Panel.new()
	evolution_aura.set_anchors_preset(Control.PRESET_CENTER)
	evolution_aura.offset_left = -210
	evolution_aura.offset_top = -105
	evolution_aura.offset_right = 210
	evolution_aura.offset_bottom = 105
	evolution_aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dog_stage.add_child(evolution_aura)

	dog_button = TextureButton.new()
	dog_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dog_button.ignore_texture_size = true
	dog_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED

	if ResourceLoader.exists("res://assets/dog_transparent.png"):
		dog_button.texture_normal = load("res://assets/dog_transparent.png")
	else:
		push_error("Не найден assets/dog_transparent.png")

	dog_button.pressed.connect(click_dog)
	dog_stage.add_child(dog_button)

	evolution_label = make_label("ОБЫЧНЫЙ ПЁС", 16, "#60745F")
	evolution_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	evolution_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	evolution_label.offset_left = -180
	evolution_label.offset_top = -32
	evolution_label.offset_right = 180
	evolution_label.offset_bottom = -5
	evolution_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dog_stage.add_child(evolution_label)

	var collection_title := make_label("КОЛЛЕКЦИЯ АКСЕССУАРОВ", 20, "#344C36")
	collection_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(collection_title)

	stands_grid = GridContainer.new()
	stands_grid.columns = 3
	stands_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stands_grid.add_theme_constant_override("h_separation", 10)
	stands_grid.add_theme_constant_override("v_separation", 8)
	layout.add_child(stands_grid)
	create_accessory_stands()

	power_label = make_label("Сила клика: 1", 21, "#344C36")
	power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(power_label)

	upgrade_button = Button.new()
	upgrade_button.custom_minimum_size = Vector2(340, 64)
	upgrade_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	upgrade_button.add_theme_font_size_override("font_size", 19)
	upgrade_button.add_theme_stylebox_override("normal", make_button_style("#659B62"))
	upgrade_button.add_theme_stylebox_override("hover", make_button_style("#78B574"))
	upgrade_button.add_theme_stylebox_override("pressed", make_button_style("#477B49"))
	apply_font(upgrade_button)
	upgrade_button.pressed.connect(buy_upgrade)
	layout.add_child(upgrade_button)

	create_bonus_controls(layout)


func create_achievement_interface() -> void:
	achievements_button = Button.new()
	achievements_button.text = "🏆"
	achievements_button.custom_minimum_size = Vector2(66, 62)
	achievements_button.anchor_left = 1.0
	achievements_button.anchor_right = 1.0
	achievements_button.offset_left = -90
	achievements_button.offset_right = -24
	achievements_button.offset_top = 24
	achievements_button.offset_bottom = 86
	achievements_button.add_theme_font_size_override("font_size", 30)
	achievements_button.add_theme_stylebox_override("normal", make_button_style("#D6A94B"))
	achievements_button.add_theme_stylebox_override("hover", make_button_style("#E5BA60"))
	achievements_button.add_theme_stylebox_override("pressed", make_button_style("#B88925"))
	apply_font(achievements_button)
	achievements_button.pressed.connect(toggle_achievements_panel)
	add_child(achievements_button)

	achievements_panel = PanelContainer.new()
	achievements_panel.custom_minimum_size = Vector2(430, 650)
	achievements_panel.anchor_left = 1.0
	achievements_panel.anchor_right = 1.0
	achievements_panel.anchor_top = 0.0
	achievements_panel.anchor_bottom = 1.0
	achievements_panel.offset_left = -454
	achievements_panel.offset_right = -24
	achievements_panel.offset_top = 100
	achievements_panel.offset_bottom = -24
	achievements_panel.add_theme_stylebox_override("panel", make_panel_style())
	achievements_panel.visible = false
	achievements_panel.z_index = 50
	add_child(achievements_panel)

	var panel_layout := VBoxContainer.new()
	panel_layout.add_theme_constant_override("separation", 12)
	achievements_panel.add_child(panel_layout)

	var header := HBoxContainer.new()
	panel_layout.add_child(header)

	var heading := make_label("🏆 ДОСТИЖЕНИЯ", 24, "#344C36")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(heading)

	var close_button := Button.new()
	close_button.text = "✕"
	close_button.custom_minimum_size = Vector2(44, 42)
	close_button.add_theme_font_size_override("font_size", 20)
	close_button.add_theme_stylebox_override("normal", make_button_style("#B87954"))
	close_button.add_theme_stylebox_override("hover", make_button_style("#CA8D68"))
	apply_font(close_button)
	close_button.pressed.connect(close_achievements_panel)
	header.add_child(close_button)

	var subtitle := make_label("Выполняй задания и забирай монеты!", 14, "#60745F")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel_layout.add_child(subtitle)
	panel_layout.add_child(HSeparator.new())

	achievements_list = VBoxContainer.new()
	achievements_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	achievements_list.add_theme_constant_override("separation", 10)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_layout.add_child(scroll)
	scroll.add_child(achievements_list)

	achievement_popup = PanelContainer.new()
	achievement_popup.anchor_left = 1.0
	achievement_popup.anchor_right = 1.0
	achievement_popup.anchor_top = 1.0
	achievement_popup.anchor_bottom = 1.0
	achievement_popup.offset_left = -430
	achievement_popup.offset_right = -24
	achievement_popup.offset_top = -135
	achievement_popup.offset_bottom = -24
	achievement_popup.z_index = 200
	achievement_popup.add_theme_stylebox_override("panel", make_achievement_popup_style())
	achievement_popup.visible = false
	achievement_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(achievement_popup)

	var popup_layout := HBoxContainer.new()
	popup_layout.add_theme_constant_override("separation", 12)
	achievement_popup.add_child(popup_layout)

	var trophy := make_label("🏆", 36, "#D6A94B")
	trophy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	popup_layout.add_child(trophy)

	var popup_text_layout := VBoxContainer.new()
	popup_text_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	popup_text_layout.alignment = BoxContainer.ALIGNMENT_CENTER
	popup_layout.add_child(popup_text_layout)

	achievement_popup_title = make_label("ДОСТИЖЕНИЕ ОТКРЫТО!", 17, "#9A6B1F")
	popup_text_layout.add_child(achievement_popup_title)

	achievement_popup_description = make_label("Название достижения", 14, "#344C36")
	achievement_popup_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	popup_text_layout.add_child(achievement_popup_description)

	achievement_popup_timer = Timer.new()
	achievement_popup_timer.one_shot = true
	achievement_popup_timer.wait_time = 2.0
	achievement_popup_timer.timeout.connect(hide_achievement_popup)
	add_child(achievement_popup_timer)


func make_achievement_popup_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#FFF4D9")
	style.set_corner_radius_all(18)
	style.set_content_margin_all(14)
	style.set_border_width_all(3)
	style.border_color = Color("#D6A94B")
	style.shadow_color = Color(0, 0, 0, 0.25)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 4)
	return style


func toggle_achievements_panel() -> void:
	achievements_panel.visible = not achievements_panel.visible
	if achievements_panel.visible:
		shop_panel.visible = false
		shop_toggle_button.visible = true
		casino_panel.visible = false
		refresh_achievements_list()


func close_achievements_panel() -> void:
	achievements_panel.visible = false


func get_achievement_progress(achievement: Dictionary) -> int:
	var achievement_type := str(achievement["type"])
	var target := int(achievement["target"])
	match achievement_type:
		"clicks":
			return mini(total_clicks, target)
		"coins":
			return mini(coins, target)
		"level":
			return mini(dog_level, target)
	return 0


func check_achievements() -> void:
	for achievement in achievements:
		var achievement_id := str(achievement["id"])
		if unlocked_achievements.has(achievement_id):
			continue

		if get_achievement_progress(achievement) >= int(achievement["target"]):
			unlocked_achievements.append(achievement_id)
			achievement_popup_queue.append({
				"name": str(achievement["name"]),
				"reward": int(achievement["reward"])
			})
			show_next_achievement_popup()
			save_game()

	if is_instance_valid(achievements_panel) and achievements_panel.visible:
		refresh_achievements_list()


func refresh_achievements_list() -> void:
	if not is_instance_valid(achievements_list):
		return

	for child in achievements_list.get_children():
		achievements_list.remove_child(child)
		child.queue_free()

	for achievement in achievements:
		var achievement_id := str(achievement["id"])
		var reward := int(achievement["reward"])
		var target := int(achievement["target"])
		var unlocked := unlocked_achievements.has(achievement_id)
		var claimed := claimed_achievements.has(achievement_id)
		var progress := get_achievement_progress(achievement)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", make_shop_card_style())
		achievements_list.add_child(card)

		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 5)
		card.add_child(content)

		var title_row := HBoxContainer.new()
		content.add_child(title_row)

		var title := make_label(("🏆  " if unlocked else "🔒  ") + str(achievement["name"]), 17, "#344C36")
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_row.add_child(title)

		title_row.add_child(make_label("+" + str(reward) + " 🪙", 14, "#B88925"))
		content.add_child(make_label(str(achievement["description"]), 13, "#60745F"))
		content.add_child(make_label("Прогресс: " + str(progress) + " / " + str(target), 12, "#60745F"))

		var progress_bar := ProgressBar.new()
		progress_bar.custom_minimum_size = Vector2(0, 13)
		progress_bar.min_value = 0
		progress_bar.max_value = target
		progress_bar.value = progress
		progress_bar.show_percentage = false
		content.add_child(progress_bar)

		var claim_button := Button.new()
		claim_button.custom_minimum_size = Vector2(0, 38)
		claim_button.add_theme_font_size_override("font_size", 13)
		apply_font(claim_button)

		if claimed:
			claim_button.text = "✓ НАГРАДА ПОЛУЧЕНА"
			claim_button.disabled = true
			claim_button.add_theme_stylebox_override("normal", make_button_style("#999999"))
		elif unlocked:
			claim_button.text = "ЗАБРАТЬ НАГРАДУ · " + str(reward) + " 🪙"
			claim_button.add_theme_stylebox_override("normal", make_button_style("#659B62"))
			claim_button.pressed.connect(claim_achievement.bind(achievement_id))
		else:
			claim_button.text = "ЕЩЁ НЕ ВЫПОЛНЕНО"
			claim_button.disabled = true
			claim_button.add_theme_stylebox_override("normal", make_button_style("#B8B8B8"))

		content.add_child(claim_button)


func claim_achievement(achievement_id: String) -> void:
	if not unlocked_achievements.has(achievement_id) or claimed_achievements.has(achievement_id):
		return

	for achievement in achievements:
		if str(achievement["id"]) == achievement_id:
			var reward := int(achievement["reward"])
			coins += reward
			claimed_achievements.append(achievement_id)
			shop_status.text = "🏆 Получена награда: +" + str(reward) + " монет!"
			refresh_everything()
			refresh_achievements_list()
			save_game()
			return


func show_next_achievement_popup() -> void:
	if achievement_popup_busy or achievement_popup_queue.is_empty():
		return
	if not is_instance_valid(achievement_popup):
		return

	var notification: Dictionary = achievement_popup_queue.pop_front()
	achievement_popup_busy = true
	achievement_popup_title.text = "🏆 ДОСТИЖЕНИЕ ОТКРЫТО!"
	achievement_popup_description.text = str(notification["name"]) + " · +" + str(notification["reward"]) + " монет"
	achievement_popup.modulate.a = 1.0
	achievement_popup.visible = true
	achievement_popup_timer.start()


func hide_achievement_popup() -> void:
	if not is_instance_valid(achievement_popup):
		return
	var tween := create_tween()
	tween.tween_property(achievement_popup, "modulate:a", 0.0, 0.25)
	tween.finished.connect(_on_achievement_popup_hidden)


func _on_achievement_popup_hidden() -> void:
	achievement_popup.visible = false
	achievement_popup.modulate.a = 1.0
	achievement_popup_busy = false
	show_next_achievement_popup()


func get_evolution_stage() -> int:
	if dog_level >= 30:
		return 4
	elif dog_level >= 20:
		return 3
	elif dog_level >= 10:
		return 2
	elif dog_level >= 5:
		return 1
	return 0


func get_evolution_name() -> String:
	match get_evolution_stage():
		1:
			return "ЗОЛОТОЙ ПЁС"
		2:
			return "ЭЛИТНЫЙ ПЁС"
		3:
			return "ЛЕГЕНДАРНЫЙ ПЁС"
		4:
			return "КОРОЛЕВСКИЙ ПЁС"
	return "ОБЫЧНЫЙ ПЁС"


func get_evolution_color() -> Color:
	match get_evolution_stage():
		1:
			return Color("#FFD34E")
		2:
			return Color("#55DDEE")
		3:
			return Color("#B47AFF")
		4:
			return Color("#FFC52E")
	return Color("#FFFFFF")


func get_evolution_scale() -> float:
	match get_evolution_stage():
		1:
			return 1.0
		2:
			return 1.04
		3:
			return 1.08
		4:
			return 1.12
	return 1.0


func update_evolution(silent: bool = false) -> void:
	if not is_instance_valid(dog_button):
		return

	var new_stage := get_evolution_stage()
	var changed := new_stage != current_evolution
	current_evolution = new_stage
	var evolution_color := get_evolution_color()

	dog_button.modulate = evolution_color
	dog_button.scale = Vector2.ONE * get_evolution_scale()
	dog_button.pivot_offset = dog_button.size / 2

	evolution_label.text = get_evolution_name()
	evolution_label.add_theme_color_override("font_color", evolution_color)

	var aura_style := StyleBoxFlat.new()
	aura_style.bg_color = Color(0, 0, 0, 0)
	aura_style.set_corner_radius_all(100)
	aura_style.border_color = evolution_color

	if new_stage == 0:
		aura_style.border_color = Color(0, 0, 0, 0)
	else:
		aura_style.set_border_width_all(5)

	evolution_aura.add_theme_stylebox_override("panel", aura_style)

	if changed and not silent:
		play_evolution_effect()
		shop_status.text = "🎉 ЭВОЛЮЦИЯ! Твоя собака стала: " + get_evolution_name()


func play_evolution_effect() -> void:
	if not is_instance_valid(dog_button):
		return

	var tween := create_tween()
	tween.tween_property(dog_button, "scale", Vector2.ONE * (get_evolution_scale() * 1.2), 0.2)
	tween.tween_property(dog_button, "scale", Vector2.ONE * get_evolution_scale(), 0.2)

	if is_instance_valid(evolution_aura):
		var aura_tween := create_tween()
		evolution_aura.modulate.a = 0.3
		aura_tween.tween_property(evolution_aura, "modulate:a", 1.0, 0.35)


func create_bonus_controls(parent: VBoxContainer) -> void:
	var bonus_row := HBoxContainer.new()
	bonus_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bonus_row.add_theme_constant_override("separation", 10)
	parent.add_child(bonus_row)

	daily_reward_button = Button.new()
	daily_reward_button.custom_minimum_size = Vector2(285, 58)
	daily_reward_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	daily_reward_button.add_theme_font_size_override("font_size", 15)
	daily_reward_button.add_theme_stylebox_override("normal", make_button_style("#D6A94B"))
	daily_reward_button.add_theme_stylebox_override("hover", make_button_style("#E5BA60"))
	apply_font(daily_reward_button)
	daily_reward_button.pressed.connect(claim_daily_reward)
	bonus_row.add_child(daily_reward_button)

	passive_upgrade_button = Button.new()
	passive_upgrade_button.custom_minimum_size = Vector2(285, 58)
	passive_upgrade_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	passive_upgrade_button.add_theme_font_size_override("font_size", 14)
	passive_upgrade_button.add_theme_stylebox_override("normal", make_button_style("#659B62"))
	passive_upgrade_button.add_theme_stylebox_override("hover", make_button_style("#78B574"))
	apply_font(passive_upgrade_button)
	passive_upgrade_button.pressed.connect(buy_passive_upgrade)
	bonus_row.add_child(passive_upgrade_button)

	passive_income_label = make_label("Автодоход: 0 монет/сек", 15, "#344C36")
	passive_income_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(passive_income_label)


func get_passive_upgrade_cost() -> int:
	return int(100 * pow(1.8, passive_level))


func get_today_day_index() -> int:
	var date_dict := Time.get_date_dict_from_system()
	date_dict["hour"] = 0
	date_dict["minute"] = 0
	date_dict["second"] = 0
	return int(Time.get_unix_time_from_datetime_dict(date_dict) / 86400)


func claim_daily_reward() -> void:
	var today := get_today_day_index()
	if last_daily_claim_day == today:
		shop_status.text = "Сегодня подарок уже получен. Загляни завтра!"
		return

	if last_daily_claim_day == today - 1:
		daily_streak += 1
	else:
		daily_streak = 1

	var reward := mini(100 + (daily_streak - 1) * 50, 500)
	coins += reward
	last_daily_claim_day = today
	shop_status.text = "Ежедневный подарок: +" + str(reward) + " монет! Серия: " + str(daily_streak)
	refresh_everything()
	save_game()


func buy_passive_upgrade() -> void:
	var cost := get_passive_upgrade_cost()
	if coins < cost:
		shop_status.text = "Для автодохода нужно ещё " + str(cost - coins) + " монет"
		return

	coins -= cost
	passive_level += 1
	shop_status.text = "Автодоход улучшен! Теперь +" + str(passive_level) + " монет в секунду"
	refresh_everything()
	save_game()


func _on_passive_timer_timeout() -> void:
	if passive_level <= 0:
		return

	coins += passive_level
	passive_save_counter += 1
	if is_instance_valid(balance_label):
		balance_label.text = "🪙  " + str(coins)

	check_achievements()
	if passive_save_counter >= 10:
		passive_save_counter = 0
		save_game()


func update_bonus_controls() -> void:
	if daily_reward_button == null or passive_upgrade_button == null:
		return

	var today := get_today_day_index()
	if last_daily_claim_day == today:
		daily_reward_button.text = "🎁 ПОДАРОК ПОЛУЧЕН\nСерия: " + str(daily_streak) + " дней"
		daily_reward_button.disabled = true
	else:
		daily_reward_button.text = "🎁 ЗАБРАТЬ ПОДАРОК\nДо 500 монет · серия " + str(daily_streak)
		daily_reward_button.disabled = false

	passive_income_label.text = "Автодоход: " + str(passive_level) + " монет/сек"
	passive_upgrade_button.text = "⚙ АВТОДОХОД +1/СЕК\nУлучшить: " + str(get_passive_upgrade_cost()) + " монет"


func create_accessory_stands() -> void:
	for child in stands_grid.get_children():
		child.queue_free()

	for item in accessories:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(200, 118)
		card.add_theme_stylebox_override("panel", make_stand_style())
		stands_grid.add_child(card)

		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 2)
		card.add_child(content)

		var preview := TextureRect.new()
		preview.custom_minimum_size = Vector2(170, 43)
		preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var image_path := ACCESSORY_FOLDER + str(item["file"])
		if ResourceLoader.exists(image_path):
			preview.texture = load(image_path)
		else:
			push_warning("Не найден файл аксессуара: " + image_path)
		content.add_child(preview)

		var wooden_stand := ColorRect.new()
		wooden_stand.custom_minimum_size = Vector2(100, 8)
		wooden_stand.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		wooden_stand.color = Color("#98633A")
		wooden_stand.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(wooden_stand)

		var status_label := make_label(get_accessory_status(item), 12, get_accessory_status_color(item))
		status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

		var name_label := make_label(str(item["name"]), 13, "#344C36")
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		content.add_child(name_label)
		content.add_child(status_label)

		var action_button := Button.new()
		action_button.custom_minimum_size = Vector2(150, 28)
		action_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		action_button.add_theme_font_size_override("font_size", 11)
		action_button.add_theme_stylebox_override("normal", make_button_style(get_accessory_button_color(item)))
		action_button.add_theme_stylebox_override("hover", make_button_style("#78B574"))
		apply_font(action_button)
		action_button.text = get_accessory_button_text(item)
		action_button.pressed.connect(_on_accessory_pressed.bind(item))
		content.add_child(action_button)


func make_stand_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#F3E8D4")
	style.set_corner_radius_all(13)
	style.set_content_margin_all(5)
	style.set_border_width_all(2)
	style.border_width_bottom = 4
	style.border_color = Color("#B78350")
	return style


func get_accessory_status(item: Dictionary) -> String:
	var item_id := str(item["id"])
	if is_accessory_equipped(item_id):
		return "● ИСПОЛЬЗУЕТСЯ"
	if owned_accessories.has(item_id):
		return "В КОЛЛЕКЦИИ"
	return "ЕЩЁ НЕ КУПЛЕНО"


func get_accessory_status_color(item: Dictionary) -> String:
	if is_accessory_equipped(str(item["id"])):
		return "#2F8745"
	if owned_accessories.has(str(item["id"])):
		return "#A16B27"
	return "#777777"


func get_accessory_button_text(item: Dictionary) -> String:
	var item_id := str(item["id"])
	if is_accessory_equipped(item_id):
		return "СНЯТЬ"
	if owned_accessories.has(item_id):
		return "ВЫБРАТЬ"
	return "КУПИТЬ · " + str(item["price"])


func get_accessory_button_color(item: Dictionary) -> String:
	if is_accessory_equipped(str(item["id"])):
		return "#B87954"
	if owned_accessories.has(str(item["id"])):
		return "#659B62"
	return "#C69A45"


func create_shop_panel(parent: Node) -> void:
	shop_panel = PanelContainer.new()
	shop_panel.custom_minimum_size = Vector2(430, 930)
	shop_panel.add_theme_stylebox_override("panel", make_panel_style())
	parent.add_child(shop_panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	shop_panel.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)

	var title := make_label("МАГАЗИН ОДЕЖДЫ", 25, "#344C36")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(title)

	var close_button := Button.new()
	close_button.text = "✕"
	close_button.custom_minimum_size = Vector2(44, 42)
	close_button.add_theme_font_size_override("font_size", 20)
	close_button.add_theme_stylebox_override("normal", make_button_style("#B87954"))
	close_button.add_theme_stylebox_override("hover", make_button_style("#CA8D68"))
	apply_font(close_button)
	close_button.pressed.connect(close_shop_tab)
	header.add_child(close_button)

	var description := make_label("Покупай аксессуары для своего пёсика!", 15, "#60745F")
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(description)
	layout.add_child(HSeparator.new())

	shop_status = make_label("Выбери понравившийся аксессуар", 15, "#344C36")
	shop_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(shop_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)

	shop_items_container = VBoxContainer.new()
	shop_items_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_items_container.add_theme_constant_override("separation", 10)
	scroll.add_child(shop_items_container)


func create_shop_toggle_button() -> void:
	shop_toggle_button = Button.new()
	shop_toggle_button.text = "👕  ОДЕЖДА"
	shop_toggle_button.custom_minimum_size = Vector2(190, 58)
	shop_toggle_button.anchor_left = 1.0
	shop_toggle_button.anchor_right = 1.0
	shop_toggle_button.offset_left = -300
	shop_toggle_button.offset_right = -110
	shop_toggle_button.offset_top = 24
	shop_toggle_button.offset_bottom = 82
	shop_toggle_button.add_theme_font_size_override("font_size", 18)
	shop_toggle_button.add_theme_stylebox_override("normal", make_button_style("#659B62"))
	shop_toggle_button.add_theme_stylebox_override("hover", make_button_style("#78B574"))
	apply_font(shop_toggle_button)
	shop_toggle_button.visible = false
	shop_toggle_button.pressed.connect(open_shop_tab)
	add_child(shop_toggle_button)


func close_shop_tab() -> void:
	shop_panel.visible = false
	shop_toggle_button.visible = true


func open_shop_tab() -> void:
	achievements_panel.visible = false
	casino_panel.visible = false
	shop_panel.visible = true
	shop_toggle_button.visible = false


func make_label(text_value: String, font_size: int, color_value: String) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(color_value))
	apply_font(label)
	return label


func apply_font(element: Control) -> void:
	if game_font != null:
		element.add_theme_font_override("font", game_font)


func make_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.91)
	style.set_corner_radius_all(26)
	style.set_content_margin_all(18)
	style.shadow_color = Color(0, 0, 0, 0.20)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0, 5)
	style.set_border_width_all(1)
	style.border_color = Color(1, 1, 1, 0.8)
	return style


func make_button_style(color_value: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color_value)
	style.set_corner_radius_all(13)
	style.set_content_margin_all(7)
	return style


func make_shop_card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#F0F5EC")
	style.set_corner_radius_all(15)
	style.set_content_margin_all(9)
	return style


func get_xp_needed() -> int:
	return dog_level * 50


func add_dog_xp(amount: int) -> void:
	dog_xp += amount

	while dog_xp >= get_xp_needed():
		dog_xp -= get_xp_needed()
		dog_level += 1
		var reward := dog_level * 50
		coins += reward

		var message := "НОВЫЙ УРОВЕНЬ! Теперь уровень " + str(dog_level) + "! +" + str(reward) + " монет"
		if dog_level % 5 == 0:
			click_power += 1
			message += " Сила клика +1!"
		if dog_level == 5 or dog_level == 10 or dog_level == 20 or dog_level == 30:
			message += " НОВАЯ ЭВОЛЮЦИЯ!"

		if is_instance_valid(shop_status):
			shop_status.text = message
		update_evolution()

	update_level_ui()
	check_achievements()


func update_level_ui() -> void:
	if not is_instance_valid(level_label):
		return
	var needed := get_xp_needed()
	level_label.text = "⭐ УРОВЕНЬ " + str(dog_level)
	xp_bar.max_value = needed
	xp_bar.value = dog_xp
	xp_label.text = "Опыт: " + str(dog_xp) + " / " + str(needed) + " XP"


func click_dog() -> void:
	coins += click_power
	total_clicks += 1
	add_dog_xp(1)

	dog_button.pivot_offset = dog_button.size / 2
	var tween := create_tween()
	tween.tween_property(dog_button, "scale", Vector2(0.94, 0.94) * get_evolution_scale(), 0.07)
	tween.tween_property(dog_button, "scale", Vector2.ONE * get_evolution_scale(), 0.07)

	show_click_number(click_power)
	refresh_everything()
	save_game()


func show_click_number(amount: int) -> void:
	var popup := make_label("+" + str(amount), 38, "#FFD34E")
	popup.add_theme_color_override("font_outline_color", Color("#80531B"))
	popup.add_theme_constant_override("outline_size", 5)
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.size = Vector2(140, 65)
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var mouse_position := get_global_mouse_position()
	var offset := randf_range(-35.0, 35.0)
	popup.position = mouse_position + Vector2(offset - 70, -35)
	popup.z_index = 100
	add_child(popup)

	var float_tween := create_tween()
	float_tween.set_parallel(true)
	float_tween.tween_property(popup, "position", popup.position + Vector2(offset * 0.3, -110), 0.75)
	float_tween.tween_property(popup, "modulate:a", 0.0, 0.75)
	float_tween.finished.connect(popup.queue_free)


func buy_upgrade() -> void:
	if coins >= upgrade_cost:
		coins -= upgrade_cost
		click_power += 1
		upgrade_cost = int(upgrade_cost * 1.7)
		refresh_everything()
		save_game()
	else:
		shop_status.text = "Не хватает монет!"


func get_accessory_slot(item_id: String) -> String:
	for item in accessories:
		if str(item["id"]) == item_id:
			return str(item["slot"])
	return ""


func is_accessory_equipped(item_id: String) -> bool:
	return equipped_accessories.values().has(item_id)


func _on_accessory_pressed(item: Dictionary) -> void:
	var item_id := str(item["id"])
	var price := int(item["price"])
	var slot := str(item["slot"])

	if is_accessory_equipped(item_id):
		equipped_accessories[slot] = ""
		shop_status.text = "Аксессуар убран на подставку"
	elif owned_accessories.has(item_id):
		equipped_accessories[slot] = item_id
		shop_status.text = "Теперь используется: " + str(item["name"])
	else:
		if coins < price:
			shop_status.text = "Не хватает монет!"
			return
		coins -= price
		owned_accessories.append(item_id)
		equipped_accessories[slot] = item_id
		shop_status.text = "Покупка успешна! Предмет используется"

	refresh_everything()
	save_game()


func refresh_everything() -> void:
	balance_label.text = "🪙  " + str(coins)
	power_label.text = "Сила клика: " + str(click_power)
	upgrade_button.text = "УЛУЧШИТЬ КЛИК\n" + str(upgrade_cost) + " монет"
	refresh_accessory_stands()
	update_shop()
	update_bonus_controls()
	update_level_ui()
	update_casino_ui()
	check_achievements()


func refresh_accessory_stands() -> void:
	create_accessory_stands()


func update_shop() -> void:
	for child in shop_items_container.get_children():
		shop_items_container.remove_child(child)
		child.queue_free()

	for item in accessories:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", make_shop_card_style())
		shop_items_container.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var thumbnail := TextureRect.new()
		thumbnail.custom_minimum_size = Vector2(68, 68)
		thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var image_path := ACCESSORY_FOLDER + str(item["file"])
		if ResourceLoader.exists(image_path):
			thumbnail.texture = load(image_path)
		row.add_child(thumbnail)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(make_label(str(item["name"]), 15, "#344C36"))
		info.add_child(make_label(str(item["price"]) + " монет", 14, "#B88925"))
		info.add_child(make_label("Слот: " + get_slot_name(str(item["slot"])), 12, "#60745F"))

		var action_button := Button.new()
		action_button.custom_minimum_size = Vector2(112, 45)
		action_button.add_theme_font_size_override("font_size", 12)
		action_button.add_theme_stylebox_override("normal", make_button_style(get_accessory_button_color(item)))
		action_button.add_theme_stylebox_override("hover", make_button_style("#78B574"))
		apply_font(action_button)
		action_button.text = get_accessory_button_text(item)
		action_button.pressed.connect(_on_accessory_pressed.bind(item))
		row.add_child(action_button)


func get_slot_name(slot: String) -> String:
	match slot:
		"head":
			return "голова"
		"eyes":
			return "глаза"
		"neck":
			return "шея"
		"body":
			return "тело"
	return slot


func create_casino_interface() -> void:
	casino_button = Button.new()
	casino_button.text = "🎰  КАЗИНО"
	casino_button.custom_minimum_size = Vector2(190, 62)
	casino_button.anchor_left = 1.0
	casino_button.anchor_right = 1.0
	casino_button.offset_left = -530
	casino_button.offset_right = -340
	casino_button.offset_top = 24
	casino_button.offset_bottom = 86
	casino_button.add_theme_font_size_override("font_size", 19)
	casino_button.add_theme_stylebox_override("normal", make_button_style("#A34DAD"))
	casino_button.add_theme_stylebox_override("hover", make_button_style("#BD62C8"))
	casino_button.add_theme_stylebox_override("pressed", make_button_style("#80358A"))
	apply_font(casino_button)
	casino_button.pressed.connect(open_casino)
	add_child(casino_button)

	casino_panel = PanelContainer.new()
	casino_panel.custom_minimum_size = Vector2(900, 680)
	casino_panel.anchor_left = 0.5
	casino_panel.anchor_right = 0.5
	casino_panel.anchor_top = 0.5
	casino_panel.anchor_bottom = 0.5
	casino_panel.offset_left = -450
	casino_panel.offset_right = 450
	casino_panel.offset_top = -340
	casino_panel.offset_bottom = 340
	casino_panel.z_index = 100
	casino_panel.visible = false
	casino_panel.add_theme_stylebox_override("panel", make_casino_panel_style())
	add_child(casino_panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	casino_panel.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)

	var heading := make_label("🎰 DOG HOUSE SLOTS 🎰", 30, "#FFD34E")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(heading)

	var close_button := Button.new()
	close_button.text = "✕"
	close_button.custom_minimum_size = Vector2(50, 45)
	close_button.add_theme_font_size_override("font_size", 22)
	close_button.add_theme_stylebox_override("normal", make_button_style("#B87954"))
	apply_font(close_button)
	close_button.pressed.connect(close_casino)
	header.add_child(close_button)

	var subtitle := make_label("ПОЙМАЙ УДАЧНУЮ КОМБИНАЦИЮ!", 17, "#F3DFA5")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(subtitle)

	casino_balance_label = make_label("🪙 Баланс: 0", 21, "#FFD34E")
	casino_balance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(casino_balance_label)

	layout.add_child(HSeparator.new())

	var reels_background := PanelContainer.new()
	reels_background.add_theme_stylebox_override("panel", make_reels_background_style())
	layout.add_child(reels_background)

	var reels_row := HBoxContainer.new()
	reels_row.alignment = BoxContainer.ALIGNMENT_CENTER
	reels_row.add_theme_constant_override("separation", 10)
	reels_background.add_child(reels_row)

	casino_reels.clear()
	for i in range(5):
		var reel := PanelContainer.new()
		reel.custom_minimum_size = Vector2(145, 145)
		reel.add_theme_stylebox_override("panel", make_reel_style())
		reels_row.add_child(reel)

		var symbol := make_label("🐶", 58, "#FFFFFF")
		symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		symbol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		symbol.custom_minimum_size = Vector2(130, 130)
		reel.add_child(symbol)
		casino_reels.append(symbol)

	casino_free_spins_label = make_label("БОНУСНЫЕ ВРАЩЕНИЯ: 0", 19, "#FFD34E")
	casino_free_spins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(casino_free_spins_label)

	casino_result_label = make_label("Удачи! Пусть повезёт!", 18, "#FFFFFF")
	casino_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	casino_result_label.custom_minimum_size = Vector2(0, 32)
	layout.add_child(casino_result_label)

	var bet_row := HBoxContainer.new()
	bet_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bet_row.add_theme_constant_override("separation", 12)
	layout.add_child(bet_row)

	var decrease_button := Button.new()
	decrease_button.text = "−"
	decrease_button.custom_minimum_size = Vector2(55, 48)
	decrease_button.add_theme_font_size_override("font_size", 24)
	decrease_button.add_theme_stylebox_override("normal", make_button_style("#596B91"))
	apply_font(decrease_button)
	decrease_button.pressed.connect(change_casino_bet.bind(-1))
	bet_row.add_child(decrease_button)

	casino_bet_label = make_label("СТАВКА: 100", 20, "#FFD34E")
	casino_bet_label.custom_minimum_size = Vector2(210, 48)
	casino_bet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	casino_bet_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bet_row.add_child(casino_bet_label)

	var increase_button := Button.new()
	increase_button.text = "+"
	increase_button.custom_minimum_size = Vector2(55, 48)
	increase_button.add_theme_font_size_override("font_size", 24)
	increase_button.add_theme_stylebox_override("normal", make_button_style("#596B91"))
	apply_font(increase_button)
	increase_button.pressed.connect(change_casino_bet.bind(1))
	bet_row.add_child(increase_button)

	casino_spin_button = Button.new()
	casino_spin_button.text = "🎰 КРУТИТЬ!"
	casino_spin_button.custom_minimum_size = Vector2(300, 75)
	casino_spin_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	casino_spin_button.add_theme_font_size_override("font_size", 25)
	casino_spin_button.add_theme_stylebox_override("normal", make_button_style("#B34A9B"))
	casino_spin_button.add_theme_stylebox_override("hover", make_button_style("#D45DB8"))
	casino_spin_button.add_theme_stylebox_override("pressed", make_button_style("#873775"))
	apply_font(casino_spin_button)
	casino_spin_button.pressed.connect(start_casino_spin)
	layout.add_child(casino_spin_button)

	var rules := make_label("3 ⭐ = 10 бесплатных вращений · 💎 заменяет символы · Выигрыши за 3–5 одинаковых", 13, "#F3DFA5")
	rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(rules)

	update_casino_ui()


func make_casino_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#241331")
	style.set_corner_radius_all(25)
	style.set_content_margin_all(20)
	style.set_border_width_all(4)
	style.border_color = Color("#D6A94B")
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 18
	return style


func make_reels_background_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#120C1C")
	style.set_corner_radius_all(18)
	style.set_content_margin_all(14)
	style.set_border_width_all(3)
	style.border_color = Color("#B88925")
	return style


func make_reel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#513B60")
	style.set_corner_radius_all(14)
	style.set_content_margin_all(5)
	style.set_border_width_all(3)
	style.border_color = Color("#E6BD59")
	return style


func open_casino() -> void:
	shop_panel.visible = false
	shop_toggle_button.visible = true
	achievements_panel.visible = false
	casino_panel.visible = true
	update_casino_ui()


func close_casino() -> void:
	if casino_spinning:
		return
	casino_panel.visible = false


func change_casino_bet(direction: int) -> void:
	if casino_spinning:
		return
	casino_bet_index = clampi(casino_bet_index + direction, 0, casino_bets.size() - 1)
	update_casino_ui()


func update_casino_ui() -> void:
	if not is_instance_valid(casino_balance_label):
		return

	casino_balance_label.text = "🪙 Баланс: " + str(coins)
	casino_bet_label.text = "СТАВКА: " + str(casino_bets[casino_bet_index])
	casino_free_spins_label.text = "БОНУСНЫЕ ВРАЩЕНИЯ: " + str(casino_free_spins)

	if casino_spinning:
		casino_spin_button.text = "⏳ ВРАЩЕНИЕ..."
		casino_spin_button.disabled = true
	elif casino_free_spins > 0:
		casino_spin_button.text = "🎰 БЕСПЛАТНО КРУТИТЬ!"
		casino_spin_button.disabled = false
	elif coins < casino_bets[casino_bet_index]:
		casino_spin_button.text = "НЕ ХВАТАЕТ МОНЕТ"
		casino_spin_button.disabled = true
	else:
		casino_spin_button.text = "🎰 КРУТИТЬ!"
		casino_spin_button.disabled = false


func start_casino_spin() -> void:
	if casino_spinning:
		return

	var bet := casino_bets[casino_bet_index]
	var is_free := casino_free_spins > 0

	if is_free:
		casino_free_spins -= 1
	else:
		if coins < bet:
			casino_result_label.text = "Не хватает монет для ставки!"
			update_casino_ui()
			return
		coins -= bet

	casino_spinning = true
	casino_spin_ticks = 0
	casino_result_label.text = "Барабаны вращаются..."
	update_casino_ui()
	refresh_everything()
	casino_timer.start()


func _on_casino_timer_timeout() -> void:
	if not casino_spinning:
		casino_timer.stop()
		return

	casino_spin_ticks += 1

	for reel in casino_reels:
		reel.text = CASINO_SYMBOLS[randi_range(0, CASINO_SYMBOLS.size() - 1)]

	if casino_spin_ticks >= 14:
		casino_timer.stop()
		finish_casino_spin()


func finish_casino_spin() -> void:
	var result: Array[String] = []

	for i in range(5):
		var symbol := CASINO_SYMBOLS[randi_range(0, CASINO_SYMBOLS.size() - 1)]
		result.append(symbol)
		casino_reels[i].text = symbol

	casino_spinning = false

	var scatter_count := 0
	for symbol in result:
		if symbol == CASINO_SCATTER:
			scatter_count += 1

	if scatter_count >= 3:
		casino_free_spins += 10
		casino_result_label.text = "⭐ БОНУС! +10 БЕСПЛАТНЫХ ВРАЩЕНИЙ!"
	else:
		var win := calculate_casino_win(result, casino_bets[casino_bet_index])
		if win > 0:
			coins += win
			casino_result_label.text = "🎉 ВЫИГРЫШ: +" + str(win) + " МОНЕТ!"
		else:
			casino_result_label.text = "Не повезло! Попробуй ещё раз."

	refresh_everything()
	update_casino_ui()
	save_game()


func calculate_casino_win(result: Array[String], bet: int) -> int:
	var best_win := 0

	for target_symbol in CASINO_SYMBOLS:
		if target_symbol == CASINO_SCATTER:
			continue

		var matching := 0

		for symbol in result:
			if symbol == target_symbol or symbol == CASINO_WILD:
				matching += 1
			else:
				break

		if matching >= 3:
			var multiplier := 0
			match matching:
				3:
					multiplier = 2
				4:
					multiplier = 5
				5:
					multiplier = 15

			best_win = maxi(best_win, bet * multiplier)

	return best_win


func is_valid_accessory(item_id: String) -> bool:
	for item in accessories:
		if str(item["id"]) == item_id:
			return true
	return false


func is_valid_achievement(achievement_id: String) -> bool:
	for achievement in achievements:
		if str(achievement["id"]) == achievement_id:
			return true
	return false


func save_game() -> void:
	var save_file := ConfigFile.new()

	save_file.set_value("game", "coins", coins)
	save_file.set_value("game", "click_power", click_power)
	save_file.set_value("game", "upgrade_cost", upgrade_cost)
	save_file.set_value("game", "dog_level", dog_level)
	save_file.set_value("game", "dog_xp", dog_xp)
	save_file.set_value("game", "passive_level", passive_level)
	save_file.set_value("game", "last_seen_unix", int(Time.get_unix_time_from_system()))

	save_file.set_value("achievements", "total_clicks", total_clicks)
	save_file.set_value("achievements", "unlocked", unlocked_achievements)
	save_file.set_value("achievements", "claimed", claimed_achievements)

	save_file.set_value("shop", "owned_accessories", owned_accessories)
	save_file.set_value("shop", "equipped_accessories", equipped_accessories)

	save_file.set_value("daily", "streak", daily_streak)
	save_file.set_value("daily", "last_claim_day", last_daily_claim_day)

	save_file.set_value("casino", "free_spins", casino_free_spins)
	save_file.set_value("casino", "bet_index", casino_bet_index)

	var error := save_file.save(SAVE_PATH)
	if error == OK:
		print("DOG CLICKER: сохранение успешно!")
	else:
		push_error("Ошибка сохранения DOG CLICKER!")


func load_game() -> void:
	var save_file := ConfigFile.new()

	if not FileAccess.file_exists(SAVE_PATH):
		print("Новое сохранение. Начинаем игру!")
		return

	var error := save_file.load(SAVE_PATH)
	if error != OK:
		push_error("Не удалось загрузить сохранение!")
		return

	coins = max(0, int(save_file.get_value("game", "coins", 0)))
	click_power = max(1, int(save_file.get_value("game", "click_power", 1)))
	upgrade_cost = max(1, int(save_file.get_value("game", "upgrade_cost", 25)))
	dog_level = max(1, int(save_file.get_value("game", "dog_level", 1)))
	dog_xp = max(0, int(save_file.get_value("game", "dog_xp", 0)))
	passive_level = max(0, int(save_file.get_value("game", "passive_level", 0)))

	daily_streak = max(0, int(save_file.get_value("daily", "streak", 0)))
	last_daily_claim_day = int(save_file.get_value("daily", "last_claim_day", -1))

	casino_free_spins = max(0, int(save_file.get_value("casino", "free_spins", 0)))
	casino_bet_index = clampi(int(save_file.get_value("casino", "bet_index", 0)), 0, casino_bets.size() - 1)

	var now_unix := int(Time.get_unix_time_from_system())
	var previous_seen := int(save_file.get_value("game", "last_seen_unix", now_unix))

	if passive_level > 0 and previous_seen > 0 and now_unix > previous_seen:
		var away_seconds := mini(now_unix - previous_seen, 28800)
		var offline_coins := int(away_seconds * passive_level)
		if offline_coins > 0:
			coins += offline_coins
			offline_earnings_message = "Пока тебя не было, собака заработала " + str(offline_coins) + " монет!"

	last_seen_unix = now_unix

	total_clicks = max(0, int(save_file.get_value("achievements", "total_clicks", 0)))

	unlocked_achievements.clear()
	var saved_unlocked = save_file.get_value("achievements", "unlocked", [])
	if saved_unlocked is Array:
		for achievement_id in saved_unlocked:
			var id := str(achievement_id)
			if is_valid_achievement(id) and not unlocked_achievements.has(id):
				unlocked_achievements.append(id)

	claimed_achievements.clear()
	var saved_claimed = save_file.get_value("achievements", "claimed", [])
	if saved_claimed is Array:
		for achievement_id in saved_claimed:
			var id := str(achievement_id)
			if is_valid_achievement(id) and not claimed_achievements.has(id):
				claimed_achievements.append(id)

	owned_accessories.clear()
	var saved_owned = save_file.get_value("shop", "owned_accessories", [])
	if saved_owned is Array:
		for item_id in saved_owned:
			if item_id is String and is_valid_accessory(item_id):
				if not owned_accessories.has(item_id):
					owned_accessories.append(item_id)

	equipped_accessories = {
		"head": "",
		"eyes": "",
		"neck": "",
		"body": ""
	}

	var saved_equipped = save_file.get_value("shop", "equipped_accessories", null)
	if saved_equipped is Dictionary:
		for slot in ["head", "eyes", "neck", "body"]:
			var item_id := str(saved_equipped.get(slot, ""))
			if is_valid_accessory(item_id) and owned_accessories.has(item_id):
				if get_accessory_slot(item_id) == slot:
					equipped_accessories[slot] = item_id
	else:
		var old_item_id := str(save_file.get_value("shop", "equipped_accessory", ""))
		if is_valid_accessory(old_item_id) and owned_accessories.has(old_item_id):
			var old_slot := get_accessory_slot(old_item_id)
			equipped_accessories[old_slot] = old_item_id

	print("DOG CLICKER: сохранение загружено!")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
		get_tree().quit()
