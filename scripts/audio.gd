extends Node
## Автозавантаження «Audio»: звукові ефекти.
## Основне джерело — res://audio/sfx/<назва>.wav (синтезовані tools/sfx_synth.py, 44.1 кГц стерео).
## Якщо файлу немає — процедурний «біп»-запасний варіант нижче.

const SFX_DIR := "res://audio/sfx/"
## Звуки, що часто повторюються: невеликий випадковий зсув висоти, щоб не «різали» вухо.
const VARY := {"jump": 0.06, "djump": 0.05, "walljump": 0.06, "land": 0.08, "dash": 0.05, "tick": 0.08,
	"key": 0.1, "shift": 0.03, "link": 0.04, "bot": 0.08, "zap": 0.1, "acid": 0.1, "launch": 0.05, "death": 0.03}
## Мінімальна пауза між однаковими звуками (с) — щоб 10 «тіків» за кадр не злились у тріск.
const MIN_GAP := {"tick": 0.03, "key": 0.02, "land": 0.08, "acid": 0.12, "bot": 0.1, "zap": 0.06}
## Гучність окремих звуків (дБ) відносно файлу.
const GAIN := {"tick": -4.0, "menu": -2.0, "land": -5.0, "thunder": 1.0, "boom": 1.0}

var sounds := {}
var _pool: Array[AudioStreamPlayer] = []
var _i := 0
var _last := {}


func _ready() -> void:
	sounds = {
		"jump": _tone(240, 480, 0.08, "square", 0.12), "djump": _tone(380, 760, 0.08, "square", 0.12),
		"walljump": _tone(300, 520, 0.06, "square", 0.12), "dash": _tone(180, 600, 0.12, "saw", 0.14),
		"menu": _tone(520, 880, 0.05, "square", 0.12), "tick": _tone(600, 600, 0.03, "square", 0.08),
		"key": _tone(900, 700, 0.025, "square", 0.07),
		"shift": _tone(400, 900, 0.14, "square", 0.15), "link": _tone(700, 1200, 0.09, "square", 0.13),
		"deny": _tone(110, 90, 0.2, "square", 0.15), "open": _tone(330, 990, 0.4, "sine", 0.3),
		"segfault": _tone(120, 50, 0.3, "saw", 0.2), "boom": _tone(90, 30, 1.2, "noise", 0.6),
		"underflow": _tone(400, 40, 1.2, "sine", 0.3), "death": _tone(200, 40, 0.35, "saw", 0.18),
		"win": _tone(523, 1046, 0.7, "sine", 0.3), "start": _tone(220, 880, 0.25, "sine", 0.25),
		"zone": _tone(440, 880, 0.3, "sine", 0.25), "thunder": _tone(70, 25, 2.2, "noise", 0.7),
		"zap": _tone(1800, 200, 0.25, "saw", 0.25), "alarm": _tone(660, 440, 0.5, "square", 0.18),
		"acid": _tone(300, 280, 0.15, "noise", 0.15), "bot": _tone(160, 220, 0.12, "square", 0.12),
	}
	for k in sounds.keys() + ["land", "respawn", "charge", "launch", "phase", "gravity", "surge_in", "surge_out", "splash"]:
		var path: String = SFX_DIR + k + ".wav"
		if ResourceLoader.exists(path):
			sounds[k] = load(path)
	for i in 16:
		var a := AudioStreamPlayer.new()
		add_child(a)
		_pool.append(a)


func play(name: String, pitch := 1.0) -> void:
	if not sounds.has(name):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(name, -1.0)) < float(MIN_GAP.get(name, 0.0)):
		return
	_last[name] = now
	# вільний плеєр; якщо всі зайняті — перериваємо найстаріший
	var a: AudioStreamPlayer = null
	for k in _pool.size():
		var c := _pool[(_i + k) % _pool.size()]
		if not c.playing:
			a = c
			_i = (_i + k + 1) % _pool.size()
			break
	if a == null:
		a = _pool[_i]
		_i = (_i + 1) % _pool.size()
	a.stream = sounds[name]
	var v: float = VARY.get(name, 0.0)
	a.pitch_scale = pitch * (1.0 + randf_range(-v, v))
	a.volume_db = GAIN.get(name, 0.0)
	a.play()


func _tone(f0: float, f1: float, dur: float, wave := "square", vol := 0.25) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		var f := f0 * pow(f1 / f0, t)
		phase += f / rate
		var s: float
		match wave:
			"square":
				s = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			"saw":
				s = fmod(phase, 1.0) * 2.0 - 1.0
			"noise":
				s = randf() * 2.0 - 1.0
			_:
				s = sin(phase * TAU)
		s *= vol * pow(1.0 - t, 2.0)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w
