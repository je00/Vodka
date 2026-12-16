// =============================================================================
// 自定义控件开发接口速查 —— 本文件既是说明，也是可直接复制的最小模板。
// 一个控件 = 一个继承 ResizableRectangle 的 .qml；目录名、文件名、path 三者一致。
// 下列是控件能用到的全部接口，按用途分组；无需 import，全局对象已自动注入。
//
// ■ 控件骨架（必备）
//   property string path             目录名，主程序靠它定位控件
//   get_widget_ctx() / set_widget_ctx(ctx)
//                                    导出/还原本控件全部配置(JSON)，做保存与恢复
//   property Item ref                把内部菜单 id 以 ref_<id> 暴露，供配置还原定位
//   ResizableRectangle 基类          可拖拽改尺寸；常用 width/height/minimumWidth/
//                                    minimumHeight/color/border/radius
//   root.mouse                       基类开放的 MouseArea（如右键弹出菜单）
//   business_cancel_handler          Esc / 页锁定 / 销毁时基类回调，撤销进行中的业务手势
//   body_drag_enabled                纯展示控件置 true，可直接拖本体移动
//   notify_business_interaction()    控件自己接管滚轮时调用，让基类清掉单选框
//
// ■ 注入的全局对象
//   g_settings                       DPI/字体缩放：applyHScale(px)/applyVScale(px)
//                                    把设计像素换算到当前屏幕；fontPixelSizeBig/Normal、
//                                    fontFamilyNumber、colorName[key]
//   appTheme                         当前主题色，随主题切换：mainColor/fontColor/
//                                    bgColor/lineColor/goodColor… 通道色模型 lineColors
//   sys_manager                      运行环境总线，见下方“发送 / 通道”
//
// ■ 通道  —— 在 MyMenu 内放 ChMenu { id: ch_menu }
//   ch_menu.index                    绑定第几个通道(序号)，可直接读写
//   ch_menu.bind_obj                 当前通道对象，未绑定为 null
//     读  .index .name .color .value .scale .yoffset .xoffset .decimal .is_draw
//     写  .set_name(v) .set_color(v) .set_scale(v) .set_yoffset(v)
//         .set_xoffset(v) .set_decimal(v) .set_is_draw(v)
//                                    写入即同步到数据设置面板与 datahub
//
// ■ 命令  —— 在 MyMenu 内放 CmdMenu { id: cmd_menu }
//   cmd_menu.bind_cmd_index          读写：绑定的命令下标路径，顶层 [0]、群组内 [1,2]
//     具名封装 set_bind_cmd_index(p) / get_bind_cmd_index() / clear_bind() / is_bound()
//   cmd_menu.bind_obj_sending        只读：绑定的命令是否正在(循环)发送中
//   cmd_menu.exclusion               读写：是否单选绑定，默认 true
//   cmd_menu.bind_obj                当前命令对象，未绑定为 null
//     读  .name .hex_on .cmd_hex .loop_on .loop_ms .loop_count .is_group
//         .index .cmd_index .intro_on .intro
//     写  .set(key, value)           key 取上面任一字段名，如 .set("loop_count", 5)
//
// ■ 命令参数 —— 在 MyMenu 内放 ArgumentMenu { id: argument_menu; cmd_obj: cmd_menu.bind_obj }
//   argument_menu.argument_count() / argument_at(i)
//   argument_menu.set_argument_name(i,v) / set_float_value(i,v) / set_hex_value(i,v)
//                 / set_enabled(i,v) / set_hex_on(v)
//                                    写入与右键菜单改参数同源，发送时即时生效
//
// ■ 发送（内部自动判断是否已连接）
//   sys_manager.send_command(path, cmd_menu.bind_obj, argItem, hex_on)
//                                    argItem = 参数 model.get(i)，含 name/float_value/
//                                    hex_value/enabled
//   sys_manager.send_string(text, arg) / send_hex(hexStr, arg)
//   sys_manager.connected            是否已连接
//
// ■ 其它常用
//   MyMenu 内 DeleteMenuItem { target: root }    删除本控件的菜单项
// =============================================================================
import QtQuick 2.12;
import MyModules 1.0

