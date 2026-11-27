extends Control
## Treasure node: awards a Relic and bonus Gold (plus optional Oath if under cap).

@onready var title_label: Label = %TitleLabel
@onready var reward_label: Label = %RewardLabel
@onready var claim_button: Button = %ClaimButton
@onready var continue_button: Button = %ContinueButton

var _relic_reward: RelicData
var _gold_reward: int = 30
var _claimed: bool = false


func _ready() -> void:
	if not GameState.in_run:
		GameState.start_new_run()

	title_label.text = "%s — Ancient Chest" % GameState.get_act_title()
	_relic_reward = RunContentHelper.get_random_unowned_relic(GameState)
	_gold_reward = randi_range(25, 40)

	if _relic_reward != null:
		reward_label.text = (
			"Inside the chest you discover:\n• Relic: %s (%s)\n• %d Gold"
			% [_relic_reward.relic_name, _relic_reward.description, _gold_reward]
		)
	else:
		_gold_reward += 45
		reward_label.text = "You possess every known relic! Instead you claim %d Gold." % _gold_reward

	claim_button.pressed.connect(_on_claim_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	continue_button.visible = false
	claim_button.grab_focus()


func _on_claim_pressed() -> void:
	if _claimed:
		return
	_claimed = true
	if _relic_reward != null:
		GameState.add_relic(_relic_reward)
	GameState.modify_gold(_gold_reward)
	AudioManager.play_sfx(&"reward_open")
	AudioManager.play_sfx(&"gold_collect")
	claim_button.disabled = true
	GameState.mark_current_node_resolved()
	SaveManager.save_run()
	continue_button.visible = true
	continue_button.grab_focus()


func _on_continue_pressed() -> void:
	SceneManager.change_scene(&"map")
