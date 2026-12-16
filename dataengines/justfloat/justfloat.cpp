#include "justfloat.h"
#include <limits>


JustFloat::JustFloat()
{

}

JustFloat::~JustFloat()
{

}


bool JustFloat::ProcessingFrame(char *data, int count, QVector<float> &dd)
{
    if (count <= 0)
        return false;

    if (count % 4 == 0) {
        // 只有数据长度是4的倍数，才是合法的浮点数组
        for (int i = 0; i < count - 4; i += 4) {
            //            double value = datas[i].trimmed().toDouble();
            float value;
            memcpy(&value, data + i, 4);
            dd.append(value);
        }
        return true;
    }
    return false;
}


// 帧结构：小端浮点数组 0x7f800000
void JustFloat::ProcessingDatas(char *data, int count)
{

    frame_list_.clear();


    int begin = 0;
    for (int i = 3; i < count; i++) {
        char *data_ptr = data + i - 3;
        int frame_tail_data;

        memcpy(&frame_tail_data, data_ptr, 4);
        if (frame_tail_data != static_cast<int>(0x7F800000))
            continue;

        // 已经匹配到帧尾 0x7f800000
        Frame frame;

        if (count - i > 4 && memcmp(data_ptr, data + i + 1, 4) == 0) {
            // 双帧尾也可能来自末通道的 +Inf。坏前导按无效帧消费到第二个帧尾。
            i += 4;
            int image_id = -1;
            int image_size = 0;
            if (i - begin + 1 == 28) { // 5 个参数和 2 个帧尾
                memcpy(&image_id, data + begin, 4);
                memcpy(&image_size, data + begin + 4, 4);
            }

            if (image_id >= 0 && image_size >= 0) {
                if (image_size > count - i - 1) {
                    // 仅合法前导可以等待剩余图片数据
                    return;
                }

                int image_width;
                int image_height;
                RawImage::Format image_format;
                memcpy(&image_width, data + begin + 8, 4);
                memcpy(&image_height, data + begin + 12, 4);
                memcpy(&image_format, data + begin + 16, 4);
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
                                                   image_width, image_height, image_format);
                }

                // 把图片数据结尾记录为帧尾，图片前导帧+图片数据，构成了一个图片数据包
                i += image_size;
                frame.image_size_ = image_size;
                frame.is_valid_ = true;
            }
        } else {
            // 解析浮点数组，将其转换为采样数据
            frame.is_valid_ = ProcessingFrame(data + begin, (i - begin) + 1, frame.datas_);
        }

        frame.start_index_ = begin;
        frame.end_index_ = i;
        frame_list_.append(frame);
        begin = i + 1;
    }
}


