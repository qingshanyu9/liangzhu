extends RefCounted
## 单周目。只保留章节、信件与选择，不保存人物位置和动作。
const FORMAT=1
const BASE="user://"
var folder:=BASE
var state:Dictionary={}
var settings:Dictionary={}
var dirty:=false
var mobile:=false
var warning:=""
func _init(path:=BASE, handheld:=false):
    folder=path
    mobile=handheld
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
    restore()
func options():
    return {"music":.8,"sfx":.76,"auto":true,"brightness":.5,"quality":1 if mobile else 3,"fog":1 if mobile else 2}
func blank():
    return {"v":FORMAT,"active":false,"unlocked":1,"done":false,"tutorial":0,"seen":[],
        "ordinary":false,"hidden":false,"ever_hidden":false,"ball_chapter":0,"place":[],"obtained":[],"read":[],
        "picked":[[],[],[],[],[]],"random":randi_range(1024,2130000000),"four_count":randi_range(1,9)}
func valid_file(name,record):
    if not record is Dictionary or record.get("v")!=FORMAT:return false
    if name=="settings.json":
        for key in ["music","sfx","brightness","fog","quality"]:
            if record.has(key) and not _number(record[key]):return false
        return not record.has("auto") or record.auto is bool
    if not record.has("active") or not record.active is bool:return false
    if not record.get("active",false):return true
    for key in ["random","four_count","unlocked","tutorial","ball_chapter"]:
        if not _number(record.get(key)):return false
    for key in ["ordinary","hidden","done","ever_hidden"]:
        if record.has(key) and not record[key] is bool:return false
    for key in ["obtained","seen","read","place","picked"]:
        if not record.get(key) is Array:return false
    if record.picked.size()!=5:return false
    for group in record.picked:
        if not group is Array:return false
    for n in record.place:
        if not _number(n):return false
    return true
func _number(value):
    return value is int or (value is float and is_finite(value))
func _read_one(name:String,suffix:String):
    var file=FileAccess.open(folder+name+suffix,FileAccess.READ)
    if file==null:return {}
    var raw=file.get_as_text()
    file.close()
    var decoder=JSON.new()
    if decoder.parse(raw)==OK and valid_file(name,decoder.data):return decoder.data
    return {}
func _read(name:String):
    var fresh=_read_one(name,"")
    return fresh if not fresh.is_empty() else _read_one(name,".bak")
func _write(name:String,obj:Dictionary):
    var final=folder+name
    var tmp=final+".tmp"
    var f=FileAccess.open(tmp,FileAccess.WRITE)
    if not f:return failure()
    f.store_string(JSON.stringify(obj))
    f.flush()
    var error=f.get_error()
    f.close()
    if error!=OK:return failure()
    var absolute=ProjectSettings.globalize_path(final)
    if FileAccess.file_exists(final):
        # 主文件意外损坏后，不用损坏的数据覆盖最后一份有效的备份。
        if FileAccess.file_exists(final+".bak") and _read_one(name,"").is_empty():
            if DirAccess.remove_absolute(absolute)!=OK:return failure()
        else:
            if FileAccess.file_exists(final+".bak"):
                if DirAccess.remove_absolute(absolute+".bak")!=OK:return failure()
            if DirAccess.rename_absolute(absolute,absolute+".bak")!=OK:return failure()
    if DirAccess.rename_absolute(absolute+".tmp",absolute)!=OK:
        if FileAccess.file_exists(final+".bak"):
            DirAccess.rename_absolute(absolute+".bak",absolute)
        return failure()
    warning=""
    return true
func failure():
    warning="保存失败，请检查设备剩余空间"
    push_error(warning)
    return false
func restore():
    settings=options()
    var stored=_read("settings.json")
    for key in settings:
        if stored.has(key):settings[key]=stored[key]
    normalize_settings()
    reload_progress()
func normalize_settings():
    for k in ["music","sfx","brightness"]:settings[k]=clampf(float(settings[k]),0.,1.)
    settings.quality=clampi(int(settings.quality),0,3)
    settings.fog=clampi(int(settings.fog),0,2)
    settings.auto=bool(settings.auto)
func _numbers(items,smallest,largest):
    var result=[]
    if items is Array:
        for j in items:
            if (j is float or j is int) and j>=smallest and j<=largest and not result.has(int(j)):
                result.append(int(j))
    return result
