extends Node
## 章节原声、溪流、拟音、单独的书信对白。章节动画和主页保留各自的原声。
signal voice_changed(id:int)
var music:AudioStreamPlayer
var brook:AudioStreamPlayer
var voice:AudioStreamPlayer
var takes=[]
var current=0
var foley:Dictionary={}
var channels:Array=[]
var cursor=0
var dim=false
var playing=false
var ambience=false
var setting:Dictionary
var steps=0.
var depth=2.
var duck_gain=1.
var music_gain=.0
var water_gain=.0
var gain=1.
var last_kind=""
var panning=1.
func make_track():
    var p=AudioStreamPlayer.new()
    add_child(p)
    return p
func setup(cfg):
    setting=cfg
    music=make_track()
    voice=make_track()
    brook=make_track()
    for j in 12:channels.append(make_track())
    for n in range(1,28):
        if ResourceLoader.exists("res://voice/%02d.mp3"%n):takes.append(n)
    voice.finished.connect(stop_reading)
    for kind in ["jump","page","tap","paper","metal","rest","surface","wings","break","kitten"]:
        foley[kind]=load("res://sound/"+kind+".wav")
    for kind in ["board","dust","slab"]:
        for j in 3:foley[kind+str(j)]=load("res://sound/"+kind+str(j)+".wav")
    var loop=load("res://sound/Brook.mp3")
    loop.loop=true
    brook.stream=loop
func chapter(ch):
    var theme=load("res://music/season_%02d.ogg"%ch)
    theme.loop=true
    theme.loop_offset=0.
    music.stream=theme
    playing=true
    music_gain=0.
    water_gain=0.
    music.volume_db=-80.
    music.play()
    brook.volume_db=-80.
    if not brook.playing:brook.play()
    ambience=true
    gain=1.
    steps=0.
func silence():
    playing=false
    ambience=false
    music.stop()
    music.stream=null
    stop_reading()
    brook.stop()
    for player in channels:player.stop()
func level(p,water):
    depth=maxf(.0,p.y-water)
func stop_reading():
    voice.stop()
    voice.stream=null
    if current:
        current=0
        voice_changed.emit(0)
func speak(n):
    if current==n:
        stop_reading()
        return
    if not n in takes:return
    stop_reading()
    current=n
    voice.stream=load("res://voice/%02d.mp3"%n)
    voice.volume_db=linear_to_db(maxf(.0001,setting.sfx))
    voice.play()
    voice_changed.emit(n)
func sound(what,db=-6.,variation=.035):
    if not foley.has(what) or setting.sfx<.001:return
    var track=channels[cursor]
    cursor=(cursor+1)%channels.size()
    track.stop()
    track.stream=foley[what]
    track.pitch_scale=1.+randf_range(-variation,variation)
    track.volume_db=linear_to_db(setting.sfx)+db
    track.play()
func walking(g,dt):
    var tr=g.traveller
    level(tr.location,g.habitat.water(tr.location))
    if g.flying or not tr.backed() or tr.velocity.length()<.3:return
    var moved=tr.velocity.slide(Vector3.UP).length()
    if g.habitat.motor.get_real_velocity().length()<.21:return
    steps-=dt*moved
    if steps<=0.:
        steps=.61 if tr.puppet else (.95 if moved<4. else 1.24)
        step(g,-14. if tr.puppet else -12.)
func step(g,db):
    var kind=g.habitat.category
    if kind=="Gold":
        sound("rest",db-2.)
        return
    var k="slab"
    if kind in ["Lacquered","Bark","Plank","Wood","Timber","Woven","Rungs"]:k="board"
    elif kind in ["Meadow","Moss","Ground"]:k="dust"
    sound(k+str(randi()%3),db+randf_range(-1.,1.),.095)
func _process(dt):
    if not music or not setting:return
    duck_gain=lerpf(duck_gain,.22 if current!=0 else (.45 if dim else 1.),1.-exp(-dt*6.2))
    music_gain=lerpf(music_gain,(.51*setting.music*gain*duck_gain) if playing else .0,1.-exp(-dt*2.6))
    music.volume_db=linear_to_db(maxf(.0001,music_gain))
    var near=lerpf(.47,.093,smoothstep(.0,5.,depth))
    water_gain=lerpf(water_gain,(setting.sfx*near*gain*duck_gain) if ambience else .0,1.-exp(-dt*3.2))
    brook.volume_db=linear_to_db(maxf(.0001,water_gain))
    if current:voice.volume_db=linear_to_db(maxf(.0001,setting.sfx))

