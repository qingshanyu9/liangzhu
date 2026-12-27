extends RefCounted
## 在载入大量带材质的地形前，先用一个独立、不可见的小视口逐类完成真实图形管线的初始化。
## 尤其是皮肤散射会开启 Forward+ 的额外着色组，必须避免它同整片树林的网格一起争抢线程。
var kept=[]
var ready=false
static func _drain():
    pass
func prepare(app):
    if ready or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()=="gl_compatibility":
        ready=true
        return
    var plus=RenderingServer.get_current_rendering_method()=="forward_plus"
    var names=[]
    if plus:names.append("zyt_ch1/WillowSkin")
    names.append("zyt_ch1/Willow")
    if preload("res://SpringFamily.gd").combined():names.append("SpringGarden")
    else:names.append_array(["Ink","Thicket","Fall","Floret"])
    names.append_array(["StoneGarden","Joinery","story/Etching","Pool","Pearl","Cascade","story/Craft","MoonRiver"])
    var buffer=SubViewport.new()
    buffer.size=Vector2i(16,16)
    buffer.own_world_3d=true
    buffer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    app.add_child(buffer)
    var camera=Camera3D.new()
    camera.position.z=2.
    buffer.add_child(camera)
    camera.current=true
    var probe=MeshInstance3D.new()
    probe.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var shape=BoxMesh.new()
    probe.mesh=shape
    buffer.add_child(probe)
    var progress=.075
    var initial=Time.get_ticks_msec()
    await RenderingServer.frame_post_draw
    for program in names:
        var mat=ShaderMaterial.new()
        mat.shader=load("res://"+program+".gdshader")
        kept.append(mat)
        probe.material_override=mat
        app.passage.update_progress(progress,"正在准备光影")
        await RenderingServer.frame_post_draw
        # 让前一批高优先级任务取得工作线程，再创建下一组材质。
        var fence=WorkerThreadPool.add_task(_drain,true,"GardenFinish")
        while not WorkerThreadPool.is_task_completed(fence):
            await app.get_tree().process_frame
        WorkerThreadPool.wait_for_task_completion(fence)
        if OS.has_feature("editor") and OS.get_cmdline_user_args().has("timings"):
            print("COMPILE ",program," ",Time.get_ticks_msec()-initial," ms")
        progress+=.24/names.size()
    buffer.render_target_update_mode=SubViewport.UPDATE_DISABLED
    buffer.queue_free()
    ready=true
    app.mark_loading("palette")

