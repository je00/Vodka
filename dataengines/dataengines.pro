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

target.files = ./generated/*.json
target.path = C:/vofa+_publish/plugins/dataengines
INSTALLS += target
