#include "btbleinterface.h"

#include <QCoreApplication>
#include <QDateTime>
#include "btdisplaynames.h"

namespace {
// Nordic UART Service：TX = 设备→上位机(notify)，RX = 上位机→设备(write)
const QBluetoothUuid kNusService(QStringLiteral("{6e400001-b5a3-f393-e0a9-e50e24dcca9e}"));
const QBluetoothUuid kNusTx(QStringLiteral("{6e400003-b5a3-f393-e0a9-e50e24dcca9e}"));
const QBluetoothUuid kNusRx(QStringLiteral("{6e400002-b5a3-f393-e0a9-e50e24dcca9e}"));
}

BtBleInterface::BtBleInterface(QObject *parent)
    : DataInterfaceBase(parent)
{
    config_["device"] = "";
    config_["service"] = "";
    config_["notify_char"] = "";
    config_["write_char"] = "";
    config_["chunk"] = 20;
    config_["addr_type"] = "Public";
}

QString BtBleInterface::displayName() const
{
    return QStringLiteral("蓝牙 BLE");
}

QString BtBleInterface::configSchema() const
{
    // refreshAction：打开设备下拉即触发扫描；service/notify/write 标 live——
    // 连接后才被枚举填充，连接中改选即时生效
    return QStringLiteral(R"({
  "category": "蓝牙",
  "description": "低功耗蓝牙透传（GATT）",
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
      "tips": "打开下拉即扫描（约 10 秒），ESP32/nRF52 等低功耗设备会陆续加入列表"
    },
    {
      "key": "service",
      "type": "combo_dynamic",
      "label": "服务",
      "optionsKey": "service",
      "live": true,
      "valuesKey": "service_values",
      "infosKey": "service_values",
      "ghostLabelKey": "service_name",
      "clearLabel": "清除已选，连接后自动预选",
      "section": "连接后选项",
      "afterConnect": true,
      "tips": "连接后自动枚举并预选 Nordic UART 服务，连接中改选即时生效"
    },
    {
      "key": "notify_char",
      "type": "combo_dynamic",
      "label": "接收特征",
      "optionsKey": "notify_char",
      "live": true,
      "valuesKey": "notify_char_values",
      "infosKey": "notify_char_values",
      "ghostLabelKey": "notify_char_name",
      "clearLabel": "清除已选，连接后自动预选",
      "section": "连接后选项",
      "afterConnect": true,
      "tips": "设备到上位机的 notify 特征，连接后自动预选，连接中可切换"
    },
    {
      "key": "write_char",
      "type": "combo_dynamic",
      "label": "发送特征",
      "optionsKey": "write_char",
      "live": true,
      "valuesKey": "write_char_values",
      "infosKey": "write_char_values",
      "ghostLabelKey": "write_char_name",
      "clearLabel": "清除已选，连接后自动预选",
      "section": "连接后选项",
      "afterConnect": true,
      "tips": "上位机到设备的 write 特征，连接后自动预选，连接中可切换"
    },
    {
      "key": "chunk",
      "type": "int",
      "label": "发送分包",
      "suffix": "B",
      "default": 20,
      "min": 1,
      "max": 512,
      "tips": "单次写入的最大字节数，默认 20（兼容最小 MTU 23）"
    },
    {
      "key": "addr_type",
      "type": "combo_static",
      "label": "地址类型",
      "options": ["Public","Random"],
      "default": "Public",
      "tips": "Linux 下连不上时改试 Random"
    }
  ]
})");
}

