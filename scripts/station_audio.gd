extends Node

# Short synthesized cues keep the prototype self-contained.
var tones := {}
var announcement := AudioStreamPlayer.new()
var feedback := AudioStreamPlayer.new()
var recovery := AudioStreamPlayer.new()


func _ready() -> void:
	add_child(announcement)
	add_child(feedback)
	add_child(recovery)
	recovery.stream = _sequence([784, 988, 1175, 1568], 0.095)
	tones = {
		"travel": _sequence([440, 554, 659], 0.12),
		"gate": _sequence([112, 163, 105, 199, 96], 0.12),
		"banquet": _sequence([294, 349, 440, 415], 0.18),
		"belfry": _sequence([196, 98, 185, 92], 0.24),
		"wharf": _sequence([92, 98, 110, 82], 0.23),
		"theater": _sequence([330, 392, 523, 494, 392], 0.13),
		"beacon": _sequence([494, 247, 523, 261], 0.15),
		"paper-ferry": _sequence([932, 294, 147, 0, 196], 0.12),
		"paper-alley": _sequence([587, 659, 784, 392, 330], 0.14),
		"paper-shrine": _sequence([147, 0, 147, 110, 73], 0.17),
		"printshop": _sequence([110, 220, 98, 196, 73], 0.13),
		"combat": _sequence([370, 494], 0.09),
		"reinforcement": _sequence([349, 466, 349, 698], 0.105),
		"hit": _sequence([880, 554], 0.042),
		"clear": _sequence([659, 988], 0.068),
		"wrong": _sequence([170], 0.055),
		"hurt": _sequence([196, 123], 0.13),
		"boss": _sequence([220, 233, 147, 110], 0.13),
		"boss_hit": _sequence([830, 466, 349, 196], 0.065),
		"bite": _sequence([170, 110, 85, 58], 0.095),
		"victory": _sequence([440, 554, 659, 880], 0.16),
		"defeat": _sequence([294, 247, 196], 0.17),
	}


func cue(event: String) -> void:
	var player := feedback if event in ["hit", "clear", "wrong", "hurt", "boss_hit", "bite"] else announcement
	player.stream = tones[event]
	player.play()


func _sequence(notes: Array, seconds: float) -> AudioStreamWAV:
	const RATE := 22050
	var count := roundi(RATE * seconds)
	var data := PackedByteArray()
	data.resize(count * notes.size() * 2)
	for n in notes.size():
		var frequency: float = notes[n]
		for i in count:
			var time := float(i) / RATE
			var phase := TAU * frequency * time
			var envelope := minf(time / 0.006, 1.0) * pow(1.0 - float(i) / count, 1.7)
			var sample := sin(phase) + 0.22 * sin(phase * 2)
			data.encode_s16(2 * (n * count + i), roundi(4400.0 * sample * envelope))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
