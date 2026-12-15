#ifndef DATAINTERFACEINTERFACE_H
#define DATAINTERFACEINTERFACE_H

// 数据接口插件 ABI（镜像 dataengineinterface.h 的两层 IID 方案）。
// 不得 include datahub.h —— 插件与 DataHub 解耦，靠下面的窄抽象 IDataSink 通信，
// app 侧实现适配器(DataHubSink)。跨 DLL 用 qint64 epochMs 而非 QDateTime。

#include <QtCore>
#include <QVariantMap>
#include <QByteArray>
#include <QString>
#include <QStringList>

class DataInterfacePlugin;

// 窄数据汇：插件收到的字节、已发回显、错误、心跳、下行泵都经此抽象交给 app。
class IDataSink
{
public:
    virtual ~IDataSink() {}
    virtual void putRawData(const char *data, int count, qint64 epochMs) = 0; // 收 -> 数据引擎
    virtual void reportSent(const QByteArray &data) = 0;       // -> PutSentData（带 is_sending_file 守卫）
    virtual void putError(const QByteArray &msg) = 0;          // -> PutErrorData
    virtual void setHeartBeat(bool beat) = 0;                  // -> set_heart_beat
    virtual void pumpDownlink(DataInterfacePlugin *plugin) = 0;// 跑原 TickTimerOut 体，调 plugin->send/setTimerMs
};

// 数据接口插件契约。具体插件是 QObject（支持 QPluginLoader + 信号），
// 但接口本身保持 POD 化（非 QObject）—— 与数据引擎一致。
class DataInterfacePlugin
{
public:
    virtual ~DataInterfacePlugin() {}

    virtual QString displayName() const = 0;       // 下拉显示名（已按界面语言）
    virtual QString configSchema() const = 0;      // 通用表单 JSON schema
    virtual QVariantMap config() const = 0;        // 当前配置键值
    virtual void setConfig(const QVariantMap &cfg) = 0;
    virtual QStringList dynamicOptions(const QString &key) const = 0;            // 如 "port" -> 可用串口
    virtual QVariant invokeAction(const QString &action, const QVariantMap &args = QVariantMap()) = 0; // 如 "refresh_ports"
    virtual void setDataSink(IDataSink *sink) = 0;

    virtual void open() = 0;
    virtual void close() = 0;                       // 异步：请求停，立即返回（QML 连接按钮用，不卡 UI）
    virtual void stopAndWait() = 0;                 // 同步：停并 join io 线程（拆插件/释放 sink 前必须调）
    virtual bool isConnected() const = 0;
    virtual void send(const QByteArray &data) = 0;
    virtual void setTimerMs(int ms) = 0;           // 下行泵调步进（50ms IO 定时器）
};

#define DataInterfacePlugin_iid "VOFA+.Plugin.DataInterfacePlugin"

QT_BEGIN_NAMESPACE
Q_DECLARE_INTERFACE(DataInterfacePlugin, DataInterfacePlugin_iid)
QT_END_NAMESPACE

#endif // DATAINTERFACEINTERFACE_H
