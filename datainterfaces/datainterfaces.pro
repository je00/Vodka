# 直接打开时构建全部接口。各插件工程也包含本文件，共用 SDK 和输出目录。
!equals(TEMPLATE, lib) {
    TEMPLATE = subdirs
    SUBDIRS = virtualinterface \
              serialinterface \
              udpinterface \
              tcpclientinterface \
              tcpserverinterface \
              btsppinterface \
              btbleinterface
} else {
    CONFIG += plugin c++17
    DEFINES += QT_DEPRECATED_WARNINGS
    greaterThan(QT_MAJOR_VERSION, 5): QT += core5compat
    msvc {
        QMAKE_CXXFLAGS += /FS /utf-8
        DEFINES += UNICODE _UNICODE
    }

    INCLUDEPATH += $$PWD/shared
    SOURCES += $${TARGET}.cpp \
               $$PWD/shared/datainterfacebase.cpp \
               $$PWD/shared/commonthread.cpp
    HEADERS += $${TARGET}.h \
               $$PWD/shared/datainterfacebase.h \
               $$PWD/shared/commonthread.h \
               $$PWD/shared/datainterfaceinterface.h

    # 单独构建一个插件时，父工程没有对应的构建目录。
    buildRoot = $$shadowed($$PWD)
    isEmpty(buildRoot): buildRoot = $$OUT_PWD
    DESTDIR = $$buildRoot/plugins/datainterfaces
}