// 连接中 live 改选：服务/特征切换即时生效。本函数在主线程被调，而 GATT 对象属 io 线程——
// 不直接触碰，检测到变更后经 QueuedConnection 投 io 线程执行；ctx_ 为 io 线程锚点，
// 与 deinitialization 删 ctx_ 存在极窄竞窗。
void BtBleInterface::setConfig(const QVariantMap &cfg)
{
    QVariantMap c = cfg;
    if (c.contains("device")) {
        const QString addr =
            BtDisplayNames::normalizedBtDeviceValue(c.value("device").toString());
        c["device"] = addr;
        // 设备名快照：命中扫描缓存随存 device_name（重启后幽灵显示名字）；
        // 未命中不动，保留 cfg 带来的旧快照
        QMutexLocker lock(&cache_mutex_);
        for (const QBluetoothDeviceInfo &d : qAsConst(devices_))
            if (d.address().toString() == addr && !d.name().isEmpty()) {
                c["device_name"] = d.name();
                break;
            }
    }
    // 服务/特征显示名快照：友好名是存值的纯函数，随写随生成（重启幽灵态
    // 显短形式而非 38 字符长串；旧配置首次回灌即自愈补上）
    for (const char *k : {"service", "notify_char", "write_char"})
        if (c.contains(k))
            c[QString(k) + "_name"] =
                BtDisplayNames::bleUuidFriendly(c.value(k).toString(), false);
    const QString oldSvc = config_.value("service").toString();
    const QString oldNtf = config_.value("notify_char").toString();
    const QString oldWrt = config_.value("write_char").toString();
    DataInterfaceBase::setConfig(c);
    if (!connected_ || !ctx_)
        return;
    const QString newSvc = config_.value("service").toString();
    if (c.contains("service") && newSvc != oldSvc && !newSvc.isEmpty()) {
        QMetaObject::invokeMethod(ctx_, [this, newSvc]() { applyServiceSwitch(newSvc); },
                                  Qt::QueuedConnection);
        return; // 服务切换完成后会按 config 连带重选特征
    }
    if ((c.contains("notify_char") && config_.value("notify_char").toString() != oldNtf)
        || (c.contains("write_char") && config_.value("write_char").toString() != oldWrt)) {
        QMetaObject::invokeMethod(ctx_, [this]() { applyCharSwitch(); }, Qt::QueuedConnection);
    }
}

QStringList BtBleInterface::dynamicOptions(const QString &key) const
{
    QMutexLocker lock(&cache_mutex_);
    if (key == "device") { // 显示列表：消歧短名
        QStringList names, addrs;
        for (const QBluetoothDeviceInfo &d : devices_) {
            names.append(d.name());
            addrs.append(d.address().toString());
        }
        return BtDisplayNames::disambiguatedNames(names, addrs);
    }
    if (key == "device_values") { // 存值列表：裸地址
        QStringList out;
        for (const QBluetoothDeviceInfo &d : devices_)
            out.append(d.address().toString());
        return out;
    }
    // 幽灵项也按当前语言生成，持久化的 *_name 仅作旧客户端回退。
    if (key == "service_name" || key == "notify_char_name" || key == "write_char_name")
        return {BtDisplayNames::bleUuidFriendly(config_.value(key.chopped(5)).toString())};
    // 服务/特征：显示列表经 UUID 字典映射，存值列表为裸 UUID（与 config 存值同域）
    if (key == "service" || key == "notify_char" || key == "write_char") {
        const QStringList &raw = (key == "service") ? service_options_
                               : (key == "notify_char") ? notify_options_ : write_options_;
        QStringList out;
        for (const QString &s : raw)
            out.append(BtDisplayNames::bleUuidFriendly(s));
        return out;
    }
    if (key == "service_values")
        return service_options_;
    if (key == "notify_char_values")
        return notify_options_;
    if (key == "write_char_values")
        return write_options_;
    return QStringList();
}

