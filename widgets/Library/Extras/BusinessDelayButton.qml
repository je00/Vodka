/****************************************************************************
**
** Copyright (C) 2016 The Qt Company Ltd.
** Contact: https://www.qt.io/licensing/
**
** 本文件基于 Qt Quick Extras DelayButton 的状态机，并按 GNU Lesser
** General Public License version 3 使用。
**
****************************************************************************/

import QtQml 2.14 as Qml
import QtQuick 2.12
import QtQuick.Controls 1.4

Button {
    id: root

    readonly property alias progress: root.__progress
    property int delay: 3000
    property bool canceling: false
    signal activated

    property real __progress: 0.0
    // 鼠标或空格键的原始按住态；移出按钮时 pressed 变 false，但仍属同一次按住。
    readonly property bool __held: __behavior
                                   ? (__behavior.pressed || __behavior.keyPressed)
                                   : false
    property bool __hold_active: false
    // 本次按住开始时已激活：只有原地松手（clicked）才关闭。
    property bool __release_closes: false

    on__HeldChanged: {
        if (!__held)
            __hold_active = false;
    }

    Behavior on __progress {
        id: progress_behavior

        NumberAnimation {
            id: progress_animation
        }
    }

    Qml.Binding {
        // 与 Qt 原生 DelayButton 一致：checked 完全由延时状态机控制。
        target: root
        property: "checkable"
        value: false
        restoreMode: Qml.Binding.RestoreBinding
    }

    onProgressChanged: {
        if (!canceling && __progress === 1.0) {
            checked = true;
            activated();
        }
    }

    onCheckedChanged: {
        if (checked) {
            if (__progress < 1) {
                progress_behavior.enabled = false;
                __progress = 1;
                progress_behavior.enabled = true;
            }
        } else {
            __reset_progress();
        }
    }

    onPressedChanged: {
        if (canceling)
            return;

        if (pressed && !__hold_active) {
            __hold_active = true;
            __release_closes = checked;
        }

        // 已激活态按下不动作，关闭交给 onClicked。
        if (checked)
            return;

        if (pressed) {
            progress_animation.duration = Math.max(0, (1 - __progress) * delay);
            __progress = 1;
        } else {
            // 读条未满就松手或移出按钮：立即回零，不激活也不发指令。
            __reset_progress();
        }
    }

    // clicked 只在指针仍在按钮内松手（或空格键松开）时到达；按下后移出再松手不会关闭。
    onClicked: {
        var close = __release_closes && checked && !canceling;
        __release_closes = false;
        if (close)
            checked = false;
    }

    function __reset_progress() {
        // 关掉 Behavior 再写值会停掉进行中的读条动画（动画挂在 Behavior 下，不能单独 stop）。
        progress_behavior.enabled = false;
        __progress = 0;
        progress_behavior.enabled = true;
    }

    function cancelInteraction() {
        if (canceling)
            return;

        canceling = true;
        __release_closes = false;
        if (__behavior) {
            __behavior.keyPressed = false;
            // 隐藏内部 MouseArea 会撤销抓取并走 canceled，不会合成 released。
            __behavior.visible = false;
        }
        if (!checked)
            __reset_progress();

        Qt.callLater(function() {
            if (__behavior)
                __behavior.visible = true;
            root.canceling = false;
        });
    }
}
