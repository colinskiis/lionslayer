extends "res://scripts/ui/EventCardPicker.gd"

const Edits = preload("res://scripts/core/BlessingEdits.gd")

func open_edit(opt: Dictionary, count: int) -> void:
	verb = opt.edit
	required = count
	selected.clear()
	_close_btn.text = "← Blessings"
	_confirm.text = "Choose replacement  →" if verb in ["rewrite","rebirth"] else "Confirm blessing  →"
	_scroll.scroll_vertical = 0
	show_cards(opt.name,RunState.deck)
	_update_selection()

func eligible(card: Dictionary) -> bool:
	return Edits.eligible(verb,card)

func _update_selection() -> void:
	super()
	var row: Array = preload("res://scripts/core/GuardianGifts.gd").EDITS[verb]
	if verb == "unwind":
		_confirm.disabled = selected.is_empty() or selected.size() >= RunState.deck.size()
	if selected.is_empty():
		_summary.text = row[1]
		return
	var last: Dictionary = RunState.deck[selected.back()]
	if verb in ["prune","feed"]:
		var sacrifice := GameData.get_card_display_name(RunState.deck[selected[0]])
		if selected.size() == 1 or not Edits.valid_last(verb,last):
			_summary.text = "Destroy %s. Now choose %s." % [sacrifice,"an Attack to strengthen" if verb == "feed" else "a card to upgrade"]
			_confirm.disabled = true
			return
		_summary.text = "Destroy %s. " % sacrifice
	else:
		_summary.text = "%d / %d  ·  " % [selected.size(),required]
	if verb in ["light","pack","purify","unwind","wash","eclipse","rewrite","destiny","rebirth","echo","orbit","prepare","scout"]:
		_summary.text += row[1]
	else:
		var preview := last.duplicate(true)
		Edits.modify(verb,preview)
		_summary.text += "%s  ·  %d Energy  ·  %s" % [GameData.get_card_display_name(preview),preview.cost,GameData.get_card_description(preview)]
