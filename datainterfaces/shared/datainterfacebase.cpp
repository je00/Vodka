#include "datainterfacebase.h"

void DataInterfaceTimerPump::onTick()
{
    owner_->onDownlinkTick();
}

DataInterfaceBase::DataInterfaceBase(QObject *parent)
    : QObject(parent)
{
    connected_ = false;
    io_thread_.set_obj(this);
    io_thread_.set_thread_routine(io_routine);
}

DataInterfaceBase::~DataInterfaceBase()
{
    // 析构前兜底等待 io 线程停止，避免悬挂线程。
    if (io_thread_.isRunning()) {
        io_looping_ = false;
        emit need_close();
        io_thread_.wait();
    }
}

void DataInterfaceBase::open()
{
    // io 线程仍在跑时 QThread::start() 直接忽略，再 start_routine() 会静默 no-op，
    // 用户改配置后点连接毫无反应。故先同步关闭、等旧线程真正退出再重启，
    // 保证失败态或断链后都能重新连接。
    if (io_thread_.isRunning()) {
        close();
        io_thread_.wait();
    }
    io_looping_ = true;
    io_thread_.start_routine();
}

void DataInterfaceBase::close()
{
    io_looping_ = false;
    emit need_close(); // 队列连接到 io_event_loop_->quit()，在 io 线程安全退出
}

// 同步停：请求停后 join io 线程。供 loader 拆插件/释放 DataHubSink 前调用，
// 杜绝 io 线程在 sink 释放后仍 pumpDownlink/putRawData 的释放后使用。
// 可从非 io 线程调用：need_close 经队列连接由 io 线程的 exec() 处理后 exec 返回 → 线程结束。
void DataInterfaceBase::stopAndWait()
{
    close();
    if (io_thread_.isRunning())
        io_thread_.wait();
}

void DataInterfaceBase::set_timer_ms(int ms)
{
    if (!timer_ || timer_->interval() == ms)
        return;
    timer_->stop();
    while (timer_->isActive());
    timer_->setTimerType(Qt::PreciseTimer);
    timer_->start(ms);
}

void DataInterfaceBase::onDownlinkTick()
{
    if (sink_)
        sink_->pumpDownlink(this);
}

void DataInterfaceBase::initialization()
{
    io_event_loop_ = new QEventLoop();
    qDebug() << "DataInterfaceBase::initialization";

    timer_ = new QTimer();
    timer_->setTimerType(Qt::PreciseTimer);

    // TimerPump 在 io 线程创建 → 亲和 io 线程 → timer→onTick 为直连，下行泵跑在 io 线程
    timer_pump_ = new DataInterfaceTimerPump(this);
    connect(timer_, SIGNAL(timeout()), timer_pump_, SLOT(onTick()));
    connect(this, SIGNAL(need_close()), io_event_loop_, SLOT(quit()));

    timer_->start(50);
}

void DataInterfaceBase::deinitialization()
{
    if (timer_) {
        timer_->stop();
        while (timer_->isActive());
        delete timer_;
        timer_ = nullptr;
    }
    if (timer_pump_) {
        delete timer_pump_;
        timer_pump_ = nullptr;
    }
    if (io_event_loop_) {
        delete io_event_loop_;
        io_event_loop_ = nullptr;
    }
    qDebug() << "DataInterfaceBase::deinitialization";
}

void DataInterfaceBase::io_loop()
{
}

void DataInterfaceBase::io_routine(void *obj)
{
    DataInterfaceBase *self = static_cast<DataInterfaceBase *>(obj);
    self->initialization();
    qDebug() << "DataInterfaceBase io_looping_" << self->io_looping_;
    while (self->io_looping_) {
        self->io_event_loop_->exec();
        self->io_loop();
    }
    self->deinitialization();
}
