---
name: 轻待办 · Logo
description: App 图标和品牌标志是一颗手绘橘子：黑色描边、橄榄绿叶子，放在带纸纹的暖纸底上。iOS 18 的默认、深色、着色三套图标都从同一个造型出。
status: final
updated: 2026-11-26
sources:
  - ../ux-QingTodo-palette-2026-11-24/DESIGN.md
colors:
  icon-bg: '#F3EADF'
  fruit: '#F4643A'
  leaf: '#8A9A48'
  line: '#2A2420'
  icon-bg-dark-top: '#3A2C24'
  icon-bg-dark-bottom: '#1C1815'
  fruit-dark: '#FF7A4A'
  leaf-dark: '#9DAE55'
  stem-dark: '#C9A27F'
  tinted-fruit: '#E8E8E8'
  tinted-leaf: '#8C8C8C'
  tinted-stem: '#B0B0B0'
components:
  app-icon:
    canvas: '100 × 100 单位，导出 1024 × 1024 不透明 PNG，圆角由系统裁切'
    fruit: '正圆，圆心 (50, 57)，半径 28，填 {colors.fruit}，1.8 单位 {colors.line} 描边'
    stem: '3.2 单位 {colors.line} 线，从果顶向右上微弯'
    leaf: '一片向右上斜的叶子，填 {colors.leaf}，1.8 单位描边，一条叶脉'
    scale: '整个橘子以 (50, 51) 为中心放大 1.1 倍'
    texture: '线条有轻微手抖（位移 1.5），底色叠 28% 不透明度的纸纹'
    dark: '{colors.icon-bg-dark-top} → {colors.icon-bg-dark-bottom} 渐变底；橘子 {colors.fruit-dark}，叶子 {colors.leaf-dark}，果柄 {colors.stem-dark}；纸纹 14%'
    tinted: '黑底灰度：橘子 {colors.tinted-fruit}，叶子 {colors.tinted-leaf}，果柄 {colors.tinted-stem}；无纸纹'
  symbol:
    note: '不带底色和纹理的纯造型，用在文档、启动页、关于页'
---

## Brand & Style

轻待办的标志是一颗手绘橘子。日落橘本来就是橘子的颜色，橘子圆、暖、随手可得，对应「轻盈、松弛、温暖、亲切」。画法是规整的圆加一点手抖的线和纸纹，看起来像随手画在纸上，和 App 里的纸感卡片是同一种质感。

它刻意不用对勾、方框、圆圈打勾这些待办类常见图形，和滴答、Things、Todoist 拉开距离。

## Colors

图标颜色沿用全 App 的「纸感与日落橘」配色，只做两处微调：橘子用 `{colors.fruit}`，比界面强调色 `#F25A2C` 稍亮，在纸底上更饱满；叶子是唯一的绿色 `{colors.leaf}`，只出现在标志里，不进入界面。

## Components

- 图标源文件：[final/icon-light.svg](final/icon-light.svg)、[final/icon-dark.svg](final/icon-dark.svg)、[final/icon-tinted.svg](final/icon-tinted.svg)
- 纯造型：[final/symbol.svg](final/symbol.svg)
- 已导出到 `App/Resources/Assets.xcassets/AppIcon.appiconset`（默认、深色、着色三张 1024 PNG）

改图标时改 SVG，再用 logo-design skill 的 `render_png.py --size 1024` 重新导出，转成不透明 RGB（着色版转灰度）。

## Do's and Don'ts

- Do：橘子保持正圆，规整是这个标志的性格。
- Do：深色模式下果柄换浅木色，不然会消失在深底里。
- Don't：不要加对勾、表情或第二颗橘子。这些方向都试过，用户选了最规整的一颗。
- Don't：不要给橘子加光泽高光或立体渐变，会和纸感冲突。
- Don't：小于 29pt 时不要缩小叶脉线宽，直接整体缩放。
