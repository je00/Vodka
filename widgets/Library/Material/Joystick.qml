/****************************************************************************
**
** Copyright (C) 2017 The Qt Company Ltd.
** Contact: http://www.qt.io/licensing/
**
** This file is part of the Qt Quick Controls 2 module of the Qt Toolkit.
**
** $QT_BEGIN_LICENSE:LGPL3$
** Commercial License Usage
** Licensees holding valid commercial Qt licenses may use this file in
** accordance with the commercial license agreement provided with the
** Software or, alternatively, in accordance with the terms contained in
** a written agreement between you and The Qt Company. For licensing terms
** and conditions see http://www.qt.io/terms-conditions. For further
** information use the contact form at http://www.qt.io/contact-us.
**
** GNU Lesser General Public License Usage
** Alternatively, this file may be used under the terms of the GNU Lesser
** General Public License version 3 as published by the Free Software
** Foundation and appearing in the file LICENSE.LGPLv3 included in the
** packaging of this file. Please review the following information to
** ensure the GNU Lesser General Public License version 3 requirements
** will be met: https://www.gnu.org/licenses/lgpl.html.
**
** GNU General Public License Usage
** Alternatively, this file may be used under the terms of the GNU
** General Public License version 2.0 or later as published by the Free
** Software Foundation and appearing in the file LICENSE.GPL included in
** the packaging of this file. Please review the following information to
** ensure the GNU General Public License version 2.0 requirements will be
** met: http://www.gnu.org/licenses/gpl-2.0.html.
**
** $QT_END_LICENSE$
**
****************************************************************************/

import QtQuick 2.14
import QtQuick.Controls.Private 1.0
import QtQuick.Controls 2.14
//import QtQuick.Controls.Material 2.12
//import QtQuick.Controls.Material.impl 2.12
import MyModules 1.0

