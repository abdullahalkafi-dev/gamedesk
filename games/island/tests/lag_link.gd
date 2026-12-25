extends RefCounted
## A bad connection on this PC: passes UDP packets between a port of its own and the game, late, unevenly and not all of them.

var delay := 0.06                      # seconds each way
var jitter := 0.02                     # up to this much later
var loss := 0.03                       # share of the packets that never arrive

var _server := UDPServer.new()
var _thread := Thread.new()
var _running := true


func start(port: int, game_port: int) -> Error:
	var error := _server.listen(port, "127.0.0.1")
	if error == OK:
		_thread.start(_pass.bind(game_port))
	return error


func stop() -> void:
	_running = false
	_thread.wait_to_finish()
	_server.stop()


func _pass(game_port: int) -> void:
	var links: Array[Array] = []        # [the friend, the game]
	var waiting: Array[Array] = []      # [due, to, packet]
	while _running:
		_server.poll()
		if _server.is_connection_available():
			var friend := _server.take_connection()
			var game := PacketPeerUDP.new()
			game.connect_to_host("127.0.0.1", game_port)
			links.append([friend, game])
		var now := Time.get_ticks_usec()
		for link: Array in links:
			for side in 2:
				var from: PacketPeerUDP = link[side]
				while from.get_available_packet_count() > 0:
					var packet := from.get_packet()
					if randf() >= loss:
						waiting.append([now + int((delay + randf() * jitter) * 1e6), link[1 - side], packet])
		for i in range(waiting.size() - 1, -1, -1):
			if waiting[i][0] <= now:
				waiting[i][1].put_packet(waiting[i][2])
				waiting.remove_at(i)
		OS.delay_usec(500)
