#ifndef UDPINTERFACE_H
#define UDPINTERFACE_H

// UDP 数据接口插件：继承 DataInterfaceBase（线程/50ms 下行泵由基类承载）。
// socket 与内层 IOSlotsObj 在 io 线程的 initialization() 中创建，收发都在 io 线程。

#include "datainterfacebase.h"
#include <QUdpSocket>
#include <QHostAddress>
#include <QtCore>

class UdpInterface;

// io 线程上承接 socket 信号（亲和 io 线程，同既有 IOSlotsObj 模式）。
class UdpInterfaceIOSlotsObj : public QObject
{
    Q_OBJECT
public:
    explicit UdpInterfaceIOSlotsObj(void *parent_obj) : parent_obj_(parent_obj) {}
public slots:
    void connectedSlot();
    void disconnectedSlot();
    void readyReadSlot();
    void handleError(QAbstractSocket::SocketError error);
private:
    void *parent_obj_;
};

class UdpInterface : public DataInterfaceBase
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "VOFA+.Plugin.UdpInterface")
public:
    explicit UdpInterface(QObject *parent = nullptr);

    QString displayName() const override;
    QString configSchema() const override;
    void send(const QByteArray &data) override;

    void initialization() override;
    void deinitialization() override;
    void close() override;

    QUdpSocket *socket() { return socket_; }
    IDataSink *sink() { return sink_; }

private:
    void startUdp();
    void stopUdp();

    UdpInterfaceIOSlotsObj *io_slots_obj_ = nullptr;
    QUdpSocket *socket_ = nullptr;
    QHostAddress remote_addr_;

    friend class UdpInterfaceIOSlotsObj;
};

#endif // UDPINTERFACE_H
