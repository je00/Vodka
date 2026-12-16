import QtQuick 2.12
import QtQml 2.13
import MyModules 1.0
import "../Library/Modules"

// 进度条：整行是一条水平进度条——填充宽度=通道值在[下限,上限]内的比例，
// 左侧标签、右侧「数值+单位」叠在条上（被填充覆盖的文字自动反色，保证任意填充比例下可读）。
// 默认在 80%（比例模式）画报警阈值红线，超限闪烁/声音报警（阈值支持比例/数值双模式）。
// 多个实例上下堆叠即可组合成多行遥测面板（通用优先：单值控件 + 自由组合）。
// （前身 ValueDisplay，旧配置由 WidgetsPanel.add_widget 换 path 无缝加载）
ResizableRectangle {
    id: root
    context_menu: menu
    property string path: "ProgressBar"
    property Item ref: Loader {
        active: false
        sourceComponent: Component {
            Item {
                property var ref_ch_menu    : ch_menu
                property var ref_name_menu  : name_menu
                property var ref_value_menu : value_menu
                property var ref_theme      : theme
            }
        }
    }

    color: "transparent"
    full_parent_enabled: true
    // 纯展示控件：本体无业务操作，可直接拖动移动
    body_drag_enabled: true
    width: g_settings.applyHScale(200)
    height: g_settings.applyVScale(46)   // 与 SegmentedButton 默认高一致（本体=46-2×4=38）
    minimumWidth: g_settings.applyHScale(100)
    minimumHeight: g_settings.applyVScale(32)
    // 根外框只承担移动/缩放：悬浮时显示 1px 边界提示（同 SegmentedButton；本体已沉入不遮根框）
    border {
        color: appTheme.lineColor
        width: hovered?g_settings.applyHScale(1):0
    }
    readonly property real scaleToOrigin: Math.min(width/g_settings.applyHScale(200),
                                                   height/g_settings.applyVScale(46))

    // 单位后缀，空串不显示、不占位
    property string unit_text: ""
    // 数值显示为占范围的百分比（(值−下限)÷跨度；不随填充夹断，超范围如实显示 105%）。
    // 默认开：配合占位演示值，缩略图/拖入初始态直接呈现「进度条 + 百分比」形态
    property bool value_as_percent: true
    // 百分比独立小数位数（原始数值的位数在「数值」菜单，两套量纲精度需求不同）
    property int percent_decimal: 0
    // 进度条范围（值→填充比例的映射区间）
    property real bottom_value: 0
    property real top_value: 100
    // 未绑通道的占位比例（避免空壳，也别像 50% 那样误读成 toggle）：填充与演示数值同源
    readonly property real placeholder_fraction: 1/3
    // 填充比例 [0,1]；上下限相等视为无效范围=0
    readonly property real fill_fraction: {
        if (!ch_menu.bind_obj)
            return placeholder_fraction;
        var span = top_value - bottom_value;
        if (span === 0)
            return 0;
        return Math.max(0, Math.min(1,
                   (ch_menu.bind_obj.value - bottom_value)/span));
    }

    // ── 超限报警 ──
    // 阈值双模式，单一有效值出口 alarm_value_：
    //   比例模式（默认）：阈值 = 下限 + alarm_percent% × 跨度，范围变化时报警点跟随比例
    //   数值模式：阈值 = alarm_value 绝对值（行为同旧版）
    // 默认比例 80%——拖入即见 80% 处红线+危险区，报警功能开箱即现
    property bool alarm_is_percent: true
    property real alarm_percent: 80
    property real alarm_value: 100
    // 比例换算抹浮点噪声（如 80/100*100 = 80.00000000000001），显示与序列化共用
    function _trim_float(v) { return Math.round(v*1e6)/1e6; }
    readonly property real alarm_value_: alarm_is_percent?
                                             _trim_float(bottom_value + alarm_percent/100*(top_value - bottom_value)):
                                             alarm_value
    // 有效阈值的百分比形态（比例行显示用；数值模式下反算，跨度无效时按 100）
    readonly property real alarm_percent_: {
        if (alarm_is_percent)
            return alarm_percent;
        var span = top_value - bottom_value;
        if (span === 0)
            return 100;
        return _trim_float((alarm_value - bottom_value)/span*100);
    }
    // 阈值在条上的归一化位置（红线位置）；比例模式直取比例，range 反向也成立
    readonly property real alarm_fraction: {
        if (alarm_is_percent)
            return Math.max(0, Math.min(1, alarm_percent/100));
        var span = top_value - bottom_value;
        if (span === 0)
            return 1;
        return Math.max(0, Math.min(1, (alarm_value - bottom_value)/span));
    }
    // 超限判定：两侧同除 span，range 反向（上限<下限）时语义自动跟随
    readonly property bool over_limit: {
        if (!ch_menu.bind_obj)
            return false;
        var span = top_value - bottom_value;
        if (span === 0)
            return false;
        return ((ch_menu.bind_obj.value - bottom_value)/span) >=
               ((alarm_value_ - bottom_value)/span);
    }
    property bool blink_on: true    // 超限闪烁，默认开
    property bool alarm_on: false   // 超限声音报警，默认关
    property string alarm_sound: "" // 报警音文件（空=内置默认音）
    readonly property string alarm_sound_name: alarm_sound.length>0?
                                                   alarm_sound.split(/[\\/]/).pop():
                                                   qsTr("默认")

    // 报警音起停：跟随「超限×开关」状态；换音源时先停旧再起新；销毁兜底停
    readonly property bool alarming: over_limit && alarm_on
    property bool _audio_active: false
    property string _audio_src: ""
    function sync_alarm_audio() {
        if (alarming) {
            if (_audio_active && _audio_src !== alarm_sound) {
                sound_player.stop(_audio_src);
                _audio_active = false;
            }
            if (!_audio_active) {
                sound_player.play_loop(alarm_sound);
                _audio_src = alarm_sound;
                _audio_active = true;
            }
        } else if (_audio_active) {
            sound_player.stop(_audio_src);
            _audio_active = false;
        }
    }
    onAlarmingChanged: sync_alarm_audio();
    onAlarm_soundChanged: sync_alarm_audio();
    Component.onDestruction: {
        if (_audio_active)
            sound_player.stop(_audio_src);
    }

    // 文件对话框回调（报警音选择）
    function handle_url_from_dialog(file_url, file_name) {
        alarm_sound = "" + file_url;
    }
    readonly property string value_string: {
        var span = top_value - bottom_value;
        // 未绑定：按占位比例合成演示值（与填充同源）——半透明数字直观预告「这是进度条」
        var v = ch_menu.bind_obj?
                    ch_menu.bind_obj.value:
                    (bottom_value + placeholder_fraction*span);
        if (!value_as_percent)
            return v.toFixed(value_menu.attr.decimal);
        if (span === 0)
            return "--";
        // % 不并入数值串，走单位后缀样式显示（unit_item），与普通单位同一视觉语言
        return ((v - bottom_value)/span*100).toFixed(percent_decimal);
    }

    Connections {
        target: mouse
        function onClicked(mouse) {
            if (mouse.button === Qt.RightButton)
                root.open_context_menu(menu, mouse.x, mouse.y);
        }
    }

    Item {
        id: theme
        // 三态+守卫逻辑下沉共享基建 ThemeColor；对外属性名与持久化格式不变
        property alias colorBgFollow: c_bg.follow
        property alias colorBorderFollow: c_border.follow
        property alias colorBarFollow: c_bar.follow      // 进度条跟随主题色
        property alias colorBarFollowCh: c_bar.followCh  // 进度条跟随已绑定通道色（默认）

        property alias colorBg: c_bg.custom
        property alias colorBar: c_bar.custom
        property alias colorBorder: c_border.custom

        // ThemeMenu 色块分半"所选|实显"的 raw 侧
        property alias colorBgRaw: c_bg.raw
        property alias colorBarRaw: c_bar.raw
        property alias colorBorderRaw: c_border.raw
        // 与 SegmentedButton 对齐：本体自带 1px 主题边框（悬浮另有控件边界外框）
        property real borderWidth: g_settings.applyHScale(1)
        // 行式控件常被密集堆叠，阴影会互相污染，默认关（与 Button 默认相反）
        property bool bgShadow: false

        property alias colorBg_: c_bg.effective
        property alias colorBorder_: c_border.effective
        // 未绑定 = 主题色占位条（配合 50% 填充）——特判留包装层，三态+守卫在组件内
        readonly property color colorBar_: ch_menu.bind_obj ? c_bar.effective : appTheme.mainColor

        property ThemeColor c_bg_: ThemeColor {
            id: c_bg
            follow: true; followCh: false
            custom: appTheme.bgColor
            themeColor: appTheme.bgColor
            guard_on: false   // 槽底=背景角色
        }
        property ThemeColor c_bar_: ThemeColor {
            id: c_bar
            follow: false; followCh: true
            custom: appTheme.mainColor
            themeColor: appTheme.mainColor
            chObj: ch_menu.bind_obj
            guard_on: true    // 进度填充=状态信息
        }
        property ThemeColor c_border_: ThemeColor {
            id: c_border
            follow: true; followCh: false
            custom: appTheme.lineColor
            themeColor: appTheme.lineColor
            guard_on: false   // 边框=装饰边界
        }

        property var ctx
        function get_ctx() {
            var ctx = {
                '.': {
                    'colorBg'           : ""+colorBg         ,
                    'colorBar'          : ""+colorBar        ,
                    'colorBorder'       : ""+colorBorder     ,
                    'colorBgFollow'     : colorBgFollow      ,
                    'colorBarFollow'    : colorBarFollow     ,
                    'colorBarFollowCh'  : colorBarFollowCh   ,
                    'colorBorderFollow' : colorBorderFollow  ,
                    'borderWidth'       : borderWidth        ,
                    'bgShadow'          : bgShadow           ,
                }
            }
            return ctx;
        }
        function apply_ctx(ctx) {
            if (ctx) {
                __set_ctx__(theme, ctx);
            }
        }
        function reset() {
            colorBgFollow = true;
            colorBorderFollow = true;
            colorBarFollow = false;
            colorBarFollowCh = true;
            borderWidth = g_settings.applyHScale(1);
            bgShadow = false;
        }
        onCtxChanged: {
            if (ctx) {
                apply_ctx(ctx);
                ctx = undefined;
            }
        }
    }

    // 本体（进度条容器）沉入根内 4px（同 SegmentedButton 的外/内框间距）：
    // 根=移动/缩放功能壳，本体自带边框即控件视觉外框
    Rectangle {
        id: bg
        anchors.fill: parent
        anchors.margins: g_settings.applyHScale(4)
        color: theme.colorBg_
        border.color: theme.colorBorder_
        border.width: theme.borderWidth
        radius: g_settings.applyHScale(6)
        layer.enabled: theme.bgShadow && !root.changing_geo
        layer.effect: MyDropShadow {}
    }

    // 进度条填充（从左向右，宽度=比例×可用宽；随本体 bg 沉入定位）
    Rectangle {
        id: fill_bar
        anchors {
            left: bg.left
            top: bg.top
            bottom: bg.bottom
            margins: theme.borderWidth + g_settings.applyHScale(1)
        }
        width: root.fill_fraction *
               (bg.width - 2*(theme.borderWidth + g_settings.applyHScale(1)))
        radius: g_settings.applyHScale(5)
        color: theme.colorBar_
        Behavior on width {
            enabled: !root.changing_geo
            SmoothedAnimation { duration: 120 }
        }
    }

    // 超限闪烁：填充条透明度脉动（默认开，菜单可关）
    SequentialAnimation {
        running: root.over_limit && root.blink_on
        loops: Animation.Infinite
        onRunningChanged: {
            if (!running)
                fill_bar.opacity = 1;
        }
        NumberAnimation { target: fill_bar; property: "opacity"; to: 0.25; duration: 280 }
        NumberAnimation { target: fill_bar; property: "opacity"; to: 1;    duration: 280 }
    }

    // 报警阈值刻度（对齐仪表盘 danger 刻度）：上下贴边短刻度、中段留空——
    // 数值/标签垂直居中落在中段，刻度任何比例/位数下都不会穿过文字；贴边（0%/100%）不画
    // 颜色同仪表盘语义：常态 lineColor 低调存在，超限触发才变报警色
    Item {
        visible: root.alarm_fraction > 0 && root.alarm_fraction < 1
        x: fill_bar.x - width/2 + root.alarm_fraction *
           (bg.width - 2*(theme.borderWidth + g_settings.applyHScale(1)))
        anchors {
            top: bg.top
            bottom: bg.bottom
            topMargin: theme.borderWidth
            bottomMargin: theme.borderWidth
        }
        width: g_settings.applyHScale(2)
        readonly property color mark_color: root.over_limit?
                                                appTheme.badColor:
                                                appTheme.lineColor
        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
            }
            height: parent.height*0.10
            color: parent.mark_color
        }
        Rectangle {
            anchors {
                bottom: parent.bottom
                left: parent.left
                right: parent.right
            }
            height: parent.height*0.10
            color: parent.mark_color
        }
    }

    // 文字内容双层绘制：底层常规色；上层按填充宽度裁剪、统一反色（bgColor）——
    // 被进度条盖住的那截文字自动反色，未盖住部分保持底层色，任意比例下都可读
    Item {
        id: content_area
        anchors {
            fill: bg
            leftMargin: g_settings.applyHScale(8)
            rightMargin: g_settings.applyHScale(8)
        }

        // 纯显示：改名统一走右键「名称→自定义名称」，控件上不做在位编辑（也就没有下划线）
        MyText {
            id: label_text
            visible: name_menu.attr.visible
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(text_width, parent.width*0.6)
            elide: Text.ElideMiddle
            text: name_menu.attr.name
            color: name_menu.attr.color
            font.bold: true
            font.pixelSize: name_menu.attr.font_size * scaleToOrigin
        }

        MyText {
            id: unit_item
            // 百分比模式下单位后缀固定为 %（用户设置的单位对百分比无意义，暂被顶替不丢失）
            visible: root.value_as_percent || root.unit_text.length > 0
            anchors.right: parent.right
            anchors.verticalCenter: value_text.verticalCenter
            text: root.value_as_percent?"%":root.unit_text
            color: appTheme.fontColor
            opacity: 0.6
            font.pixelSize: value_menu.attr.font_size * 0.75 * scaleToOrigin
        }

        MyText {
            id: value_text
            anchors.right: unit_item.visible?unit_item.left:parent.right
            anchors.rightMargin: unit_item.visible?g_settings.applyHScale(4):0
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(text_width,
                            parent.width
                            - (label_text.visible?label_text.width + g_settings.applyHScale(8):0)
                            - (unit_item.visible?unit_item.width + g_settings.applyHScale(4):0))
            elide: Text.ElideRight
            text: root.value_string
            visible: value_menu.attr.visible
            opacity: ch_menu.bind_obj?1:0.5
            color: ch_menu.bind_obj?value_menu.attr.color:appTheme.fontColor
            font.family: g_settings.fontFamilyNumber
            font.pixelSize: value_menu.attr.font_size * scaleToOrigin
        }

        // 反色层：裁剪到填充条宽度；内层 Item 撑满整行，克隆文字与底层同位同形、颜色统一 bgColor
        Item {
            id: invert_clip
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            // content_area 左缘距填充条左缘 = leftMargin - fill 左 margin
            width: Math.max(0, fill_bar.width - (g_settings.applyHScale(8)
                                                 - fill_bar.anchors.margins))
            clip: true

            Item {
                width: content_area.width
                height: content_area.height

                // 克隆必须也是 MyText 且整组绑定 font：裸 Text 的字体族/renderType/
                // 居中方式与 MyText 不同，会与底层错位几像素露出重影（截图实锤）
                MyText {
                    visible: label_text.visible
                    x: label_text.x
                    y: label_text.y
                    width: label_text.width
                    elide: Text.ElideMiddle
                    text: label_text.visual_text
                    color: appTheme.bgColor
                    font: label_text.font
                }
                MyText {
                    visible: unit_item.visible
                    x: unit_item.x
                    y: unit_item.y
                    width: unit_item.width
                    text: unit_item.text
                    color: appTheme.bgColor
                    opacity: 0.6
                    font: unit_item.font
                }
                MyText {
                    visible: value_text.visible
                    x: value_text.x
                    y: value_text.y
                    width: value_text.width
                    elide: Text.ElideRight
                    text: value_text.visual_text
                    color: appTheme.bgColor
                    opacity: value_text.opacity
                    font: value_text.font
                }
            }
        }
    }

    MyIconMenu {
        id: menu
        text_center: false

        DeleteMenuItem {
            target: root
        }
        FillParentMenu {
            target: root
        }
        ChMenu {
            id: ch_menu
            checked: bind_obj
            indicator_color: bind_obj?bind_obj.color:"red"
            onBind_objChanged: {
                if (!name_menu)
                    return;
                if (bind_obj) {
                    if (!name_menu.attr.name_link_ch) {
                        name_menu.attr.name_link_ch = true;
                        name_menu.attr.color_link_ch = true;
                    }
                } else {
                    name_menu.attr.name_link_ch = false;
                    name_menu.attr.color_link_ch = false;
                }
            }
        }
        NameMenu {
            id: name_menu
            ch_menu: ch_menu
        }
        ValueMenu {
            id: value_menu
            ch_menu: ch_menu
        }
        SettingsMenu {
            title: qsTr("显示与报警")
            text_center: false
            MyMenuItem {
                text_center: true
                text: qsTr("单位:")
                tips_text: qsTr("显示在数值右侧的单位后缀\n改成空白则不显示")
                // 菜单值区按 value_text 非空才实例化——空串会连编辑入口一起消失（无处可点）。
                // 空值显示「无」占位保住入口（同「报警音: 默认」的占位套路；进入编辑即全选，输入直接替换）
                value_text: root.unit_text.length>0?root.unit_text:qsTr("无")
                value_editable: true
                value_empty_enabled: true   // 允许清空提交（否则失焦被 empty_holder 回填旧单位，永远清不掉）
                onValue_inputed: root.unit_text = text;
            }
            MyMenuItem {
                text_center: true
                text: qsTr("数值显示为百分比")
                tips_text: qsTr("数值改为显示占范围的百分比：（值 − 下限）÷ 跨度\n开启时单位后缀显示为 %；超出范围如实显示（如 105%）")
                checked: root.value_as_percent
                onTriggered: root.value_as_percent = !root.value_as_percent;
            }
            MyMenuItem {
                text_center: true
                visible: root.value_as_percent
                text: qsTr("百分比小数位数:")
                tips_text: qsTr("百分比显示的小数位数\n原始数值的小数位数在「数值」菜单单独设置")
                plus_minus_on: true
                value_text: root.percent_decimal
                value_editable: true
                onPlus_triggered: root.percent_decimal = Math.min(6, root.percent_decimal + 1);
                onMinus_triggered: root.percent_decimal = Math.max(0, root.percent_decimal - 1);
                onValue_inputed: {
                    var tmp = parseInt(text);
                    if (isNaN(tmp))
                        tmp = 0;
                    root.percent_decimal = Math.max(0, Math.min(6, tmp));
                }
            }
            MyMenuSeparator {

            }
            MyMenuItem {
                text_center: true
                text: qsTr("范围下限:")
                tips_text: qsTr("通道值等于下限时进度条空")
                plus_minus_on: true
                value_text: root.bottom_value
                value_editable: true
                onPlus_triggered: root.bottom_value += 1;
                onMinus_triggered: root.bottom_value -= 1;
                onValue_inputed: {
                    var tmp = parseFloat(text);
                    if (isNaN(tmp))
                        tmp = 0;
                    root.bottom_value = tmp;
                }
            }
            MyMenuItem {
                text_center: true
                text: qsTr("范围上限:")
                tips_text: qsTr("通道值等于上限时进度条满")
                plus_minus_on: true
                value_text: root.top_value
                value_editable: true
                onPlus_triggered: root.top_value += 1;
                onMinus_triggered: root.top_value -= 1;
                onValue_inputed: {
                    var tmp = parseFloat(text);
                    if (isNaN(tmp))
                        tmp = 0;
                    root.top_value = tmp;
                }
            }
            MyMenuSeparator {

            }
            MyMenuItem {
                text_center: true
                text: qsTr("报警阈值:")
                tips_text: root.alarm_is_percent?
                               qsTr("通道值达到阈值触发闪烁/声音报警\n当前按比例设定：阈值 = 下限 + 比例 × 范围跨度"):
                               qsTr("通道值达到阈值触发闪烁/声音报警\n当前按固定数值设定")
                plus_minus_on: true
                value_text: root.alarm_is_percent?
                                (Number(root.alarm_percent_.toFixed(2)) + "%"):
                                root.alarm_value_
                value_editable: true
                onPlus_triggered: {
                    if (root.alarm_is_percent)
                        root.alarm_percent += 5;
                    else
                        root.alarm_value = root.alarm_value_ + 1;
                }
                onMinus_triggered: {
                    if (root.alarm_is_percent)
                        root.alarm_percent -= 5;
                    else
                        root.alarm_value = root.alarm_value_ - 1;
                }
                onValue_inputed: {
                    var tmp = parseFloat(text);
                    if (root.alarm_is_percent) {
                        if (isNaN(tmp))
                            tmp = 80;
                        root.alarm_percent = tmp;
                    } else {
                        if (isNaN(tmp))
                            tmp = root.top_value;
                        root.alarm_value = tmp;
                    }
                }
            }
            MyMenuItem {
                text_center: true
                text: qsTr("按比例报警")
                tips_text: qsTr("选中后阈值按范围的百分比设定\n范围变化时报警点跟随比例；切换瞬间报警点原地不动")
                checked: root.alarm_is_percent
                onTriggered: {
                    // 切换时把当前有效阈值换算进目标模式，报警点原地不动
                    if (root.alarm_is_percent) {
                        root.alarm_value = root.alarm_value_;
                        root.alarm_is_percent = false;
                    } else {
                        root.alarm_percent = root.alarm_percent_;
                        root.alarm_is_percent = true;
                    }
                }
            }
            MyMenuItem {
                text_center: true
                text: qsTr("超限闪烁")
                tips_text: qsTr("超过阈值后进度条闪烁")
                checked: root.blink_on
                onTriggered: root.blink_on = !root.blink_on;
            }
            MyMenuItem {
                text_center: true
                text: qsTr("超限声音报警")
                tips_text: qsTr("超过阈值后循环播放报警音\n回到阈值以下自动停止")
                checked: root.alarm_on
                onTriggered: root.alarm_on = !root.alarm_on;
            }
            MyMenuItem {
                text_center: true
                text: qsTr("报警音:")
                value_text: root.alarm_sound_name
                tips_text: qsTr("点击选择 WAV 音频文件\n当前:") +
                           (root.alarm_sound.length>0?root.alarm_sound:qsTr("内置默认报警音"))
                onTriggered: {
                    fileDialog.open_by_target(root, qsTr("选择报警音(WAV)"),
                                              "", "(*.wav)", false, false);
                }
            }
            MyMenuItem {
                text_center: true
                text: qsTr("试听报警音")
                onTriggered: sound_player.play(root.alarm_sound);
            }
            MyMenuItem {
                text_center: true
                visible: root.alarm_sound.length > 0
                text: qsTr("恢复默认报警音")
                onTriggered: root.alarm_sound = "";
            }
        }
        ThemeMenu {
            id: theme_menu
            text_center: false
            MyMenuItem {
                text: qsTr("重置")
                text_center: true
                tips_text: qsTr("恢复默认配色")
                onTriggered: {
                    theme.reset();
                }
            }
            MyMenuItem {
                text_center: true
                text: qsTr("边框宽度:")
                plus_minus_on: true
                value_text: theme.borderWidth
                value_editable: true
                onPlus_triggered: {
                    theme.borderWidth += 1;
                }
                onMinus_triggered: {
                    theme.borderWidth = Math.max(
                                0,
                                theme.borderWidth - 1
                                );
                }
                onValue_inputed: {
                    var tmp = parseInt(text);
                    if (isNaN(tmp))
                        tmp = 0;
                    theme.borderWidth = tmp;
                }
            }
            MyMenuItem {
                text: qsTr("背景阴影")
                checked: theme.bgShadow
                onTriggered: {
                    theme.bgShadow = !theme.bgShadow;
                }
            }

            MyMenuSeparator {

            }
            MyMenu {
                text_center: true
                title: qsTr("进度条")
                color_mark_on: true
                indicator_color: theme.colorBar_
                // 分半"所选|实显"：守卫调整过才分半
                indicator_raw_color: ch_menu.bind_obj ? theme.colorBarRaw : undefined
                MyMenuItem {
                    text: qsTr("自定义")
                    text_center: true
                    color_mark_on: true
                    selected: (sys_manager.color_dialog.parameter === "colorBar")
                    // 选中(自定义生效)时按前景角色钳制预览并分半"所选|实显"；未选中=候选保真
                    indicator_color: checked?
                                         appTheme.guard_color(theme.colorBar, appTheme.bgColor, appTheme.guardRatioLine):
                                         theme.colorBar
                    indicator_raw_color: checked? theme.colorBar: undefined
                    tips_text: checked?
                                   qsTr("已选中，再点击可修改颜色"):
                                   qsTr("点击可选中自定义颜色，再点击可修改颜色")
                    checked: !theme.colorBarFollow && !theme.colorBarFollowCh
                    onTriggered: {
                        if (checked) {
                            sys_manager.open_color_dialog(
                                        theme,
                                        "colorBar",
                                        theme.colorBar
                                        );
                        }
                        theme.colorBarFollow = false;
                        theme.colorBarFollowCh = false;
                    }
                }
                MyMenuItem {
                    text: qsTr("跟随已绑定通道")
                    text_center: true
                    checked: theme.colorBarFollowCh
                    color_mark_on: true
                    indicator_color: ch_menu.bind_obj?
                                         ch_menu.bind_obj.color:
                                         appTheme.mainColor
                    // 选中时分半"通道原色|实显"（接口色=钳后）
                    indicator_raw_color: (checked && ch_menu.bind_obj)?
                                             ch_menu.bind_obj.base_color: undefined
                    onTriggered: {
                        theme.colorBarFollowCh = true;
                        theme.colorBarFollow = false;
                    }
                }
                MyMenuItem {
                    text: qsTr("跟随") + g_settings.colorName["mainColor"]
                    text_center: true
                    checked: theme.colorBarFollow
                    color_mark_on: true
                    indicator_color: appTheme.mainColor
                    onTriggered: {
                        theme.colorBarFollow = true;
                        theme.colorBarFollowCh = false;
                    }
                }
            }
            MyMenu {
                text_center: true
                title: qsTr("背景")
                color_mark_on: true
                indicator_color: theme.colorBg_
                indicator_raw_color: theme.colorBgRaw
                MyMenuItem {
                    text: qsTr("自定义")
                    text_center: true
                    color_mark_on: true
                    selected: (sys_manager.color_dialog.parameter === "colorBg")
                    indicator_color: theme.colorBg
                    tips_text: checked?
                                   qsTr("已选中，再点击可修改颜色"):
                                   qsTr("点击可选中自定义颜色，再点击可修改颜色")
                    checked: !theme.colorBgFollow
                    onTriggered: {
                        if (checked) {
                            sys_manager.open_color_dialog(
                                        theme,
                                        "colorBg",
                                        theme.colorBg
                                        );
                        }
                        theme.colorBgFollow = false;
                    }
                }
                MyMenuItem {
                    text: qsTr("跟随") + g_settings.colorName["bgColor"]
                    text_center: true
                    checked: theme.colorBgFollow
                    color_mark_on: true
                    indicator_color: appTheme.bgColor
                    onTriggered: {
                        theme.colorBgFollow = !theme.colorBgFollow;
                    }
                }
            }
            MyMenu {
                text_center: true
                title: qsTr("边框")
                color_mark_on: true
                indicator_color: theme.colorBorder_
                indicator_raw_color: theme.colorBorderRaw
                MyMenuItem {
                    text: qsTr("自定义")
                    text_center: true
                    color_mark_on: true
                    selected: (sys_manager.color_dialog.parameter === "colorBorder")
                    indicator_color: theme.colorBorder
                    tips_text: checked?
                                   qsTr("已选中，再点击可修改颜色"):
                                   qsTr("点击可选中自定义颜色，再点击可修改颜色")
                    checked: !theme.colorBorderFollow
                    onTriggered: {
                        if (checked) {
                            sys_manager.open_color_dialog(
                                        theme,
                                        "colorBorder",
                                        theme.colorBorder
                                        );
                        }
                        theme.colorBorderFollow = false;
                    }
                }
                MyMenuItem {
                    text: qsTr("跟随") + g_settings.colorName["lineColor"]
                    text_center: true
                    checked: theme.colorBorderFollow
                    color_mark_on: true
                    indicator_color: appTheme.lineColor
                    onTriggered: {
                        theme.colorBorderFollow = !theme.colorBorderFollow;
                    }
                }
            }
        }
    }

    function onBind() {
    }

    function onUnbind() {
    }

    function get_widget_ctx() {
        var ctx = {
            'path': path,
            'ctx': {
                '.': {
                    'ctx'          : get_ctx()     ,
                    'unit_text'    : unit_text     ,
                    'value_as_percent' : value_as_percent ,
                    'percent_decimal'  : percent_decimal  ,
                    'bottom_value' : bottom_value  ,
                    'top_value'    : top_value     ,
                    'alarm_is_percent' : alarm_is_percent ,
                    'alarm_percent'    : alarm_percent    ,
                    'alarm_value'  : alarm_value_  ,   // 双写有效绝对阈值：旧版无模式键，按数值模式读语义正确
                    'blink_on'     : blink_on      ,
                    'alarm_on'     : alarm_on      ,
                    'alarm_sound'  : alarm_sound   ,
                },
                'ch_menu'    : { 'ctx': ch_menu.get_ctx()    },
                'name_menu'  : { 'ctx': name_menu.get_ctx()  },
                'value_menu' : { 'ctx': value_menu.get_ctx() },
                'theme'      : { 'ctx': theme.get_ctx()      },
            }
        }
        return ctx;
    }

    function set_widget_ctx(ctx) {
        // 旧配置（无 alarm_is_percent 键）兼容：一律数值模式；
        // 旧「阈值跟随范围上限」= alarm_value 缺省 → 数值 = 上限，维持旧行为不强改成 80%
        var dot = ctx.ctx?ctx.ctx['.']:undefined;
        if (dot && dot.alarm_is_percent === undefined) {
            dot.alarm_is_percent = false;
            if (dot.alarm_value === undefined || dot.alarm_value === null)
                dot.alarm_value = (dot.top_value !== undefined)?dot.top_value:100;
        }
        __set_ctx__(root, ctx.ctx, ref);
    }
}
