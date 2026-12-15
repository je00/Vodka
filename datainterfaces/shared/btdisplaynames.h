#ifndef BTDISPLAYNAMES_H
#define BTDISPLAYNAMES_H

// 蓝牙显示名工具，header-only、纯 QString、不依赖 Qt5Bluetooth——测试可零链接单测。
// 显示/存值分离约定：下拉显示友好名，config 存裸地址与裸 UUID；本文件只管显示侧
// 文案与旧存值归一化，连接逻辑不在此。

#include <QCoreApplication>
#include <QString>
#include <QStringList>
#include <QVector>
#include <QPair>
#include <QRegularExpression>

namespace BtDisplayNames {

// 设备名消歧：names 与 addresses 同序同长。重名组内每项追加 " [地址后5位]"，
// 唯一名不加缀；空名回落"未知设备"，回落后同样参与重名判定。
inline QStringList disambiguatedNames(const QStringList &names, const QStringList &addresses)
{
    QStringList base;
    for (int i = 0; i < names.size(); i++)
        base.append(names.at(i).isEmpty() ? QCoreApplication::translate("DataInterface", "未知设备") : names.at(i));
    QStringList out;
    for (int i = 0; i < base.size(); i++) {
        const bool dup = base.count(base.at(i)) > 1;
        if (dup && i < addresses.size() && addresses.at(i).length() >= 5)
            out.append(base.at(i) + QStringLiteral(" [") + addresses.at(i).right(5)
                       + QStringLiteral("]"));
        else
            out.append(base.at(i));
    }
    return out;
}

// 旧存值归一化："名称 [AA:BB:CC:DD:EE:FF]" 提取裸地址；其余原样返回
inline QString normalizedBtDeviceValue(const QString &v)
{
    const QRegularExpressionMatch m =
        QRegularExpression(QStringLiteral("\\[([0-9A-Fa-f:]{17})\\]\\s*$")).match(v);
    return m.hasMatch() ? m.captured(1) : v;
}

// BLE UUID 友好名：入参为 QBluetoothUuid::toString() 的字符串。命中字典返回
// "友好名 (缩写…)"，标准 16-bit 形态返回 "友好名 (0xXXXX)"。未知也不显全串
// （UUID 是识别键不是阅读文本，完整值恒在行注释/逐项 tooltip）：标准基未知
// 返回 "0xXXXX"（蓝牙 SIG 官方短形式，与固件手册写法一致）；自定义 128-bit
// 返回首组 8 hex+…（区分度几乎全在首组，同 git 短 SHA 惯例）；非 UUID 形态
// 原样返回。
inline QString bleUuidFriendly(const QString &uuidStr, bool localized = true)
{
    // 静态字典只存原文，切换语言后重新查询，写入配置的快照不随界面语言变化。
    const auto label = [localized](const char *source) {
        return localized ? QCoreApplication::translate("DataInterface", source)
                         : QString::fromUtf8(source);
    };
    static const QVector<QPair<QString, const char *>> kVendor = {
        { QStringLiteral("6e400001"), QT_TRANSLATE_NOOP("DataInterface", "Nordic UART 服务") },
        { QStringLiteral("6e400002"), QT_TRANSLATE_NOOP("DataInterface", "Nordic UART 写入(RX)") },
        { QStringLiteral("6e400003"), QT_TRANSLATE_NOOP("DataInterface", "Nordic UART 通知(TX)") },
        { QStringLiteral("49535343-fe7d"), QT_TRANSLATE_NOOP("DataInterface", "ISSC 透传服务") },
        { QStringLiteral("49535343-1e4d"), QT_TRANSLATE_NOOP("DataInterface", "ISSC 通知(TX)") },
        { QStringLiteral("49535343-8841"), QT_TRANSLATE_NOOP("DataInterface", "ISSC 写入(RX)") },
    };
    static const QVector<QPair<QString, const char *>> kShort16 = {
        { QStringLiteral("1800"), QT_TRANSLATE_NOOP("DataInterface", "通用访问") },
        { QStringLiteral("1801"), QT_TRANSLATE_NOOP("DataInterface", "通用属性") },
        { QStringLiteral("180a"), QT_TRANSLATE_NOOP("DataInterface", "设备信息") },
        { QStringLiteral("180f"), QT_TRANSLATE_NOOP("DataInterface", "电池服务") },
        { QStringLiteral("ffe0"), QT_TRANSLATE_NOOP("DataInterface", "HM-10 透传服务") },
        { QStringLiteral("ffe1"), QT_TRANSLATE_NOOP("DataInterface", "HM-10 收发") },
        { QStringLiteral("fff0"), QT_TRANSLATE_NOOP("DataInterface", "透传服务 FFF0") },
        { QStringLiteral("fff1"), QT_TRANSLATE_NOOP("DataInterface", "透传特征 FFF1") },
        { QStringLiteral("fff2"), QT_TRANSLATE_NOOP("DataInterface", "透传特征 FFF2") },
    };
    QString u = uuidStr.toLower();
    u.remove(QLatin1Char('{'));
    u.remove(QLatin1Char('}'));
    // Bluetooth Base UUID 形态 0000xxxx-0000-1000-8000-00805f9b34fb → 16-bit 短号
    if (u.length() == 36 && u.startsWith(QLatin1String("0000"))
        && u.endsWith(QLatin1String("-0000-1000-8000-00805f9b34fb"))) {
        const QString short16 = u.mid(4, 4);
        for (const auto &it : kShort16)
            if (short16 == it.first)
                return label(it.second) + QStringLiteral(" (0x") + short16.toUpper()
                       + QStringLiteral(")");
        return QStringLiteral("0x") + short16.toUpper(); // 未知标准基：官方短形式
    }
    for (const auto &it : kVendor)
        if (u.startsWith(it.first))
            return label(it.second) + QStringLiteral(" (") + u.left(8) + QStringLiteral("…)");
    if (u.length() == 36 && u.at(8) == QLatin1Char('-'))
        return u.left(8) + QStringLiteral("…"); // 未知自定义 128-bit：首组+省略号
    return uuidStr;
}

} // namespace BtDisplayNames

#endif // BTDISPLAYNAMES_H
