import QtQuick 2.12;
import QtQuick.Controls 2.12
import QtQml 2.13
import QtGraphicalEffects 1.0
import MyModules 1.0

ResizableRectangle {
    id: root
    color: "transparent"
    property Item ref: Loader {
        active: false
        sourceComponent: Component {
            Item {
                property var ref_argument_menu:  argument_menu
                property var ref_cmd_menu:       cmd_menu
                property var ref_name_menu:      name_menu
                property var ref_theme:          theme
            }
        }
    }
    property string path:  "bound_bt"

    full_parent_enabled: true
    width: g_settings.applyHScale(80)
    height: g_settings.applyVScale(45)
    readonly property real scaleToOrigin: Math.min(width/g_settings.applyHScale(80), height/g_settings.applyVScale(45))
    border.width: 0


    Connections {
        target: mouse
        function onClicked(mouse) {
            if (mouse.button === Qt.RightButton)
                menu.popup();
        }
    }

    Item {
        id: theme
        property bool color1Follow: true
        property bool color2Follow: true
        property bool colorBorderFollow: true

        property color color1: appTheme.bgColor
        property color color2: appTheme.mainColor
        property color colorBorder: appTheme.lineColor
        property real borderWidth: g_settings.applyHScale(1)
        property bool bgShadow: true

        property color color1_: color1Follow?appTheme.bgColor:color1
        property color color2_: color2Follow?appTheme.mainColor:color2
        property color colorBorder_: colorBorderFollow?appTheme.lineColor:colorBorder

        property var ctx
        function get_ctx() {
            var ctx = {
                '.': {
                    'color1'             : ""+color1         ,
                    'color2'             : ""+color2         ,
                    'colorBorder'        : ""+colorBorder    ,
                    'color1Follow'       : color1Follow      ,
                    'color2Follow'       : color2Follow      ,
                    'colorBorderFollow'  : colorBorderFollow ,
                    'borderWidth'        : borderWidth       ,
                    'bgShadow'           : bgShadow          ,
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
            color1Follow = true;
            color2Follow = true;
            colorBorderFollow = true;
            borderWidth = g_settings.applyHScale(1)
            bgShadow = true;
        }

        onCtxChanged: {
            if (ctx) {
                apply_ctx(ctx);
                ctx = undefined;
            }
        }
    }

    Rectangle {
        scale: bt_mouse.pressed?0.95:1
        border.color: theme.colorBorder_
        border.width: theme.borderWidth
        opacity: bt_mouse.pressed?0.9:1
        anchors.fill: parent
        anchors.margins: border.width
        color: ((bt_mouse.pressed||bt_mouse.containsMouse)?
                    theme.color2_:
                    theme.color1_)
        radius: g_settings.applyHScale(10)
        layer.enabled: theme.bgShadow && !root.changing_geo
        layer.effect: MyDropShadow {}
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
    MyMouseArea {
        id: bt_mouse
        cursorShape: Qt.PointingHandCursor
        enabled: !bound_bt_name.editing
        anchors {
            fill: parent
            margins: g_settings.applyHScale(12)
        }
        hoverEnabled: !bound_bt_name.editing
//        propagateComposedEvents: true
        onPressed: send_command(0)
        onReleased: send_command(1)
        onDoubleClicked: {}
        function send_command(argment_index) {
            var press_argument = argument_model.get(argment_index);
            sys_manager.send_command(name_menu.attr.name,
                                     cmd_menu.bind_obj,
                                     press_argument,
                                     argument_menu.hex_on
                                     );
        }
    }

    MyText {
        id: bound_bt_name
        scale: {
            if (bt_mouse.pressed)
                0.8
            else if (bt_mouse.containsMouse)
                0.9
            else
                1
        }
        width: root.width
        editable: true
        enter_edit_mode_by_click: false
        elide: Text.ElideMiddle
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter
        text: name_menu.attr.name
        color: bt_mouse.containsMouse?
                   theme.color1_:
                   theme.color2_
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

        NameMenu {
            id: name_menu
            cmd_menu: cmd_menu
            support_color: false
        }
        CmdMenu {
            id: cmd_menu
            title: qsTr("绑定命令")
            onBind_objChanged: {
                if (bind_obj) {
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
                    name: qsTr("按下")
                    float_value: 1
                    hex_value: "00 00 80 3f"
                    enabled: true
                    changable: true
                }
                ListElement {
                    name: qsTr("抬起")
                    float_value: 0
                    hex_value: "00 00 00 00"
                    enabled: true
                    changable: true
                }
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
                    theme.bgShadow =
                            !theme.bgShadow;
                }
            }

            MyMenuSeparator {

            }
            Instantiator {
                model: ListModel {
                    ListElement {
                        text: qsTr("颜色1")
                        parameter: "color1"
                        follow: "bgColor"
                    }
                    ListElement {
                        text: qsTr("颜色2")
                        parameter: "color2"
                        follow: "mainColor"
                    }
                    ListElement {
                        text: qsTr("边框")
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
                    MyMenuItem {
                        text: qsTr("自定义")
                        text_center: true
                        color_mark_on: true
                        //                    selected: sys_manager.color_dialog.target_obj === this
                        selected: (sys_manager.color_dialog.parameter ===
                                   model.parameter)
                        indicator_color: color_.length>0?
                                             color_:appTheme.lineColor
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



    function onBind() {
    }

    function onUnbind() {
    }

    function get_widget_ctx() {
        var ctx = {
            'path': path,
            'ctx': {
                '.': {  'ctx':  get_ctx()   },
                "argument_menu" : {  'ctx': argument_menu.get_ctx()  },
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
