#!/bin/bash
set -euo pipefail
mkdir -p /work /output/web
tar -C /source --exclude=.git --exclude='./opencv4' --exclude='./build-wasm' --exclude='./build-asmjs' --exclude='./dist' --exclude='./samples' -cf - . | tar -C /work -xf -
mkdir -p /work/opencv4
tar -xzf /opencv.tar.gz --strip-components=1 -C /work/opencv4
cd /work
python3 - <<'PY'
from pathlib import Path
for name in ['package-wasm.sh', 'web/wasmgz.sh']:
    path = Path(name)
    text = path.read_text().replace('\r', '')
    if name == 'package-wasm.sh':
        text = '\n'.join(line for line in text.splitlines() if not line.startswith('apt ')) + '\n'
        text = text.replace('mkdir opencv-build-wasm', 'mkdir -p opencv-build-wasm').replace('mkdir build-wasm', 'mkdir -p build-wasm').replace('mkdir build-asmjs', 'mkdir -p build-asmjs')
    path.write_text(text)
path = Path('opencv4/platforms/js/build_js.py')
text = path.read_text().replace('multiprocessing.cpu_count()', '6')
text = text.replace('str(6), "opencv.js"', 'str(6), "opencv_core", "opencv_imgproc", "opencv_photo", "opencv_calib3d"')
path.write_text(text)
PY
export CIMBAR_ROOT=/work
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-$(date +%s)}
bash -e ./package-wasm.sh
cp web/cimbar_js.html web/cimbar.wasm.tar.gz web/cimbar.asmjs.zip /output/
tar -xzf web/cimbar.wasm.tar.gz -C /output/web
cp web/favicon.ico web/icon-192x192.png web/icon-512x512.png /output/web/
echo 'HTML_BUILD_SUCCEEDED'
