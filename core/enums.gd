class_name GameEnums
## Shared enumerations used across data resources, game state, and combat.

enum CardType {
	ATTACK,
	SKILL,
	POWER,
	STATUS,
	CURSE,
}

enum Rarity {
	STARTER,
	COMMON,
	UNCOMMON,
	RARE,
	BOSS,
	SPECIAL,
}

enum TargetType {
	NONE,
	SINGLE_ENEMY,
	ALL_ENEMIES,
	SELF,
}

enum EnemyIntentType {
	ATTACK,
	MULTI_ATTACK,
	DEFEND,
	ATTACK_DEFEND,
	BUFF,
	DEBUFF,
	UNKNOWN,
	HEAL,
}

enum RelicTrigger {
	PASSIVE,
	ON_RUN_START,
	ON_COMBAT_START,
	ON_TURN_START,
	ON_TURN_END,
	ON_CARD_PLAYED,
	ON_DAMAGE_TAKEN,
	ON_ENEMY_DEFEATED,
	ON_COMBAT_END,
}

enum CombatState {
	INACTIVE,
	INITIALIZING,
	PLAYER_TURN,
	ENEMY_TURN,
	VICTORY,
	DEFEAT,
}

enum StatusType {
	STRENGTH,
	DEXTERITY,
	VULNERABLE,
	WEAK,
	FRAIL,
	POISON,
	BURN,
	BLEED,
}

enum MapNodeType {
	NORMAL_COMBAT,
	ELITE_COMBAT,
	BOSS,
	REST_SITE,
	SHOP,
	EVENT,
	TREASURE,
}
