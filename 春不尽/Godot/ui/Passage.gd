extends Control
## 暖绢上只有一只灰狸奴和一只朱尾蝶。逻辑进度与动作解耦，快慢盘使用同一条循环。
const LEFT=preload("res://ui/flight/left.png")
const RIGHT=preload("res://ui/flight/right.png")
const BODY=preload("res://ui/flight/body.png")
const TABBY=preload("res://ui/flight/pursuit.png")
const PAPER=Color("fffaf2")
const CELL=Vector2(360.,280.)
const DURATION=4.80
const STRIDE=.80
const NOSES=[
    Vector2(251.6,130.3),
    Vector2(251.5,125.6),
    Vector2(251.6,127),
    Vector2(251.6,133),
    Vector2(251.5,138.4),
    Vector2(252.6,140),
    Vector2(255.6,134),
    Vector2(257.5,121.6),
    Vector2(257.6,124.3),
    Vector2(255.6,131.7)
]
var loaded=.0
var elapsed=.0
var stamp=0
var drawn_at=.0
var frame=0
var nose=Vector2.ZERO
var moth=Vector2.ZERO
var preview=false

func _ready():
    mouse_filter=MOUSE_FILTER_IGNORE
    texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    visible=false
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func enter(_stage):
    elapsed=.0
    loaded=.0
    drawn_at=.0
    stamp=Time.get_ticks_msec()
    modulate=Color.WHITE
    visible=true
    update_progress(.045)

func update_progress(portion,_text=""):
    loaded=maxf(loaded,portion)
    queue_redraw()

func _process(_dt):
    if not visible or preview:return
    elapsed=(Time.get_ticks_msec()-stamp)*.001
    if elapsed-drawn_at>=.015:
        drawn_at=elapsed
        queue_redraw()

func butterfly(pivot,at,lean,beat,scale_px):
    # 同一套朱尾蝶原始色层，仅围绕真实翅根转动，永远以白色绘制。
    var rect=Rect2(Vector2(-512.,-418.),Vector2(1024.,1024.))
    var aperture=.30+.7*pow(.50+.50*sin(beat),.69)
    var parallax=.098*sin(beat-.86)
    for side in [-1.,1.]:
        var posture=Vector2(maxf(.18,aperture+side*parallax),1.)*scale_px/1024.
        draw_set_transform_matrix(pivot*Transform2D(lean+side*(1.-aperture)*.144,posture,0.,at))
        draw_texture_rect(LEFT if side<0. else RIGHT,rect,false,Color.WHITE)
    draw_set_transform_matrix(pivot*Transform2D(lean,Vector2.ONE*scale_px/1024.,0.,at))
    draw_texture_rect(BODY,rect,false,Color.WHITE)

func _draw():
    draw_rect(Rect2(Vector2.ZERO,size),PAPER)
    var sc=minf(size.x/1196.,size.y/576.)
    var pivot=Transform2D(0.,Vector2.ONE*sc,0.,size*.5)
    # 参考小跑每周期约 24 个视频帧。每帧重绘四肢轮廓，用十张关键姿态还原轻快的停顿。
    # 视点在最初几秒慢慢跟上，慢设备等候再久也不会有折返、出画或两只猫同时出现。
    var u=TAU*fposmod(elapsed,DURATION)/DURATION
    var pose=int(floor(fposmod(elapsed,STRIDE)*10./STRIDE))%10
    var calling=elapsed>=.058 and elapsed<.69
    frame=pose+(10 if calling else 0)
    var advance=171.*(1.-exp(-elapsed*.405))
    var foot=Vector2(-194.+advance,79.)
    var scale_cat=.717
    var source=Rect2(Vector2(frame%5,floori(frame/5.))*CELL,CELL)
    var rect=Rect2(foot-Vector2(180.,241.)*scale_cat,CELL*scale_cat)
    draw_set_transform_matrix(pivot)
    draw_texture_rect_region(TABBY,rect,source,Color.WHITE,false,true)
    nose=rect.position+NOSES[pose]*scale_cat
    # 蝶先俯冲、再向右上方飞，猫鼻与蝶翅留出空气。翅根画法和原色不变。
    var ahead=194.+18.*sin(2.*u-.46)+9.*cos(3.*u+.4)
    moth=Vector2(foot.x+ahead,-51.-23.*sin(2.*u+.21)-12.*sin(3.*u-1.25))
    var lean=.92-.32*cos(u*2.+.27)-.089*cos(u*3.-1.15)
    butterfly(pivot,moth,lean,TAU*13.*elapsed/DURATION+.43*sin(u*3.)+1.12,84.+3.*cos(u*2.))
    draw_set_transform_matrix(Transform2D.IDENTITY)
