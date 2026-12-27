extends RefCounted
## 舞台环境光变化较大，在保留天空反射和方向光的同时，用内盂和金壳遮光修正不做探针时的天空漏光。
const Finish = preload("res://orb/Gilt.gdshader")
static func install(node: Node) -> void:
    if node is MeshInstance3D:
        var body := node as MeshInstance3D
        if body.mesh:
            for slot in range(body.mesh.get_surface_count()):
                var base := body.mesh.surface_get_material(slot) as BaseMaterial3D
                if not base:
                    continue
                var m := ShaderMaterial.new()
                m.shader = Finish
                m.set_shader_parameter("gold", base.albedo_color)
                m.set_shader_parameter("finish", base.roughness)
                m.set_shader_parameter("purity", base.metallic)
                m.set_shader_parameter("recess", 1.0 if base.roughness > 0.38 else 0.0)
                body.set_surface_override_material(slot,m)
    for child in node.get_children():
        install(child)
