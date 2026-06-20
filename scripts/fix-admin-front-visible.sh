#!/usr/bin/env bash
set -euo pipefail

echo "== Fix visibilidad frontend admin: catálogo + actividades =="

if [ ! -d apps/react/src ]; then
  echo "ERROR: no encuentro apps/react/src. Ejecuta desde la raíz del proyecto."
  exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
mkdir -p "backups/front_visible_${STAMP}"

cp apps/react/src/App.tsx "backups/front_visible_${STAMP}/App.tsx.bak" 2>/dev/null || true
cp apps/react/src/components/layout/LayoutAdmin.tsx "backups/front_visible_${STAMP}/LayoutAdmin.tsx.bak" 2>/dev/null || true

echo "== 1. Verificando páginas admin =="
ls -la apps/react/src/pages/admin | grep -E "CatalogoAdmin|ActividadesPuntosAdmin" || true

if [ ! -f apps/react/src/pages/admin/ActividadesPuntosAdmin.tsx ]; then
  echo "ERROR: no existe apps/react/src/pages/admin/ActividadesPuntosAdmin.tsx"
  echo "Primero ejecuta el script anterior de admin-beneficios-actividades-puntos.sh"
  exit 1
fi

if [ ! -f apps/react/src/pages/admin/CatalogoAdmin.tsx ]; then
  echo "ERROR: no existe apps/react/src/pages/admin/CatalogoAdmin.tsx"
  echo "Primero ejecuta el script anterior de admin-beneficios-actividades-puntos.sh"
  exit 1
fi

echo "== 2. Forzando imports y rutas en App.tsx =="
python3 - <<'PY'
from pathlib import Path
import re

p = Path("apps/react/src/App.tsx")
txt = p.read_text()

imports = [
    "import CatalogoAdmin from './pages/admin/CatalogoAdmin';",
    "import ActividadesPuntosAdmin from './pages/admin/ActividadesPuntosAdmin';",
]

for imp in imports:
    if imp not in txt:
        # insertar después del último import
        m = list(re.finditer(r"^import .+;$", txt, flags=re.M))
        if m:
            pos = m[-1].end()
            txt = txt[:pos] + "\n" + imp + txt[pos:]
        else:
            txt = imp + "\n" + txt

routes_to_add = [
    '              <Route path="catalogo" element={<CatalogoAdmin />} />',
    '              <Route path="catalog" element={<CatalogoAdmin />} />',
    '              <Route path="beneficios" element={<CatalogoAdmin />} />',
    '              <Route path="actividades" element={<ActividadesPuntosAdmin />} />',
    '              <Route path="acciones-puntos" element={<ActividadesPuntosAdmin />} />',
]

missing = [r for r in routes_to_add if r not in txt]

if missing:
    # Mejor caso: insertar dentro del bloque /admin, antes del cierre del Route admin.
    anchors = [
        '              <Route path="reglas" element={<ReglasAdmin />} />',
        '              <Route path="dashboard" element={<DashboardAdmin />} />',
        '              <Route index element={<DashboardAdmin />} />',
    ]

    inserted = False
    for a in anchors:
        if a in txt:
            txt = txt.replace(a, a + "\n" + "\n".join(missing))
            inserted = True
            break

    if not inserted:
        # Fallback: insertar antes del primer cierre de Routes si existe.
        marker = "            </Route>"
        if marker in txt:
            txt = txt.replace(marker, "\n".join(missing) + "\n" + marker, 1)
            inserted = True

    if not inserted:
        print("WARN: no pude insertar rutas automáticamente. Revisa App.tsx manualmente.")
else:
    print("Rutas ya estaban registradas.")

p.write_text(txt)
PY

echo "== 3. Forzando menú admin =="
python3 - <<'PY'
from pathlib import Path
import re

p = Path("apps/react/src/components/layout/LayoutAdmin.tsx")
if not p.exists():
    print("WARN: no existe LayoutAdmin.tsx")
    raise SystemExit(0)

txt = p.read_text()

items = [
    "{ to: '/admin/catalogo', label: 'Catálogo de beneficios' }",
    "{ to: '/admin/actividades', label: 'Actividades de puntos' }",
]

for item in items:
    if item in txt:
        continue

    # Caso array simple de menú
    if "const menu" in txt or "menuItems" in txt or "navItems" in txt:
        # insertar después de la primera entrada de reglas/catálogo si existe
        patterns = [
            r"(\{\s*to:\s*['\"]/admin/reglas['\"].*?\},)",
            r"(\{\s*to:\s*['\"]/admin/dashboard['\"].*?\},)",
            r"(\{\s*to:\s*['\"]/admin['\"].*?\},)",
        ]
        done = False
        for pat in patterns:
            m = re.search(pat, txt, flags=re.S)
            if m:
                insert = m.group(1) + "\n  " + item + ","
                txt = txt[:m.start(1)] + insert + txt[m.end(1):]
                done = True
                break
        if done:
            continue

    # Fallback visual: agregar bloque fijo de accesos arriba del contenido si existe <main
    if item not in txt and "Accesos rápidos admin" not in txt and "<main" in txt:
        quick = """
        <div style={{display:'flex',gap:8,flexWrap:'wrap',margin:'0 0 12px'}}>
          <a href="/admin/catalogo" style={{padding:'8px 12px',border:'1px solid #CBD5E1',borderRadius:10,textDecoration:'none',color:'#1E3A8A',fontWeight:700}}>Catálogo de beneficios</a>
          <a href="/admin/actividades" style={{padding:'8px 12px',border:'1px solid #CBD5E1',borderRadius:10,textDecoration:'none',color:'#1E3A8A',fontWeight:700}}>Actividades de puntos</a>
        </div>
"""
        txt = txt.replace("<main", quick + "\n      <main", 1)
        break

p.write_text(txt)
PY

echo "== 4. Mostrando evidencias =="
echo "-- App.tsx --"
grep -n "CatalogoAdmin\\|ActividadesPuntosAdmin\\|path=\"catalogo\"\\|path=\"actividades\"" apps/react/src/App.tsx || true

echo ""
echo "-- LayoutAdmin.tsx --"
grep -n "Catálogo de beneficios\\|Actividades de puntos\\|/admin/catalogo\\|/admin/actividades" apps/react/src/components/layout/LayoutAdmin.tsx || true

echo "== 5. Build local/contenedor =="
docker compose exec -T react sh -lc 'npm run build' || true

echo "== 6. Reconstruyendo React sin caché y recreando contenedor =="
docker compose build --no-cache react
docker compose up -d --force-recreate react proxy

echo "== 7. Health =="
curl -i http://localhost:${PROXY_PORT:-39080}/api/health || true

echo ""
echo "LISTO."
echo "Prueba estas rutas:"
echo "  http://localhost:${PROXY_PORT:-39080}/admin/catalogo"
echo "  http://localhost:${PROXY_PORT:-39080}/admin/actividades"
echo ""
echo "Si no aparece, abre en incógnito o limpia cache del navegador."
echo "Backup: backups/front_visible_${STAMP}"
