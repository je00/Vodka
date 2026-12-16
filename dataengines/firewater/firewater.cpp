#include "firewater.h"
#include <QDebug>
#include <limits>

FireWater::FireWater()
{

}

FireWater::~FireWater()
{

}

static bool parseImageHeader(const QList<QString> &fields, int (&values)[5])
{
    if (fields.size() != 5)
        return false;

    for (int n = 0; n < 5; ++n) {
        bool ok;
        values[n] = fields[n].toInt(&ok);
        if (!ok)
            return false;
    }
    return values[0] >= 0 && values[1] >= 0; // 图片编号、大小
}

// 帧结构：任意字符串 : CSV结构的数据 \n
void FireWater::ProcessingDatas(char *data, int count)
{
    frame_list_.clear();
    int begin = 0;
    for (int i = 0; i < count; i++) {
        if (data[i] != '\n')
            continue;

        // 已找到帧尾 —— '\n'
        char *frame_head_ptr = data + begin;
        int frame_count = i - begin + 1;
        Frame frame;

        // 将分别位于':'左右两侧的任意字符串和CSV结构的数据分割
        // 如果符合firewater的帧结构，分割出的段数为2
        QString frame_str = QString::fromLocal8Bit(frame_head_ptr , frame_count);
        QList<QString> name_and_datas = frame_str.split(':');

        if (name_and_datas.size() >= 2) {
            // 为什么分割段数>2，也进行帧解析？
            // 答：没有关系，d:d:1,2,3,4\n，这样分割段数是3，不影响解析。

            if (name_and_datas.size() > 2) {
                // 采用最后一个':'后面的数据作为有效CSV数据
                begin += frame_count - name_and_datas.last().length() - 2;
            }
            QString name =  name_and_datas[name_and_datas.size()-2].trimmed();
            QList<QString> datas = name_and_datas[name_and_datas.size()-1].trimmed().split(',');
            int params[5];
            if (name != "image") {
                // 解析CSV数据，将其转换为采样数据
                for (int i = 0; i < datas.length(); i++) {
                    float value = datas[i].trimmed().toFloat();
                    frame.datas_.append(value);
                }
                frame.is_valid_ = true;
            } else if (parseImageHeader(datas, params)) {
                // 坏前导按无效行消费，只有合法前导才等待图片数据。
                const int image_id = params[0];
                const int image_size = params[1];
                const int image_width = params[2];
                const int image_height = params[3];
                const auto image_format = static_cast<RawImage::Format>(params[4]);

                if ((count - (i + 1)) < image_size) {
                    // 图片长度超过缓冲区长度，可能还没接收完，直接返回，下次再来
                    return;
                }

                if (image_id > (image_channels_.length() - 1)) {
                    // 图片id > 图片通道数量，扩充图片通道
                    // 在扩充图片通道之前，为过滤异常情况，保证发送了6帧大id的图片之后，再进行扩充

                    image_count_mutation_count_++;
                    if (image_id < 6 || image_count_mutation_count_ >= 6) {
                        image_count_mutation_count_ = 0;
                        while (image_channels_.length() < image_id + 1) {
                            image_channels_.append(new RawImage());
                        }
                    }
                }
                if (image_id < image_channels_.length()) {
                    // 图片id合法，把图片数据放到图片通道中
                    image_channels_[image_id]->set((uchar*)data + i + 1, image_size,
                                                   image_width, image_height,
                                                   image_format);
                }

                // 把图片数据结尾记录为帧尾，图片前导帧+图片数据，构成了一个图片数据包
                i += image_size;
                frame.image_size_ = image_size;
                frame.is_valid_ = true;
            }
        } else {
            // 以下代码对不以冒号开头的纯CSV数据添加支持
            QList<QString> datas = frame_str.trimmed().split(',');
            bool ok;
            for (int i = 0; i < datas.length(); i++) {
                float value = datas[i].trimmed().toFloat(&ok);
                if (!ok) {
                    frame.datas_.clear();
                    break;
                }
                frame.datas_.append(value);
            }
            frame.is_valid_ = !frame.datas_.isEmpty();
        }

        frame.start_index_ = begin;
        frame.end_index_ = i;
        frame_list_.append(frame);
        begin = i + 1;
    }
}
