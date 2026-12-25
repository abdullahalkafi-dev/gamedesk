extends SceneTree
## The router port opening with a pretend router, so no real one is asked: agreed, refused, shared address, none.
## godot --headless --path games/island -s tests/router_test.gd

var _failed := 0


class Gateway:
	func is_valid_gateway() -> bool:
		return true


class Pretend:
	var found := true
	var agrees := true
	var address := "203.0.113.7"
	var open := []                     # shared between the copies, to see what was closed again

	func discover(_ms: int) -> int:
		return UPNP.UPNP_RESULT_SUCCESS if found else UPNP.UPNP_RESULT_NO_DEVICES

	func get_gateway() -> Gateway:
		return Gateway.new() if found else null

	func add_port_mapping(port: int, _inside: int, _name: String, _protocol: String) -> int:
		if not agrees:
			return UPNP.UPNP_RESULT_NOT_AUTHORIZED
		open.append(port)
		return UPNP.UPNP_RESULT_SUCCESS

	func delete_port_mapping(port: int, _protocol: String) -> int:
		open.erase(port)
		return UPNP.UPNP_RESULT_SUCCESS

	func query_external_address() -> String:
		return address


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var net := root.get_node("Net")
	var router: Node = net.router
	var pretend := Pretend.new()
	router.make_upnp = func() -> Object: return pretend
	await _open(router)
	_check(router.public_address == "203.0.113.7" and pretend.open == [24545], "agreed: " + router.message)
	net.leave()
	_check(pretend.open.is_empty() and router.public_address == "", "leaving closes the port again")
	pretend.agrees = false
	await _open(router)
	_check(router.public_address == "" and router.message.contains("forward UDP port 24545"), "refused: " + router.message)
	pretend.agrees = true
	pretend.address = "100.72.3.4"
	await _open(router)
	_check(router.public_address == "" and router.message.contains("shares one address"), "shared address: " + router.message)
	net.leave()
	pretend.found = false
	await _open(router)
	_check(router.public_address == "" and router.message.contains("did not open"), "no router: " + router.message)
	pretend.found = true
	pretend.address = "203.0.113.7"
	router.open(24545)
	net.leave()                        # gone before the router answers
	await create_timer(0.3).timeout
	_check(pretend.open.is_empty() and router.message == "", "a late answer is thrown away and closed")
	print("ALL PASSED" if _failed == 0 else "%d FAILED" % _failed)
	quit(_failed)


func _open(router: Node) -> void:
	router.open(24545)
	var end := Time.get_ticks_msec() + 3000
	while router.message.begins_with("Asking") and Time.get_ticks_msec() < end:
		await process_frame


func _check(ok: bool, what: String) -> void:
	_failed += int(not ok)
	print("%s  %s" % ["pass" if ok else "FAIL", what])
