#include "btsppinterface.h"

#include <QCoreApplication>
#include <QDateTime>
#include "btdisplaynames.h"

void BtSppIOSlotsObj::readyReadSlot() { static_cast<BtSppInterface *>(owner_)->handleReadyRead(); }
void BtSppIOSlotsObj::connectedSlot() { static_cast<BtSppInterface *>(owner_)->handleConnected(); }
void BtSppIOSlotsObj::disconnectedSlot() { static_cast<BtSppInterface *>(owner_)->handleDisconnected(); }
void BtSppIOSlotsObj::errorSlot(QBluetoothSocket::SocketError error)
{ static_cast<BtSppInterface *>(owner_)->handleError(error); }

BtSppInterface::BtSppInterface(QObject *parent)
    : DataInterfaceBase(parent)
{
    config_["device"] = "";
}

QString BtSppInterface::displayName() const
{
    return QStringLiteral("蓝牙 SPP");
}

QString BtSppInterface::configSchema() const
{
    // refreshAction：打开设备下拉即触发扫描，结果陆续补进列表（无独立扫描按钮）
    return QStringLiteral(R"({
  "category": "蓝牙",
  "description": "经典蓝牙串口透传（SPP/RFCOMM），Windows 需先在系统设置中配对设备",
  "fields": [
    {
      "key": "device",
      "type": "combo_dynamic",
      "label": "设备",
      "optionsKey": "device",
      "refreshAction": "scan_devices",
      "valuesKey": "device_values",
      "infosKey": "device_values",
      "ghostLabelKey": "device_name",
      "emptyText": "正在扫描，请稍候",
      "tips": "打开下拉即扫描（约 10 秒），HC-05/HC-06 等透传模块；Windows 请先在系统设置中配对设备"
    }
  ]
})");
}

// 旧配置"名称 [MAC]"归一化为裸地址；新存值本就是裸地址，原样通过。
// 设备名快照：地址命中扫描缓存时随存 device_name——重启后扫描缓存为空，
// 幽灵显示靠这份快照显名字而非裸地址；未命中（如重启回灌）不动，保留
// cfg 带来的旧快照
void BtSppInterface::setConfig(const QVariantMap &cfg)
{
    QVariantMap c = cfg;
    if (c.contains("device")) {
        const QString addr =
            BtDisplayNames::normalizedBtDeviceValue(c.value("device").toString());
        c["device"] = addr;
        QMutexLocker lock(&devices_mutex_);
        for (const QBluetoothDeviceInfo &d : qAsConst(devices_))
            if (d.address().toString() == addr && !d.name().isEmpty()) {
                c["device_name"] = d.name();
                break;
            }
    }
    DataInterfaceBase::setConfig(c);
}

QStringList BtSppInterface::dynamicOptions(const QString &key) const
{
    if (key == "device") { // 显示列表：消歧短名（重名带地址尾缀）
        QMutexLocker lock(&devices_mutex_);
        QStringList names, addrs;
        for (const QBluetoothDeviceInfo &d : devices_) {
            names.append(d.name());
            addrs.append(d.address().toString());
        }
        return BtDisplayNames::disambiguatedNames(names, addrs);
    }
    if (key == "device_values") { // 存值列表：裸地址，与显示列表同序
        QMutexLocker lock(&devices_mutex_);
        QStringList out;
        for (const QBluetoothDeviceInfo &d : devices_)
            out.append(d.address().toString());
        return out;
    }
    return QStringList();
}

void BtSppInterface::ensureAgent()
{
    if (agent_)
        return;
    agent_ = new QBluetoothDeviceDiscoveryAgent(this); // 主线程亲和（插件对象在主线程创建）
    connect(agent_, &QBluetoothDeviceDiscoveryAgent::deviceDiscovered, this,
            [this](const QBluetoothDeviceInfo &info) {
        // 纯 BLE 设备开不了 RFCOMM，滤掉；双模/未知配置保留
        if (info.coreConfigurations() == QBluetoothDeviceInfo::LowEnergyCoreConfiguration)
            return;
        {
            QMutexLocker lock(&devices_mutex_);
            for (const QBluetoothDeviceInfo &d : qAsConst(devices_))
                if (d.address() == info.address())
                    return;
            devices_.append(info);
        }
        // 扫到的正是已选设备：刷新名字快照（选中对齐时 QML 不产生写回，
        // setConfig 捕获不到；这里是重启后第一次扫描恢复友好名的唯一时机）
        if (info.address().toString() == config_.value("device").toString()
            && !info.name().isEmpty())
            config_["device_name"] = info.name();
        emit optionsChanged("device");
    });
    connect(agent_, QOverload<QBluetoothDeviceDiscoveryAgent::Error>::of(&QBluetoothDeviceDiscoveryAgent::error),
            this, [this](QBluetoothDeviceDiscoveryAgent::Error) {
        if (sink_)
            sink_->putError(QString("BtSppInterface - " + agent_->errorString()).toUtf8());
    });
}

