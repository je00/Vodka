import QtQuick 2.12

// 控件主题色三态单元（共享基建）：跟随通道 > 跟随主题色 > 自定义。
// 出口统一走对比度守卫（对 appTheme.bgColor 按 appTheme.guardRatioLine；
// 通道接口色已在通道行钳过，此处 guard 幂等）。
//
// guard_on 按颜色角色定：
//   true  = 前景/状态信息色（文字、进度填充、选中段、开关状态、灯色）
//   false = 背景/面/装饰色（按钮面、槽底、外环——低调贴近背景是合法设计诉求）
//
// 铁律：custom 是持久化原值（钳后色绝不进 get_ctx）——宿主 get_ctx 只存
// custom/follow/followCh，色卡编辑/分半预览"所选"侧读 raw 或 custom。
//
// 宿主用法（保持对外属性名与旧 theme 样板一致，消费点/持久化零改动）：
//   property alias colorBtFollow:   c_bt.follow
//   property alias colorBtFollowCh: c_bt.followCh   // 无通道跟随的控件不 alias
//   property alias colorBt:         c_bt.custom
//   property alias colorBt_:        c_bt.effective
//   property alias colorBtRaw:      c_bt.raw        // ThemeMenu 入口色块分半用
//   ThemeColor { id: c_bt; custom: appTheme.bgColor; themeColor: appTheme.mainColor;
//                chObj: ch_menu.bind_obj; guard_on: false }
QtObject {
    id: root
    // 三态开关：followCh 优先于 follow；两者皆否 = 自定义
    property bool follow: true
    property bool followCh: false
    // 自定义色（持久化原值）
    property color custom
    // 跟随通道时的取色对象（ch_menu.bind_obj；其 color 已是接口钳后色）
    property var chObj: null
    // 跟随主题色时的色源（宿主绑 appTheme.xxx）
    property color themeColor
    // followCh 但通道未绑时的回退色
    property color chFallback: themeColor

    property bool guard_on: true

    // 三态归一原色（钳前）：色块分半"所选"侧/保真场景用
    readonly property color raw: followCh ? (chObj ? chObj.color : chFallback)
                                          : (follow ? themeColor : custom)
    // 恒钳出口：同一颜色的"信息性消费点"（如摇杆值文字复用环色）用
    readonly property color guarded: appTheme.guard_color(raw, appTheme.bgColor,
                                                          appTheme.guardRatioLine)
    // 生效色出口：控件渲染绑定这个
    readonly property color effective: guard_on ? guarded : raw
}
