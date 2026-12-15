import QtQuick 2.12
import QtQuick.Window 2.12
import MyModules 1.0

import "./effects"

ResizableRectangle {
    id: root
    context_menu: menu
    // 默认 1:1，配合方形占位图与常见相机帧的缓存显示
    width: g_settings.applyHScale(220)
    height: g_settings.applyHScale(220)
    border.width: ((is_hide_border&&!hovered)?0:g_settings.applyHScale(1))
    property string path:  "Image"
    property string title: "Image"
    property string current_directory: ""   // set by system
    property int img_index: -1
    // 当前通道是否已有真实图像；false = 占位（等待数据）状态，走科技感覆盖层
    property bool img_valid: false
    property bool is_hide_name: true
    property bool is_hide_border: true
    property bool is_show_effect_setting: true
    property string effect_file: effect_loader.file_name
    property var parameters: []
    property var parent_container
    property real scaleToOrigin: Math.min(root.width/g_settings.applyHScale(220), root.height/g_settings.applyHScale(220))
    color: "transparent"

    Connections {
        target: mouse
        function onClicked(mouse) {
            if (mouse.button === Qt.RightButton)
                root.open_context_menu(menu, mouse.x, mouse.y);
        }
    }

    Component {
        id: tips_component
        MyToolTip {

        }
    }

    Connections {
        id: connections
        target: null
        function onDataChanged() {
            var parameters = [];
            for (var i = 0; i < target.count; i++) {
                parameters[i] = target.get(i).value;
            }
            root.parameters = parameters;
        }
    }


    Item {
        id: image_rect
        anchors {
            fill: parent
            margins: g_settings.applyVScale(10)
        }

        Rectangle {
            id: image_border
            // anchors.centerIn: parent
            anchors.horizontalCenter: parent.horizontalCenter
            y: {
                if (is_hide_name) {
                    (parent.height - height)/2
                } else {
                    (parent.height - height - title_input.height)/2
                }
            }

            // 占位图自带边框，真实图像才描 1px 细框
            border.width: root.img_valid ? 1 : 0
            color: "transparent"
            // 有效宽高比来源：占位（svg 方形）恒 1:1；真实图像取 sourceSize（加载间隙防 0/0）
            property real srcW: (root.img_valid && image.sourceSize.width > 0) ? image.sourceSize.width : 1
            property real srcH: (root.img_valid && image.sourceSize.height > 0) ? image.sourceSize.height : 1
            property bool heightLager: srcH > srcW
            width: {
                var real_parent_height = parent.height;
                if (!is_hide_name)
                    real_parent_height = parent.height - title_input.height;

                if (heightLager) {
                    height * srcW / srcH
                } else {
                    Math.min(parent.width, (real_parent_height * srcW / srcH))
                }
            }
            height: {
                var real_parent_height = parent.height;
                if (!is_hide_name)
                    real_parent_height = parent.height - title_input.height;

                if (heightLager) {
                    Math.min(real_parent_height, (parent.width * srcH / srcW))
                } else {
                    width * srcH / srcW
                }
            }

            ShaderEffectSource {
                id: theSource
                visible: false
                smooth: true
                hideSource: true
                sourceItem: image
            }

            Image {
                id: image
                anchors.fill: parent
                cache: false
                source: ""   // 只在有真实图像时由 refresh() 填入，占位由下方 svg 呈现
                fillMode: Image.PreserveAspectFit
            }

            // 占位图：矢量 svg 按显示尺寸×DPR 栅格化，任意大小都不糊。
            // svg 四周约 11% 是透明留白，放大 1.26 倍吃掉留白让卡片占满绘制区
            Image {
                id: placeholder_img
                anchors.centerIn: parent
                width: parent.width * 1.26
                height: parent.height * 1.26
                visible: !root.img_valid
                source: "./place_holder.svg"
                fillMode: Image.PreserveAspectFit
                // 单维 sourceSize：保持 svg 纵横比，另一维自动跟随
                sourceSize.width: Math.max(1, Math.ceil(width * Screen.devicePixelRatio))
            }

            // 占位状态覆盖层：扫描线动效，配合占位图营造科技感
            // z 抬高保证盖在后加入的特效 item 之上
            Item {
                id: placeholder_overlay
                anchors.fill: placeholder_img
                visible: !root.img_valid
                z: 10
                // 与 place_holder_img.png 的蓝紫斜线同色系
                readonly property color holoBlue: "#4C9AFF"
                readonly property color holoPurple: "#8B5CF6"

                // 扫描范围收进占位图的内层浅色面板，不出圆角框。
                // 只在已指定通道、等待数据时扫描（动效=系统在工作）；
                // 未指定通道是静态空状态，不做虚假的活动暗示
                Item {
                    id: scan_area
                    anchors.fill: parent
                    anchors.margins: Math.round(Math.min(parent.width, parent.height) * 0.14)
                    visible: root.img_index >= 0
                    clip: true

                    Item {
                        id: scan_group
                        width: parent.width
                        height: Math.max(g_settings.applyVScale(20), scan_area.height * 0.16)
                        // 归一化扫描进度：0=完全在顶部外、1=完全滑出底部，缩放控件时范围实时跟随
                        property real scan_t: 0
                        y: -height + scan_t * (scan_area.height + height)

                        Rectangle { // 扫过的余晖
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: parent.top
                                bottom: scan_line.top
                            }
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 1.0; color: Qt.rgba(0.30, 0.60, 1.0, 0.08) }
                            }
                        }
                        Rectangle { // 扫描亮线
                            id: scan_line
                            anchors {
                                left: parent.left
                                right: parent.right
                                bottom: parent.bottom
                            }
                            height: Math.max(2, g_settings.applyVScale(2))
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0;  color: "transparent" }
                                GradientStop { position: 0.35; color: placeholder_overlay.holoBlue }
                                GradientStop { position: 0.65; color: placeholder_overlay.holoPurple }
                                GradientStop { position: 1.0;  color: "transparent" }
                            }
                        }

                        // 每趟扫描之间停一拍，动效更克制
                        SequentialAnimation on scan_t {
                            running: placeholder_overlay.visible && scan_area.visible
                            loops: Animation.Infinite
                            NumberAnimation {
                                from: 0
                                to: 1
                                duration: 2600
                                easing.type: Easing.InOutSine
                            }
                            PauseAnimation { duration: 900 }
                        }
                    }
                }
            }
        }

        MyText {
            id: title_input
            text: root.title
            editable: true
            tips_text: qsTr("点击此处可修改图片标题")
            // anchors.bottom: parent.bottom
            anchors.top: image_border.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            color: appTheme.fontColor
            visible: !is_hide_name
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: g_settings.fontPixelSizeNormal * root.scaleToOrigin
            font.underline: mouse.containsMouse
            onText_inputed: {
                root.title = text;
            }
        }
    }

    Loader {
        id: effect_loader
        property string file_name: root.effect_file
        property bool first_load: true
        source: "./effects/" + ((file_name.length>0)?file_name:"EffectPassThrough.qml.default")
        onSourceChanged: {
            item.targetWidth = image.width;
            item.targetHeight = image.height;
            item.fragmentShaderFilename = current_directory + "/shaders/" + item.fragmentShaderFilename;
            item.vertexShaderFilename = current_directory + "/shaders/" + item.vertexShaderFilename;
            item.parent = image_border;
            item.anchors.fill = image;
            //            item.anchors.topMargin = (image.height - image.paintedHeight)/2;
            //            item.anchors.leftMargin = (iamge.width - image.paintedWidth)/2;
            item.source = theSource;
            item.dividerValue = 1;
            item.is_show_setting = Qt.binding(function() { return is_show_effect_setting_menu.checked; } );
            if (root.parameters.length > 0) {
                first_load = false;
                if (item.parameters.count === 0)
                    return;
                for (var i = 0; i < parameters.length; i++) {
                    item.parameters.setProperty(i, "value", parameters[i]);
                }
                root.parameters = [];
            }
            ;
            if (item.parameters.count === 0)
                return;
            connections.target = item.parameters;
            item.appTheme = appTheme;
            item.tips_component = tips_component;
        }
    }

    MyIconMenu { // 右键菜单
        id: menu
        visible: false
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
        MyMenu {
            id: ch_menu
            title: qsTr("指定图片")
        }
        MyMenu {
            id: effect_menu
            title: qsTr("特效")
            MyMenuItem {
                property string file_name: "EffectPassThrough.qml.default"
                checked: root.effect_file === file_name
                text: qsTr("None")
                onTriggered: {
                    root.effect_file = file_name;
                }
            }
        }
        MyMenuItem {
            id: is_show_effect_setting_menu
            text: qsTr("显示特效参数")
            checked: root.is_show_effect_setting
            onTriggered: {
                root.is_show_effect_setting =
                        !root.is_show_effect_setting;
            }
        }
        MyMenuItem {
            id: is_hide_name_menu
            text: qsTr("隐藏标题")
            checked: root.is_hide_name
            onTriggered: {
                root.is_hide_name =
                        !root.is_hide_name;
            }
        }
        MyMenuItem {
            id: is_hide_border_menu
            text: qsTr("隐藏外框")
            checked: root.is_hide_border
            onTriggered: {
                root.is_hide_border =
                        !root.is_hide_border;
            }
        }

        Component {
            id: effect_menu_component
            MyMenuItem {
                id: effect_menu_item
                property string file_name
                checked: root.effect_file === file_name
                onTriggered: {
                    if (!checked)
                        root.effect_file = file_name;
                    else
                        root.effect_file = "";
                }
            }
        }
        Component {
            id: ch_menu_component
            MyMenuItem {
                id: ch_menu_item
                property int index
                checked: (img_index === index)

                onTriggered: {
                    if (img_index !== index)
                        img_index = index;
                    else
                        img_index = -1;

                    refresh(true);
                }
            }
        }

        function update_ch_menu() {
            while ((ch_menu.count) > sys_manager.image_count) {
                ch_menu.removeItem(
                            ch_menu.itemAt(ch_menu.count-1)
                            );
            }
            while ((ch_menu.count) < sys_manager.image_count) {
                ch_menu.addItem(ch_menu_component.createObject(ch_menu.contentItem));
            }
            var start = 0;
            var items = ch_menu.contentData;
            for (var i = start; i < items.length; i++) {
                items[i].text = "img" + i;
                items[i].index = i - start;
            }
        }
        function update_effect_menu() {
            var file_list = sys_manager.file_reader.filesInDirectory(current_directory + "/effects");
            var text_max_length=0;
            for (var i = 0; i < file_list.length; i++) {
                var file_name = file_list[i];
                if (file_name !== "Effect.qml" &&
                        file_name.substring(0, 6) === "Effect" &&
                        file_name.substring(file_name.length-4, file_name.length) === ".qml") {
                    var name = file_name.substring(6, file_name.length-4);
                    var item = effect_menu_component.createObject(effect_menu.contentItem);
                    effect_menu.addItem(item);
                    item.text = name;
                    item.file_name = file_name;
                    text_max_length = Math.max(item.text.length, text_max_length);
                }
            }
        }
    }

    Connections {
        target: sys_manager
        function onImage_countChanged() {
            menu.update_ch_menu();
        }
        function onNeed_update() {
            refresh();
        }
    }

    Component.onCompleted: {
        menu.update_ch_menu();
        update_img_valid();
    }

    onCurrent_directoryChanged: menu.update_effect_menu();

    // 真实图像首次到达时轻微放大淡入
    onImg_validChanged: {
        if (img_valid)
            image_appear_anim.restart();
    }

    ParallelAnimation {
        id: image_appear_anim
        NumberAnimation {
            target: image_border
            property: "opacity"
            from: 0.0; to: 1.0
            duration: 280
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: image_border
            property: "scale"
            from: 0.965; to: 1.0
            duration: 280
            easing.type: Easing.OutCubic
        }
    }

    function update_img_valid() {
        if (img_index < 0) {
            img_valid = false;
            return;
        }
        // 兼容不提供 image_valid 的宿主：退化为始终按有效处理（保持旧观感）
        img_valid = (typeof sys_manager.image_valid === "function")
                    ? sys_manager.image_valid(img_index) : true;
    }

    function refresh(force=false) {
        update_img_valid();
        // 占位状态由 place_holder.svg 呈现，不向 provider 发无效请求
        if (!img_valid) {
            if (image.source != "")
                image.source = "";
            return;
        }

        image.source = "";
        image.source = "image://data/" + img_index;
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
                    'ctx'                    : get_ctx()                   ,
                    'title'                  : root.title                  ,
                    'img_index'              : root.img_index              ,
                    'is_hide_name'           : root.is_hide_name           ,
                    'is_hide_border'         : root.is_hide_border         ,
                    'is_show_effect_setting' : root.is_show_effect_setting ,
                    'parameters'             : root.parameters             ,
                    'effect_file'            : root.effect_file            ,
                }
            }
        }

        return ctx;
    }

    function set_widget_ctx(ctx) {
        effect_loader.first_load = true;
        __set_ctx__(root, ctx.ctx);

        for (var i = 0; i < root.parameters.length; i++) {
            effect_loader.item.parameters.get(i).value = root.parameters[i];
        }
        update_img_valid();
    }
}
