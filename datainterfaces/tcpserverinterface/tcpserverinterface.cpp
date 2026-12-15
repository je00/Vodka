#include "tcpserverinterface.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QHostAddress>

// ── io 线程信号承接者：转发给 owner 的成员方法（成员函数才能访问基类 protected sink_） ──
void TcpServerIOSlotsObj::newConnectionSlot() { owner_->handleNewConnection(); }
void TcpServerIOSlotsObj::disconnectedSlot() { owner_->handleDisconnected(); }
void TcpServerIOSlotsObj::readyReadSlot() { owner_->handleReadyRead(); }

TcpServerInterface::TcpServerInterface(QObject *parent)
    : DataInterfaceBase(parent)
{
    config_["listen_port"] = "1347";
    config_["current_client"] = "";
    current_client_id_ = 0;
}

TcpServerInterface::~TcpServerInterface()
{
}

QString TcpServerInterface::displayName() const
{
    return QStringLiteral("TCP服务端");
}

QString TcpServerInterface::configSchema() const
{
    return QStringLiteral(R"({
  "category": "网络",
  "description": "本机监听端口等待下位机接入，可切换当前收发的客户端",
  "fields": [
    {
      "key": "listen_port",
      "type": "text",
      "label": "监听端口",
      "default": "1347"
    },
    {
      "key": "current_client",
      "type": "combo_dynamic",
      "label": "当前连接",
      "optionsKey": "current_client",
      "section": "监听后选项",
      "afterConnect": true,
      "emptyText": "监听后接入的客户端会出现在这里",
      "live": true,
      "tips": "选择与哪个已接入的客户端收发数据，监听中可随时切换、即时生效"
    }
  ]
})");
}

void TcpServerInterface::setConfig(const QVariantMap &cfg)
{
    DataInterfaceBase::setConfig(cfg); // 存 config_ 并 emit configChanged
    QVariant cc = config_.value("current_client");
    int id = 0;
    if (cc.type() == QVariant::String) {
        QString s = cc.toString();
        if (s.startsWith("client"))
            id = s.mid(6).toInt();
        else if (!s.isEmpty())
            id = s.toInt();
    } else {
        id = cc.toInt();
    }
    set_current_client_id(id);
}

QStringList TcpServerInterface::dynamicOptions(const QString &key) const
{
    if (key == QStringLiteral("current_client")) {
        QStringList list;
        for (int i = 0; i < clients_.size(); i++)
            list.append(QStringLiteral("client") + QString::number(i));
        return list;
    }
    return QStringList();
}

void TcpServerInterface::set_current_client_id(int value)
{
    if (value < 0 || value >= clients_.size())
        return;
    current_client_id_ = value;
}

void TcpServerInterface::send(const QByteArray &data)
{
    if (!connected_) {
        if (sink_)
            sink_->putError(QCoreApplication::translate("DataInterface", "TcpServerInterface - 未开始监听。").toUtf8());
        return;
    }
    if (current_client_id_ >= 0 && clients_.size() > current_client_id_) {
        if (sink_)
            sink_->setHeartBeat(true);
        clients_.at(current_client_id_)->write(data.constData(), data.length());
    }
    if (sink_)
        sink_->reportSent(data);
}

void TcpServerInterface::startServer()
{
    int port = config_.value("listen_port").toString().toInt();
    if (port <= 0)
        port = 1347;
    connected_ = server_->listen(QHostAddress::Any, static_cast<quint16>(port));
    if (connected_) {
        emit connectedChanged();
    } else if (sink_) {
        QString tmp = QStringLiteral("TcpServerInterface - ") + server_->errorString();
        sink_->putError(tmp.toUtf8());
    }
}

void TcpServerInterface::stopServer()
{
    if (server_)
        server_->close();
    connected_ = false;
    for (QTcpSocket *c : qAsConst(clients_))
        c->close();
    clients_.clear();
    current_client_id_ = 0;
    emit connectedChanged();
    emit optionsChanged(QStringLiteral("current_client"));
}

void TcpServerInterface::handleNewConnection()
{
    QTcpSocket *client = server_->nextPendingConnection(); // 父对象为 server_，随 server_ 释放
    connect(client, SIGNAL(readyRead()), io_slots_obj_, SLOT(readyReadSlot()));
    connect(client, SIGNAL(disconnected()), io_slots_obj_, SLOT(disconnectedSlot()));
    clients_.append(client);
    emit optionsChanged(QStringLiteral("current_client"));
}

void TcpServerInterface::handleDisconnected()
{
    QTcpSocket *socket = nullptr;
    if (current_client_id_ < clients_.size()) {
        socket = clients_.at(current_client_id_);
        if (socket->state() == QTcpSocket::UnconnectedState) {
            clients_.removeAt(current_client_id_);
            current_client_id_ = 0;
            socket = nullptr;
        }
    }
    for (QList<QTcpSocket *>::Iterator it = clients_.begin(); it != clients_.end();) {
        if ((*it)->state() == QTcpSocket::UnconnectedState)
            it = clients_.erase(it);
        else
            ++it;
    }
    for (int i = 0; i < clients_.size(); i++) {
        if (socket == clients_.at(i)) {
            current_client_id_ = i;
            break;
        }
    }
    emit optionsChanged(QStringLiteral("current_client"));
}

void TcpServerInterface::handleReadyRead()
{
    qint64 now = QDateTime::currentMSecsSinceEpoch();
    QTcpSocket *socket = nullptr;
    if (current_client_id_ >= 0 && current_client_id_ < clients_.size()) {
        socket = clients_.at(current_client_id_);
        while (socket->bytesAvailable()) {
            QByteArray buf = socket->read(socket->bytesAvailable());
            if (sink_ && buf.size() > 0)
                sink_->putRawData(buf.constData(), buf.size(), now);
        }
    }
    // 非选中客户端的数据丢弃
    for (QTcpSocket *c : qAsConst(clients_)) {
        if (c == socket)
            continue;
        while (c->bytesAvailable())
            c->readAll();
    }
}

void TcpServerInterface::initialization()
{
    DataInterfaceBase::initialization(); // 建 timer_/io_event_loop_/pump，连 need_close->quit
    io_slots_obj_ = new TcpServerIOSlotsObj(this);
    server_ = new QTcpServer();
    connect(server_, SIGNAL(newConnection()), io_slots_obj_, SLOT(newConnectionSlot()));
    startServer();
}

void TcpServerInterface::deinitialization()
{
    stopServer();
    delete io_slots_obj_;
    io_slots_obj_ = nullptr;
    delete server_; // 连带释放其子 QTcpSocket
    server_ = nullptr;
    DataInterfaceBase::deinitialization();
}
