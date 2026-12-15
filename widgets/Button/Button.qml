import QtQuick 2.12;
import QtQuick.Controls 2.12
import QtQml 2.13
import QtGraphicalEffects 1.0
import MyModules 1.0

ResizableRectangle {
    id: root
    context_menu: menu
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
    property string path:  "Button"
    property bool __business_cancel_gate: false
    property bool __business_armed: false
    business_cancel_handler: function() {
        root.__cancel_pending_business();
    }

    function __business_action_allowed() {
        return root.__business_input_enabled
                && !root.__business_cancel_gate;
    }

    function __cancel_pending_business() {
        // 先撤销本次按压资格，再短暂禁用 MouseArea 令其立即释放抓取。
        // 下一事件循环只恢复取消门；布局态仍由业务输入许可继续禁用。
        root.__business_armed = false;
        root.__business_cancel_gate = true;
        Qt.callLater(function() {
            root.__business_cancel_gate = false;
        });
    }

    full_parent_enabled: true
    width: g_settings.applyHScale(80)
    height: g_settings.applyVScale(45)
    readonly property real scaleToOrigin: Math.min(width/g_settings.applyHScale(80), height/g_settings.applyVScale(45))
    // 根外框只承担移动/缩放：悬浮时显示 1px 边界提示（同 SegmentedButton；本体已沉入不遮根框）
    border {
        color: appTheme.lineColor
        width: hovered?g_settings.applyHScale(1):0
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

    // 本体沉入根内 4px（同 SegmentedButton 的外/内框间距）：根=移动/缩放功能壳，
    // 本体自带边框即控件视觉外框
    Rectangle {
        scale: bt_mouse.pressed?0.95:1
        border.color: theme.colorBorder_
        border.width: theme.borderWidth
        opacity: bt_mouse.pressed?0.9:1
        anchors.fill: parent
        anchors.margins: g_settings.applyHScale(4)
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
        visible: !root.__business_cancel_gate
        enabled: !bound_bt_name.editing
                 && root.__business_action_allowed()
        anchors {
            fill: parent
            margins: g_settings.applyHScale(12)
        }
        hoverEnabled: !bound_bt_name.editing
//        propagateComposedEvents: true
        property real __drag_x0: 0
        property real __drag_y0: 0
        property bool __drag_hinted: false
        onPressed: {
            __drag_x0 = mouse.x;
            __drag_y0 = mouse.y;
            __drag_hinted = false;
            root.__business_armed =
                    root.__business_action_allowed();
            if (root.__business_armed)
                send_command(0);
        }
        onPositionChanged: {
            if (!pressed || __drag_hinted)
                return;
            if ((Math.abs(mouse.x - __drag_x0) + Math.abs(mouse.y - __drag_y0))
                    >= g_settings.applyHScale(24)) {
                __drag_hinted = true;
                root.notify_run_drag_attempt("widget");
            }
        }
        onReleased: {
            __drag_hinted = false;
            var commit = root.__business_armed
                    && root.__business_action_allowed();
            root.__business_armed = false;
            if (commit)
                send_command(1);
        }
        onCanceled: {
            __drag_hinted = false;
            root.__business_armed = false;
        }
        onDoubleClicked: {}
        function send_command(argment_index) {
            // 发送前二次检查，防止模式切换与 release 回调处于同一事件批次。
            if (!root.__business_action_allowed())
                return;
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
