extends RefCounted
# 从脚下的实体地面开始，用略收肩、屈膝的体积扫过树干两侧。
# 只在抓握时检查。上行和下行复用完全相同的路径，镜头不影响落点。
const UP=Vector3.UP
var field
var stem
var guide
var radius
var entry
var foot
var exit
var facing
var bend
var sink=.0
var floor_h=.0
var edge_h=.0
var shape=CapsuleShape3D.new()
var query=PhysicsShapeQueryParameters3D.new()
var water=false
var ladder=false
var course=PackedVector3Array()
var normals=PackedVector3Array()
var top=PackedVector3Array()
var debug=""
var ceiling={}
var tried={}
var detail=false
func _init():
    shape.radius=.159
    shape.height=1.328
    query.shape=shape
    query.collision_mask=1
    query.margin=.002
func clear(p):
    query.transform=Transform3D(Basis.IDENTITY,p+UP*.891)
    return field.world.direct_space_state.intersect_shape(query,1).is_empty()
func sweep(a,b):
    var length=a.distance_to(b)
    if length<.013:return true
    var count=ceili(length/.102)
    for j in range(1,count+1):
        if not clear(a.lerp(b,float(j)/count)):return false
    return true
func sample(chain,progress):
    var u=clampf(progress,.0,1.)*(chain.size()-1)
    var i=mini(chain.size()-2,floori(u))
    return chain[i].lerp(chain[i+1],u-i)
func parameter(y):return (y-floor_h)/maxf(.001,edge_h-floor_h)
func at(y):return sample(course,parameter(y))
func face(y):return sample(normals,parameter(y)).normalized()
func arc(u):
    return sample(top,u)
func ground_for(p):
    var z=field.vertical(Vector3(p.x,stem.base.y,p.z),1.32,1.91)
    var w=field.water(p)-.92
    if z and z.position.y>w:
        if z.normal.y<.617:return null
        var q=z.position+UP*.031
        if not field.has_room(q):return null
        return q
    if absf(stem.base.y-w)>1.67:return null
    p.y=w
    if not field.has_room(p):return null
    return p
func low_side(guide_in,normal,descend):
    var origin=stem.base
    var x=guide_in.point_at(stem,origin.y+(.22 if ladder else .73))
    x.y=origin.y
    var dist=guide_in.radius_at(stem,origin.y+.73)
    if not descend and entry.y<origin.y+1.26 and entry.y>origin.y-1.62 and guide_in.tr.backed() and field.has_room(entry):
        return entry
    var ds=[.417,.58,.813,.993] if not ladder else [.34,.18,.54,.68]
    for d in ds:
        var p=ground_for(x+normal*(d+dist))
        if p!=null and p.y<stem.points[-1].y-.26:return p
    return null
func strip(guide_in,radial,final,extra):
    course.clear()
    normals.clear()
    var n=maxi(2,ceili((edge_h-floor_h)/.173))
    var rotation=radial.signed_angle_to(final,UP)
    for j in range(n+1):
        var u=float(j)/n
        var y=lerpf(floor_h,edge_h,u)
        var normal=radial.rotated(UP,rotation*smoothstep(.045,.98,u))
        var ring=y+(.205 if ladder else .785)
        var trunk=guide_in.point_at(stem,ring)
        var r=guide_in.radius_at(stem,ring)+(.315 if ladder else .34)+extra
        var p=Vector3(trunk.x,y,trunk.z)+normal*r
        if not clear(p):return false
        if j>0 and not sweep(course[-1],p):return false
        course.append(p)
        normals.append(normal)
    return true
func crest(final,depth,early=false):
    top.clear()
    var a=course[-1]
    var b=exit
    var count=23
    for i in range(count+1):
        var u=float(i)/count
        var v=smoothstep(.39 if not ladder else .47,.982,u)
        # 先把肩膀绕到分叉外沿，再侧身翻上树枝。
        var p=a.lerp(b,v)+final*(sin((u if early else v)*PI)*depth)
        p.y=lerpf(a.y,b.y,smoothstep(.0,.606,u))+.126*sin(PI*u)
        if not clear(p) or (i and not sweep(top[-1],p)):
            if detail:
                var test=field.world.direct_space_state.intersect_shape(query,1)
                if test:ceiling[test[0].collider.name]=[i,p.snapped(Vector3.ONE*.01)]
            return false
        top.append(p)
    return true
func solve(gr,radial,descending,landing):
    detail=OS.get_cmdline_user_args().has("detail")
    stem=gr.hold
    field=gr.field
    entry=gr.tr.location
    exit=landing
    ladder=stem.kind=="ladder"
    var end=stem.points[-1]
    var upper=end.y-(.961 if ladder else .944)
    var axis=stem.face
    # 先从人物正面握住，遇到分枝再试从侧面绕。梯脚必须贴着架梁。
    var angles=[.0] if ladder else [.0,.32,-.32,.68,-.68,1.03,-1.03,1.41,-1.41,1.96,-1.96,2.48,-2.48,PI]
    var approaches=[.0] if ladder else [.0,.233,-.233,.514,-.514,.84,-.84,1.24,-1.24]
    if descending and not ladder:approaches.append_array([1.72,-1.72,2.38,-2.38,PI])
    var offsets=[.0,.105,.205] if not ladder else [.0,.068,.165]
    var farthest=-1
    for twist in approaches:
        var direction=radial.rotated(UP,twist)
        foot=low_side(gr,direction,descending)
        if foot==null:continue
        farthest=maxi(farthest,0)
        water=foot.y<field.water(foot)-.88
        floor_h=maxf(stem.base.y+.026,foot.y+.021)
        edge_h=maxf(floor_h+.071,upper)
        if floor_h>end.y-.133:continue
        for bonus in offsets:
            for theta in angles:
                var mark=Vector3(theta,bonus,edge_h).snapped(Vector3.ONE*.001)
                if tried.has(mark):continue
                var final=axis.rotated(UP,theta)
                if not strip(gr,direction,final,bonus):continue
                farthest=maxi(farthest,1)
                if not sweep(foot,course[0]):continue
                if not descending:
                    var p=at(entry.y)
                    if p.distance_to(entry)>1.74 or not sweep(entry,p):continue
                elif not sweep(landing,entry):continue
                farthest=maxi(farthest,2)
                tried[mark]=true
                for depth in [.106,.31,.54,-.107,.73] if not ladder else [.0,.13]:
                    if crest(final,depth):return true
                if not ladder:
                    for depth in [.24,.47,.69,-.22]:
                        if crest(final,depth,true):return true
                    var side=(exit-course[-1]).cross(UP).normalized()
                    for depth in [.42,-.42,.68,-.68]:
                        if crest(side,depth,true):return true
    debug=str(farthest)+" "+str(ceiling)
    return false

