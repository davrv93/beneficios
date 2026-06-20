#!/usr/bin/env bash
set -euo pipefail

echo "== Espacio actual =="
df -h /

echo ""
echo "== 1. Limpiando build Flutter del proyecto =="
if [ -d apps/flutter ]; then
  cd apps/flutter
  flutter clean || true
  rm -rf build
  rm -rf ios/Pods
  rm -rf ios/Podfile.lock
  cd ../..
fi

echo ""
echo "== 2. Limpiando DerivedData de Xcode =="
rm -rf ~/Library/Developer/Xcode/DerivedData/*

echo ""
echo "== 3. Limpiando temporales de Xcode/Flutter =="
rm -rf /var/folders/*/*/*/flutter_tools.* 2>/dev/null || true
rm -rf /var/folders/*/*/*/temporary_xcresult_bundle 2>/dev/null || true
rm -rf ~/Library/Developer/Xcode/Archives/* 2>/dev/null || true
rm -rf ~/Library/Developer/Xcode/iOS\ DeviceSupport/* 2>/dev/null || true

echo ""
echo "== 4. Limpiando simuladores no disponibles =="
xcrun simctl delete unavailable || true

echo ""
echo "== 5. Limpiando cache CocoaPods =="
rm -rf ~/Library/Caches/CocoaPods
rm -rf ~/.cocoapods/repos/trunk 2>/dev/null || true

echo ""
echo "== 6. Limpiando cache Flutter/Pub sin borrar SDK =="
flutter pub cache repair || true

echo ""
echo "== 7. Limpiando Docker SIN borrar volúmenes =="
docker builder prune -af || true
docker image prune -af || true
docker container prune -f || true

echo ""
echo "== 8. Espacio después =="
df -h /

echo ""
echo "LISTO."
echo "IMPORTANTE: NO se ejecutó docker system prune --volumes ni docker compose down -v."
