#ifndef SERIALINTERFACE_H
#define SERIALINTERFACE_H

// 串口接口插件：继承 DataInterfaceBase、收发走 sink_、参数走 config_。
// 端口名经 dynamicOptions("port")，刷新经 invokeAction("refresh_ports")。
// DTR/RTS/Break 保留“端口已开则实时生效，否则缓存”的原行为。

#include "datainterfacebase.h"
#include <QtSerialPort/QSerialPort>
#include <QtSerialPort/QSerialPortInfo>

class SerialInterface;

// io 线程上承接串口 readyRead/error（亲和 io 线程，同既有 IOSlotsObj 模式）。
class SerialIOSlotsObj : public QObject
{
    Q_OBJECT
public:
    explicit SerialIOSlotsObj(void *owner) : owner_(owner) {}
public slots:
    void readyReadSlot();
    void handleError(QSerialPort::SerialPortError error);
private:
    void *owner_;
};

class SerialInterface : public DataInterfaceBase
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "VOFA+.Plugin.SerialInterface")
public:
    explicit SerialInterface(QObject *parent = nullptr);

    QString displayName() const override;
    QString configSchema() const override;
    void setConfig(const QVariantMap &cfg) override;
    QStringList dynamicOptions(const QString &key) const override;
    QVariant invokeAction(const QString &action, const QVariantMap &args = QVariantMap()) override;

    void send(const QByteArray &data) override;
    void initialization() override;
    void deinitialization() override;

    QSerialPort *serial() { return serial_; }

public slots:
    void onDtrChanged(bool v);
    void onRtsChanged(bool v);
    void onBreakChanged(bool v);

private:
    void connectCom();
    void disconnectCom();
    void handleReadyRead();                                   // io 线程：读串口 → sink_->putRawData
    void handleSerialError(QSerialPort::SerialPortError err); // io 线程：报错 + close

    SerialIOSlotsObj *io_slots_obj_ = nullptr;
    QSerialPort *serial_ = nullptr;

    friend class SerialIOSlotsObj;
};

#endif // SERIALINTERFACE_H