Control {
    id: control
    property real positionX: 0.5
    property real positionY: 0.5
    property real xValue
    property real yValue
    property real mouseXValueOrigin
    property real mouseYValueOrigin
    property bool input_enabled: true
    property bool __cancel_input_pulse: false
    property int __cancel_input_generation: 0
    readonly property bool __input_surface_visible:
        input_enabled && !__cancel_input_pulse
    property bool pressed:
        __input_surface_visible && mouseArea.pressed && isMouseInHandle()
    property real from: -1
    property real to: 1
    property real stepSize: 0.1
    property color color: appTheme.mainColor
    property color handleColor: appTheme.mainColor
    property real customScale: 1
    property real mouseXValue: mouseXValueOrigin.toFixed(stepDecimals)
    property real mouseYValue: mouseYValueOrigin.toFixed(stepDecimals)
    property int stepDecimals:{
        var stepSize_str = "" + stepSize;
        (stepSize_str.indexOf(".")<0?
             0:(stepSize_str.length -
                stepSize_str.indexOf(".") - 1))
    }
    property bool boundEnabled: true
    signal valueChanged();

    function cancel_input() {
        var generation = ++__cancel_input_generation;
        // MouseArea 退出可见树会释放 grab；回中只更新本地视觉，不发 valueChanged。
        __cancel_input_pulse = true;
        mouseArea.clear_press_state();
        control.focus = false;
        if (boundEnabled)
            resetCenter(false);
        Qt.callLater(function() {
            if (generation === control.__cancel_input_generation)
                control.__cancel_input_pulse = false;
        });
    }

    onInput_enabledChanged: {
        if (!input_enabled)
            cancel_input();
    }

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)


    background: Rectangle {
        antialiasing: true
        implicitWidth: g_settings.applyHScale(100)
        implicitHeight: g_settings.applyVScale(100)

        x: control.width / 2 - width / 2
        y: control.height / 2 - height / 2
        width: Math.min(control.width, control.height)
        height: width
        color: "transparent"
        radius: width / 2

        opacity: control.enabled?1:0.7
        border.color: control.color
        border.width: Math.max(g_settings.applyHScale(2), width * 0.02)
    }

    property Item handle: SliderHandle {
        handleHasFocus: control.visualFocus
        handlePressed: control.pressed
        handleHovered: control.hovered && isMouseInHandle()
        ratio: 0.25
        parent: control
        x: {
            if (mouseArea.pressed || !boundEnabled) {
                control.background.x + control.background.width * control.positionX - control.handle.width / 2
            } else {
                control.background.x + control.background.width / 2 - control.handle.width / 2
            }
        }
        y: {
            if (mouseArea.pressed || !boundEnabled) {
                control.background.y + control.background.height * control.positionY - control.handle.height / 2
            } else {
                control.background.y + control.background.height / 2 - control.handle.height / 2
            }
        }
    }

    MyMouseArea {
        id: mouseArea
        visible: control.__input_surface_visible
        property real mouseXPressed: -1
        property real mouseYPressed: -1
        property real handleXPressed: -1
        property real handleYPressed: -1
        acceptedButtons: Qt.LeftButton
        cursorShape: isMouseInHandle()?Qt.PointingHandCursor:Qt.ArrowCursor
        hoverEnabled: true
        parent: control.background.parent
        anchors.centerIn: parent
        width: background.width
        height: background.height

        function clear_press_state() {
            mouseXPressed = -1;
            mouseYPressed = -1;
            handleXPressed = -1;
            handleYPressed = -1;
        }

        function updateTargetPosition() {
            if (!control.__input_surface_visible)
                return;
            var centerHandleX = handleXPressed + handle.width/2;
            var centerHandleY = handleYPressed + handle.height/2;

            var mouseXFixed = mouseX - (mouseXPressed - centerHandleX);
            var mouseYFixed = mouseY - (mouseYPressed - centerHandleY);
            var angle;
            var mouseXInCoord = mouseXFixed - width/2;
            var mouseYInCoord = height/2 - mouseYFixed;

            var targetX, targetY;
            if (mouseXInCoord === 0) {
                if (mouseYInCoord === 0)
                    angle = 0;
                else if (mouseYInCoord > 0)
                    angle = Math.PI/2;
                else if (mouseYInCoord < 0)
                    angle = -Math.PI/2;
            } else {
                angle = Math.atan(mouseYInCoord/mouseXInCoord);
                if (mouseXInCoord < 0) {
                    angle = Math.PI + angle;
                }
            }
            var cos = Math.cos(angle)* background.width /2;
            var sin = Math.sin(angle)* background.height /2;
            if (cos > 0) {
                targetX = Math.min(mouseXFixed, width/2 + cos);
            } else {
                targetX = Math.max(mouseXFixed, width/2 + cos);
            }

            if (sin > 0) {
                targetY = Math.max(mouseYFixed, height/2 - sin);
            } else {
                targetY = Math.min(mouseYFixed, height/2 - sin);
            }

            var point = valueFromPoint(targetX, targetY);

            if (mouseArea.pressed) {
                var changed = (xValue !== point.x || yValue !== point.y);
                xValue = point.x;
                yValue = point.y;

                var range = control.to - control.from;

                // control.positionX = targetX / width;
                // control.positionY = targetY / height;
                control.positionX = (xValue - control.from) / range;
                control.positionY = (control.to - yValue) / range;
                // control.positionY = targetY / height;

                control.valueChanged();
            }
            mouseXValueOrigin = point.x;
            mouseYValueOrigin = point.y;
        }

        onPositionChanged: {
            if (mouseXPressed < 0 || mouseYPressed < 0)
                return;
            if (mouseXPressed === mouseX && mouseYPressed === mouseY)
                return;
            updateTargetPosition();
        }
        onPressed: {
            if (!control.__input_surface_visible) {
                mouse.accepted = true;
                return;
            }
            if (!isMouseInHandle())
                return;
            mouseXPressed = mouseX;
            mouseYPressed = mouseY;
            handleXPressed = handle.x;
            handleYPressed = handle.y;
            updateTargetPosition();
        }

        onReleased: {
            clear_press_state();
            if (boundEnabled) {
                resetCenter();
            }

        }
        onCanceled: clear_press_state()
    }

    onBoundEnabledChanged: {
        resetCenter();
    }

    function resetCenter(notify=true) {
        var xTarget = control.from + (control.to - control.from)/2;
        var yTarget = xTarget;
        var changed = (xValue !== xTarget || yValue !== yTarget);

        control.positionX = 0.5;
        control.positionY = 0.5;
        xValue = xTarget;
        yValue = yTarget;

        if (changed && notify)
            control.valueChanged();
    }

    function bound(val) {
        return Math.max(control.from, Math.min(control.to, val));
    }

    function adjustToMultiple(num, multiple, method = 'round') {
        const operations = {
            round: Math.round,
            ceil: Math.ceil,
            floor: Math.floor
        };
        const operation = operations[method] || Math.round;
        return operation(num / multiple) * multiple;
    }

    function valueFromPoint(x, y)
    {
        var yy = background.height - y;
        var xx = x;

        var range = control.to - control.from;
        var xValue = (control.from + range * xx / background.width);
        var yValue = (control.from + range * yy / background.height);
        xValue = adjustToMultiple(xValue, stepSize);
        yValue = adjustToMultiple(yValue, stepSize);
        return Qt.point(bound(xValue), bound(yValue));
    }

    function isMouseInHandle() {
        var centerHandleX = handle.x + handle.width/2;
        var centerHandleY = handle.y + handle.height/2;
        if (mouseArea.mouseX < centerHandleX - handle.width/2)
            return false;
        if (mouseArea.mouseY < centerHandleY - handle.height/2)
            return false;
        if (mouseArea.mouseX > centerHandleX + handle.width/2)
            return false;
        if (mouseArea.mouseY > centerHandleY + handle.height/2)
            return false;
        return true;
    }
}
