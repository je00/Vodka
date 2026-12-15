import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Extras 1.4
import QtQml 2.13
import MyModules 1.0
import "../Library/Modules"

ResizableRectangle {
    id: root
    context_menu: menu
    property string path:  "Light"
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
        // 点击型控件先撤销提交资格，再临时禁用一拍以释放 MouseArea 抓取。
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
                property var ref_argument_menu :   argument_menu
                property var ref_cmd_menu      :   cmd_menu
                property var ref_ch_menu       :   ch_menu
                property var ref_value_menu    :   value_menu
                property var ref_name_menu     :   name_menu
            }
        }
    }

    height: g_settings.applyHScale(120)
    width: g_settings.applyHScale(80)
//    full_parent_enabled: false
    radius: g_settings.applyHScale(5)
    color: "transparent"
    border {
        color: "#D0D0D0"
        width: (hovered||!hide_border)?g_settings.applyHScale(1):0
    }
    property real scaleToOrigin: Math.min(root.width/g_settings.applyHScale(80), root.height/g_settings.applyHScale(120))
    // 文本与灯体的净距，凑齐字体行框残留后视觉约 6~8px
    readonly property real text_gap: g_settings.applyHScale(4)

    property real bottom_value: -1
    property real top_value: 1
    property var command: null
    property bool fix_size: true

    property bool three_color_mode: false
    // 灯色三态+守卫下沉共享基建 ThemeColor；对外属性名与持久化格式不变
    property alias light_color_link_ch: c_light.followCh
    property alias light_color: c_light.custom
    property alias light_color_: c_light.effective
    property bool reverse_logic: false

    property bool hide_border: true
    // 三色模式的三个自定义状态色：同样经守卫出口渲染（_后缀），custom 存所选原值
    property alias light_color1: c_light1.custom
    property alias light_color2: c_light2.custom
    property alias light_color3: c_light3.custom
    property alias light_color1_: c_light1.effective
    property alias light_color2_: c_light2.effective
    property alias light_color3_: c_light3.effective

    property ThemeColor c_light_: ThemeColor {
        id: c_light
        follow: false; followCh: true
        custom: "#0080ff"
        chObj: ch_menu.bind_obj
        chFallback: custom   // 未绑通道回退自定义色（原行为）
        guard_on: true       // 灯体+辉光=状态信息
    }
    property ThemeColor c_light1_: ThemeColor {
        id: c_light1
        follow: false; followCh: false
        custom: "red"
        guard_on: true
    }
    property ThemeColor c_light2_: ThemeColor {
        id: c_light2
        follow: false; followCh: false
        custom: "yellow"
        guard_on: true
    }
    property ThemeColor c_light3_: ThemeColor {
        id: c_light3
        follow: false; followCh: false
        custom: "green"
        guard_on: true
    }
    property real value: ch_menu.bind_obj?
                             ch_menu.bind_obj.value.toFixed(value_menu.attr.decimal):
                             "0"
    property var threshold_model_ctx

    Connections {
        target: mouse
        function onClicked(mouse) {
            if (mouse.button === Qt.RightButton)
                root.open_context_menu(menu, mouse.x, mouse.y);
        }
    }

    onThreshold_model_ctxChanged: {
        set_threshold_model_ctx();
    }

    Item {
        anchors {
            fill: parent
            margins: g_settings.applyHScale(5)
        }
        MyStatusIndicator {
            id: light_bt
            anchors.horizontalCenter: parent.horizontalCenter
            y: {
                var result = (parent.height - height)/2;
                if (value_text.visible)
                    result += (value_text.height + root.text_gap)/2;
                if (name_text.visible)
                    result -= (name_text.height + root.text_gap)/2;
                return result;
            }

            width: height
            height: {
                var result =  parent.height
                if (value_text.visible)
                    result -= value_text.height + root.text_gap;
                if (name_text.visible)
                    result -= name_text.height + root.text_gap;
                result = Math.min(parent.width, result);
                return result;
            }

            // anchors {
            //     fill: parent
            //     margins: g_settings.applyHScale(5)
            // }

            property bool active_: false
            property color color_: light_color1_
            active: {
                if (ch_menu.bind_obj) {
                    if (three_color_mode)
                        true
                    else {
                        if (reverse_logic)
                            root.value < on_off_model.get(0).value
                        else
                            root.value > on_off_model.get(0).value
                    }
                } else {
                    if (three_color_mode)
                        true
                    else
                        active_
                }
            }


            color: {
                if (!three_color_mode)
                    light_color_
                else if (ch_menu.bind_obj) {
                    if (root.value < three_color_model.get(0).value)
                        light_color1_
                    else if (root.value >= three_color_model.get(0).value &&
                             root.value < three_color_model.get(1).value)
                        light_color2_
                    else if (root.value > three_color_model.get(1).value)
                        light_color3_
                } else {
                    color_
                }
            }

            MyMouseArea {
                id: ligth_mouse
                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height)*2/3
                height: width
                visible: !root.__business_cancel_gate
                enabled: root.__business_action_allowed()
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                property real __drag_x0: 0
                property real __drag_y0: 0
                property bool __drag_hinted: false

                onPressed: {
                    __drag_x0 = mouse.x;
                    __drag_y0 = mouse.y;
                    __drag_hinted = false;
                    root.__business_armed =
                            root.__business_action_allowed();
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
                // 与分段按钮相同：clicked 在 released 后同步到达，故延后一拍兜底清 armed。
                onReleased: {
                    __drag_hinted = false;
                    Qt.callLater(function() {
                        root.__business_armed = false;
                    });
                }
                onCanceled: {
                    __drag_hinted = false;
                    root.__business_armed = false;
                }
                onClicked: {
                    var commit = root.__business_armed
                            && root.__business_action_allowed();
                    root.__business_armed = false;
                    if (!commit)
                        return;
                    if (three_color_mode) {
                        if (Qt.colorEqual(light_bt.color, light_color1_)) {
                            if (!ch_menu.bind_obj)
                                light_bt.color_ = light_color2_;
                            send_command(2);
                        } else if (Qt.colorEqual(light_bt.color, light_color2_)) {
                            if (!ch_menu.bind_obj)
                                light_bt.color_ = light_color3_;
                            send_command(3);
                        } else if (Qt.colorEqual(light_bt.color, light_color3_)) {
                            if (!ch_menu.bind_obj)
                                light_bt.color_ = light_color1_;
                            send_command(4);
                        }
                    } else {
                        if (light_bt.active)
                            send_command(1);
                        else
                            send_command(0);
                        if (!ch_menu.bind_obj)
                            light_bt.active_ = !light_bt.active_;
                    }
                }
                function send_command(argment_index) {
                    // 本地状态改变与发送共用同一许可；这里再守一次迟到回调。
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
        }

        MyText {
            id: value_text
            anchors {
                bottom: light_bt.top
                bottomMargin: root.text_gap
                horizontalCenter: parent.horizontalCenter
            }
            text: ch_menu.bind_obj?
                      ch_menu.bind_obj.value.toFixed(value_menu.attr.decimal):
                      "0"
            visible: value_menu.attr.visible
            font.family: g_settings.fontFamilyNumber
            font.pixelSize: value_menu.attr.font_size * scaleToOrigin
            color: value_menu.attr.color
        }

        MyText {
            id: name_text
            editable: name_menu.attr.editable
            tips_text: name_menu.attr.tips_text
            anchors {
                top: light_bt.bottom
                topMargin: root.text_gap
                horizontalCenter: parent.horizontalCenter
            }
            text: name_menu.attr.name
            visible: name_menu.attr.visible
            font.pixelSize: name_menu.attr.font_size * scaleToOrigin
            font.underline: mouse.containsMouse
            color: name_menu.attr.color
            onText_inputed: name_menu.set_name(text);
        }

    }


    function onBind() {
    }

    function onUnbind() {
    }

    ListModel {
        id: on_off_model
        ListElement {
            name: qsTr("阈值")
            value: 0
        }
    }

    ListModel {
        id: three_color_model
        ListElement {
            name: qsTr("阈值1")
            value: -0.5
        }
        ListElement {
            name: qsTr("阈值2")
            value: 0.5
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
            text_center: false
            cmd_obj: cmd_menu.bind_obj
            model: ListModel {
                id: argument_model
                ListElement {
                    name: qsTr("亮灭模式 灯灭时点击")
                    float_value: 0
                    hex_value: "00 00 00 00"
                    enabled: true
                    changable: true
                }
                ListElement {
                    name: qsTr("亮灭模式 灯亮时点击")
                    float_value: 1
                    hex_value: "00 00 80 3f"
                    enabled: true
                    changable: true
                }
                ListElement {
                    name: qsTr("三色模式 颜色1时点击")
                    float_value: 1
                    hex_value: "00 00 80 3f"
                    enabled: true
                    changable: true
                }
                ListElement {
                    name: qsTr("三色模式 颜色2时点击")
                    float_value: 2
                    hex_value: "00 00 00 40"
                    enabled: true
                    changable: true
                }
                ListElement {
                    name: qsTr("三色模式 颜色3时点击")
                    float_value: 3
                    hex_value: "00 00 40 40"
                    enabled: true
                    changable: true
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
        SettingsMenu {
            id: light_menu
            text_center: false
            title: qsTr("模式配置")
//            tips_text: ((light_color_menuitem.binded&&
//                         !three_color_mode)?
//                           qsTr("颜色<C>由已绑定频道决定"):"")
            MyMenuItem {
                text_center: true
                text: qsTr("模式:") + (three_color_mode?qsTr("三色"):qsTr("亮灭"))
                tips_text: three_color_mode?
                               qsTr("点击可切换为亮灭模式"):
                               qsTr("点击可切换为三色模式")
                onTriggered: three_color_mode = !three_color_mode
            }
            MyMenuSeparator {

            }
            MyMenuItem {
                visible: !three_color_mode
                text: qsTr("逻辑:%1阈值时,灯亮").arg(reverse_logic ? "<" : ">")
                tips_text: qsTr("点击可切换逻辑")
                onTriggered: reverse_logic = !reverse_logic
            }
            Instantiator {
                model: three_color_mode?three_color_model:on_off_model
                onObjectAdded: light_menu.insertItem(object.index+3, object)
                onObjectRemoved: light_menu.removeItem(object)
                delegate: MyMenuItem {
                    id: ch_menu_item
                    required property var model
                    text_center: true
                    property int index: model.index
                    text: model.name + ":"
                    value_text: model.value
                    value_editable: true
                    plus_minus_on: true
                    onPlus_triggered: model.value += 1
                    onMinus_triggered: model.value -= 1
                    onValue_inputed: {
                        var tmp = parseFloat(text);
                        if (isNaN(tmp))
                            tmp = 0;
                        model.value = tmp;
                    }
                }
            }
            MyMenuSeparator {

            }
            MyMenuItem {
                id: light_color_menuitem
                text_center: true
                visible: !three_color_mode
                text: qsTr("自定义颜色")
                tips_text: checked?
                               qsTr("已选中，再点击可修改颜色"):
                               qsTr("点击可选中自定义颜色，再点击可修改颜色")
                // 选中(自定义生效)时显示生效色并分半"所选|实显"；未选中=候选保真
                indicator_color: checked? light_color_: light_color
                indicator_raw_color: checked? light_color: undefined
                color_mark_on: true
                checked: !light_color_link_ch
                onTriggered: {
                    if (checked)
                        sys_manager.open_color_dialog(
                                    root,
                                    "light_color",
                                    light_color
                                    );
                    light_color_link_ch = false;
                }
            }
            MyMenuItem {
                text_center: true
                visible: !three_color_mode
                text: qsTr("颜色跟随已绑定频道")
                checked: light_color_link_ch
                color_mark_on: true
                indicator_color: ch_menu.bind_obj?
                                     ch_menu.bind_obj.color:
                                     "white"
                // 选中时分半"通道原色|实显"（接口色=钳后）
                indicator_raw_color: (checked && ch_menu.bind_obj)?
                                         ch_menu.bind_obj.base_color: undefined
                onTriggered: light_color_link_ch = !light_color_link_ch
            }
            MyMenuItem {
                text_center: true
                visible: three_color_mode
                text: qsTr("颜色 ( -∞ ,阈值1)")
                tips_text: text + ":" + color
                // 三色恒生效：实显=钳后，分半展示"所选|实显"
                indicator_color: light_color1_
                indicator_raw_color: light_color1
                color_mark_on: true
                onTriggered: {
                    sys_manager.open_color_dialog(
                                root,
                                "light_color1",
                                light_color1
                                );
                    menu.visible = false;
                }
            }
            MyMenuItem {
                text_center: true
                visible: three_color_mode
                text: qsTr("颜色 [阈值1,阈值2)")
                tips_text: text + ":" + color
                indicator_color: light_color2_
                indicator_raw_color: light_color2
                color_mark_on: true
                onTriggered: {
                    sys_manager.open_color_dialog(
                                root,
                                "light_color2",
                                light_color2
                                );
                    menu.visible = false;
                }
            }
            MyMenuItem {
                text_center: true
                visible: three_color_mode
                text: qsTr("颜色 [阈值2, +∞ )")
                tips_text: text + ":" + color
                indicator_color: light_color3_
                indicator_raw_color: light_color3
                color_mark_on: true
                onTriggered: {
                    sys_manager.open_color_dialog(
                                root,
                                "light_color3",
                                light_color3
                                );
                    menu.visible = false;
                }
            }

        }
    }


    function set_threshold_model_ctx() {
        if (!threshold_model_ctx ||
                threshold_model_ctx.length !== 2 ||
                threshold_model_ctx[1].length !== 2)
            return;
        on_off_model.get(0).value = threshold_model_ctx[0];
        for (var i = 0; i < 2; i++) {
            three_color_model.get(i).value =
                    threshold_model_ctx[1][i];
        }
    }

    function get_threshold_model_ctx() {
        var threshold_model = [
                    on_off_model.get(0).value,
                    [three_color_model.get(0).value,
                     three_color_model.get(1).value]
                ];
        return threshold_model;
    }

    function get_widget_ctx() {
        var ctx = {
            'path': path,
            'ctx': {
                '.': {
                    'ctx'                   :   get_ctx()                ,
                    'top_value'             :   top_value                ,
                    'bottom_value'          :   bottom_value             ,
                    'three_color_mode'      :   three_color_mode         ,
                    'light_color_link_ch'   :   light_color_link_ch      ,
                    'light_color'           :   light_color              ,
                    'light_color1'          :   light_color1             ,
                    'light_color2'          :   light_color2             ,
                    'light_color3'          :   light_color3             ,
                    'hide_border'           :   hide_border              ,
                    'reverse_logic'         :   reverse_logic            ,
                    'threshold_model_ctx'   :   get_threshold_model_ctx(),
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
                }
            }
        }

        return ctx;
    }

    function set_widget_ctx(ctx) {
        __set_ctx__(root, ctx.ctx, ref);
    }

    // called by sys_manager
    function set_color(parameter, color) {
        root[parameter] = "" + color;
    }

}
