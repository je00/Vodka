import QtQuick 2.12
import QtQuick.Extras 1.4
import QtQuick.Controls.Styles 1.4
import QtQml 2.13
import QtGraphicalEffects 1.0
import MyModules 1.0
import "../Library/Extras"
import "../Library/Modules"

ResizableRectangle {
    id: root
    context_menu: menu
    color: "transparent"
    property string path:  "ExtraButtonToggle"
    property bool __business_canceling: false
    property bool __business_armed: false
    property bool __committed_checked: false
    business_cancel_handler: function() {
        root.cancel_business_press();
    }
    property Item ref: Loader {
        active: false
        sourceComponent: Component {
            Item {
                property var ref_argument_menu:  argument_menu
                property var ref_cmd_menu:       cmd_menu
                property var ref_ch_menu:       ch_menu
                property var ref_name_menu:      name_menu
                property var ref_theme:          theme
            }
        }
    }
    property bool reverse_logic: false
    property real threshold: 0
    readonly property real scaleToOrigin: (Math.min(width, height)/(g_settings.applyHScale(100)))

    full_parent_enabled: true
    width: g_settings.applyHScale(100)
    height: width

    border.width: ((hovered)?
                       g_settings.applyHScale(1):0)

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
        property alias colorBtFollow: c_bt.follow
        property alias colorBorderFollow: c_border.follow
        property alias colorTextFollow: c_text.follow
        property alias colorOnFollow: c_on.follow
        property alias colorOffFollow: c_off.follow

        property alias colorBtFollowCh: c_bt.followCh
        property alias colorBorderFollowCh: c_border.followCh
        property alias colorTextFollowCh: c_text.followCh
        property alias colorOnFollowCh: c_on.followCh
        property alias colorOffFollowCh: c_off.followCh

        property alias colorBt: c_bt.custom
        property alias colorText: c_text.custom
        property alias colorBorder: c_border.custom
        property alias colorOn: c_on.custom
        property alias colorOff: c_off.custom

        property alias colorBt_: c_bt.effective
        property alias colorText_: c_text.effective
        property alias colorBorder_: c_border.effective
        property alias colorOn_: c_on.effective
        property alias colorOff_: c_off.effective

        // ThemeMenu 入口色块分半"所选|实显"的 raw 侧
        property alias colorBtRaw: c_bt.raw
        property alias colorTextRaw: c_text.raw
        property alias colorBorderRaw: c_border.raw
        property alias colorOnRaw: c_on.raw
        property alias colorOffRaw: c_off.raw

        property ThemeColor c_bt_: ThemeColor {
            id: c_bt
            follow: true; followCh: false
            custom: appTheme.bgColor
            themeColor: appTheme.bgColor
            chObj: ch_menu.bind_obj
            guard_on: false   // 按钮面=背景角色
        }
        property ThemeColor c_text_: ThemeColor {
            id: c_text
            follow: false; followCh: true
            custom: appTheme.fontColor
            themeColor: appTheme.fontColor
            chObj: ch_menu.bind_obj
            guard_on: true    // 按钮文字=前景
        }
        property ThemeColor c_border_: ThemeColor {
            id: c_border
            follow: true; followCh: false
            custom: appTheme.lineColor
            themeColor: appTheme.lineColor
            chObj: ch_menu.bind_obj
            guard_on: false   // 边框=装饰边界
        }
        property ThemeColor c_on_: ThemeColor {
            id: c_on
            follow: false; followCh: true
            custom: appTheme.goodColor
            themeColor: appTheme.goodColor
            chObj: ch_menu.bind_obj
            guard_on: true    // 开态=状态信息
        }
        property ThemeColor c_off_: ThemeColor {
            id: c_off
            follow: true; followCh: false
            custom: appTheme.badColor
            themeColor: appTheme.badColor
            chObj: ch_menu.bind_obj
            guard_on: true    // 关态=状态信息
        }

        property var ctx

        function reset() {
            colorBtFollow       =   true
            colorBorderFollow   =   true
            colorTextFollow     =   false
            colorOnFollow       =   false
            colorOffFollow      =   true

            colorBtFollowCh     =   false
            colorBorderFollowCh =   false
            colorTextFollowCh   =   true
            colorOnFollowCh     =   true
            colorOffFollowCh    =   false
        }

        function get_ctx() {
            var ctx = {
                '.': {
                    'colorBt'               : ""+colorBt            ,
                    'colorText'             : ""+colorText          ,
                    'colorBorder'           : ""+colorBorder        ,
                    'colorOn'               : ""+colorOn            ,
                    'colorBtFollow'         : colorBtFollow         ,
                    'colorTextFollow'       : colorTextFollow       ,
                    'colorBorderFollow'     : colorBorderFollow     ,
                    'colorOnFollow'         : colorOnFollow         ,
                    'colorOffFollow'        : colorOffFollow        ,
                    'colorBtFollowCh'       : colorBtFollowCh       ,
                    'colorTextFollowCh'     : colorTextFollowCh     ,
                    'colorBorderFollowCh'   : colorBorderFollowCh   ,
                    'colorOnFollowCh'       : colorOnFollowCh       ,
                    'colorOffFollowCh'      : colorOffFollowCh      ,
                }
            }

            return ctx;

        }
        function apply_ctx(ctx) {
            if (ctx) {
                __set_ctx__(theme, ctx);
            }
        }

        onCtxChanged: {
            if (ctx) {
                apply_ctx(ctx);
                ctx = undefined;
            }
        }
        // called by sys_manager
        //        function set_color(parameter, color) {
        //            root[parameter] = "" + color;
        //        }
    }

    Rectangle {
        anchors.fill: button
        radius: width/2
        layer.effect: MyDropShadow{}
        layer.enabled: !root.changing_geo
    }

    ToggleButton {
        id: button
        property bool threshold_checked: {
            if (!ch_menu.bind_obj)
                return false;
            if (!root.reverse_logic)
                return ch_menu.bind_obj.value >= root.threshold
            else
                return ch_menu.bind_obj.value <= root.threshold
        }
        property bool waiting: false

        checked: false
        enabled: root.__business_input_enabled
        // 每边让位 12：Extras 按钮内置 MouseArea 填满控件矩形且无法加 margins，只能缩本体
        // 给边缘移动/缩放带腾位（与 Button 命中区 margins=12 同一语义，否则原生尺寸下拖不动）
        width: Math.min(parent.width, parent.height) - g_settings.applyHScale(24)
        height: width
        anchors.centerIn: parent
        style: ToggleButtonStyle {
            id: button_style
            resizing: root.mouse.pressed
            property var __appTheme: appTheme
            checkedDropShadowColor: theme.colorOn_
            on__AppThemeChanged: {
                checkedGradient.stops[0].color = Qt.lighter(theme.colorOn_, 1.2);
                checkedGradient.stops[1].color = theme.colorOn_;
                button_style.updateStyle();
            }

            Connections {
                target: theme
                function updateStyle() {
                    checkedGradient.stops[0].color = Qt.lighter(theme.colorOn_, 1.2);
                    checkedGradient.stops[1].color = theme.colorOn_;
                    uncheckedGradient.stops[0].color = Qt.lighter(theme.colorOff_, 1.2);
                    uncheckedGradient.stops[1].color = theme.colorOff_;
                    button_style.updateStyle();
                }

                function onColorBt_Changed() {
                    updateStyle();
                }

                function onColorOn_Changed() {
                    updateStyle();
                }

                function onColorBorder_Changed() {
                    updateStyle();
                }
            }

            Component.onCompleted: {
                __commonStyleHelper.onColor = Qt.binding(function(){
                    return theme.colorOn_;
                });
                __commonStyleHelper.onColorShine = Qt.binding(function(){
                    return Qt.lighter(theme.colorOn_, 1.2)
                });
                __commonStyleHelper.offColor = Qt.binding(function(){
                    return theme.colorOff_;
                });
                __commonStyleHelper.offColorShine = Qt.binding(function(){
                    return Qt.lighter(theme.colorOff_, 1.2)
                });
                __commonStyleHelper.inactiveColor = Qt.binding(function(){
                    return theme.colorBorder_;
                });
                __commonStyleHelper.inactiveColorShine = Qt.binding(function(){
                    return Qt.darker(theme.colorBorder_, 1.2)
                });

                __buttonHelper.buttonColorUpTop = Qt.binding(function(){
                    var target_color;
                    if (sys_manager.lightness(theme.colorBt_) <= 0.001)
                        target_color = Qt.rgba(0.05, 0.05, 0.05, 1);
                    else
                        target_color = theme.colorBt_;
                    if (sys_manager.lightness(target_color) > 0.5) {
                        return target_color;
                    } else {
                        return Qt.lighter(target_color, 3.5);
                    }
                })
                __buttonHelper.buttonColorUpBottom = Qt.binding(function(){
                    var target_color;
                    if (sys_manager.lightness(theme.colorBt_) <= 0.001)
                        target_color = Qt.rgba(0.05, 0.05, 0.05, 1);
                    else
                        target_color = theme.colorBt_;

                    if (sys_manager.lightness(target_color) > 0.5) {
                        return Qt.darker(target_color,1.5);
                    } else {
                        return target_color;
                    }
                })
                __buttonHelper.buttonColorDownTop = Qt.binding(function(){
                    return Qt.darker(__buttonHelper.buttonColorUpBottom, 1.05);
                })
                __buttonHelper.buttonColorDownBottom = Qt.binding(function(){
                    return Qt.darker(__buttonHelper.buttonColorUpTop, 1.05);
                })

                __buttonHelper.outerArcColorTop = Qt.binding(function(){
                    return theme.colorBorder_
                })
                __buttonHelper.outerArcColorBottom = Qt.binding(function(){
                    return Qt.rgba(
                                theme.colorBorder_.r,
                                theme.colorBorder_.g,
                                theme.colorBorder_.b,
                                0.29)
                })
                __buttonHelper.innerArcColorTop = Qt.binding(function(){
                    return Qt.darker(theme.colorBorder_, 1.5);
                })
                __buttonHelper.innerArcColorBottom = Qt.binding(function(){
                    var target_color = Qt.lighter(theme.colorBorder_, 1.5);
                    return Qt.rgba(
                                target_color.r,
                                target_color.g,
                                target_color.b,
                                0.5);
                })
            }
        }

        onThreshold_checkedChanged: {
            if (button.pressed)
                return;
            if (ch_menu.bind_obj) {
                waiting = true;
                checked = threshold_checked;
                root.__committed_checked = checked;
                waiting = false;
            }
        }

        onPressedChanged: {
            if (pressed && root.__business_input_enabled)
                root.__business_armed = true;
        }

        onClicked: root.__business_armed = false

        onCheckedChanged: {
            if (waiting)
                return;

            if (!root.__business_input_enabled
                    || root.__business_canceling) {
                waiting = true;
                checked = root.__committed_checked;
                waiting = false;
                return;
            }

            if (ch_menu.bind_obj) {
                waiting = true;
                if (checked) {
                    send_command(0);
                } else {
                    send_command(1);
                }
                checked = threshold_checked;
                root.__committed_checked = checked;
                waiting = false;
            } else {
                if (checked) {
                    send_command(0);
                } else {
                    send_command(1);
                }
                root.__committed_checked = checked;
            }
        }
    }

    function cancel_business_press() {
        if (__business_canceling)
            return;

        __business_canceling = true;
        __business_armed = false;
        if (button.__behavior) {
            button.__behavior.keyPressed = false;
            button.__behavior.visible = false;
        }
        Qt.callLater(function() {
            if (button.__behavior)
                button.__behavior.visible = true;
            root.__business_canceling = false;
        });
    }

   function send_command(argment_index) {
       if (!root.__business_input_enabled || root.__business_canceling)
           return;
       var press_argument = argument_model.get(argment_index);
       sys_manager.send_command(name_menu.attr.name,
                                cmd_menu.bind_obj,
                                press_argument,
                                argument_menu.hex_on
                                );
   }

    states: [
        State {
            when: theme.opacity!==1
            PropertyChanges {
                target: root
                color: "transparent"
            }
        }
    ]

    MyText {
        id: name_text
        style: Text.Outline
        styleColor: Qt.rgba(
                        theme.colorBt_.r,
                        theme.colorBt_.g,
                        theme.colorBt_.b,
                        0.5
                        )
        width: button.width
        editable: true
        enter_edit_mode_by_click: false
        elide: Text.ElideMiddle
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter
        text: name_menu.attr.name
        color: theme.colorText_
        visible: name_menu.attr.visible
        font.bold: true
        font.pixelSize: name_menu.attr.font_size * scaleToOrigin
        onText_inputed: name_menu.set_name(text);
    }

    MyIconMenu {
        id: menu
        DeleteMenuItem {
            target: root
        }

        FillParentMenu {
            target: root
        }

        SettingsMenu {
            MyMenuItem {
                text: qsTr("重置")
                text_center: true
                onTriggered: {
                    reverse_logic   = false
                    threshold       = 0
                }
            }

            MyMenuSeparator {
            }

            MyMenuItem {
                text: qsTr("通道数值%1阈值时,按钮激活").arg(reverse_logic ? "<=" : ">=")
                tips_text: qsTr("点击可切换逻辑")
                onTriggered: reverse_logic = !reverse_logic
            }

            MyMenuItem {
                text_center: true
                text: qsTr("阈值：")
                value_text: root.threshold
                value_editable: true
                plus_minus_on: true
                onPlus_triggered: root.threshold += 1;
                onMinus_triggered: root.threshold -= 1;
                onValue_inputed: {
                    var tmp = parseFloat(text);
                    if (isNaN(tmp))
                        tmp = 0;
                    root.threshold = tmp;
                }
            }
        }

        CmdMenu {
            id: cmd_menu
            title: qsTr("绑定命令")
            onBind_objChanged: {
                if (!name_menu)
                    return;
                if (bind_obj) {
                    if (!name_menu.attr.name_link_ch)
                        name_menu.attr.name_link_cmd = true;
                } else {
                    name_menu.attr.name_link_cmd = false;
                }
            }
        }

        ChMenu {
            id: ch_menu
            checked: bind_obj
            indicator_color: bind_obj?bind_obj.color:"red"
            onBind_objChanged: {
                if (!name_menu)
                    return;
                if (bind_obj) {
                    if (!name_menu.attr.name_link_cmd
                            && !name_menu.attr.name_link_ch) {
                        name_menu.attr.name_link_ch = true;
                        name_menu.attr.color_link_ch = true;
                    }
                } else {
                    name_menu.attr.name_link_ch = false;
                    name_menu.attr.color_link_ch = false;
                }
            }
        }

        ArgumentMenu {
            id: argument_menu
            cmd_obj: cmd_menu.bind_obj
            model: ListModel {
                id: argument_model
                ListElement {
                    name: qsTr("请求激活")
                    float_value: 1
                    hex_value: "00 00 80 3f"
                    enabled: true
                    changable: true
                }
                ListElement {
                    name: qsTr("请求关闭")
                    float_value: 0
                    hex_value: "00 00 00 00"
                    enabled: true
                    changable: true
                }
            }
        }

        NameMenu {
            id: name_menu
            cmd_menu: cmd_menu
            ch_menu: ch_menu
            support_color: false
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

            MyMenuSeparator {

            }
            Instantiator {
                model: ListModel {
                    ListElement {
                        text: qsTr("字体颜色")
                        parameter: "colorText"
                        follow: "fontColor"
                    }
                    ListElement {
                        text: qsTr("按钮颜色")
                        parameter: "colorBt"
                        follow: "bgColor"
                    }
                    ListElement {
                        text: qsTr("外环颜色")
                        parameter: "colorBorder"
                        follow: "lineColor"
                    }
                    ListElement {
                        text: qsTr("关闭颜色")
                        parameter: "colorOff"
                        follow: "badColor"
                    }
                    ListElement {
                        text: qsTr("激活颜色")
                        parameter: "colorOn"
                        follow: "goodColor"
                    }
                }
                onObjectAdded: theme_menu.addMenu(object);
                onObjectRemoved: theme_menu.removeMenu(object)
                delegate: MyMenu {
                    required property var model
                    text_center: true
                    title: model.text
                    color_mark_on: true
                    indicator_color: theme[model.parameter+"_"]
                    // 分半"所选|实显"：守卫调整过才分半（raw==实显时基建自动单色）
                    indicator_raw_color: theme[model.parameter+"Raw"]
                    MyMenuItem {
                        text: qsTr("自定义")
                        text_center: true
                        color_mark_on: true
                        //                    selected: sys_manager.color_dialog.target_obj === this
                        selected: (sys_manager.color_dialog.parameter ===
                                   model.parameter)
                        // 选中(自定义生效)时显示生效色并分半"所选|实显"；未选中=候选保真单色
                        indicator_color: checked?
                                             theme[model.parameter+"_"]:
                                             (color_.length>0? color_:appTheme.lineColor)
                        indicator_raw_color: checked? theme[model.parameter]: undefined
                        tips_text: checked?
                                       qsTr("已选中，再点击可修改颜色"):
                                       qsTr("点击可选中自定义颜色，再点击可修改颜色")
                        checked: !theme[model.parameter+"Follow"]
                        && !theme[model.parameter+"FollowCh"]
                        property string color_: theme[model.parameter]
                        onTriggered: {
                            if (checked) {
                                sys_manager.open_color_dialog(
                                            theme,
                                            model.parameter,
                                            color_
                                            );
                            }
                            theme[model.parameter+"Follow"] = false;
                            theme[model.parameter+"FollowCh"] = false;
                        }

                    }
                    MyMenuItem {
                        text: qsTr("跟随") + g_settings.colorName[model.follow]
                        text_center: true
                        checked: theme[model.parameter + "Follow"]
                        color_mark_on: true
                        indicator_color: appTheme[model.follow]
                        onTriggered: {
                            theme[model.parameter + "FollowCh"] = false;
                            theme[model.parameter + "Follow"] = !checked;
                        }
                    }
                    MyMenuItem {
                        text: qsTr("跟随已绑定通道")
                              + (ch_menu.bind_obj?qsTr("（暂无）"):"")
                        text_center: true
                        checked: theme[model.parameter + "FollowCh"]
                        color_mark_on: true
                        indicator_color: {
                            if (ch_menu.bind_obj) {
                                return ch_menu.bind_obj.color
                            } else {
                                return appTheme.bgColor
                            }
                        }
                        // 选中时分半"通道原色|实显"（接口色=钳后）
                        indicator_raw_color: (checked && ch_menu.bind_obj)?
                                                 ch_menu.bind_obj.base_color: undefined

                        onTriggered: {
                            theme[model.parameter + "Follow"] = false;
                            theme[model.parameter + "FollowCh"] = !checked;
                        }
                    }
                }
            }
        }
    }

    function get_widget_ctx() {
        var ctx = {
            'path': path,
            'ctx': {
                '.': {
                    'ctx'           : get_ctx(),
                    'reverse_logic' : reverse_logic,
                    'threshold'     : threshold,
                },
                "argument_menu" : {  'ctx': argument_menu.get_ctx()  },
                "ch_menu"       : {  'ctx': ch_menu.get_ctx()       },
                "cmd_menu"      : {  'ctx': cmd_menu.get_ctx()       },
                "name_menu"     : {  'ctx': name_menu.get_ctx()      },
                'theme'         : {  "ctx": theme.get_ctx()          },
            }
        }

        return ctx;
    }

    function set_widget_ctx(ctx) {
        __set_ctx__(root, ctx.ctx, ref);
    }
}
