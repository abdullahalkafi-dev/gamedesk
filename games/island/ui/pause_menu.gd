extends Control
## Opens session options while the island keeps running.

signal close_panel
signal open_panel(panel: String)

const SHEET := Vector2(520, 670)


func _ready() -> void:
	var box := IslandUI.sheet(self, SHEET.x, SHEET.y)
	IslandUI.title(box, "Take a moment", "Island menu")
	IslandUI.button(box, "Resume", func() -> void: close_panel.emit(), true)
	var alone := multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	var invite := VBoxContainer.new()
	IslandUI.button(box, "Invite", func() -> void: invite.visible = not invite.visible)
	box.add_child(invite)
	if alone:
		IslandUI.label(invite, "Host a game to invite friends.", 20, IslandUI.TEAL)
	else:
		_invite_address(invite)
	invite.hide()
	IslandUI.button(box, "Vote for an Island Hunt", func() -> void:
		IslandHunt.current.propose()
		close_panel.emit())
	IslandUI.button(box, "Character", func() -> void: open_panel.emit("character"))
	IslandUI.button(box, "Settings", func() -> void: open_panel.emit("settings"))
	IslandUI.spacer(box)
	IslandUI.button(box, "Leave island", func() -> void: Net.leave())
	IslandUI.appear(self)


func _invite_address(parent: Control) -> void:
	var line := IslandUI.row(parent)
	var item := OptionButton.new()
	item.custom_minimum_size.y = IslandUI.ROW
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if Net.is_host():
		for address: String in IslandUI.addresses().split("\n"):
			item.add_item(address)
	else:
		var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if peer:
			var host := peer.get_peer(1)
			if host:
				item.add_item("%s:%d" % [host.get_remote_address(), host.get_remote_port()])
	line.add_child(item)
	var copy := IslandUI.button(line, "Copy", func() -> void:
		if item.item_count > 0:
			DisplayServer.clipboard_set(item.get_item_text(item.selected)))
	copy.icon = load("res://ui/icons/copy.svg")
	copy.size_flags_horizontal = Control.SIZE_SHRINK_END
