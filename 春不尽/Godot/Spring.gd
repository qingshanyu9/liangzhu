extends Node
## 影片、首页、选关与五个独立世界的生命周期。没有关内位置存档。
signal film_started(title:String)
const Archive=preload("res://story/Archive.gd")
const Soundscape=preload("res://story/Soundscape.gd")
const UI=preload("res://ui/SeasonUI.gd")
const Garden=preload("res://Garden.tscn")
const Journey=preload("res://story/Journey.gd")
const INK=preload("res://ui/fonts/Ink.res")
var mode="boot"
var user
var ui
var audio
var g
var run
var stage=1
var mobile=false
var busy=true
var want_quit=false
var closing=false
var pending_quit=false
var movie:VideoStreamPlayer
var film_track:AudioStreamPlayer
var walk_time_budget=5
var previous_position=0.
var correct_after=0.
var curtain:ColorRect
var film_layer:CanvasLayer
var dim:ColorRect
var passage
var requests=[]
var awaiting_path=""
var anticipated_path=""
var anticipated_file
var expected_stage=0
var io_progress=0.
var palette=preload("res://story/Palette.gd").new()
var io_started=0
var stage_started=0
func mark_loading(what):
    if OS.has_feature("editor") and not OS.get_cmdline_user_args().has("timings"):return
    if not OS.has_feature("editor") and not mobile:return
    print("LOAD ",stage," ",what," elapsed_ms=",Time.get_ticks_msec()-stage_started)
var cache=[]
var retained_assets=[]
var retained_stage=0
var memory_pressure=false
var opened=false
var chapter_time=.0
var last_hint=""
var placement=0.
var ui_layer:CanvasLayer
var notice=""
var notice_time=.0
var write_delay=.0
var resize_delay=.0
var headless=false
var lock_count=0
var last_error=""
var checking=false
# Test runners can instantiate this scene with a separate directory before it enters the tree.
var archive_folder="user://"
func _ready():
    headless=DisplayServer.get_name()=="headless"
    mobile=OS.has_feature("mobile")
    if OS.has_feature("editor") and OS.get_cmdline_user_args().has("touch"):mobile=true
    get_tree().auto_accept_quit=false
    get_tree().quit_on_go_back=false
    Engine.max_fps=60
    walk_time_budget=Engine.max_physics_steps_per_frame
    if not mobile and not headless:
        get_window().min_size=Vector2i(750,360)
    user=Archive.new(archive_folder,mobile)
    audio=Soundscape.new()
    add_child(audio)
    audio.setup(user.settings)
    film_layer=layer(5)
    movie=VideoStreamPlayer.new()
    movie.name="SilkScreen"
    movie.mouse_filter=Control.MOUSE_FILTER_IGNORE
    movie.expand=true
    movie.buffering_msec=420
    movie.visible=false
    film_layer.add_child(movie)
    # 高清 Theora 的画面与定稿中的原声分别读取，避免解码器一直等待声卡缓冲区。
    film_track=AudioStreamPlayer.new()
    film_track.name="OriginalSound"
    film_layer.add_child(film_track)
    ui_layer=layer(10)
    ui=UI.new()
    ui_layer.add_child(ui)
    ui.command.connect(command)
    var upper=layer(50)
    dim=ColorRect.new()
    dim.color=Color(0.,0.,0.,1.)
    dim.mouse_filter=Control.MOUSE_FILTER_IGNORE
    upper.add_child(dim)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    passage=preload("res://ui/Passage.gd").new()
    upper.add_child(passage)
    audio.voice_changed.connect(voice_changed)
    get_viewport().size_changed.connect(fit_movie)
    configure()
    ui.clear()
    sync_ui()
    if not checking:call_deferred("start")
func layer(order):
    var n=CanvasLayer.new()
    n.layer=order
    add_child(n)
    return n
