import QtQuick 2.12;
import QtQuick.Extras 1.4
//import QtQuick.Controls 2.12
//import QtQuick.Layouts 1.12
import MyModules 1.0
import "../Library/Extras"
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
                property var ref_ch_menu       :   ch_menu
                property var ref_value_menu    :   value_menu
                property var ref_name_menu     :   name_menu
                property var ref_theme         :   theme
            }
        }
    }

    property string path: "ExtraDial"
    property real from: 0
    property real to: 1000
    property real step_size: 1
    property bool loading: false
    business_cancel_handler: function() {
        slider_inside.cancel_input();
    }
    readonly property real scaleToOrigin: Math.min(width/g_settings.applyHScale(120), height/g_settings.applyHScale(160))
    // 文本与拨盘的净距，凑齐字体行框残留后视觉约 6~8px
    readonly property real text_gap: g_settings.applyHScale(4)

    border.width: ((hovered)?
                       g_settings.applyHScale(1):0)
    width: g_settings.applyHScale(120)
    height: g_settings.applyHScale(160)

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

        property alias colorBtFollowCh: c_bt.followCh
        property alias colorBorderFollowCh: c_border.followCh
        property alias colorTextFollowCh: c_text.followCh

        property alias colorBt: c_bt.custom
        property alias colorText: c_text.custom
        property alias colorBorder: c_border.custom

        property alias colorBt_: c_bt.effective
        property alias colorText_: c_text.effective
        property alias colorBorder_: c_border.effective

        // ThemeMenu 入口色块分半"所选|实显"的 raw 侧
        property alias colorBtRaw: c_bt.raw
        property alias colorTextRaw: c_text.raw
        property alias colorBorderRaw: c_border.raw

        property ThemeColor c_bt_: ThemeColor {
            id: c_bt
            follow: true; followCh: false
            custom: appTheme.bgColor
            themeColor: appTheme.bgColor
            chObj: ch_menu.bind_obj
            guard_on: false   // 拨盘按钮面=背景角色
        }
        property ThemeColor c_text_: ThemeColor {
            id: c_text
            follow: false; followCh: true
            custom: appTheme.fontColor
            themeColor: appTheme.fontColor
            chObj: ch_menu.bind_obj
            guard_on: true    // 中置名称文字=前景
        }
        property ThemeColor c_border_: ThemeColor {
            id: c_border
            follow: true; followCh: false
            custom: appTheme.lineColor
            themeColor: appTheme.lineColor
            chObj: ch_menu.bind_obj
            guard_on: false   // 外环=装饰边界
        }

        property var ctx
        function reset() {
            colorBtFollow        = true
            colorBorderFollow   = true
            colorTextFollow        = true

            colorBtFollowCh      = false
            colorBorderFollowCh = false
            colorTextFollowCh      = true
        }

        function get_ctx() {
            var ctx = {
                '.': {
                    'colorBt'               : ""+colorBt            ,
                    'colorText'             : ""+colorText          ,
                    'colorBorder'           : ""+colorBorder        ,
                    'colorBtFollow'         : colorBtFollow         ,
                    'colorTextFollow'       : colorTextFollow       ,
                    'colorBorderFollow'     : colorBorderFollow     ,
                    'colorBtFollowCh'       : colorBtFollowCh       ,
                    'colorTextFollowCh'     : colorTextFollowCh     ,
                    'colorBorderFollowCh'   : colorBorderFollowCh   ,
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
        id: actual_rect
        anchors.centerIn: parent
        width: Math.min(root.width, root.height)
        height: width

        // Rectangle {
        //     anchors.fill: slider_inside
        //     radius: width/2
        //     layer.effect: MyDropShadow{}
        //     layer.enabled: !root.changing_geo
        // }

        Dial {
            id: slider_inside
            input_enabled: root.__business_input_enabled
            //        color2: value_menu.attr.color
            property real target_value: 0
            //        height: root.height
    //        anchors.fill: parent
    //        anchors.margins: g_settings.applyHScale(10)
            anchors {
                // top: parent.top
                left: parent.left
                right: parent.right
                top: value_menu.attr.visible?value_text.bottom:parent.top
                bottom: parent.bottom
    //            margins: g_settings.applyHScale(10)
                // topMargin: g_settings.applyHScale(10)
                leftMargin: g_settings.applyHScale(10)
                rightMargin: g_settings.applyHScale(10)
                topMargin: value_menu.attr.visible?root.text_gap:g_settings.applyHScale(10)
            }

            minimumValue: root.from
            maximumValue: root.to
            stepSize: root.step_size
            value: target_value
            states: [
                State {
                    when: slider_inside.pressed||slider_inside.hovered
                    PropertyChanges {
                        explicit: true
                        target: slider_inside
                        value: target_value
                    }
                }
            ]
            function send(index=0, use_force_value=false, force_value=0) {
                if (!root.__business_input_enabled
                        || !sys_manager.command_enqueue_allowed)
                    return;
                var send_value;
                if (use_force_value) {
                    send_value = force_value;
                    target_value = send_value;
                } else
                    send_value = slider_inside.value;
                var value_string = send_value.toFixed(value_menu.attr.decimal)
                //            root_spinbox.value = value_string;
                for (var i = 0; i < argument_model.count; i++) {
                    argument_model.get(i).hex_value = sys_manager.float_to_hex(send_value);
                    argument_model.get(i).float_value = parseFloat(value_string);
                }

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
                if (!ch_menu.bind_obj) {
                    target_value = value;
                    send(0);
                } else {
                    if (pressed || hovered) {
                        send(0);
                    }
                }
            }
            onPressedChanged: {
                if (!pressed && root.__business_input_enabled) {
                    send(1);
                }
            }

            style: DialStyle {
                id: dial_style
                tickmarkStepSize: (root.to - root.from)
                Connections {
                    target: theme
                    function updateStyle() {
                        dial_style.updateStyle();
                    }

                    function onColorBt_Changed() {
                        updateStyle();
                    }

                    function onColorBorder_Changed() {
                        updateStyle();
                    }
                }

                Component.onCompleted: {
                    __backgroundHelper.buttonColorUpTop = Qt.binding(function(){
                        var target_color;
                        if (sys_manager.lightness(theme.colorBt_) === 0)
                            target_color = Qt.rgba(0.05, 0.05, 0.05, 1);
                        else
                            target_color = theme.colorBt_;
                        if (sys_manager.lightness(target_color) > 0.5) {
                            return target_color;
                        } else {
                            return Qt.lighter(target_color, 2.5);
                        }
                    })
                    __backgroundHelper.buttonColorUpBottom = Qt.binding(function(){
                        var target_color;
                        if (sys_manager.lightness(theme.colorBt_) === 0)
                            target_color = Qt.rgba(0.05, 0.05, 0.05, 1);
                        else
                            target_color = theme.colorBt_;

                        if (sys_manager.lightness(target_color) > 0.5) {
                            return Qt.darker(target_color, 1.5);
                        } else {
                            return target_color;
                        }
                    })
                    __backgroundHelper.buttonColorDownTop = Qt.binding(function(){
                        return Qt.darker(__backgroundHelper.buttonColorUpBottom, 1.05);
                    })
                    __backgroundHelper.buttonColorDownBottom = Qt.binding(function(){
                        return Qt.darker(__backgroundHelper.buttonColorUpTop, 1.05);
                    })

                    __backgroundHelper.outerArcColorTop = Qt.binding(function(){
                        return theme.colorBorder_
                    })
                    __backgroundHelper.outerArcColorBottom = Qt.binding(function(){
                        return Qt.rgba(
                                    theme.colorBorder_.r,
                                    theme.colorBorder_.g,
                                    theme.colorBorder_.b,
                                    0.29)
                    })
                    __backgroundHelper.innerArcColorTop = Qt.binding(function(){
                        return Qt.darker(theme.colorBorder_, 1.5);
                    })
                    __backgroundHelper.innerArcColorBottom = Qt.binding(function(){
                        var target_color = Qt.lighter(theme.colorBorder_, 1.5);
                        return Qt.rgba(
                                    target_color.r,
                                    target_color.g,
                                    target_color.b,
                                    0.5);
                    })
                    __handleHelper.handleColorTop = Qt.binding(function(){
                        return __backgroundHelper.buttonColorUpBottom;
                    })
                    __handleHelper.handleColorBottom = Qt.binding(function(){
                        return __backgroundHelper.buttonColorUpTop;
                    })
                    __handleHelper.handleRingColorTop = Qt.binding(function(){
                        return __backgroundHelper.innerArcColorTop;
                    })
                    __handleHelper.handleRingColorBottom = Qt.binding(function(){
                        return __backgroundHelper.innerArcColorBottom;
                    })
                }
            }

        }

        MyText {
            id: value_text
            style: Text.Outline
            styleColor: Qt.rgba(
                            theme.colorBt_.r,
                            theme.colorBt_.g,
                            theme.colorBt_.b,
                            0.5
                            )
            visible: value_menu.attr.visible
            //                && (slider_inside.pressed || slider_inside.hovered)
            //            visible: false
            text: (ch_menu.bind_obj?
                       ch_menu.bind_obj.value:
                       slider_inside.value).toFixed(value_menu.attr.decimal)
            color: value_menu.attr.color
            enabled: !sys_manager.lock
            font.family: g_settings.fontFamilyNumber
            font.pixelSize: value_menu.attr.font_size * root.scaleToOrigin
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
            }
            onTextChanged: {
                if (ch_menu.bind_obj)
                    slider_inside.target_value = parseFloat(text);
            }
        }

        MyText {
            id: name_text
            z: 10
            anchors.centerIn: slider_inside
            style: Text.Outline
            styleColor: Qt.rgba(
                            theme.colorBt_.r,
                            theme.colorBt_.g,
                            theme.colorBt_.b,
                            0.5
                            )
            width: slider_inside.width
            editable: true
            enter_edit_mode_by_click: false
            elide: Text.ElideMiddle
            anchors.horizontalCenter: parent.horizontalCenter
            text: name_menu.attr.name
            color: theme.colorText_
            visible: name_menu.attr.visible
            font.bold: true
            font.pixelSize: name_menu.attr.font_size * root.scaleToOrigin
            onText_inputed: name_menu.set_name(text);
        }

    }

    // Rectangle {
    //     color: "transparent"
    //     anchors {
    //         top: slider_inside.bottom
    //         left: slider_inside.left
    //         right: slider_inside.right
    //         bottom: parent.bottom
    //     }
    // }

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
                }
            }

            MyMenuSeparator { }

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
                    float_value: 0
                    hex_value: "00 00 00 00"
                    enabled: true
                    changable: false
                }
                ListElement {
                    name: qsTr("鼠标弹起时发送，当前")
                    float_value: 0
                    hex_value: "00 00 00 00"
                    enabled: false
                    changable: false
                }
            }
        }

        NameMenu {
            id: name_menu
            ch_menu: ch_menu
            cmd_menu: cmd_menu
        }

        ValueMenu {
            id: value_menu
            ch_menu: ch_menu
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
                        text: qsTr("旋钮颜色")
                        parameter: "colorBt"
                        follow: "bgColor"
                    }
                    ListElement {
                        text: qsTr("外环颜色")
                        parameter: "colorBorder"
                        follow: "lineColor"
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
                              + (ch_menu.bind_obj?"":qsTr("（暂无）"))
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

    MyToolTip {
        text: qsTr("鼠标位置数值") + ": " + slider_inside.mouseValue
        visible: slider_inside.hovered || slider_inside.pressed
    }

    function get_widget_ctx() {
        var ctx = {
            "path": path,
            'ctx': {

                '.': {
                    'ctx'       : get_ctx(),
                    'from'      : from     ,
                    'to'        : to       ,
                    'step_size' : step_size,
                },
                'slider_inside': {
                    'target_value': (Math.max(root.from, Math.min(root.to, slider_inside.target_value)))
                },

                'argument_menu': {
                    'ctx': argument_menu.get_ctx()
                },

                'cmd_menu': {
                    'ctx': cmd_menu.get_ctx()
                },
                'ch_menu': {
                    'ctx': ch_menu.get_ctx()
                },
                'value_menu': {
                    'ctx': value_menu.get_ctx()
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