QVariant BtSppInterface::invokeAction(const QString &action, const QVariantMap &args)
{
    Q_UNUSED(args)
    if (action == "scan_devices") { // 主线程（打开设备下拉时触发）
        ensureAgent();
        // 不清缓存：结果按地址去重累积、随扫描流式补充——反复开下拉不会闪空列表；
        // 扫描进行中再触发则不重启（10s 窗口内自然续扫）
        if (!agent_->isActive())
            agent_->start(QBluetoothDeviceDiscoveryAgent::ClassicMethod);
        return true;
    }
    return QVariant();
}

QBluetoothAddress BtSppInterface::selectedAddress() const
{
    const QString dev =
        BtDisplayNames::normalizedBtDeviceValue(config_.value("device").toString());
    return QBluetoothAddress(dev); // 空串/非法串构造出 null 地址，调用方按 isNull 处理
}

void BtSppInterface::send(const QByteArray &data)
{
    if (!connected_ || !socket_)
        return;
    if (!sink_)
        return;
    sink_->setHeartBeat(true);
    socket_->write(data.constData(), data.length());
    sink_->reportSent(data);
}

void BtSppInterface::handleReadyRead()
{
    if (!sink_ || !socket_)
        return;
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    QByteArray buf = socket_->readAll();
    if (buf.size() > 0)
        sink_->putRawData(buf.constData(), buf.size(), now);
}

void BtSppInterface::handleConnected()
{
    connected_ = true;
    emit connectedChanged();
}

void BtSppInterface::handleDisconnected()
{
    if (connected_) {
        connected_ = false;
        emit connectedChanged();
    }
}

void BtSppInterface::handleError(QBluetoothSocket::SocketError error)
{
    if (error == QBluetoothSocket::NoSocketError)
        return;
    if (sink_ && socket_)
        sink_->putError(QString("BtSppInterface - " + socket_->errorString()).toUtf8());
    close();
}

void BtSppInterface::initialization()
{
    DataInterfaceBase::initialization();

    // 先校验已选设备再构造底层蓝牙 socket（与 BtBleInterface 一致）：
    // Linux BlueZ 环境下未选设备时提前返回，避免无意义创建 RFCOMM socket 阻塞 D-Bus/IO 线程。
    const QBluetoothAddress addr = selectedAddress();
    if (addr.isNull()) {
        if (sink_)
            // 中文须走 QStringLiteral(UTF-16)→toUtf8()：QByteArrayLiteral 窄字面量被 MSVC 按 GBK 编码会乱码
            sink_->putError(QCoreApplication::translate("DataInterface", "BtSppInterface - 请先扫描并选择设备").toUtf8());
        return; // io 循环空转，close 仍可正常退出
    }

    io_slots_obj_ = new BtSppIOSlotsObj(this); // io 线程亲和
    socket_ = new QBluetoothSocket(QBluetoothServiceInfo::RfcommProtocol);
    connect(socket_, SIGNAL(readyRead()), io_slots_obj_, SLOT(readyReadSlot()));
    connect(socket_, SIGNAL(connected()), io_slots_obj_, SLOT(connectedSlot()));
    connect(socket_, SIGNAL(disconnected()), io_slots_obj_, SLOT(disconnectedSlot()));
    connect(socket_, SIGNAL(error(QBluetoothSocket::SocketError)),
            io_slots_obj_, SLOT(errorSlot(QBluetoothSocket::SocketError)));
    socket_->connectToService(addr, QBluetoothUuid(QBluetoothUuid::SerialPort));
}

void BtSppInterface::deinitialization()
{
    if (socket_) {
        socket_->abort();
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