void BtBleInterface::ensureAgent()
{
    if (agent_)
        return;
    agent_ = new QBluetoothDeviceDiscoveryAgent(this); // 主线程亲和
    agent_->setLowEnergyDiscoveryTimeout(10000);
    connect(agent_, &QBluetoothDeviceDiscoveryAgent::deviceDiscovered, this,
            [this](const QBluetoothDeviceInfo &info) {
        if (!(info.coreConfigurations() & QBluetoothDeviceInfo::LowEnergyCoreConfiguration))
            return; // 只收 LE 设备
        {
            QMutexLocker lock(&cache_mutex_);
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
            sink_->putError(QString("BtBleInterface - " + agent_->errorString()).toUtf8());
    });
}

QVariant BtBleInterface::invokeAction(const QString &action, const QVariantMap &args)
{
    Q_UNUSED(args)
    if (action == "scan_devices") { // 主线程（打开设备下拉时触发）
        ensureAgent();
        // 不清缓存：按地址去重累积、随扫描流式补充——反复开下拉不闪空列表；
        // 扫描进行中再触发则不重启
        if (!agent_->isActive())
            agent_->start(QBluetoothDeviceDiscoveryAgent::LowEnergyMethod);
        return true;
    }
    return QVariant();
}

// config 存裸地址：先按地址在扫描缓存里找回完整设备信息；缓存没有（如重启后
// 直连历史配置）则按地址构造（Windows/Linux 可行；macOS 地址为 UUID 需先扫描）。
QBluetoothDeviceInfo BtBleInterface::selectedDevice() const
{
    const QString dev =
        BtDisplayNames::normalizedBtDeviceValue(config_.value("device").toString());
    if (dev.isEmpty())
        return QBluetoothDeviceInfo();
    {
        QMutexLocker lock(&cache_mutex_);
        for (const QBluetoothDeviceInfo &d : devices_)
            if (d.address().toString() == dev)
                return d;
    }
    const QBluetoothAddress addr(dev);
    if (!addr.isNull())
        return QBluetoothDeviceInfo(addr, dev, 0);
    return QBluetoothDeviceInfo();
}

void BtBleInterface::send(const QByteArray &data)
{
    // io 线程（50ms 下行泵）。WriteWithResponse 模式下连发多块可能被部分协议栈丢弃
    // （Qt5 无写完成排队保证），透传设备几乎都支持 WriteWithoutResponse，实践可用。
    if (!connected_ || !service_ || !write_char_.isValid())
        return;
    if (!sink_)
        return;
    sink_->setHeartBeat(true);
    int chunk = config_.value("chunk", 20).toInt();
    if (chunk <= 0 || chunk > 512)
        chunk = 20;
    for (int i = 0; i < data.size(); i += chunk)
        service_->writeCharacteristic(write_char_, data.mid(i, chunk),
            write_no_response_ ? QLowEnergyService::WriteWithoutResponse
                               : QLowEnergyService::WriteWithResponse);
    sink_->reportSent(data);
}

void BtBleInterface::initialization()
{
    DataInterfaceBase::initialization();

    const QBluetoothDeviceInfo dev = selectedDevice();
    if (!dev.isValid()) {
        if (sink_)
            // 中文须走 QStringLiteral(UTF-16)→toUtf8()：QByteArrayLiteral 窄字面量被 MSVC 按 GBK 编码会乱码
            sink_->putError(QCoreApplication::translate("DataInterface", "BtBleInterface - 请先扫描并选择设备").toUtf8());
        return; // io 循环空转，close 仍可正常退出
    }

    ctx_ = new QObject(); // io 线程锚点：lambda 在 io 线程投递
    controller_ = QLowEnergyController::createCentral(dev);
    if (config_.value("addr_type").toString() == QLatin1String("Random"))
        controller_->setRemoteAddressType(QLowEnergyController::RandomAddress);
    else
        controller_->setRemoteAddressType(QLowEnergyController::PublicAddress);

    connect(controller_, &QLowEnergyController::connected, ctx_, [this]() {
        controller_->discoverServices();
    });
    connect(controller_, &QLowEnergyController::discoveryFinished, ctx_, [this]() {
        onServiceDiscoveryFinished();
    });
    connect(controller_, QOverload<QLowEnergyController::Error>::of(&QLowEnergyController::error),
            ctx_, [this](QLowEnergyController::Error) {
        if (sink_)
            sink_->putError(QString("BtBleInterface - " + controller_->errorString()).toUtf8());
        close();
    });
    connect(controller_, &QLowEnergyController::disconnected, ctx_, [this]() {
        if (connected_) {
            connected_ = false;
            emit connectedChanged();
            if (sink_)
                sink_->putError(QCoreApplication::translate("DataInterface", "BtBleInterface - 设备断开连接").toUtf8());
        }
    });
    controller_->connectToDevice();
}

void BtBleInterface::onServiceDiscoveryFinished()
{
    const QList<QBluetoothUuid> svcs = controller_->services();
    {
        QMutexLocker lock(&cache_mutex_);
        service_options_.clear();
        for (const QBluetoothUuid &u : svcs)
            service_options_.append(u.toString());
    }
    emit optionsChanged("service");

    // 选服务：显式配置 → NUS → 第一个非通用服务（0x1800/0x1801 是 GAP/GATT 元服务，跳过）
    const QString want = config_.value("service").toString();
    QBluetoothUuid pick;
    for (const QBluetoothUuid &u : svcs)
        if (!want.isEmpty() && u.toString() == want) { pick = u; break; }
    if (pick.isNull() && svcs.contains(kNusService))
        pick = kNusService;
    if (pick.isNull()) {
        for (const QBluetoothUuid &u : svcs) {
            if (u == QBluetoothUuid(QBluetoothUuid::GenericAccess)
                || u == QBluetoothUuid(QBluetoothUuid::GenericAttribute))
                continue;
            pick = u;
            break;
        }
    }
    if (pick.isNull()) {
        if (sink_)
            sink_->putError(QCoreApplication::translate("DataInterface", "BtBleInterface - 未发现可用服务").toUtf8());
        close();
        return;
    }
    resolveService(pick);
}

void BtBleInterface::resolveService(const QBluetoothUuid &uuid)
{
    service_ = controller_->createServiceObject(uuid); // io 线程亲和
    if (!service_) {
        if (sink_)
            sink_->putError(QCoreApplication::translate("DataInterface", "BtBleInterface - 服务对象创建失败").toUtf8());
        close();
        return;
    }
    connect(service_, &QLowEnergyService::stateChanged, ctx_,
            [this](QLowEnergyService::ServiceState s) {
        if (s == QLowEnergyService::ServiceDiscovered)
            onServiceDetailsDiscovered();
    });
    connect(service_, &QLowEnergyService::characteristicChanged, ctx_,
            [this](const QLowEnergyCharacteristic &c, const QByteArray &value) {
        if (sink_ && connected_ && c.uuid() == notify_char_.uuid() && !value.isEmpty())
            sink_->putRawData(value.constData(), value.size(), QDateTime::currentMSecsSinceEpoch());
    });
    service_->discoverDetails();
}

void BtBleInterface::onServiceDetailsDiscovered()
{
    const QList<QLowEnergyCharacteristic> chars = service_->characteristics();
    QStringList notifyOpts, writeOpts;
    for (const QLowEnergyCharacteristic &c : chars) {
        if (c.properties() & (QLowEnergyCharacteristic::Notify | QLowEnergyCharacteristic::Indicate))
            notifyOpts.append(c.uuid().toString());
        if (c.properties() & (QLowEnergyCharacteristic::Write | QLowEnergyCharacteristic::WriteNoResponse))
            writeOpts.append(c.uuid().toString());
    }
    {
        QMutexLocker lock(&cache_mutex_);
        notify_options_ = notifyOpts;
        write_options_ = writeOpts;
    }
    emit optionsChanged("notify_char");
    emit optionsChanged("write_char");

    // 选特征：显式配置 → NUS TX/RX → 第一个候选
    auto pickChar = [&chars](const QString &want, const QBluetoothUuid &nus, quint32 mask) {
        QLowEnergyCharacteristic out;
        for (const QLowEnergyCharacteristic &c : chars)
            if (!want.isEmpty() && c.uuid().toString() == want && (c.properties() & mask)) return c;
        for (const QLowEnergyCharacteristic &c : chars)
            if (c.uuid() == nus && (c.properties() & mask)) return c;
        for (const QLowEnergyCharacteristic &c : chars)
            if (c.properties() & mask) return c;
        return out;
    };
    notify_char_ = pickChar(config_.value("notify_char").toString(), kNusTx,
        QLowEnergyCharacteristic::Notify | QLowEnergyCharacteristic::Indicate);
    write_char_ = pickChar(config_.value("write_char").toString(), kNusRx,
        QLowEnergyCharacteristic::Write | QLowEnergyCharacteristic::WriteNoResponse);

    if (!notify_char_.isValid()) {
        if (sink_)
            sink_->putError(QCoreApplication::translate("DataInterface", "BtBleInterface - 该服务无可订阅(notify)特征，请断开后改选服务").toUtf8());
        close();
        return;
    }
    write_no_response_ = (write_char_.properties() & QLowEnergyCharacteristic::WriteNoResponse) != 0;

    // 订阅 notify（Indicate 特征写 0x0200）
    QLowEnergyDescriptor cccd = notify_char_.descriptor(
        QBluetoothUuid(QBluetoothUuid::ClientCharacteristicConfiguration));
    if (cccd.isValid()) {
        const bool indicate = !(notify_char_.properties() & QLowEnergyCharacteristic::Notify);
        service_->writeDescriptor(cccd, indicate ? QByteArray::fromHex("0200")
                                                 : QByteArray::fromHex("0100"));
    }

    // 自动选中结果回写 config，队列投主线程；config_ 以主线程读写为主。
    // 此回写必须先于下方 connectedChanged 发出——表单 afterConnect 兜底选首项依赖"连接可见时存值已就位"的投递序
    const QString svc = service_->serviceUuid().toString();
    const QString ntf = notify_char_.uuid().toString();
    const QString wrt = write_char_.isValid() ? write_char_.uuid().toString() : QString();
    QMetaObject::invokeMethod(this, [this, svc, ntf, wrt]() {
        config_["service"] = svc;
        config_["notify_char"] = ntf;
        config_["write_char"] = wrt;
        emit configChanged();
    }, Qt::QueuedConnection);

    connected_ = true;
    emit connectedChanged();
}

void BtBleInterface::unsubscribeNotify() // io 线程
{
    if (!service_ || !notify_char_.isValid())
        return;
    QLowEnergyDescriptor cccd = notify_char_.descriptor(
        QBluetoothUuid(QBluetoothUuid::ClientCharacteristicConfiguration));
    if (cccd.isValid())
        service_->writeDescriptor(cccd, QByteArray::fromHex("0000")); // 尽力而为，失败无害
}

void BtBleInterface::applyServiceSwitch(const QString &svcUuid) // io 线程
{
    if (!controller_ || !connected_)
        return;
    unsubscribeNotify();
    if (service_) {
        delete service_;
        service_ = nullptr;
    }
    notify_char_ = QLowEnergyCharacteristic();
    write_char_ = QLowEnergyCharacteristic();
    resolveService(QBluetoothUuid(svcUuid)); // 详情发现后按 config 重选特征并订阅
}

void BtBleInterface::applyCharSwitch() // io 线程
{
    if (!service_ || service_->state() != QLowEnergyService::ServiceDiscovered)
        return;
    const QList<QLowEnergyCharacteristic> chars = service_->characteristics();
    const QString wantNtf = config_.value("notify_char").toString();
    const QString wantWrt = config_.value("write_char").toString();
    for (const QLowEnergyCharacteristic &c : chars) {
        if (!wantNtf.isEmpty() && c.uuid().toString() == wantNtf
            && (c.properties() & (QLowEnergyCharacteristic::Notify | QLowEnergyCharacteristic::Indicate))
            && c.uuid() != notify_char_.uuid()) {
            unsubscribeNotify();
            notify_char_ = c;
            QLowEnergyDescriptor cccd = c.descriptor(
                QBluetoothUuid(QBluetoothUuid::ClientCharacteristicConfiguration));
            if (cccd.isValid()) {
                const bool indicate = !(c.properties() & QLowEnergyCharacteristic::Notify);
                service_->writeDescriptor(cccd, indicate ? QByteArray::fromHex("0200")
                                                         : QByteArray::fromHex("0100"));
            }
        }
        if (!wantWrt.isEmpty() && c.uuid().toString() == wantWrt
            && (c.properties() & (QLowEnergyCharacteristic::Write | QLowEnergyCharacteristic::WriteNoResponse))) {
            write_char_ = c;
            write_no_response_ = (c.properties() & QLowEnergyCharacteristic::WriteNoResponse) != 0;
        }
    }
}

void BtBleInterface::deinitialization()
{
    if (service_) {
        delete service_;
        service_ = nullptr;
    }
    notify_char_ = QLowEnergyCharacteristic();
    write_char_ = QLowEnergyCharacteristic();
    if (controller_) {
        controller_->disconnectFromDevice();
        delete controller_;
        controller_ = nullptr;
    }
    if (ctx_) {
        delete ctx_;
        ctx_ = nullptr;
    }
    DataInterfaceBase::deinitialization();
    connected_ = false;
    emit connectedChanged();
}