func fit_movie():
    resize_delay=.14
    if not movie:return
    var area=get_viewport().get_visible_rect().size
    var aspect=(1920./862. if movie.loop else 2.296) if movie.get_meta("wide",false) else (20./9.)
    var w=maxf(area.x,area.y*aspect)
    movie.size=Vector2(w,w/aspect)
    movie.position=(area-movie.size)*.5
func store_options():
    if write_delay<=0.:return true
    write_delay=.0
    if user.store_settings():return true
    ui.write_error("config")
    return false
func configure(heavy=true,lighting=false):
    audio.setting=user.settings
    if movie:movie.volume_db=linear_to_db(maxf(.0001,user.settings.music if mode=="home" else user.settings.sfx))
    if film_track:film_track.volume_db=movie.volume_db
    if is_instance_valid(g) and g.env and not g.defaults.is_empty():
        if heavy:g.grade(user.settings)
        elif lighting:g.adjust_light(user.settings)
func voice_changed(id):
    if is_instance_valid(ui):ui.sync({"voice":id})
func sync_ui():
    var s=user.state
    ui.sync({"chapter":stage,"config":user.settings,"has_save":s.active,
        "mobile":mobile,"can_use":run.can_use() if is_instance_valid(run) and run.ready_to_walk else false,
        "letters":s.obtained,"read":s.read,"voice":audio.current,"has_voice":audio.takes,
        "fly":g.flying if is_instance_valid(g) else false,"hidden":s.hidden and not s.ordinary,"ordinary":s.ordinary,
        "can_hide":s.tutorial>=5 and not s.ordinary,"ball":s.ball_chapter!=0,
        "stranded":s.ball_chapter==stage})
func start():
    mode="opening"
    await film("opening_lite" if mobile else "opening")
    await home(true)
func fade(to:float,duration:float):
    if headless or is_equal_approx(dim.color.a,to):
        dim.color.a=to
        return
    var tw=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    tw.tween_property(dim,"color:a",to,duration)
    await tw.finished
func stop_movie():
    Engine.max_physics_steps_per_frame=walk_time_budget
    film_track.stop()
    film_track.stream=null
    previous_position=0.
    correct_after=0.
    movie.stop()
    movie.visible=false
    movie.stream=null
func show_movie(title,repeat):
    stop_movie()
    var path="res://cinema/"+title+".ogv"
    if not ResourceLoader.exists(path):
        push_error("未找到影片 "+path)
        return false
    var original="opening" if title=="opening_lite" else title
    var soundtrack="res://cinema/"+original+".ogg"
    var separate=ResourceLoader.exists(soundtrack)
    movie.audio_track=-1 if separate else 0
    movie.stream=load(path)
    movie.loop=repeat
    movie.set_meta("wide",title in ["opening","opening_lite","home"])
    fit_movie()
    movie.volume_db=linear_to_db(maxf(.0001,user.settings.music if repeat else user.settings.sfx))
    if separate:
        var original_track=load(soundtrack)
        original_track.loop=repeat
        film_track.stream=original_track
        film_track.volume_db=movie.volume_db
    # 影片要跟随声卡的实际时间。低帧率时若套用角色每帧最多五步的限制，会放慢画面。
    # 此时游戏没有可操作的人物。stop_movie 在进入地图前恢复移动和相机的步进预算。
    Engine.max_physics_steps_per_frame=maxi(walk_time_budget,20)
    movie.visible=true
    movie.play()
    if separate:film_track.play()
    return true
func align_sound(dt):
    if film_track.stream==null or not movie.is_playing():return
    # 菜单画面 4 秒一轮，独立的 96 秒配乐不会在每一轮画面重头再播。
    if movie.loop:
        if not film_track.playing:film_track.play()
        return
    var elapsed=movie.stream_position
    var looped=movie.loop and elapsed<previous_position-.68
    previous_position=elapsed
    correct_after-=dt
    if correct_after>0 and not looped:return
    correct_after=.19
    if not film_track.playing:
        if movie.loop:film_track.play(elapsed)
        return
    var skew=absf(elapsed-film_track.get_playback_position())
    if skew>(.085 if looped else .205) and elapsed<film_track.stream.get_length()-.1:
        film_track.seek(elapsed)
