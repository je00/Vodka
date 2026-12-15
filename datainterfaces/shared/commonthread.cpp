// 与 wave/shared/commonthread.cpp 同源拷贝。

#include "commonthread.h"
#include <QStandardPaths>
#include <QDebug>

CommonThread::CommonThread()
{
    thread_routine_ = nullptr;
}

void CommonThread::run()
{
    if (thread_routine_ == nullptr) {
        qDebug() << "set thread_routine_ fisrt.";
        return;
    }
    thread_routine_(obj_);
}

bool CommonThread::start_routine()
{
    if (this->isRunning()) {
        qDebug() << tr("线程正忙！");
        return false;
    } else if (thread_routine_ == nullptr) {
        qDebug() << tr("thread_routine未设置！");
        return false;
    }
    this->start();
    return true;
}

bool CommonThread::set_thread_routine(void (*value)(void*)) {
    if (this->isRunning()) {
        qDebug() << tr("线程正忙！");
        return false;
    }
    thread_routine_ = value;
    return true;
}

bool CommonThread::set_obj(void *value) {
    if (this->isRunning()) {
        qDebug() << tr("线程正忙！");
        return false;
    }
    obj_ = value;
    return true;
}

bool CommonThread::set_extra(void *value) {
    if (this->isRunning()) {
        qDebug() << tr("线程正忙！");
        return false;
    }
    extra_ = value;
    return true;
}
