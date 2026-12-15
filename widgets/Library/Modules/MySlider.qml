import QtQuick 2.0
import QtQuick.Controls 2.5
import MyModules 1.0
import "."

Slider {
    id: root
    snapMode: Slider.SnapAlways
    touchDragThreshold: g_settings.applyHScale(100)
    hoverEnabled: true
    height: g_settings.applyHScale(16)
    width: g_settings.applyHScale(120)
    pressed: slider_mouse.pressed /*|| keys_pressed*/
    property color color1: appTheme.lineColor
    property color color2: appTheme.mainColor
    property bool input_enabled: true
    property bool __cancel_input_pulse: false
    property int __cancel_input_generation: 0
    readonly property bool __input_surface_visible:
        input_enabled && !__cancel_input_pulse
    property real mouseValue:
    {
        return Math.max(from,
                        Math.min(to,
                                 (root.from + root.stepSize
                                  * mytools.math_trunc(
                                      step_count * (slider_mouse.mouseX - root.leftPadding) /
                                      (root.width - root.leftPadding -root.rightPadding)
                                      )
                                  ).toFixed(step_decimals)
                                 )
                        )
    }
    property int step_decimals:{
        var stepSize_str = "" + stepSize;
        (stepSize_str.indexOf(".")<0?
             0:(stepSize_str.length -
                stepSize_str.indexOf(".") - 1))
    }
    property int step_count: mytools.math_trunc((root.to - root.from) / root.stepSize);
    leftPadding: handle.width/2
    rightPadding: handle.width/2
    topPadding: 0
    bottomPadding: 0

    function cancel_input() {
        var generation = ++__cancel_input_generation;
        // MouseArea 退出可见树会显式释放当前 grab；数值保持不变。
        __cancel_input_pulse = true;
        root.focus = false;
        Qt.callLater(function() {
            if (generation === root.__cancel_input_generation)
                root.__cancel_input_pulse = false;
        });
    }

    onInput_enabledChanged: {
        if (!input_enabled)
            cancel_input();
    }

    background: Rectangle {
        x: root.leftPadding
        y: root.topPadding + root.height / 2 - height / 2
        width: root.width - root.leftPadding -root.rightPadding
        height: root.height/4
        radius: height/2
        color: color1

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: handle.x + handle.width*1/4
            height: parent.height*1.5 + border.width
            color: color2
            radius: height/2
            //            border.width: g_settings.applyVScale(1)
            //            border.color: appTheme.bgColor
        }
    }

    handle: Item {
        x: root.leftPadding + root.visualPosition * (root.width - root.leftPadding -root.rightPadding)
           - width/2
        y: root.topPadding + root.height / 2 - height / 2
        width: root.height
        height: root.height

        MyRipple {
            pressed: slider_mouse.pressed
            active: slider_mouse.pressed || slider_mouse.containsMouse
        }

        Rectangle {
            id: circle
            anchors.fill: parent
            color: (slider_mouse.pressed||slider_mouse.containsMouse)?color2:color1
            radius: width/2
            scale: slider_mouse.pressed ? 0.9 : 1

            Behavior on scale {
                NumberAnimation {
                    duration: 100
                }
            }
            layer.effect: MyDropShadow {
            }

            layer.enabled: !(slider_mouse.pressed || slider_mouse.containsMouse)
        }

    }
    MyMouseArea {
        id: slider_mouse
        visible: root.__input_surface_visible
        hoverEnabled: true
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: {
            if (root.__input_surface_visible && pressed) {
                root.value = mouseValue
            }
        }
        onWheel: {
            if (!root.__input_surface_visible) {
                wheel.accepted = true;
                return;
            }
            if (wheel.angleDelta.y > 0)
                increase();
            else
                decrease();
        }
        onContainsMouseChanged: {
            if (containsMouse) {
                focus_on(root);
            }
        }
    }

    onPressedChanged: {
        if (root.__input_surface_visible && pressed) {
            root.value = mouseValue;
        }
    }

    Keys.enabled: root.__input_surface_visible
    Keys.onPressed: {
        if (!root.__input_surface_visible) {
            event.accepted = true;
            return;
        }
        switch (event.key) {
        case Qt.Key_Left:
            decrease();
            break;
        case Qt.Key_Right:
            increase();
            break;
        }
        event.accepted = true;
    }
}

