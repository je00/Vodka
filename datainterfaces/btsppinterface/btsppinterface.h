#ifndef BTSPPINTERFACE_H
#define BTSPPINTERFACE_H

// 蓝牙经典 SPP（RFCOMM）接口插件：HC-05/HC-06 等透传模块。
// 扫描（主线程 QBluetoothDeviceDiscoveryAgent，结果进互斥缓存）与连接（io 线程
// QBluetoothSocket）分离；Windows 需系统先配对。断链/错误 → putError + close，不自动重连。

#include "datainterfacebase.h"
#include <QBluetoothSocket>
#include <QBluetoothDeviceDiscoveryAgent>
#include <QBluetoothDeviceInfo>
#include <QBluetoothAddress>
#include <QBluetoothUuid>
#include <QMutex>

class BtSppInterface;

// io 线程上承接 socket 信号（亲和 io 线程，同既有 IOSlotsObj 模式）
class BtSppIOSlotsObj : public QObject
{
    Q_OBJECT
public:
    explicit BtSppIOSlotsObj(void *owner) : owner_(owner) {}
public slots:
    void readyReadSlot();
    void connectedSlot();
    void disconnectedSlot();
    void errorSlot(QBluetoothSocket::SocketError error);
private:
    void *owner_;
};

class BtSppInterface : public DataInterfaceBase
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "VOFA+.Plugin.BtSppInterface")
public:
    explicit BtSppInterface(QObject *parent = nullptr);

    QString displayName() const override;
    QString configSchema() const override;
    void setConfig(const QVariantMap &cfg) override;
    QStringList dynamicOptions(const QString &key) const override;
    QVariant invokeAction(const QString &action, const QVariantMap &args = QVariantMap()) override;

    void send(const QByteArray &data) override;
    void initialization() override;   // io 线程
    void deinitialization() override; // io 线程

private:
    void ensureAgent();               // 主线程：懒建扫描代理
    QBluetoothAddress selectedAddress() const;
    void handleReadyRead();
    void handleConnected();
    void handleDisconnected();
    void handleError(QBluetoothSocket::SocketError error);

    QBluetoothDeviceDiscoveryAgent *agent_ = nullptr; // 主线程亲和
    mutable QMutex devices_mutex_;
    QList<QBluetoothDeviceInfo> devices_;             // 扫描结果缓存

    BtSppIOSlotsObj *io_slots_obj_ = nullptr;         // io 线程
    QBluetoothSocket *socket_ = nullptr;              // io 线程

    friend class BtSppIOSlotsObj;
};

#endif // BTSPPINTERFACE_H
