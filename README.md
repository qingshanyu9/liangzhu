![春不尽游戏首页，花窗前的祝英台与白蝶](docs/images/home.jpg)

<h1 align="center">春不尽 · Everlasting Spring</h1>
<p align="center">2026 微派 Game Jam　·　五章三维平台冒险　·　Godot 4.7.1　·　v1.1.0</p>
<p align="center">开发团队　喵呜喵呜　　开发者　青山雨</p>

> 书卷依旧，共赏之人已隔云山。静候佳期，盼赴祝园之晤。
>
> —— 梁山伯，[第八封信](docs/images/letter-08.jpg)

《春不尽》从祝英台的视角重述梁祝。你穿着一身柳绿长袍走出书院，在两条岔路尽头，分别拾到山伯写来的信。一封约你灯下谈文，另一封还在回想昨日的郊游。

五章共用一颗金球。把它悬在断阶和莲台之间，就多了一个落脚点。化蝶后，你能飞过整片山涧，却也无法拾起地上的信了。

**[浏览核心源码](春不尽/Godot/)**　·　[运行与验证](#运行与验证)　·　[制作记录](#制作记录)

仓库收录游戏核心代码和制作记录。克隆后可直接跑逻辑测试。完整游玩另需同版本的模型、贴图、字体和音视频资源。

## 五章行旅

<table>
<tr>
<td width="50%"><img src="docs/images/begonia.jpg" alt="海棠酣，英台穿柳绿长袍站在海棠花下的石桥上"><br><b>一 · 海棠酣</b><br>从书院出发。左右两条小径各藏着一封信，拾齐后再学着把金球收回。</td>
<td width="50%"><img src="docs/images/ferry.jpg" alt="烟柳渡，垂柳和水榭环绕着渡口栈桥"><br><b>二 · 烟柳渡</b><br>沿栈桥走向渡口，乘舟过水。十封来信中，五封就在路上，另五封要离开主路去找。</td>
</tr>
<tr>
<td><img src="docs/images/palanquin.jpg" alt="月迟迟，月门前的红轿与英台肩上的提线"><br><b>三 · 月迟迟</b><br>月门前停着一顶红轿。提线牵住双手，英台跑不起来了。走到石沿再起跳，五封信都在支路上。</td>
<td><img src="docs/images/wedding.jpg" alt="锦盈庭，穿嫁衣的英台站在灯火映红的高台边缘"><br><b>四 · 锦盈庭</b><br>披上嫁衣，提线仍在。你可以一步步走向山伯墓前，也可以在这一章选择化蝶。</td>
</tr>
<tr>
<td><img src="docs/images/moon.jpg" alt="蝶弄影，英台独自站在高台上，面向满月"><br><b>五 · 蝶弄影</b><br>越过山涧，登上月下高台。走到同一个地方，先前做过的选择会带你走向三种结局。</td>
<td><img src="docs/images/letter-08.jpg" alt="第八封信展开在竖排信纸上，旁边留着英台亲启的信封"><br><b>英台亲启 · 二十七封信</b><br>最后十封分散在第四、五章。以人形从第五章折回第四章，拾到的信仍会接续上次的信序。</td>
</tr>
</table>

## 借金球过莲台

第二章的渡口有一段断阶。站在木桥尽头，先看清莲台前悬着的金环。

| ① 找金环 | ② 放金球 | ③ 跳上球 |
| :---: | :---: | :---: |
| ![英台停在木桥尽头，前方是莲台和金环](docs/images/step-1.jpg) | ![将金球放到木桥与莲台之间](docs/images/step-2.jpg) | ![英台站在金球上，准备第二次起跳](docs/images/step-3.jpg) |

拖动金球，让球心对准金环再松手。先跳上球，再从球顶跃上莲台。**站稳后记得收球。** 金球会留在放下它的地方，落在上一章就得回那一章取。

| 动作 | 键盘与鼠标 | Android 横屏 |
| --- | --- | --- |
| 移动、跳跃、互动 | WASD 或方向键，空格跳跃，E 互动 | 左侧摇杆，右侧跳跃和互动键 |
| 疾行、飞行 | Shift 疾行，飞行时空格上升、Shift 下降 | 疾行键，飞行时用右侧双翼控制升降 |
| 环顾、回正 | 拖动画面，滚轮调距离，C 回正 | 拖动画面空白处转动视角 |
| 取出金球 | 右键双击左上角的设置图标 | 连点三次设置图标 |
| 放置金球 | 左键拖动，滚轮调远近 | 一指拖动，双指捏合推远、张开拉近 |
| 定位、回收 | F 定位，选中金球后点虚线框上的叉 | 长按空白处定位，点球再点叉 |
| 设置与返回 | Esc，F11 切换全屏 | 系统返回键或设置图标 |

靠近信封就能收信。左上角出现红点时，点开信封即可展读。首次翻到一封信会自动朗读，重读时可以手动播放。

**游戏只有一个存档。** 选「继续游戏」会进入选章页。重进一章时，人物从章首出发，已保存的书信、选择和金球位置会保留。关闭自动存档后，退出时请按提示选择保存。确认「新游戏」会重置已有进度和设置。

<details>
<summary>查看化蝶方式和三个结局的判定（含剧透）</summary>

完成第一章教学、尚未选择普通化蝶时，在关内打开设置面板。用鼠标右键双击面板上的蝴蝶，或在触屏上连点它三次，就能开启隐藏化蝶，在人形与蝶形间切换。

| 结局 | 到达第五章高台时的判定 |
| --- | --- |
| 一 | 未开启隐藏化蝶，也未在第四章确认普通化蝶。 |
| 二 | 第四章确认化蝶，直接飞入第五章，且从未开启隐藏化蝶。 |
| 三 | 本周目曾开启隐藏化蝶。后来还身或再确认普通化蝶，仍会触发这个结局。 |

收齐书信不会改变结局。具体判定见 [Archive.finale()](春不尽/Godot/story/Archive.gd#L185)。

</details>

## 从一封信读懂代码

为什么先去右边的小径，也能读到第一封信？游戏把**信封的位置**和**信里的文字**分开保存。

1. [LongRoad.plan()](春不尽/Godot/story/LongRoad.gd#L37) 生成主路、支路和候选点。[场景里的 Letters.gd](春不尽/Godot/story/Letters.gd#L19) 用存档中的随机种子安排信封，重进时跳过已经拾取的点位。
2. [Journey.tick()](春不尽/Godot/story/Journey.gd#L283) 检查英台是否正在飞行。人形走近信封后，[Archive.collect()](春不尽/Godot/story/Archive.gd#L191) 记录点位，再按本章已收数量分配信序。第四、五章共用一组计数。
3. [界面里的 Letters.gd](春不尽/Godot/ui/Letters.gd) 保存原文，[Paper.gd](春不尽/Godot/ui/Paper.gd#L172) 把文字排成竖行。[Spring.gd](春不尽/Godot/Spring.gd#L553) 在首次展读时标记已读，交给 [Soundscape.gd](春不尽/Godot/story/Soundscape.gd#L75) 朗读。

要跟完整流程，可以从 [Spring.tscn](春不尽/Godot/Spring.tscn) 开始。[Spring.gd](春不尽/Godot/Spring.gd#L354) 在进章时装入 [Garden.tscn](春不尽/Godot/Garden.tscn)，再由 [Journey.gd](春不尽/Godot/story/Journey.gd#L51) 接管关内交互。

| 游戏机制 | 源码入口 |
| --- | --- |
| 移动、攀爬、触墙与镜头避障 | [Traverse.gd](春不尽/Godot/Traverse.gd) · [Grip.gd](春不尽/Godot/Grip.gd) · [Touch.gd](春不尽/Godot/Touch.gd) · [Sight.gd](春不尽/Godot/Sight.gd) |
| 外庭、月门与内庭的衔接 | [Environs.gd](春不尽/Godot/garden_loop/Environs.gd) · [OuterWalk.gd](春不尽/Godot/story/OuterWalk.gd) · [Garden.gd](春不尽/Godot/Garden.gd) |
| 金球拖放、落脚与起跳 | [Incense.gd](春不尽/Godot/story/Incense.gd) · [Terraces.gd](春不尽/Godot/story/Terraces.gd#L185) |
| 化蝶、飞行与章末演出 | [Wings.gd](春不尽/Godot/story/Wings.gd) · [Butterfly.gd](春不尽/Godot/zyt_butterfly/Butterfly.gd) · [Finale.gd](春不尽/Godot/story/Finale.gd) |
| 选章、设置与触屏操作 | [SeasonUI.gd](春不尽/Godot/ui/SeasonUI.gd) · [SettingsPanel.tscn](春不尽/Godot/ui/SettingsPanel/SettingsPanel.tscn) · [Journey.gd](春不尽/Godot/story/Journey.gd#L208) |
| 水面、花枝与落瓣 | [Pool.gdshader](春不尽/Godot/Pool.gdshader) · [BlossomGrove.gd](春不尽/Godot/BlossomGrove.gd) · [Fall.gdshader](春不尽/Godot/Fall.gdshader) |

## 运行与验证

### 仅用仓库源码

安装 Godot 4.7.1 Standard，在仓库根目录运行下列命令。若终端中没有 `godot` 命令，把它换成 Godot 可执行文件的路径。

```sh
godot --headless --path 春不尽/Godot --script ../制作/测试/核心逻辑.gd
```

[测试脚本](春不尽/制作/测试/核心逻辑.gd) 使用临时存档，检查五章路线、九种书信分配、重复拾取、读档和结局优先级。正常输出为 `核心逻辑检查　共 536 项，失败 0 项`。这组检查不加载三维场景。

### 已有完整的 1.1.0 工程

仓库保留了脚本、着色器、场景、关卡数据和导出预设。直接启动主场景会缺少字体、模型等预加载资源。上面的实机截图来自完整工程。

1. 将同版本完整工程中的素材及配套 `.import` 文件按原目录放入 [春不尽/Godot](春不尽/Godot/)，让 `ui/fonts/Ink.res`、`orb/gold.glb` 等文件回到原位。
2. 用 Godot 4.7.1 导入 [project.godot](春不尽/Godot/project.godot)，等待首次资源导入完成。
3. 按 F5，从 `Spring.tscn` 启动。编辑器与同机桌面发行版共用存档，试新周目前请先备份。

1.1.0 试玩版已接入开场和首页循环。五段章前片与三段结局片仍使用临时短片。

## 制作记录

<table>
<tr><th width="50%">从常服到嫁衣</th><th width="50%">朱尾蝶的振翅与光尘</th></tr>
<tr>
<td width="50%"><img src="历史记录/配图/建模/四章定稿步态.gif" alt="第二至五章的步态对比，展示提线对动作的影响"></td>
<td width="50%"><img src="历史记录/配图/建模/朱尾蝶_飞行与光尘.gif" alt="蓝粉朱尾蝶振翅，尾翅随飞行摆动"></td>
</tr>
</table>

- [静态立绘定稿过程](历史记录/静态立绘定稿过程.md)　从书院男装、日常襦裙到两套嫁衣，看看英台的形象如何随故事变化。
- [建模定稿过程](历史记录/建模定稿过程.md)　对照跑动时的发束、提线下的手腕，以及从白模到镂空金球的变化。
- [UI 定稿过程](历史记录/UI定稿过程.md)　回看花窗首页、五章解锁、书信和设置面板的设计。
