#!/bin/bash

# 设置NDK工具链路径（根据你的实际路径修改）
NDK_PATH="/Users/davy/Library/Android/sdk/ndk/22.1.7171670"
LLVM_OBJDUMP="$NDK_PATH/toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-objdump"

# 1. 执行编译命令
echo "开始执行编译命令..."
./android.sh --lts --enable-gpl --enable-libvidstab --enable-x264 \
             --enable-x265 --enable-xvidcore --disable-x86 \
             --disable-x86-64 --disable-arm-v7a-neon

# 检查上一步命令执行结果
if [ $? -ne 0 ]; then
    echo "编译失败! 跳过so文件验证"
    exit 1
fi

echo "编译成功! 开始验证so文件16K对齐..."
echo "======================================"

# 2. 遍历并验证so文件
SO_DIR="android/libs/arm64-v8a"
ERROR_COUNT=0

# 安全遍历所有so文件（处理含空格/特殊字符的文件名）
find "$SO_DIR" -type f -name "*.so" -print0 | while IFS= read -r -d '' sofile; do
    echo "验证文件: $sofile"

    # 使用llvm-objdump检查LOAD段
    output=$("$LLVM_OBJDUMP" -p "$sofile" 2>&1 | grep LOAD)

    # 检查命令执行状态
    if [ $? -ne 0 ]; then
        echo "错误: 无法解析文件"
        echo "--------------------------------------"
        continue
    fi

    # 检查对齐情况
    misaligned=$(echo "$output" | awk '{ if (strtonum("0x"$5) < 16384) print }')

    if [ -n "$misaligned" ]; then
        echo "发现未16K对齐的段:"
        echo "$misaligned"
        ERROR_COUNT=$((ERROR_COUNT + 1))
    else
        echo "所有段均已16K对齐"
    fi

    echo "--------------------------------------"
done

# 3. 最终结果汇总
if [ "$ERROR_COUNT" -gt 0 ]; then
    echo "验证失败! 共发现 $ERROR_COUNT 个文件存在未对齐段"
    exit 2
else
    echo "所有so文件均已完美16K对齐!"
    exit 0
fi
#验证apk是否已适配 16k对齐：
#/Users/davy/Library/Android/sdk/build-tools/35.0.0/zipalign -v -c -P 16 4 APK_NAME.apk