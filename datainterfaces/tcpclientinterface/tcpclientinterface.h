#ifndef TCPCLIENTINTERFACE_H
#define TCPCLIENTINTERFACE_H

// TCP 客户端数据接口插件。
// 继承 DataInterfaceBase（线程/50ms 下行泵由基类承载）；socket 在 io 线程的 IOSlotsObj 上收发。

#include "datainterfacebase.h"
#include <QTcpSocket>

class TcpClientInterface;

// io 线程亲和的 socket 事件承接者（同既有 IOSlotsObj 模式）。
// 下行 50ms 定时器由 DataInterfaceBase 承载，这里只接 socket 信号。
class TcpClientIOSlotsObj : public QObject
{
    Q_OBJECT
public:
    explicit TcpClientIOSlotsObj(TcpClientInterface *owner) : owner_(owner) {}
public slots:
    void connectedSlot();
    void disconnectedSlot();
    void readyReadSlot();
    void handleError(QAbstractSocket::SocketError error);
private:
    TcpClientInterface *owner_;
};

class TcpClientInterface : public DataInterfaceBase
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "VOFA+.Plugin.TcpClientInterface")
public:
    explicit TcpClientInterface(QObject *parent = nullptr);

    QString displayName() const override;
    QString configSchema() const override;
    void send(const QByteArray &data) override;

    void initialization() override;
    void deinitialization() override;

    QTcpSocket *socket() { return socket_; }

private:
    // 由 IOSlotsObj 在 io 线程回调（访问 sink_/connected_/socket_）
    void onConnected();
    void onDisconnected();
    void onReadyRead();
    void onSocketError();

    TcpClientIOSlotsObj *io_slots_obj_ = nullptr;
    QTcpSocket *socket_ = nullptr;

    friend class TcpClientIOSlotsObj;
};

#endif // TCPCLIENTINTERFACE_H
