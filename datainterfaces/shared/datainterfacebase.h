#ifndef DATAINTERFACEBASE_H
#define DATAINTERFACEBASE_H

// DataInterfaceBase —— 数据接口插件基类，承载线程/生命周期：
// io_thread_ 上跑 io_routine：initialization → io_event_loop_->exec() 循环 → deinitialization。
// 50ms timer_ 每 tick 经 io 线程亲和的 TimerPump 回调 sink_->pumpDownlink(this)（下行泵在 app 侧）。
// 5 个现有子类几乎不改地继承它（socket/IOSlotsObj 仍由子类在 initialization 里建，跑在 io 线程）。

#include <QObject>
#include <QTimer>
#include <QEventLoop>
#include "datainterfaceinterface.h"
#include "commonthread.h"

class DataInterfaceBase;

// 50ms 定时器 tick 的承接者：必须创建在 io 线程上（亲和 io 线程），
// 否则 timer→slot 走队列连接跨回主线程，破坏“下行/收发都在 io 线程”的模型。
class DataInterfaceTimerPump : public QObject
{
    Q_OBJECT
public:
    explicit DataInterfaceTimerPump(DataInterfaceBase *owner) : owner_(owner) {}
public slots:
    void onTick();
private:
    DataInterfaceBase *owner_;
};

class DataInterfaceBase : public QObject, public DataInterfacePlugin
{
    Q_OBJECT
    Q_INTERFACES(DataInterfacePlugin)
public:
    explicit DataInterfaceBase(QObject *parent = nullptr);
    virtual ~DataInterfaceBase();

    // ── DataInterfacePlugin 默认实现（子类按需覆盖；displayName/configSchema/send 仍纯虚） ──
    QVariantMap config() const override { return config_; }
    // 合并式（非替换）：QML 通用表单按字段逐键写回 setConfig(idx,{key:val})，
    // 替换会抹掉其它键。子类覆盖时应先调本基类版完成合并。
    void setConfig(const QVariantMap &cfg) override
    {
        for (auto it = cfg.constBegin(); it != cfg.constEnd(); ++it)
            config_.insert(it.key(), it.value());
        emit configChanged();
    }
    QStringList dynamicOptions(const QString &key) const override { Q_UNUSED(key); return QStringList(); }
    QVariant invokeAction(const QString &action, const QVariantMap &args = QVariantMap()) override
    { Q_UNUSED(action); Q_UNUSED(args); return QVariant(); }
    void setDataSink(IDataSink *sink) override { sink_ = sink; }
    bool isConnected() const override { return connected_; }
    void setTimerMs(int ms) override { set_timer_ms(ms); }

    void open() override;
    void close() override;
    void stopAndWait() override;

    // ── 线程/生命周期（子类覆盖时须先调基类版） ──
    // 【强制契约】子类覆盖 initialization() 须第一步调用基类版本建立退出通道并启动定时器，
    // 且返回前不得做任何同步阻塞调用，connect 一律用异步形式。open() 的重连依赖此契约
    // 保证 wait() 短暂有界；违反它会让主线程在重连时长时间挂起。
    virtual void initialization();
    virtual void deinitialization();
    virtual void io_loop();

signals:
    void connectedChanged();
    void configChanged();
    void optionsChanged(QString key);
    void need_close();   // 内部：跨线程安全退出 io 事件循环

protected:
    void set_timer_ms(int ms);
    void onDownlinkTick();              // TimerPump 调用 -> sink_->pumpDownlink(this)
    static void io_routine(void *obj);

    IDataSink *sink_ = nullptr;
    QVariantMap config_;
    bool connected_ = false;

    QTimer *timer_ = nullptr;
    QEventLoop *io_event_loop_ = nullptr;
    bool io_looping_ = false;
    CommonThread io_thread_;
    DataInterfaceTimerPump *timer_pump_ = nullptr;

    friend class DataInterfaceTimerPump;
};

#endif // DATAINTERFACEBASE_H
