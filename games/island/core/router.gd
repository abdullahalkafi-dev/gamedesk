class_name Router
extends Node
## Asks the home router to let friends in (UPnP). It waits for the router on a thread, so the game runs on.

signal changed

const FIND_MS := 2000
const NAME := "GameDesk Island"
const HELP := "Friends on the same Wi-Fi can still join. For the internet, forward UDP port %d to this PC in the router's settings, or use a private network app together."

var public_address := ""               # what friends over the internet type, once the router agreed
var message := ""                      # what happened, in words for a player
var make_upnp := func() -> Object: return UPNP.new()   # tests put a pretend router here

var _asking: Array[Dictionary] = []     # {"thread", "port", "upnp"} for every answer that is still out
var _open_port := 0
var _upnp: Object
var _wanted := 0                       # the newest request; an older answer is thrown away


func open(port: int) -> void:
	close()
	message = "Asking your router to let friends in…"
	changed.emit()
	var job := {"thread": Thread.new(), "port": port, "upnp": make_upnp.call()}
	_asking.append(job)
	job.thread.start(_ask.bind(job, _wanted))


func close() -> void:
	_wanted += 1
	if _open_port:
		_upnp.delete_port_mapping(_open_port, "UDP")
	_open_port = 0
	public_address = ""
	message = ""
	changed.emit()


## A router that answers while the game ends must not keep the port open.
func _exit_tree() -> void:
	close()
	for job in _asking:
		if job.thread.wait_to_finish():
			job.upnp.delete_port_mapping(job.port, "UDP")
	_asking.clear()


## Runs on the thread. Returns whether the port is open.
func _ask(job: Dictionary, request: int) -> bool:
	var upnp: Object = job.upnp
	var opened := false
	var address := ""
	if upnp.discover(FIND_MS) == UPNP.UPNP_RESULT_SUCCESS and upnp.get_gateway() and upnp.get_gateway().is_valid_gateway():
		opened = upnp.add_port_mapping(job.port, job.port, NAME, "UDP") == UPNP.UPNP_RESULT_SUCCESS
		if opened:
			address = upnp.query_external_address()
	_answer.call_deferred(job, request, opened, address)
	return opened


func _answer(job: Dictionary, request: int, opened: bool, address: String) -> void:
	if not job in _asking:
		return
	_asking.erase(job)
	job.thread.wait_to_finish()
	var port: int = job.port
	if request != _wanted:
		if opened and port != _open_port:
			job.upnp.delete_port_mapping(port, "UDP")
		return
	if opened:
		_open_port = port
		_upnp = job.upnp
	if not opened:
		message = "Your router did not open the game. " + HELP % port
	elif address.is_empty() or is_private(address):
		message = "Your internet provider shares one address between many homes, so friends cannot reach you directly. Friends on the same Wi-Fi can join; for the internet use a private network app together."
	else:
		public_address = address if port == Net.PORT else "%s:%d" % [address, port]
		message = "Your router lets friends in. Over the internet they type %s" % public_address
	changed.emit()


## Addresses that only work inside a home or a provider's own network.
static func is_private(address: String) -> bool:
	var part := address.split(".")
	if part.size() != 4:
		return false
	var a := int(part[0])
	var b := int(part[1])
	return a == 10 or a == 127 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31) or (a == 100 and b >= 64 and b <= 127) or (a == 169 and b == 254)
