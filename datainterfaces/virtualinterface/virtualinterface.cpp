#include "virtualinterface.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QRandomGenerator>
#include <QDir>
#include <QFile>
#include <QCollator>
#include <algorithm>
#include <cmath>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

// 演示相位计时，文件域 static：断开/重连不清零，波形与位置圆周接续推进。
static quint64 g_phase_ms = 0;

namespace {
// 目录文件列表按文件名数字感排序
QStringList sortedFiles(const QString &dir, const QString &pattern)
{
    QDir d(dir);
    QStringList list = d.entryList(QStringList() << pattern,
                                   QDir::Files | QDir::Readable, QDir::Name);
    QCollator collator;
    collator.setNumericMode(true);
    std::sort(list.begin(), list.end(),
              [&collator](const QString &a, const QString &b) { return collator.compare(a, b) < 0; });
    return list;
}
}

void VirtualInjectPump::onInject()
{
    if (owner_->send_csv_list())
        owner_->injectCsv(csv_index_);
    else
        owner_->injectWave();
}

void VirtualInjectPump::onPicture()
{
    owner_->injectPicture(img_index_);
}

VirtualInterface::VirtualInterface(QObject *parent)
    : DataInterfaceBase(parent)
{
    config_["protocal"] = "JustFloat";
    config_["timeout"] = 50;
    config_["inject"] = true;
    config_["send_csv_list"] = false;
    config_["csv_dir"] = "";
    config_["csv_timeout"] = 15;
    config_["send_picture"] = false;
    config_["picture_dir"] = "";
    config_["picture_timeout"] = 15;
}

QString VirtualInterface::displayName() const
{
    return QStringLiteral("虚拟接口");
}

QString VirtualInterface::configSchema() const
{
    return QStringLiteral(R"({
  "category": "模拟",
  "description": "由软件生成数据，无需硬件支持，以便您评估与测试本软件；软件启动时的默认接口",
  "fields": [
    {
      "key": "protocal",
      "type": "combo_static",
      "label": "注入数据格式",
      "tips": "数据引擎与此一致时，可以成功解析注入的数据",
      "options": ["FireWater","JustFloat"],
      "default": "JustFloat"
    },
    {
      "key": "inject",
      "type": "bool",
      "label": "注入演示数据",
      "tips": "由软件生成的演示波形",
      "default": true,
      "excludes": ["send_csv_list"]
    },
    {
      "key": "timeout",
      "type": "int",
      "label": "注入周期",
      "suffix": "ms",
      "default": 50,
      "min": 1,
      "max": 100000,
      "parent": "inject"
    },
    {
      "key": "send_csv_list",
      "type": "bool",
      "label": "CSV数据源",
      "tips": "每个发送周期发送目录中一个 CSV 文件，按文件名排序",
      "default": false,
      "excludes": ["inject"]
    },
    {
      "key": "csv_timeout",
      "type": "int",
      "label": "CSV发送周期",
      "suffix": "ms",
      "default": 15,
      "min": 1,
      "max": 100000,
      "parent": "send_csv_list"
    },
    {
      "key": "csv_dir",
      "type": "path",
      "label": "CSV文件目录",
      "dir": true,
      "parent": "send_csv_list"
    },
    {
      "key": "send_picture",
      "type": "bool",
      "label": "发送jpg图片",
      "tips": "每个发送周期发送目录中一张 jpg 图片，按文件名排序",
      "default": false
    },
    {
      "key": "picture_timeout",
      "type": "int",
      "label": "图片发送周期",
      "suffix": "ms",
      "default": 15,
      "min": 1,
      "max": 100000,
      "parent": "send_picture"
    },
    {
      "key": "picture_dir",
      "type": "path",
      "label": "图片目录",
      "dir": true,
      "parent": "send_picture"
    }
  ]
})");
}

// 互斥归一化：演示波形与 CSV 数据源二选一，勾谁清对方。旧配置两者同开时
// 归一化为只勾 CSV——旧语义此组合发 CSV，行为一致，兼容无损。
void VirtualInterface::setConfig(const QVariantMap &cfg)
{
    for (auto it = cfg.constBegin(); it != cfg.constEnd(); ++it)
        config_.insert(it.key(), it.value());
    if (cfg.value("send_csv_list", false).toBool())
        config_["inject"] = false;
    else if (cfg.value("inject", false).toBool())
        config_["send_csv_list"] = false;
    emit configChanged();
}

// 环回：发送字节经 putRawData 原样收回，再 reportSent 回显。由下行泵在 io 线程调用。
void VirtualInterface::send(const QByteArray &data)
{
    if (!connected_) {
        if (sink_)
            sink_->putError(QCoreApplication::translate("DataInterface", "VirtualInterface - 未连接。").toUtf8());
        return;
    }
    if (!sink_)
        return;
    sink_->setHeartBeat(true);
    sink_->putRawData(data.constData(), data.size(), QDateTime::currentMSecsSinceEpoch());
    sink_->reportSent(data);
}

