#ifndef TCPSERVERINTERFACE_H
#define TCPSERVERINTERFACE_H

// TCP 服务端接口插件：监听端口、接受多客户端；下行 send 发往“当前连接”选中的客户端。
// 继承 DataInterfaceBase（线程/50ms 下行泵由基类承载）。
// 多客户端建模：dynamicOptions("current_client") 给出 ["client0", ...]，客户端增减时
// emit optionsChanged("current_client")；当前选中索引经 config_["current_client"] 设置。

#include "datainterfacebase.h"
#include <QTcpServer>
#include <QTcpSocket>
#include <QList>

class TcpServerInterface;

// io 线程上的信号承接者（亲和 io 线程，同既有 IOSlotsObj 模式）。
class TcpServerIOSlotsObj : public QObject
{
    Q_OBJECT
public:
    explicit TcpServerIOSlotsObj(TcpServerInterface *owner) : owner_(owner) {}
public slots:
    void newConnectionSlot();
    void disconnectedSlot();
    void readyReadSlot();
private:
    TcpServerInterface *owner_;
};

class TcpServerInterface : public DataInterfaceBase
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "VOFA+.Plugin.TcpServerInterface")
public:
    explicit TcpServerInterface(QObject *parent = nullptr);
    ~TcpServerInterface();

    QString displayName() const override;
    QString configSchema() const override;
    void setConfig(const QVariantMap &cfg) override;
    QStringList dynamicOptions(const QString &key) const override;
    void send(const QByteArray &data) override;

    void initialization() override;
    void deinitialization() override;

    // 供 io 线程信号承接者访问
    QTcpServer *server() { return server_; }
    QList<QTcpSocket *> *clients() { return &clients_; }
    TcpServerIOSlotsObj *io_slots_obj() { return io_slots_obj_; }

private:
    void startServer();
    void stopServer();
    void handleNewConnection();
    void handleDisconnected();
    void handleReadyRead();
    void set_current_client_id(int value);

    TcpServerIOSlotsObj *io_slots_obj_ = nullptr;
    QTcpServer *server_ = nullptr;
    QList<QTcpSocket *> clients_;
    int current_client_id_ = 0;

    friend class TcpServerIOSlotsObj;
};

#endif // TCPSERVERINTERFACE_H
