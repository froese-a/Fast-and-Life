class_name SwimPose
extends SkeletonModifier3D
## Schwimmen: Kraulen in Bewegung, Wassertreten im Stand. Läuft nach der Animation
## (Idle) und stellt Arme, Beine und Oberkörper. Richtungen im Modellraum der Figur
## (vorn = +Z, oben = +Y); die Figur wird zum Kraulen von außen nach vorn gekippt,
## +Y zeigt dann in Schwimmrichtung und +Z zum Grund.

var crawl := 0.0      ## 0 = Wassertreten, 1 = Kraulen (dazwischen wird überblendet)
var phase := 0.0      ## Armzug-Phase in Umdrehungen (1.0 = ein Zug beider Arme)
var amount := 0.0     ## 0 = aus (normale Animation), 1 = ganz Schwimmen

var _legs := []   # [Oberschenkel, Unterschenkel, Fuß, Länge Oberschenkel, Länge Unterschenkel, Seite]
var _arms := []   # [Oberarm, Unterarm, Handgelenk, Länge Oberarm, Länge Unterarm, Seite]
var _torso := -1
var _neck := -1


func _setup() -> bool:
	var sk := get_skeleton()
	if sk == null:
		return false
	if not _legs.is_empty():
		return true
	for s in [".L", ".R"]:
		var ul := sk.find_bone("UpperLeg" + s)
		var ll := sk.find_bone("LowerLeg" + s)
		var ft := sk.find_bone("Foot" + s)
		var ua := sk.find_bone("UpperArm" + s)
		var la := sk.find_bone("LowerArm" + s)
		var wr := sk.find_bone("Wrist" + s)
		if ul < 0 or ll < 0 or ft < 0 or ua < 0 or la < 0 or wr < 0:
			_legs.clear()
			return false
		var side := signf(sk.get_bone_global_rest(ul).origin.x)
		_legs.append([ul, ll, ft, sk.get_bone_rest(ll).origin.length(),
			(sk.get_bone_global_rest(ft).origin - sk.get_bone_global_rest(ll).origin).length(), side])
		_arms.append([ua, la, wr, sk.get_bone_rest(la).origin.length(), sk.get_bone_rest(wr).origin.length(), side])
	_torso = sk.find_bone("Torso")
	_neck = sk.find_bone("Neck")
	return true


