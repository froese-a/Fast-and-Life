class_name SitPose
extends SkeletonModifier3D
## Setzt eine Figur hin: Oberschenkel nach vorn, Unterschenkel nach unten, Füße auf den Boden.
## Läuft nach der Animation (Idle), der Oberkörper atmet also weiter.
## Optional: Hände nach vorn (z. B. ans Lenkrad oder auf den Tisch).
## Bekommt die Richtungen im Modellraum der Figur (vorn = +Z, oben = +Y).

var thigh_dir := Vector3(0.0, -0.05, 1.0)    ## Richtung Hüfte -> Knie
var shin_dir := Vector3(0.0, -1.0, 0.12)     ## Richtung Knie -> Knöchel
var arms_forward := 0.0                      ## 0 = Arme hängen, 1 = Hände nach vorn (Tisch, Lenkrad)
var upper_arm_dir := Vector3(0.0, -0.55, 0.85)
var lower_arm_dir := Vector3(0.0, 0.1, 1.0)
var leg_spread := 0.06       ## Knie nach außen (Motorrad: mehr)
var arm_in := 0.12           ## Ellbogen nach innen (negativ = nach außen, breiter Lenker)
var hand_in := 0.25          ## Hände nach innen (negativ = nach außen)

var _legs := []   # [Oberschenkel, Unterschenkel, Fuß, Länge Oberschenkel, Länge Unterschenkel]
var _arms := []   # [Oberarm, Unterarm, Handgelenk, Länge Oberarm, Länge Unterarm]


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
		if ul < 0 or ll < 0:
			return false
		var ul_len := sk.get_bone_rest(ll).origin.length()
		# Unterschenkel-Länge aus der Ruhehaltung: Knie bis Fuß
		var ll_len := 0.45
		if ft >= 0:
			ll_len = (sk.get_bone_global_rest(ft).origin - sk.get_bone_global_rest(ll).origin).length()
		_legs.append([ul, ll, ft, ul_len, ll_len])
		var ua := sk.find_bone("UpperArm" + s)
		var la := sk.find_bone("LowerArm" + s)
		var wr := sk.find_bone("Wrist" + s)
		if ua >= 0 and la >= 0 and wr >= 0:
			_arms.append([ua, la, wr, sk.get_bone_rest(la).origin.length(), sk.get_bone_rest(wr).origin.length()])
	return true


func _process_modification() -> void:
	if not _setup():
		return
	var sk := get_skeleton()
	for e in _legs:
		var side: float = signf(sk.get_bone_global_pose(e[0]).origin.x)
		var td := Vector3(thigh_dir.x + side * leg_spread, thigh_dir.y, thigh_dir.z).normalized()
		var hip: Transform3D = sk.get_bone_global_pose(e[0])
		var knee := hip.origin + td * float(e[3])
		_aim(sk, e[0], hip, td, hip.origin)
		var lp: Transform3D = sk.get_bone_global_pose(e[1])
		var sd := shin_dir.normalized()
		_aim(sk, e[1], lp, sd, knee)
		if e[2] >= 0:
			var fp: Transform3D = sk.get_bone_global_pose(e[2])
			var ankle := knee + sd * float(e[4])
			fp.origin = ankle
			sk.set_bone_global_pose(e[2], fp)
	if arms_forward > 0.0:
		for a in _arms:
			var side: float = signf(sk.get_bone_global_pose(a[0]).origin.x)
			var up: Transform3D = sk.get_bone_global_pose(a[0])
			var hang: Vector3 = up.basis.y.normalized()
			var ud := hang.lerp(Vector3(upper_arm_dir.x - side * arm_in, upper_arm_dir.y, upper_arm_dir.z).normalized(), arms_forward).normalized()
			_aim(sk, a[0], up, ud, up.origin)
			var elbow := up.origin + ud * float(a[3])
			var lp2: Transform3D = sk.get_bone_global_pose(a[1])
			var hang2: Vector3 = lp2.basis.y.normalized()
			var ld := hang2.lerp(Vector3(lower_arm_dir.x - side * hand_in, lower_arm_dir.y, lower_arm_dir.z).normalized(), arms_forward).normalized()
			_aim(sk, a[1], lp2, ld, elbow)
			var wp: Transform3D = sk.get_bone_global_pose(a[2])
			wp.origin = elbow + ld * float(a[4])
			wp.basis = Basis(Quaternion(wp.basis.y.normalized(), ld)) * wp.basis
			sk.set_bone_global_pose(a[2], wp)


## Dreht einen Knochen so, dass seine Y-Achse (Knochenrichtung) nach dir zeigt
func _aim(sk: Skeleton3D, bone: int, pose: Transform3D, dir: Vector3, origin: Vector3) -> void:
	var cur := pose.basis.y.normalized()
	var q := Quaternion(cur, dir)
	pose.basis = Basis(q) * pose.basis
	pose.origin = origin
	sk.set_bone_global_pose(bone, pose)


## Hängt die Sitzhaltung an eine Figur aus PersonModel.build()
static func attach(person: Node3D) -> SitPose:
	var sk: Skeleton3D = person.find_children("*", "Skeleton3D", true, false)[0]
	var sp := SitPose.new()
	sk.add_child(sp)
	return sp
