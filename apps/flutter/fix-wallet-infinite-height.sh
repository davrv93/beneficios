#!/usr/bin/env bash
set -euo pipefail

echo "== Fix WalletScreen: Row con altura infinita =="

if [ ! -f lib/screens/wallet/wallet_screen.dart ]; then
  echo "ERROR: ejecuta dentro de apps/flutter"
  exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="../../backups/flutter_wallet_layout_${STAMP}"
mkdir -p "$BACKUP_DIR"
cp lib/screens/wallet/wallet_screen.dart "$BACKUP_DIR/wallet_screen.dart.bak"

echo "== 1. Reemplazando CrossAxisAlignment.stretch en WalletScreen =="
python3 - <<'PY'
from pathlib import Path

p = Path("lib/screens/wallet/wallet_screen.dart")
txt = p.read_text()

txt = txt.replace(
    "crossAxisAlignment: CrossAxisAlignment.stretch,",
    "crossAxisAlignment: CrossAxisAlignment.start,"
)

txt = txt.replace(
    "crossAxisAlignment: CrossAxisAlignment.stretch",
    "crossAxisAlignment: CrossAxisAlignment.start"
)

p.write_text(txt)
print("OK wallet_screen.dart corregido")
PY

echo "== 2. Verificando líneas críticas =="
grep -n "Row\|crossAxisAlignment" lib/screens/wallet/wallet_screen.dart | head -80 || true

echo "== 3. Analyze =="
flutter analyze || true

echo ""
echo "LISTO."
echo "Backup: $BACKUP_DIR"
