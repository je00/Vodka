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
            progress_behavior.enabled = false;
            __progress = 0;
            progress_behavior.enabled = true;
        }
    }

    onPressedChanged: {
        if (canceling)
            return;

        if (checked) {
            if (pressed)
                checked = false;
        } else {
            var effective_delay = pressed ? delay : delay * 0.3;
            progress_animation.duration = Math.max(
                        0,
                        (pressed ? 1 - __progress : __progress)
                        * effective_delay);
            __progress = pressed ? 1 : 0;
        }
    }

    function cancelInteraction() {
        if (canceling)
            return;

        canceling = true;
        if (__behavior) {
            __behavior.keyPressed = false;
            // 隐藏内部 MouseArea 会撤销抓取并走 canceled，不会合成 released。
            __behavior.visible = false;
        }
        progress_animation.stop();
        progress_behavior.enabled = false;
        if (!checked)
            __progress = 0;
        progress_behavior.enabled = true;

        Qt.callLater(function() {
            if (__behavior)
                __behavior.visible = true;
            root.canceling = false;
        });
    }
}
