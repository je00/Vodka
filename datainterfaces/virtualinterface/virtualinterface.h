#ifndef VIRTUALINTERFACE_H
#define VIRTUALINTERFACE_H

// 虚拟接口插件：环回 + 软件生成数据，无需硬件。三个数据源平级：
//   - 演示波形 inject 与 CSV 轮发 send_csv_list 二选一，都关时纯环回；
//   - 图片轮发 send_picture 独立定时器，与前两者无关；
//   - 环回：send() 的字节经 sink_->putRawData 原样收回，再 reportSent 回显。
// 继承 DataInterfaceBase，定时器全在 io 线程上跑。

#include "datainterfacebase.h"
#include <QTimer>
#include <QStringList>

class VirtualInterface;

// io 线程上的定时承接者：数据注入与图片轮发各一个槽。
class VirtualInjectPump : public QObject
{
    Q_OBJECT
public:
    explicit VirtualInjectPump(VirtualInterface *owner) : owner_(owner) {}
public slots:
    void onInject();
    void onPicture();
private:
    VirtualInterface *owner_;
    quint64 csv_index_ = 0;
    quint64 img_index_ = 0;
    friend class VirtualInterface;
};

class VirtualInterface : public DataInterfaceBase
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "VOFA+.Plugin.VirtualInterface")
public:
    explicit VirtualInterface(QObject *parent = nullptr);

    QString displayName() const override;
    QString configSchema() const override;
    void send(const QByteArray &data) override;
    void setConfig(const QVariantMap &cfg) override;

    void initialization() override;
    void deinitialization() override;

    // 供注入泵读取，均派生自 config_
    QString protocal() const { return config_.value("protocal", "JustFloat").toString(); }
    int timeout() const { return config_.value("timeout", 50).toInt(); }
    bool inject() const { return config_.value("inject", true).toBool(); }
    bool send_csv_list() const { return config_.value("send_csv_list", false).toBool(); }
    QString csv_dir() const { return config_.value("csv_dir").toString(); }
    int csv_timeout() const { return config_.value("csv_timeout", 15).toInt(); }
    bool send_picture() const { return config_.value("send_picture", false).toBool(); }
    QString picture_dir() const { return config_.value("picture_dir").toString(); }
    int picture_timeout() const { return config_.value("picture_timeout", 15).toInt(); }

private:
    void injectWave();                   // 注入一帧 8 通道演示波形
    void injectCsv(quint64 &index);      // 轮发一个 CSV 文件
    void injectPicture(quint64 &index);  // 轮发一张 jpg 图片

    VirtualInjectPump *inject_pump_ = nullptr;
    QTimer *data_timer_ = nullptr;
    QTimer *picture_timer_ = nullptr;
    QStringList csv_file_list_;
    QStringList picture_file_list_;
    friend class VirtualInjectPump;
};

#endif // VIRTUALINTERFACE_H
