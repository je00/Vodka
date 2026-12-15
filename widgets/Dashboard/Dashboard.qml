import QtQuick 2.12
import QtQuick.Extras 1.4
import QtQml 2.13
import QtGraphicalEffects 1.14
import QtQuick.Controls 2.12
import QtQuick.Controls.Styles 1.4
import QtQuick.Controls.Material 2.12
import QtQuick.Controls.Material.impl 2.12

import MyModules 1.0
import "../Library/Modules"

ResizableRectangle {
    id: root
    context_menu: menu
    readonly property real real_from_angle: {
        var from_angle = root.from_angle % 360;
        if (from_angle < 0)
            from_angle += 360;
        return from_angle;
    }
    readonly property real real_to_angle: {
        var to_angle = root.to_angle % 360;
        if (to_angle < 0)
            to_angle += 360;
        return to_angle;
    }

    color: "transparent"
    // path属性是每个控件都需要指定的，务必保证它们与你的控件目录名字一致
    property string path:  "Dashboard"

    property Item ref: Loader {
        active: false
        sourceComponent: Component {
            Item {
                // ref_<对象id>：对象id
                property var ref_ch_menu: ch_menu
                property var ref_name_menu: name_menu
                property var ref_value_menu:   value_menu
            }
        }
    }
    property real from_angle: -145
    property real to_angle: 145
    property int tick_count: 10
    property real from: -1
    property real to: 1
    property real danger_ratio: 0.9
    property bool danger_on: true
    property bool danger_reverse: false
    property int decimal: 1
    property real font_scale: 1
    property real label_inset: 0.25
    property bool __ratio_cancel_pulse: false
    property int __ratio_cancel_generation: 0
    readonly property bool __ratio_drag_enabled:
        root.__business_input_enabled && !__ratio_cancel_pulse
    readonly property real scaleToOrigin: (Math.min(gauge.width, gauge.height)/(g_settings.applyHScale(250)))
    readonly property real danger: parseFloat((root.from + (root.to - root.from)*danger_ratio).toFixed(fix_decimal))
    readonly property int fix_decimal: Math.max(6, decimal)
    readonly property real minTickRatioStep: 1.0/(root.tick_count*5);
    //    border.width: g_settings.applyHScale(1)

    business_cancel_handler: function() {
        root.cancel_ratio_interaction();
    }

    function cancel_ratio_interaction() {
        var generation = ++__ratio_cancel_generation;
        // 实际拖柄退出可见树，立即释放 grab；状态清空后迟到 move/release 为空操作。
        __ratio_cancel_pulse = true;
        ratio_rect_mouse.status = null;
        Qt.callLater(function() {
            if (generation === root.__ratio_cancel_generation)
                root.__ratio_cancel_pulse = false;
        });
    }

    onDanger_onChanged: {
        if (!danger_on)
            cancel_ratio_interaction();
    }

    border.width: (((!hovered
                     &&!main_mouse.containsMouse))?
                       0:g_settings.applyHScale(1))

    width: g_settings.applyHScale(250)
    height: g_settings.applyHScale(250)
    //    radius: width/2
    Item {
        id: theme
        property bool hideBorder: false
        property color bgColor: "white"
        property bool bgColorFollow: true
        property real bgOpacity: 1
        property bool bgShadow: true
        property var ctx
        function get_ctx() {
            var ctx = {
                '.': {
                    "hideBorder"         : hideBorder        ,
                    "bgColor"            : ""+bgColor        ,
                    "bgColorFollow"      : ""+bgColorFollow  ,
                    "bgOpacity"          : bgOpacity         ,
                    "bgShadow"          : bgShadow         ,
                }
            }

            return ctx;
        }
        function apply_ctx(ctx) {
            if (ctx)
                __set_ctx__(theme, ctx);
        }

        onCtxChanged: {
            if (ctx) {
                apply_ctx(ctx);
                ctx = undefined;
            }
        }
    }

    Rectangle {
        id: bg_rect
        anchors.centerIn: parent
        width: Math.min(root.width, root.height) * 0.95
        height: width
        border.width: {
            if (theme.bgShadow && root.changing_geo)
                return g_settings.applyHScale(1)
            else
                return theme.hideBorder?0:g_settings.applyHScale(1)
        }
        border.color: danger_ratio_rect.visible?danger_ratio_rect.color:appTheme.lineColor
        color: theme.bgColorFollow?appTheme.bgColor:theme.bgColor
        opacity: theme.bgOpacity
        radius: width/2
        layer.enabled: theme.bgShadow && !root.changing_geo
        layer.effect: MyDropShadow {
            color: danger_ratio_rect.visible?danger_ratio_rect.color:appTheme.lineColor
        }
    }

    Item {
        id: gauge_actual_border
        z: (ratio_rect_mouse.pressed || ratio_rect_mouse.containsMouse)?100:0
        height: Math.min(gauge.width, gauge.height)
        width: height
        anchors.centerIn: gauge

        MyText {
            id: ratio_text
//            rotation: -danger_ratio_item.rotation
            z: 20
            visible: ratio_rect_mouse.containsMouse || ratio_rect_mouse.pressed
            font.pixelSize: g_settings.fontPixelSizeSmall
                            * root.scaleToOrigin
                            * root.font_scale
            font.family: g_settings.fontFamilyAxis
            anchors.centerIn: parent
            text: "" + root.danger
            color: appTheme.badColor
            Rectangle {
                z: -1
                anchors.fill: parent
                color: bg_rect.color
                opacity: 0.5
                radius: height/2
            }
        }

        Item {
            id: danger_ratio_item
//            opacity: 0.7
            rotation: root.from_angle + danger_ratio*(root.to_angle - root.from_angle)
            height: parent.height
            width: g_settings.applyVScale(2) * root.scaleToOrigin
            anchors.centerIn: parent
            Rectangle {
                id: danger_ratio_rect
                visible: root.danger_on
                height: parent.height/4
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                }
                color: {
                    if (gauge.value >= root.danger)
                        return appTheme.badColor
                    else
                        return appTheme.lineColor
                }
                layer.effect: MyDropShadow{}
                layer.enabled: !root.changing_geo
            }

            MyRipple {
                anchors.centerIn: base_handle
                width: base_handle.width * 1.5
                height: width
                pressed: ratio_rect_mouse.pressed
                active: ratio_rect_mouse.pressed || ratio_rect_mouse.containsMouse
            }

            Rectangle {
                id: base_handle
                visible: ratio_rect_mouse.containsMouse || ratio_rect_mouse.pressed
                anchors.top: danger_ratio_rect.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                width: g_settings.applyHScale(12) * root.scaleToOrigin
                height: width
                radius: width/2
                color: (ratio_rect_mouse.pressed || ratio_rect_mouse.containsMouse)?
                           value_menu.attr.color:appTheme.lineColor
                scale: ratio_rect_mouse.pressed ? 0.9 : 1
                Behavior on scale {
                    NumberAnimation {
                        duration: 100
                    }
                }
                layer.enabled: !root.changing_geo && !(ratio_rect_mouse.pressed || ratio_rect_mouse.containsMouse)
                layer.effect: MyDropShadow {}
            }


            MyMouseArea {
                id: ratio_rect_mouse
                visible: root.danger_on && !root.__ratio_cancel_pulse
                enabled: root.danger_on && root.__ratio_drag_enabled
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton
                property var status
                anchors.horizontalCenter: danger_ratio_rect.horizontalCenter
                width: base_handle.width

                y: danger_ratio_rect.y
                height: danger_ratio_rect.height + base_handle.height

                states: [
                    State {
                        when: ratio_rect_mouse.pressed
                        PropertyChanges {
                            explicit: true
                            target: ratio_rect_mouse
                            y: y
                        }
                    }
                ]
                onPressed: {
                    if (!root.danger_on || !root.__ratio_drag_enabled) {
                        mouse.accepted = false;
                        status = null;
                        return;
                    }
                    status = {
                        mouseY: mouseY,
                        ratio: root.danger_ratio
                    }
                }

                onPositionChanged: {
                    if (!root.danger_on || !root.__ratio_drag_enabled
                            || !pressed || !status)
                        return;
                    var mouse_point = mapToItem(gauge_actual_border, mouseX, mouseY);
                    var center_point = [ gauge_actual_border.width/2, gauge_actual_border.height/2 ]

                    var mouse_vector = [ mouse_point.x - center_point[0], center_point[1] - mouse_point.y ]

                    var len_mouse_vector = Math.sqrt(Math.pow(mouse_point.x - center_point[0], 2)
                                                     + Math.pow(center_point[1] - mouse_point.y, 2))


                    var cos_angle = mouse_vector[0]/len_mouse_vector;
                    var angle = 180*Math.acos(cos_angle)/Math.PI;

                    if (center_point[1] < mouse_point.y) {
                        angle = 360 - angle;
                    }

                    angle = 180 - Math.abs((angle + 90) %360)

                    var target_danger_ratio = (angle - root.from_angle)/(root.to_angle - root.from_angle);
                    fix_danger(target_danger_ratio);
                }
                onReleased: status = null
                onCanceled: status = null
            }
        }
    }


    CircularGauge {
        id: gauge
        property real ratio: {
            var tmp_ratio = Math.max(-Math.cos(Math.PI/180*root.real_from_angle),
                                     -Math.cos(Math.PI/180*root.real_to_angle))
            if (root.from_angle < -180)
                tmp_ratio = 1;
            if (root.to_angle > 180)
                tmp_ratio = 1;

            return (1 + tmp_ratio)/2;
        }

        anchors {
            verticalCenter: parent.verticalCenter
            horizontalCenter: parent.horizontalCenter
        }
        width: Math.min(root.width, root.height) *0.9
        height: width

        minimumValue : root.from
        maximumValue : root.to
        stepSize : 0
        tickmarksVisible :true
        value: ch_menu.bind_obj?
                   ch_menu.bind_obj.value:
                   0
        Behavior on value {
            enabled: !sys_manager.connected
            NumberAnimation {
                duration: 200
            }
        }
        style: CircularGaugeStyle {
            id: circular_gauge_style
            labelStepSize: (gauge.maximumValue - gauge.minimumValue)/root.tick_count
            tickmarkStepSize : (gauge.maximumValue-gauge.minimumValue)/root.tick_count
            minimumValueAngle: root.from_angle
            maximumValueAngle: root.to_angle
            labelInset: outerRadius * label_inset

            tickmarkLabel: Label {
                visible: {
                    if (styleData.index !== 0)
                        return true;
                    else {
                        var from_angle = root.from_angle % 360;
                        var to_angle = root.to_angle % 360;
                        if (from_angle < 0)
                            from_angle += 360;
                        if (to_angle < 0)
                            to_angle += 360;
                        return (from_angle !== to_angle);
                    }
                }

                text: "" + styleData.value.toFixed(root.decimal)
                font.pixelSize: g_settings.fontPixelSizeSmall
                                * root.scaleToOrigin
                                * root.font_scale

                font.family: g_settings.fontFamilyAxis
                color: {
                    if (!root.danger_on)
                        return appTheme.fontColor;

                    if (root.danger_reverse) {
                        return (styleData.value.toFixed(root.fix_decimal) <= root.danger)?
                                    appTheme.badColor:
                                    appTheme.fontColor
                    } else {
                        return (styleData.value.toFixed(root.fix_decimal) >= root.danger)?
                                    appTheme.badColor:
                                    appTheme.fontColor
                    }
                }
            }

            tickmark: Rectangle {
                               radius: implicitWidth/2
                antialiasing: true
                implicitWidth: outerRadius * 0.025
                implicitHeight: outerRadius * 0.09
                color: {
                    if (!root.danger_on)
                        return appTheme.fontColor;

                    if (root.danger_reverse) {

                        return (styleData.value.toFixed(root.fix_decimal) <= root.danger)?
                                    appTheme.badColor:
                                    appTheme.fontColor
                    } else {
                        return (styleData.value.toFixed(root.fix_decimal) >= root.danger)?
                                    appTheme.badColor:
                                    appTheme.fontColor
                    }
                }
                layer.enabled: !root.changing_geo
                layer.effect: MyDropShadow {
                }

            }
            minorTickmark: Rectangle {
                id: minorTickmarkRect
                radius: implicitWidth/2
                antialiasing: true
                implicitWidth: outerRadius * 0.025
                implicitHeight: outerRadius * 0.05
                color: {
                    if (!root.danger_on)
                        return appTheme.fontColorTips;

                    if (root.danger_reverse) {
                        (styleData.value.toFixed(root.fix_decimal) <= root.danger)?
                                    appTheme.badColor:
                                    appTheme.fontColorTips
                    } else {
                        (styleData.value.toFixed(root.fix_decimal) >= root.danger)?
                                    appTheme.badColor:
                                    appTheme.fontColorTips
                    }
                }
                layer.enabled: !root.changing_geo
                layer.effect: MyDropShadow {
                }
            }
            needle: Item {
                implicitWidth: outerRadius * 0.025
                implicitHeight: 1 * outerRadius

                Image {
                    id: img
                    visible: false
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                    }
                    height: parent.height*3/5
                    // fillMode: Image.PreserveAspectFit
                    source: "./images/tickmark.svg"
                }
                ColorOverlay {
                    antialiasing: false
                    smooth: false
                    x: img.x
                    y: img.y
                    width: img.width
                    height: img.height
                    //                    parent: root
                    source: img
                    color: value_menu.attr.color
                }
                layer.enabled: !root.changing_geo
                layer.effect: MyDropShadow {
                }
            }

            foreground: Item {
                visible: false
                Rectangle {
                    width: outerRadius * 0.2
                    height: width
                    radius: width / 2
                    color: appTheme.lineColor
                    anchors.centerIn: parent
                    layer.effect: MyDropShadow {

                    }
                    layer.enabled: !root.changing_geo
                }
            }
        }
    }

    MyText {
        id: value_text
        style: Text.Outline
        styleColor: Qt.rgba(
                        bg_rect.color.r,
                        bg_rect.color.g,
                        bg_rect.color.b,
                        0.5
                        )
        z: 10
        Rectangle {
            z: -1
            border.width: g_settings.applyHScale(1)
            border.color: appTheme.lineColor

            anchors.fill: parent
            color: bg_rect.color
            // opacity: 0.5
            radius: height*1/4
        }
        anchors.centerIn: gauge_actual_border

        text: ch_menu.bind_obj?
                  ch_menu.bind_obj.value.toFixed(value_menu.attr.decimal):
                  "0"
        visible: value_menu.attr.visible && !ratio_text.visible
        font.family: g_settings.fontFamilyNumber
        font.pixelSize: value_menu.attr.font_size * root.scale
        color: value_menu.attr.color
    }


    MyText {
        id: name_text
        editable: name_menu.attr.editable
        tips_text: name_menu.attr.tips_text
        anchors {
            top: value_text.bottom
            topMargin: root.height*0.025
            horizontalCenter: parent.horizontalCenter
        }
        text: name_menu.attr.name
        visible: name_menu.attr.visible
        font.bold: true
        font.pixelSize: name_menu.attr.font_size* root.scaleToOrigin
        font.underline: mouse.containsMouse
        color: name_menu.attr.color
        onText_inputed: name_menu.set_name(text);
    }

    Connections {
        // root.mouse：ResizableRectangle开放出来的MouseArea对象
        target: root.mouse
        function onClicked(mouse) {
            if (mouse.button === Qt.RightButton) {
                root.open_context_menu(menu, mouse.x, mouse.y);
            }
        }
    }
    MyIconMenu {
        id: menu
        DeleteMenuItem {
            target: root
        }

        ScreenshotMenuItem {
            target: root
        }

        FillParentMenu {
            target: root
        }

        MyMenuSeparator {

        }

        SettingsMenu {
            MyMenuItem {
                text_center: true
                text: qsTr("重置")
                onTriggered: {
                    root.from_angle = -145;
                    root.to_angle = 145;
                    root.tick_count = 10;
                    root.from = -1;
                    root.to = 1;
                    root.danger_ratio = 0.9;
                    root.danger_on = true;
                    root.danger_reverse = false;
                    root.decimal = 1;
                    root.font_scale = 0.9;
                    root.label_inset = 0.2;

                }
            }

            MyMenuSeparator { }

            MyMenuItem {
                text_center: true
                text: qsTr("刻度数量") + ":"
                plus_minus_on: true
                value_text: "" + root.tick_count
                value_editable: true
                onPlus_triggered: {
                    root.tick_count = root.tick_count + 1;
                }
                onMinus_triggered: {
                    root.tick_count = Math.max(0, root.tick_count - 1);
                }
                onValue_inputed: {
                    var value = parseInt(text);
                    if (!value)
                        value = 0;
                    root.tick_count = Math.max(0, value);
                }
            }
            MyMenuItem {
                text_center: true
                text: qsTr("最小值") + ":"
                plus_minus_on: true
                value_text: "" + root.from
                value_editable: true
                onPlus_triggered: {
                    root.from = root.from + 1;
                }
                onMinus_triggered: {
                    root.from = root.from - 1;
                }
                onValue_inputed: {
                    var value = parseFloat(text);
                    if (!value)
                        value = 0;
                    root.from = value;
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
                    root.to = root.to - 1;
                }
                onValue_inputed: {
                    var value = parseFloat(text);
                    if (!value)
                        value = 0;
                    root.to = value;
                }
            }

            MyMenuItem {
                text_center: true
                text: qsTr("最小角度") + ":"
                plus_minus_on: true
                value_text: "" + root.from_angle
                value_editable: true
                onPlus_triggered: {
                    root.from_angle = root.from_angle + 1;
                }
                onMinus_triggered: {
                    root.from_angle = root.from_angle - 1;
                }
                onValue_inputed: {
                    var value = parseFloat(text);
                    if (!value)
                        value = 0;
                    root.from_angle = value;
                }
            }

            MyMenuItem {
                text_center: true
                text: qsTr("最大角度") + ":"
                plus_minus_on: true
                value_text: "" + root.to_angle
                value_editable: true
                onPlus_triggered: {
                    root.to_angle = root.to_angle + 1;
                }
                onMinus_triggered: {
                    root.to_angle = root.to_angle - 1;
                }
                onValue_inputed: {
                    var value = parseFloat(text);
                    if (!value)
                        value = 0;
                    root.to_angle = value;
                }
            }

            MyMenuSeparator {
                margins: g_settings.applyHScale(10)
            }
            MyMenu {
                text_center: true
                title: qsTr("警告线")
                MyMenuItem {
                    text_center: true
                    text: qsTr("相对位置") + ":"
                    plus_minus_on: true
                    value_text: "" + root.danger_ratio
                    value_editable: true
                    onPlus_triggered: {
                        fix_danger(root.danger_ratio + root.minTickRatioStep);
                    }
                    onMinus_triggered: {
                        fix_danger(root.danger_ratio - root.minTickRatioStep);
                    }
                    onValue_inputed: {
                        var value = parseFloat(text);
                        if (isNaN(value))
                            value = 0;
                        fix_danger(value);
                    }
                }

                MyMenuItem {
                    text_center: true
                    text: qsTr("对应数值") + ":"
                    plus_minus_on: true
                    value_text: "" + root.danger
                    value_editable: true
                    onPlus_triggered: {
                        var step = (root.to - root.from)/50;
                        var tmp_value = (root.danger + step);
                        var tmp_ratio = (tmp_value - root.from) / (root.to - root.from);
                        fix_danger(tmp_ratio, true)
                    }
                    onMinus_triggered: {
                        var step = (root.to - root.from)/50;
                        var tmp_value = (root.danger - step);
                        var tmp_ratio = (tmp_value - root.from) / (root.to - root.from);

                        fix_danger(tmp_ratio, true)
                    }
                    onValue_inputed: {
                        var value = parseFloat(text);
                        if (isNaN(value))
                            value = root.from;
                        var tmp_value = value;
                        var tmp_ratio = (tmp_value - root.from) / (root.to - root.from);
                        fix_danger(tmp_ratio, false)
                    }
                }
            }

            MyMenuItem {
                text_center: true
                text: qsTr("开启警告")
                checked: root.danger_on
                onTriggered: {
                    root.danger_on = !root.danger_on;
                }
            }

            MyMenuItem {
                text_center: true
                text: qsTr("警告反向")
                checked: root.danger_reverse
                onTriggered: {
                    root.danger_reverse = !root.danger_reverse;
                }
            }

            MyMenuSeparator {
                margins: g_settings.applyHScale(10)
            }

            MyMenuItem {
                text_center: true
                text: qsTr("刻度小数位数") + ":"
                plus_minus_on: true
                value_text: "" + root.decimal
                value_editable: true
                onPlus_triggered: {
                    root.decimal = root.decimal + 1;
                }
                onMinus_triggered: {
                    root.decimal = Math.max(0,
                                            root.decimal - 1);
                }
                onValue_inputed: {
                    var value = parseInt(text);
                    if (isNaN(value) || value < 0)
                        value = 0;
                    root.decimal = value;
                }
            }
            MyMenuItem {
                text_center: true
                text: qsTr("刻度数字缩放") + ":"
                plus_minus_on: true
                value_text: "" + root.font_scale
                value_editable: true
                onPlus_triggered: {
                    root.font_scale = (root.font_scale + 0.01).toFixed(2);
                }
                onMinus_triggered: {
                    root.font_scale = Math.max(0.1,
                                               root.font_scale - 0.01).toFixed(2);
                }
                onValue_inputed: {
                    var value = parseFloat(text);
                    if (isNaN(value) || value <= 0)
                        value = 0.1;
                    root.font_scale = value;
                }
            }
            MyMenuItem {
                text_center: true
                text: qsTr("刻度数字位置") + ":"
                plus_minus_on: true
                value_text: "" + root.label_inset
                value_editable: true
                onPlus_triggered: {
                    root.label_inset = (root.label_inset + 0.01).toFixed(2);
                }
                onMinus_triggered: {
                    root.label_inset = (root.label_inset - 0.01).toFixed(2);
                }
                onValue_inputed: {
                    var value = parseFloat(text).toFixed(2);
                    if (!value)
                        value = 0;
                    root.label_inset = value;
                }
            }
        }

        MyMenuSeparator {

        }

        ChMenu {
            id: ch_menu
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
        NameMenu {
            id: name_menu
            ch_menu: ch_menu
        }
        ValueMenu {
            id: value_menu
            ch_menu: ch_menu
        }

        ThemeMenu {
            id: theme_menu

            MyMenu {
                title: qsTr("背景颜色")
                MyMenuItem {
                    color_mark_on: true
                    indicator_color: appTheme.bgColor
                    text: qsTr("跟随") + g_settings.colorName["bgColor"]
                    checked: theme.bgColorFollow
                    onTriggered: {
                        theme.bgColorFollow = true;
                    }
                }
                MyColorMenuItem {
                    checked: !theme.bgColorFollow
                    text: qsTr("自定义颜色...")
                    target_obj: theme
                    target_name: "bgColor"
                    onTriggered: {
                        theme.bgColorFollow = false;
                    }
                }
            }

            MyMenuItem {
                text: qsTr("背景不透明度：")
                value_text: theme.bgOpacity.toFixed(2)
                plus_minus_on: true
                value_editable: true
                onPlus_triggered: {
                    theme.bgOpacity =
                            Math.min(1, theme.bgOpacity + 0.1).toFixed(2);
                }
                onMinus_triggered: {
                    theme.bgOpacity =
                            Math.max(0, theme.bgOpacity - 0.1).toFixed(2);
                }
                onValue_inputed: {
                    var tmp = parseFloat(text);
                    tmp = Math.max(0, tmp);
                    tmp = Math.min(1, tmp);
                    theme.bgOpacity = tmp.toFixed(2);
                }
            }
            MyMenuItem {
                text: qsTr("背景外框")
                checked: !theme.hideBorder
                onTriggered: {
                    theme.hideBorder =
                            !theme.hideBorder;
                }
            }

            MyMenuItem {
                text: qsTr("背景阴影")
                checked: theme.bgShadow
                onTriggered: {
                    theme.bgShadow =
                            !theme.bgShadow;
                }
            }

        }
    }

    function fix_danger(target_danger_ratio, stick_to_mark=true) {
        var target_danger = parseFloat((root.from + (root.to - root.from) * target_danger_ratio).toFixed(Math.max(6,root.decimal)));
        target_danger_ratio = (target_danger - root.from)/(root.to - root.from)
        target_danger_ratio = Math.min(1, Math.max(0, target_danger_ratio));
        if (stick_to_mark) {
            var count = Math.round(target_danger_ratio/root.minTickRatioStep)
            target_danger_ratio = root.minTickRatioStep * count;
        }

        root.danger_ratio = target_danger_ratio.toFixed(6);
    }

    //数据保存恢复
    function get_widget_ctx() {
        var ctx = {
            'path': path,
            'ctx': {
                '.': {
                    'ctx': get_ctx()   ,
                    'from_angle'    : from_angle    ,
                    'to_angle'      : to_angle      ,
                    'tick_count'    : tick_count    ,
                    'from'          : from          ,
                    'to'            : to            ,
                    'danger_ratio'  : danger_ratio  ,
                    'danger_on'     : danger_on     ,
                    'danger_reverse': danger_reverse,
                    'decimal'       : decimal       ,
                    'font_scale'    : font_scale    ,
                    'label_inset'   : label_inset   ,
                },
                'ch_menu': {
                    'ctx': ch_menu.get_ctx()
                },
                'name_menu': {
                    'ctx': name_menu.get_ctx()
                },
                'value_menu': {
                    'ctx': value_menu.get_ctx()
                },
                'theme': {
                    'ctx': theme.get_ctx()
                },
            }
        }

        return ctx;
    }

    function set_widget_ctx(ctx) {
        __set_ctx__(root, ctx.ctx, ref);
    }
}
