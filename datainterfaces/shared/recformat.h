#ifndef RECFORMAT_H
#define RECFORMAT_H

// 原始录制格式（单一来源：app 侧 RawRecorder 写、RawReplayer 读）——
// 数据与时间戳分离双文件，兼顾可读性与回放保真：
//   <数据文件>       纯载荷字节流按序拼接，无任何头/包裹（文本协议可直接阅读）
//   <数据文件>.vidx  文本索引：首行魔数 "VOFAREC-IDX 1"，其后每块一行
//                    "<相对时间戳ms> <数据偏移> <长度>"（十进制，空格分隔，LF 结尾）
// 回放：索引在则按时间戳还原节拍；索引缺失/损坏则整流定速回放（数据文件独立可用）。
// 纯头文件、只依赖 QtCore —— 插件 DLL 与主程序都可直接 include。

#include <QIODevice>
#include <QByteArray>
#include <QString>

namespace RecFormat {

const int kIdxVersion = 1;

inline QString indexPathFor(const QString &dataPath)
{
    return dataPath + QStringLiteral(".vidx");
}

// 通道/分组配置伴生文件（JSON，可选第三 sidecar）：录制时快照通道与分组配置，
// 回放可选还原。与 .vidx 同哲学——数据文件保持纯净，缺失不影响回放。
inline QString cfgPathFor(const QString &dataPath)
{
    return dataPath + QStringLiteral(".vcfg");
}

// 用户误选了索引文件时反推数据文件路径；非索引路径原样返回
inline QString dataPathFor(const QString &anyPath)
{
    if (anyPath.endsWith(QStringLiteral(".vidx"), Qt::CaseInsensitive))
        return anyPath.left(anyPath.length() - 5);
    return anyPath;
}

inline bool writeIndexHeader(QIODevice *d)
{
    const QByteArray line = QByteArrayLiteral("VOFAREC-IDX 1\n");
    return d->write(line) == line.size();
}

inline bool appendIndexEntry(QIODevice *d, qint64 tsMs, qint64 offset, int len)
{
    const QByteArray line = QByteArray::number(tsMs) + ' '
                            + QByteArray::number(offset) + ' '
                            + QByteArray::number(len) + '\n';
    return d->write(line) == line.size();
}

// 首行魔数与版本校验；失败后流位置不保证
inline bool readIndexHeader(QIODevice *d)
{
    const QByteArray line = d->readLine(64).trimmed();
    const QList<QByteArray> parts = line.split(' ');
    return parts.size() == 2 && parts.at(0) == "VOFAREC-IDX"
           && parts.at(1).toInt() == kIdxVersion;
}

// 逐行读一条索引；EOF/坏行返回 false
inline bool readIndexEntry(QIODevice *d, qint64 *tsMs, qint64 *offset, int *len)
{
    const QByteArray line = d->readLine(128).trimmed();
    if (line.isEmpty())
        return false;
    const QList<QByteArray> parts = line.split(' ');
    if (parts.size() != 3)
        return false;
    bool ok1 = false, ok2 = false, ok3 = false;
    *tsMs = parts.at(0).toLongLong(&ok1);
    *offset = parts.at(1).toLongLong(&ok2);
    *len = parts.at(2).toInt(&ok3);
    return ok1 && ok2 && ok3 && *tsMs >= 0 && *offset >= 0 && *len >= 0;
}

} // namespace RecFormat

#endif // RECFORMAT_H
