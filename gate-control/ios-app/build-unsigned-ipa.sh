#!/bin/bash
# 在 Mac 上一键编译未签名 IPA（无需开发者证书，之后用 AltStore/爱思助手/Xcode 自签安装）
# 用法：cd ios-app && ./build-unsigned-ipa.sh
# 产物：ios-app/build/ZhiXingGate-unsigned.ipa
set -e
cd "$(dirname "$0")"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "错误：未找到 xcodebuild。请在 Mac 上安装 Xcode（App Store 免费）后重试。"
  echo "本脚本不能在 Linux/Windows 上运行——iOS 编译必须有 Xcode 与 iOS SDK。"
  exit 1
fi

echo "==> 编译（关闭签名）..."
xcodebuild \
  -project ZhiXingGate.xcodeproj \
  -scheme ZhiXingGate \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP_PATH="build/DerivedData/Build/Products/Release-iphoneos/ZhiXingGate.app"
if [ ! -d "$APP_PATH" ]; then
  echo "错误：未找到编译产物 $APP_PATH"
  exit 1
fi

echo "==> 打包未签名 IPA（Payload 结构）..."
rm -rf build/Payload build/ZhiXingGate-unsigned.ipa
mkdir -p build/Payload
cp -R "$APP_PATH" build/Payload/
(cd build && zip -qry ZhiXingGate-unsigned.ipa Payload)
rm -rf build/Payload

echo "完成：$(pwd)/build/ZhiXingGate-unsigned.ipa"
echo "下一步签名安装（任选其一，手机需开启开发者模式：设置→隐私与安全性→开发者模式）："
echo "  1) AltStore：电脑装 AltServer，手机装 AltStore，同一 Wi-Fi 下用免费 Apple ID 签名安装此 IPA（7天自动续签）"
echo "  2) 爱思助手：数据线连电脑，爱思助手「工具箱→IPA签名」用自己的 Apple ID 签名后安装"
echo "  3) Xcode 自签：直接用 Xcode 打开工程选自己的 Team 运行到手机（见 README 路径①）"