func film(title):
    ui.clear()
    film_started.emit(title)
    if headless:return
    var started=Time.get_ticks_msec()
    if not show_movie(title,false):return
    var uncovered=false
    while movie.is_playing():
        await get_tree().process_frame
        if not uncovered and (movie.stream_position>.01 or Time.get_ticks_msec()-started>300):
            dim.color.a=.0
            uncovered=true
    if title.begins_with("opening"):
        if film_track.stream and film_track.playing:
            var tail=film_track.stream.get_length()-film_track.get_playback_position()
            if tail>.008 and tail<.25:await get_tree().create_timer(tail).timeout
        return
    dim.color.a=1.
    stop_movie()
func home(first=false):
    busy=true
    if not first:await fade(1.,.34)
    ui.clear()
    release_map()
    drop_retained()
    mode="home"
    get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
    if not headless:show_movie("home",true)
    sync_ui()
    if not headless:
        await get_tree().process_frame
        await get_tree().process_frame
    if first:dim.color.a=0.
    else:await fade(0.,.42)
    busy=false
    ui.menu(user.state.active)
    if not user.state.active:anticipate(1)
func selection():
    busy=true
    await fade(1.,.32)
    ui.clear()
    stop_movie()
    release_map()
    mode="chapters"
    get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
    sync_ui()
    ui.chapters(user.state.unlocked)
    if retained_stage==0:anticipate(user.state.unlocked)
    await fade(0.,.35)
    busy=false
func release_map():
    audio.dim=false
    audio.silence()
    if is_instance_valid(run):
        run.dispose()
        run.queue_free()
    run=null
    if is_instance_valid(g):
        g.visible=false
        g.queue_free()
    g=null
    get_viewport().scaling_3d_scale=1.
    last_hint=""
    notice=""
    notice_time=.0
# 在选关页只保留刚离开关卡的只读资源。人物、平台、场景、碰撞和信件节点一律重建。
# 选了另一章、退回首页或系统提示内存紧张，就让引擎释放上一关的模型。
func drop_retained():
    retained_assets.clear()
    retained_stage=0
# 首页及选章空闲时只读入最有可能使用的一份地形。换章时回收旧请求，不持有整幅世界。
func anticipate(n:int):
    if headless or checking or memory_pressure or expected_stage!=0 or not anticipated_path.is_empty():return
    var path="res://land/Garden%02d.glb"%n
    if ResourceLoader.load_threaded_request(path)==OK:
        expected_stage=n
        anticipated_path=path
func poll_anticipated():
    if anticipated_path.is_empty():return
    var st=ResourceLoader.load_threaded_get_status(anticipated_path)
    if st==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
    if st==ResourceLoader.THREAD_LOAD_LOADED:
        var payload=ResourceLoader.load_threaded_get(anticipated_path)
        if expected_stage>0 and not memory_pressure:anticipated_file=payload
    else:expected_stage=0
    anticipated_path=""
func prefetch(n):
    io_progress=0.
    requests.clear()
    cache.clear()
    if n==retained_stage and not retained_assets.is_empty():
        cache=retained_assets.duplicate()
        mark_loading("reuse "+str(n))
        return
    drop_retained()
    # 页内进行串行资源上传，同时准备材质管线。
    for path in ["res://land/Garden%02d.glb"%n,"res://zyt_ch%d/ZYT_Ch%02d.glb"%[n,n],
                 "res://land/hulls%02d.res"%n, "res://music/season_%02d.ogg"%n,
                 "res://land/Flora%02d.glb"%n]:
        if ResourceLoader.exists(path):requests.append(path)
    if n==expected_stage:
        if anticipated_file:
            cache.append(anticipated_file)
            requests.pop_front()
        elif not anticipated_path.is_empty():
            awaiting_path=anticipated_path
            io_started=Time.get_ticks_msec()
            requests.pop_front()
            anticipated_path=""
    expected_stage=0
    anticipated_file=null
    if ResourceLoader.exists("res://garden_loop/Forms.glb"):requests.append("res://garden_loop/Forms.glb")
    if int(user.settings.quality)<=1 and ResourceLoader.exists("res://garden_loop/Portable.glb"):requests.append("res://garden_loop/Portable.glb")
    if n<=2:requests.append_array(["res://shoal/Kohaku.glb","res://shoal/KiUtsuri.glb"])
    if n==1:requests.append("res://story/landing.glb")
    if n==2:requests.append_array(["res://story/intact_bridge.glb","res://story/broken_bridge.glb","res://story/falls.glb"])
    if n==3:requests.append("res://orb/palanquin.glb")
    if n==4:requests.append("res://story/memorial.glb")
    if n==4:requests.append("res://orb/stele.glb")
    pump_loader()
