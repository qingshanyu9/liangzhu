extends RefCounted
# 在同一次绘制中所有实例具有同一组 family 值，纹样和摆动沿各组原有逻辑计算。
static func combined():
    var renderer=RenderingServer.get_current_rendering_method()
    return renderer=="mobile" or (OS.has_feature("macos") and renderer=="forward_plus")
static func bind(material:ShaderMaterial,source:Shader,kind:int):
    if combined():
        material.shader=load("res://SpringGarden.gdshader")
        material.set_shader_parameter("family",kind)
    else:
        material.shader=source
