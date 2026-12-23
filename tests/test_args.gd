extends RefCounted
## Angaben hinter "--" für den Test selbst, ohne Schalter fürs Spiel wie --karte=klein oder --grafik=einfach.


static func own() -> PackedStringArray:
	var out := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			out.append(a)
	return out