func pump_loader():
    if not awaiting_path.is_empty():
        var parts=[]
        var status=ResourceLoader.load_threaded_get_status(awaiting_path,parts)
        if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
            if not parts.is_empty():io_progress=clampf(parts[0],.0,1.)
            return
        mark_loading(awaiting_path.get_file()+" "+str(Time.get_ticks_msec()-io_started)+" ms")
        io_progress=0.
        if status==ResourceLoader.THREAD_LOAD_LOADED:cache.append(ResourceLoader.load_threaded_get(awaiting_path))
        else:push_error("资源加载失败 "+awaiting_path)
        awaiting_path=""
    if requests.is_empty():return
    awaiting_path=requests.pop_front()
    io_started=Time.get_ticks_msec()
    if ResourceLoader.load_threaded_request(awaiting_path)!=OK:
        cache.append(load(awaiting_path))
        awaiting_path=""
func wait_prefetch():
    while not (awaiting_path.is_empty() and requests.is_empty()):
        pump_loader()
        if DisplayServer.get_name()=="headless":OS.delay_msec(1)
        await get_tree().process_frame
    var warmed=cache
    cache=[]
    return warmed
func enter(n:int):
    if n<1 or n>user.state.unlocked:return
    busy=true
    want_quit=false
    mode="chapter"
    if is_instance_valid(run):run.halt()
    await fade(1.,.46)
    ui.clear()
    release_map()
    stop_movie()
    get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
    await get_tree().process_frame
    stage=n
    memory_pressure=false
    var begin=Time.get_ticks_msec()
    stage_started=begin
    var starting=not palette.ready
    var has_movie=user.movie_due(stage)
    prefetch(stage)
    dim.color.a=1.
    mode="loading"
    get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
    passage.enter(stage)
    # 取景只管画，猫叫每回进章只触发一次，静音规则与其他音效一致。
    if not headless:audio.sound("kitten",-9.,0.)
    # 新关卡准备期间，移动端限制过渡页的绘制频率。
    # 给移动设备留出运算时间。章前片与玩家进入场景后的帧率保持原值。
    var play_limit=Engine.max_fps
    var hold_frames=mobile and not headless and (play_limit==0 or play_limit>24)
    if hold_frames:Engine.max_fps=24
    if not headless:await RenderingServer.frame_post_draw
    if starting:
        await palette.prepare(self)
        passage.update_progress(.316,"正在载入")
    var warmed=await wait_prefetch()
    if hold_frames:Engine.max_fps=play_limit
    if not memory_pressure and not warmed.is_empty():
        retained_stage=stage
        retained_assets=warmed.duplicate()
    mark_loading("payload")
    passage.update_progress(.44,"正在准备光影")
    if not headless:await RenderingServer.frame_post_draw
    g=Garden.instantiate()
    add_child(g)
    await g.make_stage(stage,user.settings)
    mark_loading("garden")
    passage.update_progress(.86,"正在布置场景")
    if not headless:await RenderingServer.frame_post_draw
    run=Journey.new()
    add_child(run)
    run.notice.connect(toast)
    run.changed.connect(sync_ui)
    await run.setup(g,user,ui,audio,mobile)
    run.g.approach.fader=dim
    mark_loading("story")
    warmed.clear()
    sync_ui()
    chapter_time=0.
    passage.update_progress(1.,"")
    if not headless:
        for _i in 3:await RenderingServer.frame_post_draw
        await create_tween().tween_property(passage,"modulate:a",.0,.21).finished
    passage.visible=false
    var ready_cost=Time.get_ticks_msec()-begin
    print("SCENE_READY ",stage," cost_ms=",ready_cost," camera=",g.cam.current," approach=",g.approach.mounted)
    if has_movie:
        mode="chapter"
        get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
        # 影片期间世界完整驻留，角色和机关待机，影片结束后一帧内恢复取景。
        g.root.visible=false
        await film("chapter_%02d"%stage)
        user.viewed(stage)
        g.root.visible=true
        get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
        if not headless:
            g.frame(1./60.)
            await RenderingServer.frame_post_draw
    audio.chapter(stage)
    await fade(.0,.75)
    mode="play"
    busy=false
    ui.hud()
    run.activate()
    print("ENTER ",stage," / ",Time.get_ticks_msec()-begin," ms")