func reload_progress():
    state=blank()
    var data=_read("chapter.json")
    if data.get("active",false):
        for key in state:
            if data.has(key):state[key]=data[key]
        for key in ["random","four_count","unlocked","tutorial","ball_chapter"]:state[key]=int(state[key])
        state.unlocked=clampi(state.unlocked,1,5)
        state.four_count=clampi(state.four_count,1,9)
        state.tutorial=clampi(state.tutorial,0,5)
        state.seen=_numbers(state.seen,1,5)
        state.obtained=_numbers(state.obtained,1,27)
        state.read=_numbers(state.read,1,27).filter(func(n):return state.obtained.has(n))
        if not (state.picked is Array and state.picked.size()==5):state.picked=[[],[],[],[],[]]
        for ch in range(1,6):state.picked[ch-1]=_numbers(state.picked[ch-1],0,count(ch)-1)
        state.ever_hidden=bool(state.ever_hidden) or bool(state.hidden)
        if state.ordinary:state.hidden=false
        if state.ball_chapter<1 or state.ball_chapter>state.unlocked or not state.place is Array or state.place.size()!=3:
            state.ball_chapter=0
            state.place=[]
    dirty=false
func update_settings(config):
    apply_settings(config)
    return store_settings()
func apply_settings(config):
    for k in settings:
        if config.has(k):settings[k]=config[k]
    normalize_settings()
func store_settings():
    var stored=settings.duplicate()
    stored.v=FORMAT
    var ok=_write("settings.json",stored)
    if settings.auto and dirty:ok=persist() and ok
    return ok
func start_new():
    # 只在玩家确认新游戏后覆盖旧周目。先写新文件，再清除旧周目的备份。
    var fresh=blank()
    fresh.active=true
    var starting_over=state.active
    var defaults=options() if starting_over else settings.duplicate()
    if not _write("chapter.json",fresh):return false
    var previous=["settings.json","settings.json.bak","chapter.json.bak"] if starting_over else ["chapter.json.bak"]
    for name in previous:
        if FileAccess.file_exists(folder+name):DirAccess.remove_absolute(ProjectSettings.globalize_path(folder+name))
    state=fresh
    settings=defaults
    dirty=false
    return true
func persist():
    if not state.active:return true
    if not _write("chapter.json",state):return false
    dirty=false
    return true
func changed():
    dirty=true
    if settings.auto:persist()
func movie_due(ch):
    return ch<=3 or not state.seen.has(ch)
func viewed(ch):
    if not state.seen.has(ch):
        state.seen.append(ch)
        changed()
func complete(ch):
    if ch==5:state.done=true
    state.unlocked=maxi(state.unlocked,mini(5,ch+1))
    changed()
func set_tutorial(step):
    if step>state.tutorial:
        state.tutorial=mini(5,step)
        changed()
func reveal():
    if state.tutorial<5 or state.ordinary or state.hidden:return false
    state.hidden=true
    state.ever_hidden=true
    changed()
    return true
func exchange():
    if state.ordinary or state.unlocked<4:return false
    state.ordinary=true
    state.hidden=false
    complete(4)
    return true
func finale():
    # 形态和结局是两件事。只要激活过隐藏能力，结局三就已确定。
    if state.ever_hidden or state.hidden:return 3
    return 2 if state.ordinary else 1
func count(ch):
    return [2,10,5,state.four_count,10-state.four_count][ch-1]
func collect(ch,token):
    var item=state.picked[ch-1]
    if token<0 or token>=count(ch) or token in item:return 0
    var index=item.size()
    if ch>=4:index=state.picked[3].size()+state.picked[4].size()
    var n=[1,3,13,18,18][ch-1]+index
    if n in state.obtained:return 0
    item.append(token)
    state.obtained.append(n)
    changed()
    return n
func mark_read(n):
    if n in state.read or not n in state.obtained:return false
    state.read.append(n)
    changed()
    return true
func park(ch,p):
    state.ball_chapter=ch
    state.place=[p.x,p.y,p.z] if ch else []
    changed()
func ball_pos():
    if state.ball_chapter==0:return Vector3.ZERO
    var p=state.place
    return Vector3(p[0],p[1],p[2])

