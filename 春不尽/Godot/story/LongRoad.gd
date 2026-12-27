extends RefCounted
## 章首的山水长径按行进顺序建造，平台坐标同时用于庭院、踏面、引线及寻信路线。
const WATER=[-1.30,-.98,-1.10,-9.5,-3.57]
const COUNT=[28,31,21,22,32]
const INTERVAL=[6.12,6.34,4.92,4.96,6.12]
const RIDGE=[
    [0.,.18,.32,.09,.26,1.46,2.43,1.74,1.03,.75,1.27],
    [.17,.12,.43,1.41,.26,.08,.51,1.73,1.41,.68,.29],
    [.29,.57,1.63,2.63,3.74,3.66,3.16,2.01,1.74,1.01,.96],
    [-.01,-.48,-1.26,-1.81,-2.59,-3.66,-3.62,-3.1,-2.07,-1.4,-.19],
    [.24,.54,1.75,2.02,1.59,2.96,3.83,5.32,5.26,5.34,6.12]
]
const BENDS=[
    [2.3,.18,-1.65,-4.25,-2.0,1.93,4.55,.74,-3.0,-2.1,.64],
    [-.24,-4.5,-5.4,-1.3,3.8,6.34,2.2,-1.79,-1.51,2.4,1.0],
    [.35,1.34,3.16,.53,-2.99,-3.5,-.26,2.14,2.33,.12,-.64],
    [.15,-2.43,-2.44,.21,3.64,3.17,1.24,-1.21,-3.27,-1.65,-.2],
    [.88,4.50,6.84,2.44,-2.16,-1.80,2.95,4.69,.73,-2.47,-1.25]]
const HOPS=[
    [3,7,8,13,17,20,21,24],
    [3,6,7,11,14,15,19,23,24,28],
    [2,5,6,9,12,15,16,19],
    [2,5,9,10,13,14,16,19],
    [2,5,6,8,11,15,16,18,19,21,24,26,27,30]]
const LANES=[
    [1,4,10,13,18,22,25],
    [1,4,7,10,13,18,21,24,27,29],
    [1,3,6,8,11,14,17,19],
    [1,3,5,7,9,11,13,15,17,19,20],
    [1,4,6,8,11,14,16,19,21,24,26,28,30]]
static func sample_row(points,t):
    var u=clampf(t,0.,1.)*float(points.size()-1)
    var i=mini(floori(u),points.size()-2)
    return lerpf(points[i],points[i+1],u-i)
static func section(a,b,width,kind,id,style):
    return {"a":a,"b":b,"width":float(width),"kind":kind,"id":int(id),"style":int(style)}
static func plan(stage:int)->Dictionary:
    var j=stage-1
    var main=[]
    var spurs=[]
    var flags=[]
    var flag_sections=[]
    var n=int(COUNT[j])
    var inc=INTERVAL[j]
    var start_x=-67.5-inc*n
    var puppet=stage in [3,4]
    var low=sample_row(RIDGE[j],0.)
    var curve=sample_row(BENDS[j],0.)
    for i in n:
        var u=float(i+1)/n
        var kind=["hall","garden","walk","stone","garden","ramp","bridge","garden","stone","walk","hall"][(i+j*3)%11]
        var gap=.0
        if i in HOPS[j]:
            gap=(.58+.066*(i%3) if puppet else (1.06+.14*(i%4) if stage!=5 else 1.40+.16*(i%4)))
            kind="stone"
        var style=mini(4,floori(u*5.))
        var h=sample_row(RIDGE[j],u)
        var z=sample_row(BENDS[j],u)
        if i==0 or i==n-1 or i in LANES[j] or gap>0.:
            if i in LANES[j] and not gap:kind="garden"
            h=low
            z=curve
        if i==0:kind="hall"
        if i==n-1:kind="gate"
        var span=inc-gap
        var a=Vector3(start_x+i*inc+gap,low,curve)
        var b=Vector3(start_x+(i+1)*inc,move_toward(low,h,span*(.175 if puppet else .24)),move_toward(curve,z,span*.50))
        if absf(b.y-a.y)>.18:kind="ramp"
        var width={"hall":5.8,"garden":4.66,"bridge":3.32,"walk":3.82,"stone":3.16,"ramp":3.62,"gate":5.8}[kind]
        if i in LANES[j]:width=4.86 if kind!="stone" else 3.76
        main.append(section(a,b,width,kind,i,style))
        low=b.y
        curve=b.z
    var start=main[0].a+Vector3(1.58,0.,0.)
    var gate=main[-1].b-Vector3(1.42,0.,0.)
    for i in LANES[j]:
        var lane=main[i]
        var center=lane.a.lerp(lane.b,.50)
        var sign_z=-1. if (j+flags.size())%2==0 else 1.
        var length=4.54+float((i+stage)%4)*.79
        if stage==1 and flags.size()<2:length=3.65+flags.size()*.64
        var v=Vector3(.31*float((i%3)-1),0.,sign_z)
        var turn=center+v*length
        var branch=center+v*(lane.width*.5-.6)
        var slope=.27 if flags.size()%3==2 else 0.
        turn.y+=slope
        var tip=turn+Vector3(.0,0.,sign_z*(3.26 if i%2 else 4.12))
        spurs.append(section(branch,turn,2.18,"spur",i,lane.style))
        spurs.append(section(turn-Vector3(0.,0.,sign_z*.17),tip,3.76,"alcove",i,lane.style))
        flags.append(turn.lerp(tip,.56))
        flag_sections.append(i)
    return {"stage":stage,"water":WATER[j],"start":start,"gate":gate,"main":main,"spurs":spurs,"flags":flags,"split":flag_sections}

