import QtQuick 2.12;
//import QtQuick.Extras 1.4
//import QtQuick.Controls 2.12
//import QtQuick.Layouts 1.12
import MyModules 1.0
import "../Library/Material"
import "../Library/Modules"

ResizableRectangle {
    id: root
    context_menu: menu
    color: "transparent"
    property Item ref: Loader {
        active: false
        sourceComponent: Component {
            Item {
                property var ref_slider_inside :   slider_inside
                property var ref_argument_menu :   argument_menu
                property var ref_cmd_menu      :   cmd_menu
                property var ref_name_menu     :   name_menu
                property var ref_theme         :   theme
            }
        }
    }

    property string path: "MaterialJoystick"
    property real from: -5
    property real to: 5
    property real step_size: 1
    property alias boundEnabled: slider_inside.boundEnabled

    property bool loading: false
    business_cancel_handler: function() {
        slider_inside.cancel_input();
    }
    property real scaleToOrigin: Math.min(root.width/g_settings.applyHScale(120), root.height/g_settings.applyVScale(120))
    // 文本与摇杆的净距；手柄满偏越出圆环半个手柄(圆径/8)，文字侧还需附加净空
    readonly property real text_gap: g_settings.applyHScale(4)
    property bool hideValue: false
    border.width: ((hovered)?
                       g_settings.applyHScale(1):0)

    width: g_settings.applyHScale(120)
    height: g_settings.applyVScale(120)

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

        property alias colorBt: c_bt.custom
        property alias colorBorder: c_border.custom

        property alias colorBt_: c_bt.effective
        property alias colorBorder_: c_border.effective

        // ThemeMenu 入口色块分半"所选|实显"的 raw 侧
        property alias colorBtRaw: c_bt.raw
        property alias colorBorderRaw: c_border.raw
        // 值文字复用环色但属信息性消费点：恒钳出口
        property alias colorBorderGuarded: c_border.guarded

        property ThemeColor c_bt_: ThemeColor {
            id: c_bt
            follow: true; followCh: false
            custom: appTheme.mainColor
            themeColor: appTheme.mainColor
            guard_on: false   // 手柄面=操作对象
        }
        property ThemeColor c_border_: ThemeColor {
            id: c_border
            follow: true; followCh: false
            custom: appTheme.mainColor
            themeColor: appTheme.mainColor
            guard_on: false   // 外环=装饰边界
        }

        property var ctx
        function reset() {
            colorBtFollow        = true
            colorBorderFollow   = true
        }

        function get_ctx() {
            var ctx = {
                '.': {
                    'colorBt'               : ""+colorBt            ,
                    'colorBorder'           : ""+colorBorder        ,
                    'colorBtFollow'         : colorBtFollow         ,
                    'colorBorderFollow'     : colorBorderFollow     ,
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
    }
    Item {
        anchors {
            fill: parent
            margins: g_settings.applyHScale(5)
        }

        Joystick {
            id: slider_inside
            input_enabled: root.__business_input_enabled
            readonly property int stepSizeString: ""+stepSize
            //        snapMode: Dial.SnapAlways
            color: theme.colorBorder_
            handleColor: theme.colorBt_
            anchors.horizontalCenter: parent.horizontalCenter

            y: {
                var result = (parent.height - height)/2;
                var clearance = height/8;
                if (value_text.visible)
                    result += (value_text.height + root.text_gap + clearance)/2;
                if (name_text.visible)
                    result -= (name_text.height + root.text_gap + clearance)/2;
                return result;
            }

            width: height
            height: {
                var result =  parent.height
                var clearance_sides = 0;
                if (value_text.visible) {
                    result -= value_text.height + root.text_gap;
                    clearance_sides++;
                }
                if (name_text.visible) {
                    result -= name_text.height + root.text_gap;
                    clearance_sides++;
                }
                result = Math.min(parent.width, result/(1 + clearance_sides/8));
                return result;
            }

            from: root.from
            to: root.to
            stepSize: root.step_size
            function send(index=0) {
                if (!root.__business_input_enabled
                        || !sys_manager.command_enqueue_allowed)
                    return;
                var send_value;
                var xvalue_string = slider_inside.xValue.toFixed(stepDecimals)
                var yvalue_string = slider_inside.yValue.toFixed(stepDecimals)
                //            root_spinbox.value = value_string;
                for (var i = 0; i < argument_model.count; i++) {
                    argument_model.get(i).hex_values.get(0).value  = sys_manager.float_to_hex(slider_inside.xValue);
                    argument_model.get(i).hex_values.get(1).value  = sys_manager.float_to_hex(slider_inside.yValue);
                    argument_model.get(i).float_values.get(0).value = parseFloat(xvalue_string);
                    argument_model.get(i).float_values.get(1).value = parseFloat(yvalue_string);
                }
                argument_menu.update_value();
                var argument = argument_model.get(index);
                if (!loading && sys_manager.connected) {
                    sys_manager.send_command(name_menu.attr.name,
                                             cmd_menu.bind_obj,
                                             argument,
                                             argument_menu.hex_on
                                             );
                }
            }

            onValueChanged: {
                send(0);
            }

            onPressedChanged: {
                if (!pressed && root.__business_input_enabled) {
                    send(1);
                }
            }
        }
        MyText {
            id: value_text
            visible: !hideValue
            color: theme.colorBorderGuarded   // 文字=信息性消费点，恒钳（环本体保持 effective）
            // visible: value_menu.attr.visible
            //                && (slider_inside.pressed || slider_inside.hovered)
            //            visible: false
            text: slider_inside.xValue.toFixed(slider_inside.stepDecimals)
                  + ", " + slider_inside.yValue.toFixed(slider_inside.stepDecimals)
            enabled: !sys_manager.lock
            font.family: g_settings.fontFamilyNumber
            font.pixelSize: g_settings.fontPixelSizeNormal * scaleToOrigin
            anchors {
                bottom: slider_inside.top
                bottomMargin: root.text_gap + slider_inside.height/8
                horizontalCenter: parent.horizontalCenter
            }
        }

        MyText {
            id: name_text
            visible: name_menu.attr.visible
            z: 10
            anchors {
                top: slider_inside.bottom
                topMargin: root.text_gap + slider_inside.height/8
                horizontalCenter: parent.horizontalCenter
            }

            editable: true
            enter_edit_mode_by_click: true
            elide: Text.ElideMiddle
            text: name_menu.attr.name
            enabled: !sys_manager.lock
            color: name_menu.attr.color
            font.bold: true
            font.underline: mouse.containsMouse
            font.pixelSize: name_menu.attr.font_size * scaleToOrigin
            onText_inputed: name_menu.set_name(text);
        }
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
                text_center: true
                text: qsTr("重置")
                onTriggered: {
                    root.from = 0
                    root.to = 1000
                    root.step_size = 1
                    root.boundEnabled = true;
                }
            }

            MyMenuSeparator { }

            MyMenuItem {
                text_center: true
                text: qsTr("隐藏数值")
                checked: root.hideValue
                onTriggered: {
                    root.hideValue = !root.hideValue;
                }
            }
            MyMenuItem {
                text_center: true
                text: qsTr("自动回弹")
                checked: root.boundEnabled
                onTriggered: {
                    root.boundEnabled = !root.boundEnabled;
                }
            }

            MyMenuItem {
                text_center: true
                text: qsTr("最小值") + ":"
                plus_minus_on: true
                value_text: "" + root.from
                value_editable: true
                onPlus_triggered: {
                    root.from = Math.min(
                                root.to,
                                root.from + 1
                                );

                }
                onMinus_triggered: {
                    root.from = root.from - 1;
                }
                onValue_inputed: {
                    var value = parseFloat(text);
                    if (!value)
                        value = 0;
                    root.from = Math.min(
                                root.to,
                                value
                                );
                }
            }

            MyMenuItem {
                text_center: true
                text: qsTr("最大值") + ":"
                plus_minus_on: true
                value_text: "" + root.to
                value_editable: true
                onPlus_triggered: {
                    root.to = root.to + 1;
                }
                onMinus_triggered: {
                    root.to = Math.max(
                                root.from,
                                root.to - 1
                                );
                }
                onValue_inputed: {
                    var value = parseFloat(text);
                    if (!value)
                        value = 0;
                    root.to = Math.max(
                                root.from,
                                value
                                );
                }
            }
            MyMenuItem {
                text_center: true
                text: qsTr("步进") + ":"
                plus_minus_on: true
                value_text: "" + root.step_size
                value_editable: true
                onPlus_triggered: {
                    root.step_size = root.step_size + 1;
                }
                onMinus_triggered: {
                    root.step_size = Math.max(
                                0,
                                root.step_size - 1
                                );
                }
                onValue_inputed: {
                    root.step_size = Math.max(
                                0,
                                parseFloat(text)
                                );
                }
            }
        }

        MyMenuSeparator { }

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

        ArgumentMenu {
            id: argument_menu
            cmd_obj: cmd_menu.bind_obj
            model: ListModel {
                id: argument_model
                ListElement {
                    name: qsTr("数值更新时发送，当前")
                    count: 2
                    float_values: [
                        ListElement{
                            value: 0
                        },
                        ListElement{
                            value: 0
                        }
                    ]
                    hex_values: [
                        ListElement{
                            value: "00 00 00 00"
                        },
                        ListElement{
                            value: "00 00 00 00"
                        }
                    ]
                    enabled: true
                    changable: false
                }
                ListElement {
                    name: qsTr("鼠标弹起时发送，当前")
                    count: 2
                    float_values: [
                        ListElement{
                            value: 0
                        },
                        ListElement{
                            value: 0
                        }
                    ]
                    hex_values: [
                        ListElement{
                            value: "00 00 00 00"
                        },
                        ListElement{
                            value: "00 00 00 00"
                        }
                    ]
                    enabled: false
                    changable: false
                }
            }
        }

        NameMenu {
            id: name_menu
            cmd_menu: cmd_menu
            ch_menu: null
            attr.visible: false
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
                        text: qsTr("手柄颜色")
                        parameter: "colorBt"
                        follow: "mainColor"
                    }
                    ListElement {
                        text: qsTr("外环颜色")
                        parameter: "colorBorder"
                        follow: "mainColor"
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
                        }

                    }
                    MyMenuItem {
                        text: qsTr("跟随") + g_settings.colorName[model.follow]
                        text_center: true
                        checked: theme[model.parameter + "Follow"]
                        color_mark_on: true
                        indicator_color: appTheme[model.follow]
                        onTriggered: {
                            theme[model.parameter + "Follow"] = !checked;
                        }
                    }
                }
            }
        }
    }

    MyToolTip {
        delay: 0
        text: slider_inside.mouseXValue + ", " + slider_inside.mouseYValue
        visible: !value_text.visible && slider_inside.pressed
    }

    function get_widget_ctx() {
        var ctx = {
            "path": path,
            'ctx': {

                '.': {
                    'ctx'           : get_ctx(),
                    'from'          : from     ,
                    'to'            : to       ,
                    'step_size'     : step_size,
                    'boundEnabled'  : boundEnabled,
                    'hideValue'    : hideValue
                },
                'argument_menu': {
                    'ctx': argument_menu.get_ctx()
                },

                'cmd_menu': {
                    'ctx': cmd_menu.get_ctx()
                },
                'name_menu': {
                    'ctx': name_menu.get_ctx()
                },
                'theme': {
                    'ctx': theme.get_ctx()
                }
            }
        }

        return ctx;
    }

    function set_widget_ctx(ctx) {
        loading = true;
        __set_ctx__(root, ctx.ctx, ref);
        loading = false;
    }

}
