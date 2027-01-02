class_name Wholesale
extends Resource
## So much of something that merchants bring in by the wagon, for gold. Shown like anything else that a market offers; see
## [method TradeSystem.wholesale].

const LOT := 50
const ICONS := "res://art/icons/symbols/%s.svg"

static var _made: Dictionary[Vector2i, Wholesale] = {}

var kind: Account.Kind
var display_name: String
var description: String
var icon: Texture2D
var cost: Cost


## The same one every time for the same price, so that they can be compared.
static func of(p_kind: Account.Kind, gold: int) -> Wholesale:
	var key := Vector2i(p_kind, gold)
	if not _made.has(key):
		var goods := Wholesale.new()
		var what: String = Account.NAMES[p_kind]
		goods.kind = p_kind
		goods.display_name = "Buy %d %s" % [LOT, what]
		goods.description = "Merchants bring it in from far away. Each load makes the next one dearer, until they have had time to fetch more."
		goods.icon = load(ICONS % what)
		goods.cost = Cost.new()
		goods.cost.gold = gold
		_made[key] = goods
	return _made[key]


static func forget_all() -> void:
	_made.clear()