ResizableRectangle {
    id: root
    context_menu: menu

    // path属性是每个控件都需要指定的，务必保证它们与你的控件目录名字一致
    property string path:  "Example"
    property bool __business_cancel_gate: false
    property bool __business_armed: false
    business_cancel_handler: function() {
        root.__cancel_pending_business();
    }

    function __business_action_allowed() {
        return !root.__business_cancel_gate;
    }

    function __cancel_pending_business() {
        // 取消不会合成“抬起”；临时禁用一拍只用于主动释放当前抓取。
        root.__business_armed = false;
        root.__business_cancel_gate = true;
        Qt.callLater(function() {
            root.__business_cancel_gate = false;
        });
    }

    property Item ref: Loader {
        active: false
        sourceComponent: Component {
            Item {
                // ref_<对象id>：对象id
                property var ref_ch_menu: ch_menu
                property var ref_cmd_menu: cmd_menu
                property var ref_argument_menu: argument_menu
            }
        }
    }

    // 根只承担移动/缩放；可见本体沉入根内 4px，本体即业务命中区
    color: "transparent"

    // 控件宽、高均为100像素
    width: g_settings.applyHScale(100)
    height: g_settings.applyVScale(100)

    // ResizableRectangle是可用鼠标改变尺寸的
    // 这里界定它们的最小宽、高均为100像素
    minimumWidth: g_settings.applyHScale(100)
    minimumHeight: g_settings.applyVScale(100)

    MyMenu {
        id: menu
        DeleteMenuItem {
            target: root
        }
        ChMenu {
            id: ch_menu
        }
        CmdMenu {
            id: cmd_menu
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
    }

    Connections {
        // root.mouse：ResizableRectangle开放出来的MouseArea对象
        target: root.mouse
        function onClicked(mouse) {
            if (mouse.button === Qt.RightButton) {
                menu.popup();
            }
        }
    }

    Rectangle {
        id: body
        anchors.fill: parent
        anchors.margins: g_settings.applyHScale(4)
        color: "white"
        border.width: 1
    }

    MyMouseArea {
        id: business_mouse
        cursorShape: Qt.PointingHandCursor
        visible: !root.__business_cancel_gate
        enabled: root.__business_action_allowed()
        anchors.fill: body
        onPressed: {
            root.__business_armed =
                    root.__business_action_allowed();
            if (root.__business_armed)
                send_command(0);
        }
        onReleased: {
            var commit = root.__business_armed
                    && root.__business_action_allowed();
            root.__business_armed = false;
            if (commit)
                send_command(1);
        }
        onCanceled: root.__business_armed = false
        function send_command(argment_index) {
            // 与事件入口分层守卫，避免取消同拍的迟到回调越权写入。
            if (!root.__business_action_allowed())
                return;
            var press_argument = argument_model.get(argment_index);
            sys_manager.send_command("example",
                                     cmd_menu.bind_obj,
                                     press_argument,
                                     argument_menu.hex_on
                                     );
        }
    }


    MyText {
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter
        color: ch_menu.bind_obj?
                   ch_menu.bind_obj.color:
                   "#0080ff"
        text: ch_menu.bind_obj?
                  (ch_menu.bind_obj.name + ":" + ch_menu.bind_obj.value.toFixed(5)):
                  "unbinded"
    }

    function get_widget_ctx() {
        var ctx = {
            'path': path,
            'ctx': {
                '.': {  'ctx': get_ctx() },
                'ch_menu': {
                    'ctx': ch_menu.get_ctx()
                },
                'cmd_menu': {
                    'ctx': cmd_menu.get_ctx()
                },
                'argument_menu': {
                    'ctx': argument_menu.get_ctx()
                }
            }
        }
        return ctx;
    }

    function set_widget_ctx(ctx) {
        __set_ctx__(root, ctx.ctx);
    }
}
