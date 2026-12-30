class_name OldFriend
extends RefCounted
## Somebody from better days, who may help an outlaw, or sell them. See [OutlawSystem].

enum Help { WAGON, TIP, MEN }
enum State { UNHEARD, KNOWN, ASKED, WAITING, DONE }

const CALLINGS: PackedStringArray = [
	"your old steward", "a sergeant of your guard", "the widow of one of your lords", "a miller from your village",
	"an envoy of a rival", "a smith you once spared", "a carter who owes you",
]
const OFFERS: PackedStringArray = [
	"So you live. I can get you a wagon, and an ox that doesn't ask.",
	"So you live. I know where one of their wagons stands, with hardly anybody around.",
	"So you live. There are others who would come back, if there was a place to come to.",
]
## What one could notice. It mostly fits, but anybody can be nervous, or a good liar.
const HONEST: PackedStringArray = [
	"The bread that you are given was cut for one.", "Your old colours still hang inside the tent.",
	"You are told to keep your voice down, twice.", "There is a fresh scar, and no word about it.",
]
const FALSE: PackedStringArray = [
	"You catch a glance at the road. Then another.", "Those are good boots, and new.",
	"Nobody asks how you got away.", "There are hoofprints all around the tent, from today.",
]

var name: String
var calling: String
var at: Vector3
var help: Help
var is_true: bool
var state := State.UNHEARD
## What they want first.
var wants := Account.Kind.GOLD
var amount := 0
## What gives them away, or seems to.
var telltale := ""
## Match time at which it is ready, or at which others are there.
var ready_at := 0.0
## What somebody else said about them.
var word := ""


func price() -> String:
	return "%d %s" % [amount, Account.NAMES[wants]]


func save_state() -> Array:
	return [name, calling, at, help, is_true, state, wants, amount, telltale, ready_at, word]


static func from_state(saved: Array) -> OldFriend:
	var friend := OldFriend.new()
	friend.name = saved[0]
	friend.calling = saved[1]
	friend.at = saved[2]
	friend.help = saved[3]
	friend.is_true = saved[4]
	friend.state = saved[5]
	friend.wants = saved[6]
	friend.amount = saved[7]
	friend.telltale = saved[8]
	friend.ready_at = saved[9]
	friend.word = saved[10]
	return friend
