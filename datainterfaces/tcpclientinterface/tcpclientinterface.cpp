#include "tcpclientinterface.h"

#include <QCoreApplication>
#include <QHostAddress>
#include <QDateTime>

// ── IOSlotsObj：socket 信号转发到 owner 的私有处理方法（io 线程） ──
void TcpClientIOSlotsObj::connectedSlot() { owner_->onConnected(); }
void TcpClientIOSlotsObj::disconnectedSlot() { owner_->onDisconnected(); }
void TcpClientIOSlotsObj::readyReadSlot() { owner_->onReadyRead(); }
void TcpClientIOSlotsObj::handleError(QAbstractSocket::SocketError) { owner_->onSocketError(); }

TcpClientInterface::TcpClientInterface(QObject *parent)
    : DataInterfaceBase(parent)
{
    config_["server_ip"] = "127.0.0.1";
    config_["server_port"] = "1346";
    config_["banner"] = "plot0";
}

QString TcpClientInterface::displayName() const
{
    return QStringLiteral("TCP客户端");
}

QString TcpClientInterface::configSchema() const
{
    return QStringLiteral(R"({
  "category": "网络",
  "description": "作为客户端连接下位机，连上后可发送握手数据",
  "fields": [
    {
      "key": "server_ip",
      "type": "text",
      "label": "服务器IP",
      "default": "127.0.0.1"
    },
    {
      "key": "server_port",
      "type": "text",
      "label": "网络端口",
      "default": "1346"
    },
    {
      "key": "banner",
      "type": "text",
      "label": "握手数据",
      "default": "plot0"
    }
  ]
})");
}

void TcpClientInterface::send(const QByteArray &data)
{
    if (!connected_) {
        if (sink_)
            sink_->putError(QCoreApplication::translate("DataInterface", "TcpClientInterface - 套接字未连接。").toUtf8());
        return;
    }
    if (!sink_)
        return;
    sink_->setHeartBeat(true);
    if (socket_)
        socket_->write(data.constData(), data.length());
    sink_->reportSent(data);
}

void TcpClientInterface::onConnected()
{
    connected_ = true;
    emit connectedChanged();
}

void TcpClientInterface::onDisconnected()
{
    connected_ = false;
    emit connectedChanged();
}

void TcpClientInterface::onReadyRead()
{
    if (!sink_ || !socket_)
        return;
    qint64 now = QDateTime::currentMSecsSinceEpoch();
    while (socket_->bytesAvailable()) {
        QByteArray buf = socket_->read(socket_->bytesAvailable());
        if (buf.size() > 0)
            sink_->putRawData(buf.constData(), buf.size(), now);
    }
}

void TcpClientInterface::onSocketError()
{
    if (sink_ && socket_)
        sink_->putError(QByteArrayLiteral("TcpClientInterface - ") + socket_->errorString().toUtf8());
    close();
}

void TcpClientInterface::initialization()
{
    DataInterfaceBase::initialization();
    io_slots_obj_ = new TcpClientIOSlotsObj(this);
    socket_ = new QTcpSocket();
    connect(socket_, SIGNAL(connected()), io_slots_obj_, SLOT(connectedSlot()));
    connect(socket_, SIGNAL(disconnected()), io_slots_obj_, SLOT(disconnectedSlot()));
    connect(socket_, SIGNAL(readyRead()), io_slots_obj_, SLOT(readyReadSlot()));
    connect(socket_, SIGNAL(error(QAbstractSocket::SocketError)), io_slots_obj_,
            SLOT(handleError(QAbstractSocket::SocketError)));
    // 断开时退出 io 事件循环（need_close→quit 已由基类 initialization 连好）
    connect(socket_, SIGNAL(disconnected()), io_event_loop_, SLOT(quit()));

    const QString ip = config_.value("server_ip").toString();
    const int port = config_.value("server_port").toInt();
    const QString banner = config_.value("banner").toString();

    socket_->connectToHost(QHostAddress(ip), static_cast<quint16>(port));
    if (!banner.isEmpty())
        socket_->write(banner.toUtf8());
}

void TcpClientInterface::deinitialization()
{
    if (socket_) {
        if (socket_->isOpen())
            socket_->close();
        delete socket_;
        socket_ = nullptr;
    }
    if (io_slots_obj_) {
        delete io_slots_obj_;
        io_slots_obj_ = nullptr;
    }
    DataInterfaceBase::deinitialization();
    connected_ = false;
    emit connectedChanged();
}
