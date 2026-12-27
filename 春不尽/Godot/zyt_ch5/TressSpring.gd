extends SpringBoneSimulator3D
## 显示层的发尾随动。游戏角色转向、急停时在已烘焙的发束上加一层惯性。
## 束根与衣领附近由烘焙曲线定位，依长短、内外层和衣装放开末一至三段。
var _doll := false
var _level := 1.0
var _active_chains := PackedInt32Array()

func prepare(chapter: int) -> void:
    var s := get_skeleton()
    _doll = chapter in [3,4]
    mutable_bone_axes = true
    for tag in range(1,29):
        if s.find_bone("Tress_%02d_04" % tag) >= 0:
            _active_chains.append(tag)
    set_setting_count(_active_chains.size())
    for k in _active_chains.size():
        var tag: int = _active_chains[k]
        var short_curl := tag in [14,18]
        var fine := tag in [13,17] or tag > 22
        var face := tag in [7,8,9,10,19,20,21,22,23,24]
        var close_root := (chapter == 2 and not face) or (chapter == 5 and tag <= 6)
        if not _doll and tag in [19,20]:
            close_root = true
        var anchor := 6 if (chapter == 2 and tag == 13) else 5 if close_root else 4
        set_root_bone(k,s.find_bone("Tress_%02d_%02d" % [tag,6 if short_curl else anchor]))
        set_end_bone(k,s.find_bone("Tress_%02d_07" % tag))
        set_extend_end_bone(k,false)
        set_center_from(k,SpringBoneSimulator3D.CENTER_FROM_WORLD_ORIGIN)
        set_stiffness(k,(7.25 if short_curl else 2.75 if fine else 3.06 if face else 4.12)+.40*sin(tag*2.4))
        set_drag(k,(.71 if short_curl else .416 if fine else .465 if face else .578)+.045*cos(tag*2.4))
        set_gravity(k,0.)
        set_radius(k,.008 if fine else .014)
        set_enable_all_child_collisions(k,true)
    # The spine's rest frame may be rotated in a GLB imported with named bones.
    # Express both the capsule and its vertical axis in that local frame.
    var spine := s.find_bone("Spine01")
    var local := s.get_bone_global_rest(spine).affine_inverse()
    var back := SpringBoneCollisionCapsule3D.new()
    back.name = "BackClearance"
    add_child(back)
    back.set_bone(spine)
    back.set_position_offset(local*Vector3(.003,1.149,-.018))
    back.set_rotation_offset(local.basis.orthonormalized().get_rotation_quaternion())
    back.radius = .130
    back.height = .545
    if not _doll:
        # 裙子的后幅越往下越宽。让发梢在斜面上滑动，急停时仍可左右回摆。
        var train := SpringBoneCollisionPlane3D.new()
        train.name = "BrocadeClearance" if chapter == 5 else "SilkClearance"
        add_child(train)
        train.set_bone(spine)
        train.set_position_offset(local*Vector3(.003,.960,-.214 if chapter == 5 else -.194))
        var plane_basis := Basis(Vector3.RIGHT,-1.335)
        train.set_rotation_offset((local.basis.orthonormalized()*plane_basis).get_rotation_quaternion())
    set_level(1.0)
    active = false

func set_level(amount:float) -> void:
    _level = clampf(amount,0.,1.)
    influence = _level*(.121 if _doll else .149)

func simulate(enabled:bool) -> void:
    var run := enabled and _level>0.
    if active == run:
        return
    active = run
    if run:
        reset()
