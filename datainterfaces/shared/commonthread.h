#ifndef COMMONTHREAD_H
#define COMMONTHREAD_H

// 数据接口 SDK 内的 CommonThread —— 与 wave/shared/commonthread.h 同源拷贝（零 DataHub 耦合）。
// 各插件 DLL 各自编译一份，互不冲突；vofaplus 用的是 shared/ 那份。

#include <QThread>
#include <QDebug>

class CommonThread : public QThread {
    Q_OBJECT
public:
    CommonThread();
    virtual void run();

    bool set_thread_routine(void (*value)(void*));
    bool set_obj(void *value);
    bool set_extra(void *value);
    bool start_routine();

private:
    void (*thread_routine_)(void*);
    void *obj_;
    void *extra_;
    QString filepath_;
    int mode_;
};

#endif
