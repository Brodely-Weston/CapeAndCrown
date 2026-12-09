class_name Looping
## Seamless looping for an imported WAV. The loop end is counted in sample frames, worked out from the stream's
## length — not from its byte size, which is wrong for compressed imports (QOA, Godot's default) and made the
## old loops cut off part-way and jump back to the start.

static func loop(stream: AudioStreamWAV) -> AudioStreamWAV:
	var s := stream.duplicate() as AudioStreamWAV
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(round(s.get_length() * float(s.mix_rate)))
	return s
