extends SceneTree
## 直接加载正式脚本，在系统临时目录中验证关卡、信序、存档和结局。
const Archive = preload("res://story/Archive.gd")
const Road = preload("res://story/LongRoad.gd")
const Letters = preload("res://ui/Letters.gd")

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("未通过　", label)


func _initialize() -> void:
	var temp := DirAccess.create_temp("chunbujin-")
	if temp == null:
		printerr("无法创建测试存档目录")
		quit(1)
		return
	var folder := temp.get_current_dir() + "/"
	var slot = Archive.new(folder)
	check(slot.start_new(), "创建测试档")
	slot.update_settings({"auto": false})
	check_roads()
	check_letters(slot)
	check_endings(slot, folder)
	print("核心逻辑检查　共 %d 项，失败 %d 项" % [checks, failures])
	quit(1 if failures else 0)


func check_roads() -> void:
	# 第二章有五个主路信封，其余章节只用支路。后两章各自最多分到九封。
	var required := [2, 5, 5, 9, 9]
	for chapter in range(1, 6):
		var plan := Road.plan(chapter)
		check(plan.main.back().kind == "gate", "第 %d 章主路通往月门" % chapter)
		check(plan.flags.size() >= required[chapter - 1], "第 %d 章支路点位" % chapter)


func check_letters(slot) -> void:
	check(Letters.TEXT.size() == 27, "书信总数")
	for fourth in range(1, 10):
		slot.state = slot.blank()
		slot.state.active = true
		slot.state.four_count = fourth
		check(slot.count(4) == fourth and slot.count(5) == 10 - fourth, "末两章配额")
		var number := 1
		# 从第五章折回第四章，并逆序拾取每章的点位，信文仍应连续。
		for chapter in [1, 2, 3, 5, 4]:
			for token in range(slot.count(chapter) - 1, -1, -1):
				var label := "第四章分到 %d 封，第 %d 封信" % [fourth, number]
				check(slot.collect(chapter, token) == number, label + "的顺序")
				check(slot.collect(chapter, token) == 0, label + "不能重复拾取")
				number += 1
		check(slot.state.obtained.size() == Letters.TEXT.size(), "信件与原文一一对应")
		check(slot.finale() == 1, "全收集不改变人形结局")


func check_endings(slot, folder: String) -> void:
	check(slot.start_new(), "重开测试档")
	check(not slot.reveal(), "教学前不能开启隐藏化蝶")
	check(not slot.exchange(), "未解锁第四章时不能选择普通化蝶")
	slot.set_tutorial(5)
	for chapter in [1, 2, 3]:
		slot.complete(chapter)
	check(slot.finale() == 1, "人形结局")
	check(slot.exchange() and slot.finale() == 2, "普通化蝶结局")
	check(slot.start_new(), "重开隐藏路线")
	slot.set_tutorial(5)
	for chapter in [1, 2, 3]:
		slot.complete(chapter)
	check(slot.reveal() and slot.finale() == 3, "隐藏化蝶结局")
	check(slot.exchange() and slot.finale() == 3, "随后选择普通化蝶仍保留第三结局")
	slot.collect(1, 0)
	slot.mark_read(1)
	var pos := Vector3(2, 1, -3)
	slot.park(4, pos)
	check(slot.persist(), "写入测试存档")
	var saved = Archive.new(folder)
	check(saved.state.read == [1] and saved.ball_pos() == pos, "恢复已读标记和金球位置")
	check(saved.state.unlocked == 5 and saved.finale() == 3, "恢复章节和结局")