func _process_modification() -> void:
	if amount <= 0.001 or not _setup():
		return
	var sk := get_skeleton()
	var ph := phase * TAU
	# Oberkörper rollt beim Kraulen mit dem Armzug
	if _torso >= 0:
		var tp := sk.get_bone_global_pose(_torso)
		var roll := sin(ph) * 0.35 * crawl * amount
		tp.basis = Basis(Vector3.UP, roll) * tp.basis
		sk.set_bone_global_pose(_torso, tp)
	# Kopf beim Kraulen etwas anheben (Blick nach vorn statt zum Grund)
	if _neck >= 0:
		var np := sk.get_bone_global_pose(_neck)
		np.basis = Basis(Vector3.RIGHT, -0.5 * crawl * amount) * np.basis
		sk.set_bone_global_pose(_neck, np)
	for a in _arms:
		var side: float = a[5]
		# Kraulen: Arm kreist in der Längsebene. t = 0 über dem Kopf, 0.25 unter dem Körper,
		# 0.5 an der Hüfte, 0.75 über dem Rücken (Rückholphase mit hohem Ellbogen)
		var t := ph + (0.0 if side > 0.0 else PI)
		var up_c := Vector3(side * (0.15 + 0.35 * maxf(-sin(t), 0.0)), cos(t), sin(t)).normalized()
		var bend := 0.35 + 0.9 * maxf(-sin(t), 0.0)   # unter Wasser fast gestreckt, beim Rückholen gebeugt
		var low_c := up_c.rotated(Vector3(side, 0, 0).normalized(), bend * (1.0 if sin(t) < 0.0 else 0.6)).normalized()
		if sin(t) < 0.0:
			# Rückholen: Unterarm hängt Richtung Wasser (Hand vor dem Ellbogen)
			low_c = (up_c * 0.2 + Vector3(0, cos(t) * 0.5 + 0.5, 0.8)).normalized()
		# Wassertreten: Arme seitlich, Hände kreisen flach vor dem Körper
		var sc := sin(ph * 1.4 + (0.0 if side > 0.0 else PI))
		var up_t := Vector3(side * 0.85, -0.25, 0.35 + 0.25 * sc).normalized()
		var low_t := Vector3(side * (0.35 - 0.25 * sc), -0.15, 1.0).normalized()
		var ud := up_t.slerp(up_c, crawl)
		var ld := low_t.slerp(low_c, crawl)
		var up: Transform3D = sk.get_bone_global_pose(a[0])
		ud = up.basis.y.normalized().slerp(ud, amount)
		_aim(sk, a[0], up, ud, up.origin)
		var elbow: Vector3 = up.origin + ud * float(a[3])
		var lp: Transform3D = sk.get_bone_global_pose(a[1])
		ld = lp.basis.y.normalized().slerp(ld, amount)
		_aim(sk, a[1], lp, ld, elbow)
		var wp: Transform3D = sk.get_bone_global_pose(a[2])
		wp.origin = elbow + ld * float(a[4])
		wp.basis = Basis(Quaternion(wp.basis.y.normalized(), ld)) * wp.basis
		sk.set_bone_global_pose(a[2], wp)
	for e in _legs:
		var side: float = e[5]
		# Kraulen: Wechselbeinschlag, drei Schläge pro Armzug, Knie leicht gebeugt
		var k := sin(ph * 3.0 + (0.0 if side > 0.0 else PI))
		var th_c := Vector3(side * 0.08, -1.0, 0.16 * k).normalized()
		var sh_c := Vector3(side * 0.05, -1.0, 0.16 * k + 0.22 * maxf(k, 0.0)).normalized()
		# Wassertreten: Beine radeln langsam unter dem Körper
		var c := sin(ph * 1.4 + (0.0 if side > 0.0 else PI))
		var th_t := Vector3(side * 0.3, -0.75, 0.45 + 0.3 * c).normalized()
		var sh_t := Vector3(side * 0.15, -1.0, -0.35 + 0.35 * c).normalized()
		var td := th_t.slerp(th_c, crawl)
		var sd := sh_t.slerp(sh_c, crawl)
		var hip: Transform3D = sk.get_bone_global_pose(e[0])
		td = hip.basis.y.normalized().slerp(td, amount)
		_aim(sk, e[0], hip, td, hip.origin)
		var knee: Vector3 = hip.origin + td * float(e[3])
		var lp2: Transform3D = sk.get_bone_global_pose(e[1])
		sd = lp2.basis.y.normalized().slerp(sd, amount)
		_aim(sk, e[1], lp2, sd, knee)
		var fp: Transform3D = sk.get_bone_global_pose(e[2])
		fp.origin = knee + sd * float(e[4])
		# Fußspitzen gestreckt (in Beinrichtung)
		fp.basis = Basis(Quaternion((fp.basis.z).normalized(), sd.lerp(fp.basis.z.normalized(), 1.0 - amount * crawl).normalized())) * fp.basis
		sk.set_bone_global_pose(e[2], fp)


## Dreht einen Knochen so, dass seine Y-Achse (Knochenrichtung) nach dir zeigt
func _aim(sk: Skeleton3D, bone: int, pose: Transform3D, dir: Vector3, origin: Vector3) -> void:
	var cur := pose.basis.y.normalized()
	if cur.dot(dir) < -0.999:
		dir = (dir + Vector3(0.001, 0, 0.001)).normalized()
	pose.basis = Basis(Quaternion(cur, dir)) * pose.basis
	pose.origin = origin
	sk.set_bone_global_pose(bone, pose)


## Hängt die Schwimmhaltung an eine Figur aus PersonModel.build()
static func attach(person: Node3D) -> SwimPose:
	var sk: Skeleton3D = person.find_children("*", "Skeleton3D", true, false)[0]
	var sp := SwimPose.new()
	sk.add_child(sp)
	return sp
