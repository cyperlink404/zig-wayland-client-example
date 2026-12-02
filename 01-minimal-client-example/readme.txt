使用 wayland-client 的 最小例子

协议采用wayland.xml 一同发布的wayland1.26 系统库 下限没设定
许可协议一会补充
zig init -m 创建最小的项目
zig fetch --save git+https://codeberg.org/ziglang/translate-c#zig-0.17.x

wl.zig 是 使用zig translate-c ./src/c.h  > ./src/wl.zig 生成
由于zig 0.17 版本的zls 不能分析build.zig translate-c 生成的模块
所以使用命令行生成，方便分析

zig build run 一件运行
参考
https://zigbyexample.neocities.org/using-c
