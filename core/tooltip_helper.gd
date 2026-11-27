class_name TooltipHelper
extends RefCounted
## Builds descriptive tooltips for Cards, Relics, Oaths, and Potions.


static func build_card_tooltip(card: CardData) -> String:
	if card == null:
		return ""
	var lines: Array[String] = [
		"%s (%s %s)" % [card.card_name, _rarity_text(card.rarity), _card_type_text(card.card_type)],
		"Cost: %d Energy%s" % [card.cost, " + %d Oath Charge(s)" % card.oath_charge_cost if card.oath_charge_cost > 0 else ""],
		card.description,
	]

	var notes: Array[String] = []
	var lower_desc: String = card.description.to_lower()
	if card.retain or lower_desc.contains("retain"):
		notes.append("Retain: Stays in hand at the end of your turn.")
	if card.exhausts or lower_desc.contains("exhaust"):
		notes.append("Exhaust: Removed from play for the rest of combat.")
	if card.ethereal or lower_desc.contains("ethereal"):
		notes.append("Ethereal: Exhausts at end of turn if unplayed.")
	if lower_desc.contains("vulnerable"):
		notes.append("Vulnerable: Takes 50% more damage from attacks.")
	if lower_desc.contains("weak"):
		notes.append("Weak: Deals 25% less damage with attacks.")
	if lower_desc.contains("burn"):
		notes.append("Burn: Takes damage at the end of its owner's turn.")
	if lower_desc.contains("bleed"):
		notes.append("Bleed: Takes damage when performing an attack.")
	if card.oath_charge_gain > 0 or card.oath_charge_cost > 0 or lower_desc.contains("oath charge"):
		notes.append("Oath Charges: Persist during combat; reset after combat.")

	if not notes.is_empty():
		lines.append("")
		lines.append_array(notes)

	return "\n".join(lines)


static func build_relic_tooltip(relic: RelicData) -> String:
	if relic == null:
		return ""
	return "%s (%s Relic)\n%s" % [relic.relic_name, _rarity_text(relic.rarity), relic.description]


static func build_oath_tooltip(oath: OathData) -> String:
	if oath == null:
		return ""
	return "Oath: %s\n%s" % [oath.oath_name, oath.description]


static func _rarity_text(r: int) -> String:
	match r:
		GameEnums.Rarity.STARTER:
			return "Starter"
		GameEnums.Rarity.COMMON:
			return "Common"
		GameEnums.Rarity.UNCOMMON:
			return "Uncommon"
		GameEnums.Rarity.RARE:
			return "Rare"
		_:
			return "Special"


static func _card_type_text(t: int) -> String:
	match t:
		GameEnums.CardType.ATTACK:
			return "Attack"
		GameEnums.CardType.SKILL:
			return "Skill"
		GameEnums.CardType.POWER:
			return "Power"
		_:
			return "Card"
