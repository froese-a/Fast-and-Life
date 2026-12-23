class_name WebMusic
extends RefCounted
## Musik in der Web-Version: der Browser spielt die MP3 selbst ab.
## Godot müsste ein ganzes Lied auf einmal entpacken. Das kostet rund 35 MB Speicher und hält das Spiel
## bei jedem Liedwechsel spürbar an, auf dem Tablet also genau dann, wenn die Verfolgung losgeht.

## Läuft über einen eigenen Lautstärkeregler, weil iPad und iPhone die Lautstärke eines
## <audio>-Elements nicht ändern lassen. Browser erlauben Ton erst nach dem ersten Antippen.
const JS := """
(function () {
	if (window.falMusik) return;
	var el = new Audio(), urls = {}, want = false, ctx = null, gain = null;
	var Ctx = window.AudioContext || window.webkitAudioContext;
	el.preload = 'auto';
	function go() {
		if (!want || document.hidden) return;
		if (ctx && ctx.state !== 'running') ctx.resume();
		var p = el.play();
		if (p) p.catch(function () {});
	}
	try {
		ctx = new Ctx();
		gain = ctx.createGain();
		gain.gain.value = 0;
		ctx.createMediaElementSource(el).connect(gain);
		gain.connect(ctx.destination);
	} catch (e) { gain = null; }
	['pointerup', 'touchend', 'keydown'].forEach(function (n) {
		window.addEventListener(n, function () {
			if (want && (el.paused || (ctx && ctx.state !== 'running'))) go();
		}, true);
	});
	document.addEventListener('visibilitychange', function () {
		if (document.hidden) el.pause(); else go();
	});
	el.addEventListener('ended', function () { want = false; });
	window.falMusik = {
		has: function (name) { return !!urls[name]; },
		add: function (name, b64) {
			var s = atob(b64), a = new Uint8Array(s.length);
			for (var i = 0; i < s.length; i++) a[i] = s.charCodeAt(i);
			urls[name] = URL.createObjectURL(new Blob([a], { type: 'audio/mpeg' }));
		},
		play: function (name) { el.src = urls[name]; want = true; go(); },
		stop: function () { want = false; el.pause(); },
		volume: function (v) { if (gain) gain.gain.value = v; else el.volume = v; },
		playing: function () { return want; }
	};
})();
"""
var _js: JavaScriptObject
var _volume := -1.0


func _init() -> void:
	JavaScriptBridge.eval(JS, true)
	_js = JavaScriptBridge.get_interface("falMusik")


func play(name: String, song: AudioStreamMP3) -> void:
	if not _js.has(name):
		_js.add(name, Marshalls.raw_to_base64(song.data))
	_js.play(name)


func stop() -> void:
	_js.stop()


func is_playing() -> bool:
	return _js.playing()


## Lautstärke 0..1
func set_volume(v: float) -> void:
	if absf(v - _volume) > 0.002 or (v == 0.0 and _volume != 0.0):
		_volume = v
		_js.volume(v)
