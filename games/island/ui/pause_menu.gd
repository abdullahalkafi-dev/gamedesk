extends Control
## Opens session options while the island keeps running.

signal close_panel
signal open_panel(panel: String)

const WIDTH := 520.0


func _ready() -> void:
	var box := IslandUI.sheet(self, WIDTH, 0.0)
	IslandUI.title(box, "Take a moment", "The island waits for you")
	var resume := IslandUI.button(box, "Resume", func() -> void: close_panel.emit(), true)
	var invite := VBoxContainer.new()
	IslandUI.button(box, "Invite friends", func() -> void: invite.visible = not invite.visible)
	box.add_child(invite)
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		IslandUI.note(invite, "You are playing alone. To invite friends, leave the island and choose \"Host for friends\".", IslandUI.TEAL)
	else:
		_invite_address(invite)
	invite.hide()
	_activity(box)
	IslandUI.button(box, "Get free (when stuck)", func() -> void:
		close_panel.emit()
		if Player.mine:
			Player.mine.unstuck.ask())
	IslandUI.button(box, "Keys and help", func() -> void: open_panel.emit("help"))
	IslandUI.button(box, "Character", func() -> void: open_panel.emit("character"))
	IslandUI.button(box, "Settings", func() -> void: open_panel.emit("settings"))
	box.add_child(IslandMotif.new(IslandMotif.Kind.DIVIDER))
	IslandUI.button(box, "Leave island", func() -> void: Net.leave())
	IslandUI.focus_on(self, resume)
	IslandUI.appear(self)


## Leaving what one is in, or else asking the others for a hunt.
func _activity(box: VBoxContainer) -> void:
	var mine := Activity.of(Net.my_id())
	if mine == null:
		if IslandHunt.current.phase == &"open":
			IslandUI.button(box, "Vote for an Island Hunt", func() -> void:
				IslandHunt.current.propose()
				close_panel.emit())
	elif mine.can_quit or mine.has_method("ask_quit"):
		IslandUI.button(box, "Leave %s" % mine.title, func() -> void:
			if mine.has_method("ask_quit"):
				mine.call("ask_quit")
			else:
				mine.ask_leave()
			close_panel.emit())


func _invite_address(parent: Control) -> void:
	var line := IslandUI.row(parent)
	var item := OptionButton.new()
	item.custom_minimum_size.y = IslandUI.ROW
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	IslandUI.clicks(item)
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
	if Net.is_host():
		_router_news(parent, item)


## What the router said, and the address for friends over the internet once it has agreed.
func _router_news(parent: Control, list: OptionButton) -> void:
	var news := IslandUI.note(parent, "", IslandUI.TEAL)
	var show_news := func() -> void:
		news.text = Net.router.message
		news.visible = not news.text.is_empty()
		var address: String = Net.router.public_address
		if not address.is_empty() and list.get_item_text(list.item_count - 1) != address:
			list.add_item(address)
			list.select(list.item_count - 1)
	Net.router.changed.connect(show_news)
	tree_exited.connect(func() -> void: Net.router.changed.disconnect(show_news))
	show_news.call()
