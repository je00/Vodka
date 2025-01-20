QT       -= gui

TARGET = firewater
TEMPLATE = lib

DEFINES += PRINTF_LIBRARY

SOURCES += \
        firewater.cpp

HEADERS += \
        firewater.h \
        ../shared/dataengineinterface.h

INCLUDEPATH += \
    ../shared/

# 指定生成目录
DESTDIR = $$OUT_PWD
# 部署规则
target.files = $$DESTDIR/$${TARGET}.dll
target.path = C:/vofa+_publish/plugins/dataengines
INSTALLS += target

# 如果自动部署失败，尝试通过 POST_LINK 进行拷贝
# QMAKE_POST_LINK += copy /y $$OUT_PWD\\release\\$${TARGET}.dll C:\\vofa+_publish\\plugins\\dataengines
