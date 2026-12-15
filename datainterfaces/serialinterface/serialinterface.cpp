#include "serialinterface.h"

#include <QDateTime>
#include <QDebug>

void SerialIOSlotsObj::readyReadSlot()
{
    static_cast<SerialInterface *>(owner_)->handleReadyRead();
}

void SerialIOSlotsObj::handleError(QSerialPort::SerialPortError error)
{
    static_cast<SerialInterface *>(owner_)->handleSerialError(error);
}

SerialInterface::SerialInterface(QObject *parent)
    : DataInterfaceBase(parent)
{
    config_["port"] = "";
    config_["baud"] = "115200";
    config_["flow_control"] = "None";
    config_["parity"] = "None";
    config_["databits"] = "8";
    config_["stopbits"] = "1";
    config_["dtr"] = false;
    config_["rts"] = false;
    config_["break_enabled"] = false;
}

QString SerialInterface::displayName() const
{
    return QStringLiteral("串口");
}

QString SerialInterface::configSchema() const
{
    // infosKey=port_infos：端口描述列表与 port 选项平行，行注解随选中项联动（对齐旧版端口号 tips）
    return QStringLiteral(R"({
  "category": "串行",
  "description": "与下位机通信的串口（COM）接口",
  "fields": [
    {
      "key": "port",
      "type": "combo_dynamic",
      "label": "端口号",
      "optionsKey": "port",
      "infosKey": "port_infos",
      "emptyText": "未发现串口设备"
    },
    {
      "key": "baud",
      "type": "combo_static",
      "label": "波特率",
      "editable": true,
      "options": ["1200","2400","4800","9600","19200","38400","57600","74800","115200","230400","460800","500000","576000","921600","1000000","1152000","1500000","2000000","2500000","3000000","3500000","4000000"],
      "default": "115200"
    },
    {
      "key": "flow_control",
      "type": "combo_static",
      "label": "数据流控",
      "options": ["None","Hard","Soft"],
      "default": "None"
    },
    {
      "key": "parity",
      "type": "combo_static",
      "label": "校验位",
      "options": ["None","Even","Odd","Space","Mark"],
      "default": "None"
    },
    {
      "key": "databits",
      "type": "combo_static",
      "label": "数据位数",
      "options": ["8","7","6","5"],
      "default": "8"
    },
    {
      "key": "stopbits",
      "type": "combo_static",
      "label": "停止位数",
      "options": ["1","1.5","2"],
      "default": "1"
    },
    {
      "key": "flow_signals",
      "type": "flags",
      "label": "流控信号",
      "items": [
        { "key": "dtr", "icon": "dtr.svg", "label": "DTR", "width_ratio": 1.625, "default": false },
        { "key": "rts", "icon": "rts.svg", "label": "RTS", "width_ratio": 1.625, "default": false },
        { "key": "break_enabled", "icon": "break.svg", "label": "Break", "width_ratio": 2.1875, "default": false }
      ]
    }
  ]
})");
}

// 合并式 setConfig（QML 通用表单逐字段写回，须 merge 不能 replace）+ DTR/RTS/Break 实时分支。
// ⚠ 线程隐患：本函数在 QML/主线程被调，而 serial_ 在 io 线程——既有行为，原样保留。
void SerialInterface::setConfig(const QVariantMap &cfg)
{
    for (auto it = cfg.begin(); it != cfg.end(); ++it) {
        config_[it.key()] = it.value();
        if (serial_ && serial_->isOpen()) {
            if (it.key() == "dtr")
                serial_->setDataTerminalReady(it.value().toBool());
            else if (it.key() == "rts")
                serial_->setRequestToSend(it.value().toBool());
            else if (it.key() == "break_enabled")
                serial_->setBreakEnabled(it.value().toBool());
        }
    }
    emit configChanged();
}

QStringList SerialInterface::dynamicOptions(const QString &key) const
{
    if (key == "port") {
        QStringList ports;
        for (const QSerialPortInfo &info : QSerialPortInfo::availablePorts())
            ports.append(info.portName());
        return ports;
    }
    if (key == "port_infos") { // 与 port 平行的设备详情，对齐旧版三段拼接
        QStringList infos;
        for (const QSerialPortInfo &info : QSerialPortInfo::availablePorts()) {
            QStringList parts;
            if (!info.description().isEmpty())
                parts << info.description();
            if (!info.manufacturer().isEmpty())
                parts << info.manufacturer();
            if (!info.serialNumber().isEmpty())
                parts << info.serialNumber();
            infos.append(parts.join(QStringLiteral(", ")));
        }
        return infos;
    }
    return QStringList();
}

QVariant SerialInterface::invokeAction(const QString &action, const QVariantMap &args)
{
    Q_UNUSED(args)
    if (action == "refresh_ports") {
        QStringList ports = dynamicOptions("port");
        emit optionsChanged("port");
        return ports;
    }
    return QVariant();
}