func complete():
    busy=true
    mode="outro"
    run.halt()
    ui.clear()
    user.complete(stage)
    await run.ending.perform(dim)
    audio.playing=false
    audio.ambience=false
    await fade(1.,.77)
    if stage<5:
        await enter(stage+1)
        return
    var ending=user.finale()
    release_map()
    mode="finale"
    get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
    await get_tree().process_frame
    await film("ending_%02d"%ending)
    await home()
func exchange():
    if stage!=4 or mode!="play" or not user.exchange():return
    busy=true
    run.halt()
    ui.clear()
    audio.sound("wings",-4.)
    audio.playing=false
    await fade(1.,.86)
    await enter(5)
func toast(text:String,span:float=2.1):
    notice=text
    notice_time=span
func quit_game():
    if closing:return
    closing=true
    busy=true
    drop_retained()
    audio.silence()
    stop_movie()
    dim.color.a=1.
    await get_tree().create_timer(.114,true,false,true).timeout
    get_tree().quit()
func ask_exit(full=false):
    if closing:return
    if busy:
        if full:
            if user.state.active and user.dirty:pending_quit=true
            else:quit_game()
        return
    if not store_options():return
    want_quit=full
    if is_instance_valid(run):run.halt()
    if user.state.active and not user.settings.auto and (mode=="play" or user.dirty):
        ui.ask_save(full)
        return
    leave(true)
func leave(store):
    if store:
        if user.state.active and not user.persist():
            ui.write_error("save")
            return
    else:user.reload_progress()
    if want_quit:
        quit_game()
        return
    selection()
func command(what:String,v:Variant=null):
    if busy:return
    if what in ["new","continue","settings","home","chapter","letters","close","save","leave"]:
        audio.sound("tap",-11.)
    match what:
        "new","retry_new":
            if mode=="home":
                if not user.start_new():
                    ui.write_error("new")
                    return
                configure()
                enter(1)
        "retry_save":leave(true)
        "retry_config":
            write_delay=.02
            store_options()
        "continue":
            if mode=="home" and user.state.active:selection()
        "chapter":
            if mode=="chapters":enter(int(v))
        "home":
            if mode=="chapters":home()
        "exit":ask_exit(true)
        "config":
            var old=user.settings.duplicate()
            user.apply_settings(v)
            configure(old.quality!=user.settings.quality,old.brightness!=user.settings.brightness or old.fog!=user.settings.fog)
            write_delay=.22
            if old.auto!=user.settings.auto:store_options()
        "settings":
            if is_instance_valid(run):run.halt()
            audio.dim=true
            ui.settings(mode=="play")
        "close":
            store_options()
            want_quit=false
            audio.stop_reading()
            audio.dim=false
            sync_ui()
            if mode=="play":
                run.resume()
                last_hint=""
        "save":leave(bool(v))
        "leave":ask_exit(false)
        "letters":
            if mode=="play":
                run.halt()
                audio.dim=true
                ui.book()
        "read":
            audio.stop_reading()
            audio.sound("page",-14.)
            if user.mark_read(int(v)):audio.speak(int(v))
            sync_ui()
        "play":audio.speak(int(v))
        "ordinary":exchange()
        "unlock_hidden":
            if mode=="play" and user.reveal():
                audio.sound("wings",-6.)
                sync_ui()
                ui.back()
        _:
            if mode=="play" and is_instance_valid(run):run.command(what,v)
