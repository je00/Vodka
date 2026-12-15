<p align="center"><img src="images/vofa+.png" alt="VOFA+" width="260"></p>

# Vodka · VOFA+ 插件

VOFA+ 通过数据接口收发字节流，用数据引擎将字节流解析为多通道数据，再用控件显示数据或操作设备。**VOFA+ 主程序尚未开源，本仓库只提供插件代码。**

仓库包含 [7 个数据接口](#数据接口)、[4 个协议引擎](#数据引擎) 和 [14 个控件](widgets/)（按 `widget.json` 统计）。另有 [QML 控件示例](widgets/Example/) 和 [主题](themes/)。

## 数据接口

| 接口 | 工程目录 | 依赖的 Qt 模块 |
| --- | --- | --- |
| 虚拟接口（环回、模拟数据） | [virtualinterface](datainterfaces/virtualinterface/) | Core |
| 串口 | [serialinterface](datainterfaces/serialinterface/) | Core、SerialPort |
| TCP 客户端 | [tcpclientinterface](datainterfaces/tcpclientinterface/) | Core、Network |
| TCP 服务端 | [tcpserverinterface](datainterfaces/tcpserverinterface/) | Core、Network |
| UDP | [udpinterface](datainterfaces/udpinterface/) | Core、Network |
| 蓝牙 BLE | [btbleinterface](datainterfaces/btbleinterface/) | Core、Bluetooth |
| 蓝牙 SPP | [btsppinterface](datainterfaces/btsppinterface/) | Core、Bluetooth |

每个插件都编入 [shared/](datainterfaces/shared/) 的公共代码，无需单独部署公共库。

### 用 qmake 编译

插件可独立编译，无需 VOFA+ 主程序源码。请选择与目标 VOFA+ 匹配的 Qt 版本、编译器和 CPU 架构。编译全部接口需要上表中的所有 Qt 模块和支持 C++17 的编译器。

以下命令以 macOS 或 Linux 上的 Qt 5.15 为例，均从 Vodka 仓库根目录执行。

```sh
mkdir -p build/interfaces
(cd build/interfaces && qmake ../../datainterfaces/datainterfaces.pro && make)
```

7 个动态库生成在 `build/interfaces/plugins/datainterfaces/`。只需要某个接口时，可在单独的构建目录中指定它的工程文件，例如只编串口插件。

```sh
mkdir -p build/serial
(cd build/serial && qmake ../../datainterfaces/serialinterface/serialinterface.pro && make)
```

## 数据引擎

[数据引擎总工程](dataengines/dataengines.pro) 编译 FireWater、JustFloat 和 RawData。IndexFloat 使用独立工程。

```sh
mkdir -p build/engines build/indexfloat
(cd build/engines && qmake ../../dataengines/dataengines.pro && make)
(cd build/indexfloat && qmake ../../dataengines/indexfloat/indexfloat.pro && make)
```

## 放置插件

退出 VOFA+，将动态库复制到可执行文件所在目录下的对应子目录。macOS 上可执行文件位于 `vofa+.app/Contents/MacOS/`。

| 插件 | 构建产物所在目录 | 运行时目录 |
| --- | --- | --- |
| 数据接口 | 各构建目录下的 `plugins/datainterfaces/` | `plugins/datainterfaces/` |
| 数据引擎 | `build/engines/` 和 `build/indexfloat/` | `plugins/dataengines/` |

每个插件只放一份实际的动态库，跳过符号链接。已有同名插件时先备份并移出旧库，再放入新库。重新启动 VOFA+ 后即可在对应列表中选择插件。

## 更多资料

伏特加上位机更名为 VOFA+ 后，插件仓库沿用 Vodka 这个名字。本仓库在 [Gitee](https://gitee.com/gutega/Vodka) 与 [GitHub](https://github.com/je00/Vodka) 同步发布，代码统一由 VOFA+ 内部仓库单向导出。可在本仓库的 Issues 反馈使用问题，安装包请前往 [官网下载页](https://www.vofa.plus/downloads/) 或 [Gitee 下载仓](https://gitee.com/gutega/vofa-downloads/releases) 获取。

[官网](https://www.vofa.plus) · [下载 VOFA+](https://www.vofa.plus/downloads/) · [使用教程](https://www.vofa.plus/docs/learning) · [协议引擎介绍](https://www.vofa.plus/docs/learning/dataengines/introduce) · [控件介绍](https://www.vofa.plus/docs/learning/widgets/introduce)
