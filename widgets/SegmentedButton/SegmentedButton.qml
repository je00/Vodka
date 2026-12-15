import QtQuick 2.12
import QtQml 2.13
import MyModules 1.0
import "../Library/Modules"

// 分段选择：水平互斥段（iOS 分段样式），点击段发送该段参数值（下行指令）；
// 绑定通道后高亮段跟随通道实际值（最近值匹配，上行反馈）——工业 HMI 的「指令+反馈」双向模式。
// 段数可扩展（2~16），段=命令参数：段模型直接作为 ArgumentMenu 的参数模型，编辑/发送/持久化同源。
ResizableRectangle {
    id: root
    context_menu: menu
    property string path: "SegmentedButton"
    property Item ref: Loader {
        active: false
        sourceComponent: Component {
            Item {
                property var ref_ch_menu       : ch_menu
                property var ref_cmd_menu      : cmd_menu
                property var ref_argument_menu : argument_menu
                property var ref_name_menu     : name_menu
                property var ref_theme         : theme
            }
        }
    }

    color: "transparent"
    full_parent_enabled: true
    width: g_settings.applyHScale(200)
    height: g_settings.applyVScale(46)   // 默认无标题（名称默认隐藏），高度即分段条本体
    minimumWidth: g_settings.applyHScale(120)
    minimumHeight: g_settings.applyVScale(32)
    // 悬浮显示外框：标题让控件边界大于分段条，不画外框就看不出缩放热区在哪（Light 同款惯例）
    border {
        color: appTheme.lineColor
        width: hovered?g_settings.applyHScale(1):0
    }
    readonly property real scaleToOrigin: Math.min(width/g_settings.applyHScale(200),
                                                   height/g_settings.applyVScale(46))

    // 标题显隐不改分段条尺寸：切换时按标题占位高度增减【控件外框】高度做补偿，
    // 分段条像素高度保持不变。恢复布局时（存档高度已含当时的标题状态）须跳过补偿。
    property bool _restoring: false
    readonly property real _caption_zone: name_text.height + g_settings.applyVScale(2)
    Connections {
        target: name_menu.attr
        function onVisibleChanged() {
            if (root._restoring)
                return;
            if (name_menu.attr.visible)
                root.height += root._caption_zone;
            else
                root.height = Math.max(root.minimumHeight,
                                       root.height - root._caption_zone);
        }
    }
    Component.onCompleted: {
        // 名称默认隐藏（NameMenu 公共默认是显示，这里按本控件产品默认覆写；带守卫不触发高度补偿）
        _restoring = true;
        name_menu.attr.visible = false;
        _restoring = false;
    }

    // 未绑通道时的本地选中段（绑定通道后显示层由通道值驱动，见 displayed_index）
    property int selected_index_local: 0
    // 显示层选中段的单一来源，只经 update_displayed() 赋值
    property int displayed_index: 0
    property bool __business_cancel_gate: false
    property int __business_armed_segment: -1
    business_cancel_handler: function() {
        root.__cancel_pending_business();
    }

    function __business_action_allowed() {
        return root.__business_input_enabled
                && !root.__business_cancel_gate;
    }

    function __cancel_pending_business() {
        // 清除待提交段后临时禁用全部段 MouseArea，立即释放当前段的抓取。
        root.__business_armed_segment = -1;
        root.__business_cancel_gate = true;
        Qt.callLater(function() {
            root.__business_cancel_gate = false;
        });
    }

    function __disarm_segment_later(index) {
        Qt.callLater(function() {
            if (root.__business_armed_segment === index)
                root.__business_armed_segment = -1;
        });
    }

    // 持久化重建入口（模式同 Light 的 threshold_model_ctx）
    property var segments_ctx
    onSegments_ctxChanged: apply_segments_ctx();
    onSelected_index_localChanged: update_displayed();

    readonly property int segment_count_min: 2
    readonly property int segment_count_max: 16

    ListModel {
        id: segment_model
        ListElement {
            name: "IDLE"
            float_value: 0
            hex_value: "00 00 00 00"
            enabled: true
            changable: true
        }
        ListElement {
            name: "READY"
            float_value: 1
            hex_value: "00 00 80 3f"
            enabled: true
            changable: true
        }
        ListElement {
            name: "RUN"
            float_value: 2
            hex_value: "00 00 00 40"
            enabled: true
            changable: true
        }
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
        property alias colorSelFollow: c_sel.follow      // 选中段跟随主题色
        property alias colorSelFollowCh: c_sel.followCh  // 选中段跟随已绑定通道色（默认；未绑定退主题色）

        property alias colorBg: c_bg.custom
        property alias colorSel: c_sel.custom
        property alias colorBorder: c_border.custom

        // ThemeMenu 色块分半"所选|实显"的 raw 侧
        property alias colorBgRaw: c_bg.raw
        property alias colorSelRaw: c_sel.raw
        property alias colorBorderRaw: c_border.raw
        property real borderWidth: g_settings.applyHScale(1)
        property bool bgShadow: true

        property alias colorBg_: c_bg.effective
        property alias colorBorder_: c_border.effective
        property alias colorSel_: c_sel.effective

        property ThemeColor c_bg_: ThemeColor {
            id: c_bg
            follow: true; followCh: false
            custom: appTheme.bgColor
            themeColor: appTheme.bgColor
            guard_on: false   // 底面=背景角色
        }
        property ThemeColor c_sel_: ThemeColor {
            id: c_sel
            follow: false; followCh: true
            custom: appTheme.mainColor
            themeColor: appTheme.mainColor
            chObj: ch_menu.bind_obj
            guard_on: true    // 选中段填充=状态信息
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
                    'colorSel'          : ""+colorSel        ,
                    'colorBorder'       : ""+colorBorder     ,
                    'colorBgFollow'     : colorBgFollow      ,
                    'colorSelFollow'    : colorSelFollow     ,
                    'colorSelFollowCh'  : colorSelFollowCh   ,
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
            colorSelFollow = false;
            colorSelFollowCh = true;
            borderWidth = g_settings.applyHScale(1);
            bgShadow = true;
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
            margins: g_settings.applyHScale(4)
        }

        Rectangle {
            id: seg_bar
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
            height: parent.height - (name_text.visible?
                                         name_text.height + g_settings.applyVScale(2):0)
            radius: g_settings.applyHScale(8)
            color: theme.colorBg_
            border.color: theme.colorBorder_
            border.width: theme.borderWidth
            layer.enabled: theme.bgShadow && !root.changing_geo
            layer.effect: MyDropShadow {}

            Row {
                id: seg_row
                anchors.fill: parent
                anchors.margins: g_settings.applyHScale(2) + theme.borderWidth

                Repeater {
                    id: seg_repeater
                    model: segment_model
                    onItemAdded: Qt.callLater(root.update_displayed);
                    onItemRemoved: Qt.callLater(root.update_displayed);
                    delegate: Item {
                        id: seg_delegate
                        width: seg_row.width / segment_model.count
                        height: seg_row.height
                        property bool is_selected: index === root.displayed_index
                        // 依赖通道值与本段 float_value（模型角色，改值即触发）→ 值或绑定一变就重算高亮
                        property real match_dist: ch_menu.bind_obj?
                                                      Math.abs(ch_menu.bind_obj.value - model.float_value):
                                                      -1
                        onMatch_distChanged: root.update_displayed();

                        // 相邻未选中段之间的竖分隔线（选中段两侧不画，iOS 分段惯例）
                        Rectangle {
                            visible: index > 0
                                     && index !== root.displayed_index
                                     && (index-1) !== root.displayed_index
                            anchors {
                                left: parent.left
                                verticalCenter: parent.verticalCenter
                            }
                            width: g_settings.applyHScale(1)
                            height: parent.height*0.55
                            color: theme.colorBorder_
                        }

                        // 选中段填充块
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: g_settings.applyHScale(1)
                            radius: g_settings.applyHScale(6)
                            color: theme.colorSel_
                            visible: seg_delegate.is_selected
                        }

                        // 悬停轻高亮（未选中段）
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: g_settings.applyHScale(1)
                            radius: g_settings.applyHScale(6)
                            color: appTheme.fontColor
                            opacity: 0.08
                            visible: seg_mouse.containsMouse && !seg_delegate.is_selected
                                     && model.enabled
                        }

                        MyText {
                            anchors.centerIn: parent
                            // 只留 2px 余量；不随选中切换 bold——加粗会让文本变宽越过
                            // 预留宽度，选中瞬间凭空出省略号（READY 实测触发）
                            width: Math.min(text_width,
                                            parent.width - g_settings.applyHScale(2))
                            elide: Text.ElideMiddle
                            scale: seg_mouse.pressed?0.9:1
                            text: model.name
                            color: seg_delegate.is_selected?
                                       theme.colorBg_:
                                       appTheme.fontColor
                            opacity: model.enabled?1:0.4
                            font.pixelSize: g_settings.fontPixelSizeNormal * scaleToOrigin
                        }

                        MyMouseArea {
                            id: seg_mouse
                            anchors.fill: parent
                            visible: !root.__business_cancel_gate
                            enabled: model.enabled
                                     && root.__business_action_allowed()
                            // 边缘让位由 ResizableRectangle 基建的「移动优先带」统一兜底
                            //（距控件边 12 内缩放/移动优先），控件无须再内缩命中区
                            hoverEnabled: true
                            cursorShape: model.enabled?
                                             Qt.PointingHandCursor:
                                             Qt.ArrowCursor
                            onPressed: {
                                root.__business_armed_segment =
                                        root.__business_action_allowed()
                                        ? index : -1;
                            }
                            // clicked 紧随 released 同步触发；延后一拍清理，既保留正常
                            // 点击提交，又能清掉“移出后松手”等没有 clicked 的按压。
                            onReleased:
                                root.__disarm_segment_later(index)
                            onCanceled: {
                                if (root.__business_armed_segment === index)
                                    root.__business_armed_segment = -1;
                            }
                            onClicked: {
                                var commit =
                                        root.__business_armed_segment === index
                                        && root.__business_action_allowed();
                                root.__business_armed_segment = -1;
                                if (commit)
                                    root.segment_clicked(index);
                            }
                        }
                    }
                }
            }
        }

        // 纯显示：改名统一走右键「名称→自定义名称」，控件上不做在位编辑（也就没有下划线）
        MyText {
            id: name_text
            anchors {
                top: seg_bar.bottom
                topMargin: g_settings.applyVScale(2)
                horizontalCenter: parent.horizontalCenter
            }
            text: name_menu.attr.name
            visible: name_menu.attr.visible
            font.pixelSize: name_menu.attr.font_size * scaleToOrigin
            color: name_menu.attr.color
        }
    }

    // 点击段：更新本地选中 + 发送该段参数（未绑命令时 send_command 内部行为同 Button）
    function segment_clicked(index) {
        // 提交点二次守卫：权限变化与 clicked 同拍时不更新本地态也不写入。
        if (!root.__business_action_allowed())
            return;
        var seg = segment_model.get(index);
        if (!seg || !seg.enabled)
            return;
        selected_index_local = index;
        sys_manager.send_command(name_menu.attr.name,
                                 cmd_menu.bind_obj,
                                 seg,
                                 argument_menu.hex_on
                                 );
        update_displayed();
    }

    // 显示层高亮判定（单一来源）：绑通道=最近值匹配（浮点鲁棒，值并列取靠前段）；未绑=本地选中
    function update_displayed() {
        var count = segment_model.count;
        if (count <= 0)
            return;
        var idx;
        if (ch_menu.bind_obj) {
            var v = ch_menu.bind_obj.value;
            var best = 0;
            var best_d = Math.abs(v - segment_model.get(0).float_value);
            for (var i = 1; i < count; i++) {
                var d = Math.abs(v - segment_model.get(i).float_value);
                if (d < best_d) {
                    best_d = d;
                    best = i;
                }
            }
            idx = best;
        } else {
            idx = Math.min(selected_index_local, count-1);
        }
        if (displayed_index !== idx)
            displayed_index = idx;
    }

    // float → 小端小写 hex 串（与 Button 的 "00 00 80 3f" 惯例一致），供新增段生成 hex_value
    function float_to_hex_le(v) {
        var buf = new ArrayBuffer(4);
        new DataView(buf).setFloat32(0, v, true);
        var bytes = new Uint8Array(buf);
        var parts = [];
        for (var i = 0; i < 4; i++) {
            var s = bytes[i].toString(16);
            if (s.length < 2)
                s = "0" + s;
            parts.push(s);
        }
        return parts.join(" ");
    }

    function add_segment() {
        if (segment_model.count >= segment_count_max)
            return;
        var v = segment_model.count;
        segment_model.append({
                                 name: qsTr("状态") + (v+1),
                                 float_value: v,
                                 hex_value: float_to_hex_le(v),
                                 enabled: true,
                                 changable: true
                             });
    }

    function remove_segment() {
        if (segment_model.count <= segment_count_min)
            return;
        segment_model.remove(segment_model.count-1);
        if (selected_index_local >= segment_model.count)
            selected_index_local = segment_model.count-1;
        update_displayed();
    }

    // 持久化重建：段数对齐（增/删尾部）后逐字段赋值——ArgumentMenu 的 ctx 不存段名也不扩行，
    // 段的完整重建必须由控件自管；根 ctx 先于 argument_menu ctx 应用，行数就位后其值恢复不再早退
    function apply_segments_ctx() {
        if (!segments_ctx || segments_ctx.length < segment_count_min)
            return;
        while (segment_model.count > segments_ctx.length)
            segment_model.remove(segment_model.count-1);
        while (segment_model.count < segments_ctx.length)
            segment_model.append({
                                     name: "",
                                     float_value: 0,
                                     hex_value: "00 00 00 00",
                                     enabled: true,
                                     changable: true
                                 });
        for (var i = 0; i < segments_ctx.length; i++) {
            var src = segments_ctx[i];
            var dst = segment_model.get(i);
            dst.name = src.name;
            dst.float_value = src.float_value;
            dst.hex_value = src.hex_value;
            dst.enabled = src.enabled;
        }
        if (selected_index_local >= segment_model.count)
            selected_index_local = segment_model.count-1;
        update_displayed();
    }

    function get_segments_ctx() {
        var arr = [];
        for (var i = 0; i < segment_model.count; i++) {
            var s = segment_model.get(i);
            arr.push({
                         name: s.name,
                         float_value: s.float_value,
                         hex_value: s.hex_value,
                         enabled: s.enabled
                     });
        }
        return arr;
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
                if (name_menu) {
                    if (bind_obj) {
                        if (!name_menu.attr.name_link_cmd
                                && !name_menu.attr.name_link_ch) {
                            name_menu.attr.name_link_ch = true;
                        }
                    } else {
                        name_menu.attr.name_link_ch = false;
                    }
                }
                update_displayed();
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
            model: segment_model
        }
        NameMenu {
            id: name_menu
            ch_menu: ch_menu
            cmd_menu: cmd_menu
        }
        SettingsMenu {
            id: seg_menu
            text_center: false
            title: qsTr("分段配置")
            MyMenuItem {
                text_center: true
                text: qsTr("段数量:")
                tips_text: qsTr("每段对应一个可发送的参数值\n范围 2~16")
                plus_minus_on: true
                value_text: segment_model.count
                onPlus_triggered: add_segment();
                onMinus_triggered: remove_segment();
            }
            MyMenuSeparator {

            }
            Instantiator {
                model: segment_model
                onObjectAdded: seg_menu.insertItem(object.seg_index+2, object)
                onObjectRemoved: seg_menu.removeItem(object)
                delegate: MyMenuItem {
                    required property var model
                    property int seg_index: model.index
                    text_center: true
                    text: qsTr("段%1名:").arg(model.index+1)
                    value_text: model.name
                    value_editable: true
                    onValue_inputed: {
                        if (text.length > 0)
                            model.name = text;
                    }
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
                    theme.bgShadow = !theme.bgShadow;
                }
            }

            MyMenuSeparator {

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
                title: qsTr("选中段")
                color_mark_on: true
                indicator_color: theme.colorSel_
                // 分半"所选|实显"：守卫调整过才分半
                indicator_raw_color: theme.colorSelRaw
                MyMenuItem {
                    text: qsTr("自定义")
                    text_center: true
                    color_mark_on: true
                    selected: (sys_manager.color_dialog.parameter === "colorSel")
                    // 选中(自定义生效)时按前景角色钳制预览并分半"所选|实显"；未选中=候选保真
                    indicator_color: checked?
                                         appTheme.guard_color(theme.colorSel, appTheme.bgColor, appTheme.guardRatioLine):
                                         theme.colorSel
                    indicator_raw_color: checked? theme.colorSel: undefined
                    tips_text: checked?
                                   qsTr("已选中，再点击可修改颜色"):
                                   qsTr("点击可选中自定义颜色，再点击可修改颜色")
                    checked: !theme.colorSelFollow && !theme.colorSelFollowCh
                    onTriggered: {
                        if (checked) {
                            sys_manager.open_color_dialog(
                                        theme,
                                        "colorSel",
                                        theme.colorSel
                                        );
                        }
                        theme.colorSelFollow = false;
                        theme.colorSelFollowCh = false;
                    }
                }
                MyMenuItem {
                    text: qsTr("跟随") + g_settings.colorName["mainColor"]
                    text_center: true
                    checked: theme.colorSelFollow
                    color_mark_on: true
                    indicator_color: appTheme.mainColor
                    onTriggered: {
                        theme.colorSelFollow = true;
                        theme.colorSelFollowCh = false;
                    }
                }
                MyMenuItem {
                    text: qsTr("跟随已绑定通道")
                    text_center: true
                    checked: theme.colorSelFollowCh
                    color_mark_on: true
                    // 选中时分半"通道原色|实显"（接口色=钳后）
                    indicator_raw_color: (checked && ch_menu.bind_obj)?
                                             ch_menu.bind_obj.base_color: undefined
                    indicator_color: ch_menu.bind_obj?
                                         ch_menu.bind_obj.color:
                                         appTheme.mainColor
                    onTriggered: {
                        theme.colorSelFollowCh = true;
                        theme.colorSelFollow = false;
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
                    'ctx'                  : get_ctx()            ,
                    'segments_ctx'         : get_segments_ctx()   ,
                    'selected_index_local' : selected_index_local ,
                },
                'ch_menu'       : { 'ctx': ch_menu.get_ctx()       },
                'cmd_menu'      : { 'ctx': cmd_menu.get_ctx()      },
                'argument_menu' : { 'ctx': argument_menu.get_ctx() },
                'name_menu'     : { 'ctx': name_menu.get_ctx()     },
                'theme'         : { 'ctx': theme.get_ctx()         },
            }
        }
        return ctx;
    }

    function set_widget_ctx(ctx) {
        _restoring = true;
        __set_ctx__(root, ctx.ctx, ref);
        _restoring = false;
    }
}