void VirtualInterface::injectWave()
{
    if (!sink_)
        return;
    int t = timeout();
    if (t <= 0)
        t = 50;
    g_phase_ms += quint64(t);
    double t_s = double(g_phase_ms) / 1000.0;

    const double ang = (2 * M_PI / 8.0) * t_s;
    float ch[8];
    ch[0] = static_cast<float>(QRandomGenerator::global()->bounded(3400) - 1700) / 1000.0f;
    ch[1] = static_cast<float>(sin(2 * M_PI * t_s) + sin(M_PI * t_s));
    ch[2] = static_cast<float>(sin(M_PI / 4 * t_s));
    ch[3] = static_cast<float>(sin(4 * M_PI * t_s));
    ch[4] = static_cast<float>(sin(M_PI * t_s));
    ch[5] = static_cast<float>(8.0 * (1.0 - cos(ang)));
    ch[6] = static_cast<float>(8.0 * sin(ang));
    ch[7] = static_cast<float>(4.0 * sin(ang));

    qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (protocal() == "FireWater") {
        QString data = QString::asprintf("loop:%f,%f,%f,%f,%f,%f,%f,%f\r\n",
                                         ch[0], ch[1], ch[2], ch[3], ch[4], ch[5], ch[6], ch[7]);
        QByteArray bytes = data.toUtf8();
        sink_->putRawData(bytes.constData(), bytes.size(), now);
    } else {
        float frame[9];
        memcpy(frame, ch, 8 * sizeof(float));
        *(reinterpret_cast<quint32 *>(&frame[8])) = 0x7F800000u; // JustFloat 帧尾
        QByteArray bytes(reinterpret_cast<char *>(frame), 9 * sizeof(float));
        sink_->putRawData(bytes.constData(), bytes.size(), now);
    }
}

void VirtualInterface::injectCsv(quint64 &index)
{
    if (!sink_ || csv_file_list_.isEmpty())
        return;
    if (index >= quint64(csv_file_list_.length()))
        index = 0;
    QFile csv_file(csv_dir() + "/" + csv_file_list_.at(int(index)));
    index++;
    if (!csv_file.open(QFile::ReadOnly))
        return;
    qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (protocal() == "FireWater") {
        QByteArray csv_data = csv_file.readAll();
        sink_->putRawData(csv_data.constData(), csv_data.length(), now);
    } else {
        QByteArray buffer;
        int tail = 0x7F800000;
        while (!csv_file.atEnd()) {
            QByteArray csv_data = csv_file.readLine();
            QList<QByteArray> datas = csv_data.trimmed().split(',');
            for (int i = 0; i < datas.length(); i++) {
                float value = datas[i].trimmed().toFloat();
                buffer.append((char *)(&value), 4);
            }
            buffer.append((char *)(&tail), 4);
        }
        sink_->putRawData(buffer.constData(), buffer.length(), now);
    }
    csv_file.close();
}

void VirtualInterface::injectPicture(quint64 &index)
{
    if (!sink_ || picture_file_list_.isEmpty())
        return;
    if (index >= quint64(picture_file_list_.length()))
        index = 0;
    QFile img_file(picture_dir() + "/" + picture_file_list_.at(int(index)));
    index++;
    if (!img_file.open(QFile::ReadOnly))
        return;
    QByteArray image_data = img_file.readAll();
    img_file.close();
    qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (protocal() == "FireWater") {
        // 27 = RawImage::Format_JPG，见 dataengineinterface.h
        QString data = QString::asprintf("image:0,%d,%d,%d,%d\n", image_data.length(), 30, 40, 27);
        QByteArray hdr = data.toUtf8();
        sink_->putRawData(hdr.constData(), hdr.length(), now);
    } else {
        int d2[7] = {0, image_data.length(), 200, 300, 27, 0x7F800000, 0x7F800000};
        sink_->putRawData((char *)&d2, 7 * sizeof(float), now);
    }
    sink_->putRawData(image_data.constData(), image_data.length(), now);
}

void VirtualInterface::initialization()
{
    DataInterfaceBase::initialization();
    inject_pump_ = new VirtualInjectPump(this); // io 线程亲和

    // 数据定时器：CSV 与演示波形二选一（互斥已在 setConfig 归一化，这里按
    // CSV 优先取周期）；图片定时器独立。周期钳下限：配置可被外部直接写入
    // 绕过表单校验，非正值会让 QTimer 退化忙轮询。
    if (send_csv_list() || inject()) {
        data_timer_ = new QTimer();
        data_timer_->setTimerType(Qt::PreciseTimer);
        connect(data_timer_, SIGNAL(timeout()), inject_pump_, SLOT(onInject()));
        if (send_csv_list()) {
            csv_file_list_ = sortedFiles(csv_dir(), "*.csv");
            const int ct = csv_timeout();
            data_timer_->start(ct > 0 ? ct : 50);
        } else {
            const int t = timeout();
            data_timer_->start(t > 0 ? t : 50);
        }
    }

    if (send_picture()) {
        picture_file_list_ = sortedFiles(picture_dir(), "*.jpg");
        picture_timer_ = new QTimer();
        picture_timer_->setTimerType(Qt::PreciseTimer);
        connect(picture_timer_, SIGNAL(timeout()), inject_pump_, SLOT(onPicture()));
        const int pt = picture_timeout();
        picture_timer_->start(pt > 0 ? pt : 50);
    }

    connected_ = true;
    emit connectedChanged();
}

void VirtualInterface::deinitialization()
{
    if (data_timer_) {
        data_timer_->stop();
        delete data_timer_;
        data_timer_ = nullptr;
    }
    if (picture_timer_) {
        picture_timer_->stop();
        delete picture_timer_;
        picture_timer_ = nullptr;
    }
    if (inject_pump_) {
        delete inject_pump_;
        inject_pump_ = nullptr;
    }
    DataInterfaceBase::deinitialization();
    connected_ = false;
    emit connectedChanged();
}
