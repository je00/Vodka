#include "udpinterface.h"

#include <QCoreApplication>
#include <QDateTime>

UdpInterface::UdpInterface(QObject *parent)
    : DataInterfaceBase(parent)
{
    // 默认配置（键名与旧 QML udp_parameters 对齐，便于持久化平滑迁移）
    config_["remote_ip"] = "127.0.0.1";
    config_["remote_port"] = "1346";
    config_["local_port"] = "1347";
}

QString UdpInterface::displayName() const
{
    return QStringLiteral("UDP");
}

QString UdpInterface::configSchema() const
{
    return QStringLiteral(R"({
  "category": "网络",
  "description": "绑定本地端口接收数据，向远程 IP 与端口发送",
  "fields": [
    {
      "key": "remote_ip",
      "type": "text",
      "label": "远程IP",
      "default": "127.0.0.1"
    },
    {
      "key": "remote_port",
      "type": "text",
      "label": "远程端口",
      "default": "1346"
    },
    {
      "key": "local_port",
      "type": "text",
      "label": "本地端口",
      "default": "1347"
    }
  ]
})");
}

void UdpInterface::startUdp()
{
    remote_addr_ = QHostAddress(config_.value("remote_ip").toString());
    quint16 local_port = static_cast<quint16>(config_.value("local_port").toString().toInt());
    socket_->bind(QHostAddress::AnyIPv4, local_port);
    connected_ = true;
    emit connectedChanged();
}

void UdpInterface::stopUdp()
{
    if (socket_)
        socket_->close();
    connected_ = false;
    emit connectedChanged();
}

void UdpInterface::send(const QByteArray &data)
{
    if (!connected_) {
        if (sink_)
            sink_->putError(QCoreApplication::translate("DataInterface", "UdpInterface - 套接字未连接。").toUtf8());
        return;
    }
    if (sink_)
        sink_->setHeartBeat(true);

    quint16 remote_port = static_cast<quint16>(config_.value("remote_port").toString().toInt());
    socket_->writeDatagram(data, data.size(), remote_addr_, remote_port);

    if (sink_)
        sink_->reportSent(data);
}

void UdpInterface::initialization()
{
    DataInterfaceBase::initialization();
    io_slots_obj_ = new UdpInterfaceIOSlotsObj(this);
    socket_ = new QUdpSocket();
    connect(socket_, SIGNAL(connected()), io_slots_obj_, SLOT(connectedSlot()));
    connect(socket_, SIGNAL(disconnected()), io_slots_obj_, SLOT(disconnectedSlot()));
    connect(socket_, SIGNAL(readyRead()), io_slots_obj_, SLOT(readyReadSlot()));
    connect(socket_, SIGNAL(error(QAbstractSocket::SocketError)), io_slots_obj_,
            SLOT(handleError(QAbstractSocket::SocketError)));

    connect(socket_, SIGNAL(disconnected()), io_event_loop_, SLOT(quit()));
    connect(this, SIGNAL(need_close()), io_event_loop_, SLOT(quit()));

    startUdp();
}

void UdpInterface::deinitialization()
{
    stopUdp();
    delete io_slots_obj_;
    io_slots_obj_ = nullptr;
    delete socket_;
    socket_ = nullptr;
    DataInterfaceBase::deinitialization();
}

void UdpInterface::close()
{
    DataInterfaceBase::close();
}

// ── IOSlotsObj 槽（io 线程） ──
void UdpInterfaceIOSlotsObj::connectedSlot()
{
    UdpInterface *du = static_cast<UdpInterface *>(parent_obj_);
    du->connected_ = true;
    emit du->connectedChanged();
}

void UdpInterfaceIOSlotsObj::disconnectedSlot()
{
    UdpInterface *du = static_cast<UdpInterface *>(parent_obj_);
    du->connected_ = false;
    emit du->connectedChanged();
}

void UdpInterfaceIOSlotsObj::readyReadSlot()
{
    UdpInterface *du = static_cast<UdpInterface *>(parent_obj_);
    QByteArray buffer;
    while (du->socket()->hasPendingDatagrams()) {
        qint64 sz = du->socket()->pendingDatagramSize();
        if (sz < 0)
            break;
        buffer.resize(static_cast<int>(sz));
        QHostAddress address;
        quint16 port;
        qint64 read = du->socket()->readDatagram(buffer.data(), sz, &address, &port);
        if (read > 0 && du->sink())
            du->sink()->putRawData(buffer.constData(), static_cast<int>(read),
                                   QDateTime::currentMSecsSinceEpoch());
    }
}

void UdpInterfaceIOSlotsObj::handleError(QAbstractSocket::SocketError error)
{
    Q_UNUSED(error);
    UdpInterface *du = static_cast<UdpInterface *>(parent_obj_);
    if (du->sink())
        du->sink()->putError(QByteArray("UdpInterface - ") + du->socket()->errorString().toUtf8());
    du->close();
}
