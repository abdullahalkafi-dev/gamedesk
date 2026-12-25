class_name Tunnel
extends RefCounted
## Carries the game over TCP for homes whose internet lets no UDP through. The game itself still speaks UDP:
## on both ends a helper on the same PC passes each packet on. Packets go as two bytes of length, then the bytes.

const IDLE_USEC := 1000
const MOST_PIPES := 16
const MOST_WAITING := 1 << 20          # bytes a stuck line may keep before it is given up

var port := 0                          # client: where the game connects to on this PC
var _thread := Thread.new()
var _stop := false                     # only ever set to true, by the main thread


## Host: takes TCP friends on the game's own port number and passes them to the game.
func serve(game_port: int) -> Error:
	var server := TCPServer.new()
	var error := server.listen(game_port)
	if error == OK:
		_thread.start(_serve.bind(server, game_port))
	return error


## Friend: after this the game joins 127.0.0.1 at `port`.
func connect_to(address: String, there: int) -> Error:
	var udp := PacketPeerUDP.new()
	var error := udp.bind(0, "127.0.0.1")
	if error == OK:
		port = udp.get_local_port()
		_thread.start(_carry.bind(udp, address, there))
	return error


func close() -> void:
	_stop = true
	if _thread.is_started():
		_thread.wait_to_finish()


func _serve(server: TCPServer, game_port: int) -> void:
	var pipes: Array[Pipe] = []
	while not _stop:
		while server.is_connection_available():
			var tcp := server.take_connection()
			var udp := PacketPeerUDP.new()
			if pipes.size() < MOST_PIPES and udp.connect_to_host("127.0.0.1", game_port) == OK:
				pipes.append(Pipe.new(tcp, udp, true))
			else:
				tcp.disconnect_from_host()
		var busy := false
		for pipe: Pipe in pipes.duplicate():
			busy = pipe.pass_on() or busy
			if pipe.broken:
				pipe.close()
				pipes.erase(pipe)
		if not busy:
			OS.delay_usec(IDLE_USEC)
	for pipe in pipes:
		pipe.close()
	server.stop()


func _carry(udp: PacketPeerUDP, address: String, there: int) -> void:
	var tcp := StreamPeerTCP.new()
	if tcp.connect_to_host(address if address.is_valid_ip_address() else IP.resolve_hostname(address), there) != OK:
		return
	var pipe := Pipe.new(tcp, udp, false)
	while not _stop and not pipe.broken:
		if not pipe.pass_on():
			OS.delay_usec(IDLE_USEC)
	pipe.close()


class Pipe:
	var broken := false
	var _tcp: StreamPeerTCP
	var _udp: PacketPeerUDP
	var _known := false                # whether the UDP side knows whom to answer
	var _swift := false
	var _in := PackedByteArray()
	var _out := PackedByteArray()

	func _init(tcp: StreamPeerTCP, udp: PacketPeerUDP, known: bool) -> void:
		_tcp = tcp
		_udp = udp
		_known = known

	## True if anything moved.
	func pass_on() -> bool:
		_tcp.poll()
		var state := _tcp.get_status()
		if state == StreamPeerTCP.STATUS_CONNECTING:
			return false
		if state != StreamPeerTCP.STATUS_CONNECTED:
			broken = true
			return false
		if not _swift:
			_tcp.set_no_delay(true)     # a small packet must not wait for a second one
			_swift = true
		var moved := false
		while _udp.get_available_packet_count() > 0:
			var packet := _udp.get_packet()
			if not _known:
				_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
				_known = true
			_out.append_array([packet.size() >> 8, packet.size() & 255])
			_out.append_array(packet)
			moved = true
		if not _out.is_empty():
			var sent: Array = _tcp.put_partial_data(_out)
			_out = _out.slice(sent[1])
			broken = sent[0] != OK or _out.size() > MOST_WAITING
		var ready := _tcp.get_available_bytes()
		if ready > 0:
			_in.append_array(_tcp.get_data(ready)[1])
			moved = true
		var at := 0
		while _in.size() - at >= 2:
			var size := _in[at] << 8 | _in[at + 1]
			if _in.size() - at - 2 < size:
				break
			if _known:
				_udp.put_packet(_in.slice(at + 2, at + 2 + size))
			at += 2 + size
		if at > 0:
			_in = _in.slice(at)
		return moved

	func close() -> void:
		_tcp.disconnect_from_host()
		_udp.close()
