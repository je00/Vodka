TEMPLATE = subdirs
CONFIG += ordered
SUBDIRS += firewater \
    justfloat \
    rawdata


# CONFIG(release, debug|release) {
#     target.path = C:/vofa+_publish/plugins/dataengines
#     target.files =  $$OUT_PWD/release/firewater/firewater.dll
# }
# else {
#     target.path = C:/vofa+_publish/plugins/dataengines
#     target.files =  $$OUT_PWD/debug/firewater/firewater.dll
# }
# INSTALLS += target

win32 {
    target.files = ./generated/*.json
    target.path = C:/vofa+_publish/plugins/dataengines
    INSTALLS += target
}

macx {
    target.files = ./generated/*.json
    target.path = /Users/je0000/vofa+_publish/plugins/dataengines
    INSTALLS += target
}

unix:!macx {
    target.files = ./generated/*.json
    target.path = /home/je00/vofa+_publish/plugins/dataengines
    INSTALLS += target
}
