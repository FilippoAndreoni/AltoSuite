#!/bin/bash
set -eu
mkdir -p .build/webp
cd .build/webp
if [[ ! -f libwebp-1.6.0/src/webp/encode.h ]];then
 curl -fLsS https://storage.googleapis.com/downloads.webmproject.org/releases/webp/libwebp-1.6.0.tar.gz -o lib.tar.gz
 echo 'e4ab7009bf0629fd11982d4c2aa83964cf244cffba7347ecd39019a9e38c4564  lib.tar.gz'|shasum -a 256 -c -
 tar xf lib.tar.gz
fi
for cpu in arm64 x86_64;do
 cmake -S libwebp-1.6.0 -B "$cpu" -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0 -DCMAKE_OSX_ARCHITECTURES=$cpu -DCMAKE_SYSTEM_NAME=Darwin -DCMAKE_SYSTEM_PROCESSOR=$cpu -DWEBP_BUILD_EXTRAS=OFF -DBUILD_SHARED_LIBS=OFF
 cmake --build "$cpu" --target webp sharpyuv -j5
done
for lib in webp sharpyuv;do
 lipo -create {arm64,x86_64}/lib$lib.a -output lib$lib.a
done