func back():
    if busy:return
    if ui.back():return
    if mode=="play":
        run.deselect_ball()
        command("settings")
func _input(e):
    if busy:return
    if (e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE) or (e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_START):
        back()
        get_viewport().set_input_as_handled()
        return
    if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F11 and not mobile:
        var active=DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
        DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if active else DisplayServer.WINDOW_MODE_FULLSCREEN)
    if mode=="play" and not ui.is_modal():
        if e is InputEventScreenTouch and e.pressed and run.orb.pointer>=0 and run.orb.contact<0 and e.index!=run.orb.pointer:
            if run.orb.start_pointer(e.position,e.index):
                get_viewport().set_input_as_handled()
                return
        if run.pointer_motion(e):get_viewport().set_input_as_handled()
func _unhandled_input(e):
    if busy or mode!="play" or ui.is_modal():return
    if run.input(e):get_viewport().set_input_as_handled()
func _physics_process(dt):
    if busy or mode!="play" or not is_instance_valid(run):return
    if ui.is_modal():
        run.halt()
        return
    run.resume()
    run.tick(dt)
    if run.finished:
        complete()
        return
    chapter_time+=dt
    notice_time=maxf(0.,notice_time-dt)
    var hint=run.hint()
    if notice_time>0.:hint=notice
    if not user.warning.is_empty():hint=user.warning
    if last_hint!=hint:
        last_hint=hint
        ui.hint(hint)
func _process(dt):
    if film_track:align_sound(dt)
    if write_delay>0.:
        if write_delay<=dt:store_options()
        else:write_delay-=dt
    if resize_delay>0.:
        resize_delay=maxf(.0,resize_delay-dt)
        if resize_delay<=0. and is_instance_valid(g) and not g.loading and g.surface:
            g.adapt_size()
    if pending_quit and not busy:
        pending_quit=false
        ask_exit(true)
        return
    if not anticipated_path.is_empty():poll_anticipated()
    if mode=="loading" and not awaiting_path.is_empty():pump_loader()
    if passage and passage.visible:
        if passage.loaded<1.:passage.modulate.a=minf(1.,passage.modulate.a+dt*1.13)
        if mode=="loading" and passage.loaded<.44:
            if palette.ready:
                passage.update_progress(.316+.114*(cache.size()+io_progress)/maxi(1,cache.size()+requests.size()+(0 if awaiting_path.is_empty() else 1)))
    if busy or mode!="play" or not is_instance_valid(run) or ui.is_modal():return
    run.present(dt)
func _notification(what):
    if not opened and what==NOTIFICATION_READY:opened=true
    if not is_node_ready() or not user:return
    match what:
        NOTIFICATION_WM_CLOSE_REQUEST:ask_exit(true)
        NOTIFICATION_WM_GO_BACK_REQUEST:back()
        NOTIFICATION_OS_MEMORY_WARNING:
            memory_pressure=true
            expected_stage=0
            anticipated_file=null
            drop_retained()
        NOTIFICATION_APPLICATION_PAUSED:
            store_options()
            if user.settings.auto and user.dirty:user.persist()
            if mode=="play" and not busy and not ui.is_modal():command("settings")
        NOTIFICATION_APPLICATION_FOCUS_OUT:
            if is_instance_valid(run) and not busy:run.release_keys()

