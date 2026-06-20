#!/usr/bin/env bash
set -euo pipefail

echo "== Volviendo CocoaPods al CDN rápido =="

cd apps/flutter

echo "== 1. Restaurando Podfile para usar CDN =="
python3 - <<'PY'
from pathlib import Path

p = Path("ios/Podfile")
txt = p.read_text()

# Quitar sources previos
lines = []
for line in txt.splitlines():
    s = line.strip()
    if s.startswith("source ") and ("CocoaPods/Specs.git" in s or "cdn.cocoapods.org" in s):
        continue
    lines.append(line)

txt = "source 'https://cdn.cocoapods.org/'\n" + "\n".join(lines) + "\n"
p.write_text(txt)

print("OK Podfile actualizado a CDN")
PY

echo "== 2. Borrando repo Git gigante parcial si quedó clonado =="
rm -rf ~/.cocoapods/repos/cocoapods
rm -rf ~/.cocoapods/repos/master

echo "== 3. Limpiando build iOS local =="
flutter clean || true
rm -rf build
rm -rf ios/Pods
rm -f ios/Podfile.lock

echo "== 4. Obteniendo dependencias Flutter =="
flutter pub get

echo "== 5. Instalando Pods SIN repo-update =="
cd ios
COCOAPODS_DISABLE_STATS=true pod install --verbose
cd ..

echo "== 6. Ejecutando iOS Simulator =="
flutter run -d 1FF988E4-79C4-4DF0-9E5A-233E8B039DFA \
  --dart-define=API_BASE_URL=http://localhost:39080