void SerialInterface::send(const QByteArray &data)
{
    if (!connected_ || !serial_)
        return; // 未连接时静默返回
    if (!sink_)
        return;
    sink_->setHeartBeat(true);
    serial_->write(data.constData(), data.length());
    sink_->reportSent(data);
}

void SerialInterface::handleReadyRead()
{
    if (!sink_ || !serial_)
        return;
    qint64 now = QDateTime::currentMSecsSinceEpoch();
    QByteArray buf;
    while (serial_->bytesAvailable()) {
        buf.resize(static_cast<int>(serial_->bytesAvailable()));
        qint64 n = serial_->read(buf.data(), buf.size());
        if (n > 0)
            sink_->putRawData(buf.constData(), static_cast<int>(n), now);
    }
}

void SerialInterface::handleSerialError(QSerialPort::SerialPortError error)
{
    if (error == QSerialPort::NoError)
        return;
    if (sink_ && serial_)
        sink_->putError(QString("SerialInterface - " + serial_->errorString()).toUtf8());
    close();
}

void SerialInterface::connectCom()
{
    QSerialPort::DataBits databits = QSerialPort::Data8;
    switch (config_.value("databits", "8").toString().toInt()) {
    case 5: databits = QSerialPort::Data5; break;
    case 6: databits = QSerialPort::Data6; break;
    case 7: databits = QSerialPort::Data7; break;
    case 8: databits = QSerialPort::Data8; break;
    }

    QSerialPort::StopBits stopbits = QSerialPort::OneStop;
    float sb = config_.value("stopbits", "1").toString().toFloat();
    if (sb == 1.5f)
        stopbits = QSerialPort::OneAndHalfStop;
    else if (sb == 2.0f)
        stopbits = QSerialPort::TwoStop;

    QString parityS = config_.value("parity", "None").toString();
    QSerialPort::Parity parity = QSerialPort::NoParity;
    if (parityS == "Even") parity = QSerialPort::EvenParity;
    else if (parityS == "Odd") parity = QSerialPort::OddParity;
    else if (parityS == "Space") parity = QSerialPort::SpaceParity;
    else if (parityS == "Mark") parity = QSerialPort::MarkParity;

    QString flowS = config_.value("flow_control", "None").toString();
    QSerialPort::FlowControl flow = QSerialPort::NoFlowControl;
    if (flowS == "Hard") flow = QSerialPort::HardwareControl;
    else if (flowS == "Soft") flow = QSerialPort::SoftwareControl;

    if (serial_->isOpen())
        serial_->close();
    serial_->setPortName(config_.value("port").toString());
    serial_->setBaudRate(config_.value("baud", "115200").toString().toInt());
    serial_->setDataBits(databits);
    serial_->setStopBits(stopbits);
    serial_->setParity(parity);
    serial_->setFlowControl(flow);

    if (!serial_->open(QIODevice::ReadWrite)) {
        if (sink_)
            sink_->putError(QString("SerialInterface - " + serial_->errorString()).toUtf8());
        return;
    }

    connected_ = serial_->isOpen();
    if (connected_) {
        serial_->setBreakEnabled(config_.value("break_enabled").toBool());
        serial_->setDataTerminalReady(config_.value("dtr").toBool());
        serial_->setRequestToSend(config_.value("rts").toBool());
    }
    emit connectedChanged();
}

void SerialInterface::disconnectCom()
{
    if (serial_ && serial_->isOpen())
        serial_->close();
    connected_ = false;
}

void SerialInterface::initialization()
{
    DataInterfaceBase::initialization();
    io_slots_obj_ = new SerialIOSlotsObj(this); // io 线程亲和
    serial_ = new QSerialPort();
    connect(serial_, SIGNAL(readyRead()), io_slots_obj_, SLOT(readyReadSlot()));
    connect(serial_, SIGNAL(error(QSerialPort::SerialPortError)),
            io_slots_obj_, SLOT(handleError(QSerialPort::SerialPortError)));
    // 这三个由 serial_(io 线程) 发到 this(主线程)，自动队列连接，回写 config_ 安全
    connect(serial_, SIGNAL(breakEnabledChanged(bool)), this, SLOT(onBreakChanged(bool)));
    connect(serial_, SIGNAL(dataTerminalReadyChanged(bool)), this, SLOT(onDtrChanged(bool)));
    connect(serial_, SIGNAL(requestToSendChanged(bool)), this, SLOT(onRtsChanged(bool)));
    connectCom();
}

void SerialInterface::deinitialization()
{
    disconnectCom();
    if (io_slots_obj_) {
        delete io_slots_obj_;
        io_slots_obj_ = nullptr;
    }
    if (serial_) {
        delete serial_;
        serial_ = nullptr;
    }
    DataInterfaceBase::deinitialization();
    connected_ = false;
    emit connectedChanged();
}

void SerialInterface::onDtrChanged(bool v)
{
    config_["dtr"] = v;
    emit configChanged();
}

void SerialInterface::onRtsChanged(bool v)
{
    config_["rts"] = v;
    emit configChanged();
}

void SerialInterface::onBreakChanged(bool v)
{
    config_["break_enabled"] = v;
    emit configChanged();
}
