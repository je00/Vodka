#ifndef BTBLEINTERFACE_H
#define BTBLEINTERFACE_H

// BLE 透传接口插件：ESP32/nRF52 生态（Nordic UART Service 约定，零配置直连）。
// 扫描（主线程，LE 模式，打开设备下拉即触发）→ 连接（io 线程 QLowEnergyController）→
// GATT 枚举填充服务/特征下拉并自动预选 NUS；连接中改选服务/特征即时生效（live 字段，
// setConfig 检测变更后经 QueuedConnection 投 io 线程切换）。
// 收 = notify 载荷 → putRawData；发 = write 特征分包写（默认 20 字节，兼容 MTU 23）。

#include "datainterfacebase.h"
#include <QBluetoothDeviceDiscoveryAgent>
#include <QBluetoothDeviceInfo>
#include <QLowEnergyController>
#include <QLowEnergyService>
#include <QMutex>

class BtBleInterface : public DataInterfaceBase
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "VOFA+.Plugin.BtBleInterface")
public:
    explicit BtBleInterface(QObject *parent = nullptr);

    QString displayName() const override;
    QString configSchema() const override;
    void setConfig(const QVariantMap &cfg) override; // 连接中 live 改选服务/特征即时生效
    QStringList dynamicOptions(const QString &key) const override;
    QVariant invokeAction(const QString &action, const QVariantMap &args = QVariantMap()) override;

    void send(const QByteArray &data) override;
    void initialization() override;   // io 线程
    void deinitialization() override; // io 线程

private:
    void ensureAgent();               // 主线程：懒建 LE 扫描代理
    void unsubscribeNotify();                        // io 线程：退订当前 notify 特征（尽力而为）
    void applyServiceSwitch(const QString &svcUuid); // io 线程：连接中切服务
    void applyCharSwitch();                          // io 线程：连接中切收/发特征
    QBluetoothDeviceInfo selectedDevice() const;
    void onServiceDiscoveryFinished();               // io 线程
    void resolveService(const QBluetoothUuid &uuid); // io 线程
    void onServiceDetailsDiscovered();               // io 线程

    // ── 主线程侧：扫描/枚举缓存（互斥保护，dynamicOptions 从主线程读） ──
    QBluetoothDeviceDiscoveryAgent *agent_ = nullptr;
    mutable QMutex cache_mutex_;
    QList<QBluetoothDeviceInfo> devices_;
    QStringList service_options_;
    QStringList notify_options_;
    QStringList write_options_;

    // ── io 线程侧：GATT 对象 ──
    QObject *ctx_ = nullptr;          // io 线程锚点，lambda 连接的 context
    QLowEnergyController *controller_ = nullptr;
    QLowEnergyService *service_ = nullptr;
    QLowEnergyCharacteristic notify_char_;
    QLowEnergyCharacteristic write_char_;
    bool write_no_response_ = false;
};

#endif // BTBLEINTERFACE_H
