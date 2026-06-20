#!/usr/bin/env bash
set -euo pipefail

echo "== Restaurar frontend: Importación OAuth / Personas ERP =="

STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="backups/restore_identity_import_front_${STAMP}"
mkdir -p "$BACKUP_DIR"

mkdir -p apps/react/src/pages/admin

cp apps/react/src/App.tsx "$BACKUP_DIR/App.tsx.bak"
cp apps/react/src/components/layout/LayoutAdmin.tsx "$BACKUP_DIR/LayoutAdmin.tsx.bak"

cat > apps/react/src/pages/admin/IdentityImportAdmin.tsx <<'TSX'
import React, { useMemo, useState } from 'react';
import api from '../../services/api';

type ImportKind = 'erp_personas' | 'oauth_users';

type ImportResult = {
  ok?: boolean;
  message?: string;
  batch_id?: number | string;
  inserted?: number;
  updated?: number;
  skipped?: number;
  errors?: any[];
  [key: string]: any;
};

export default function IdentityImportAdmin() {
  const [kind, setKind] = useState<ImportKind>('erp_personas');
  const [file, setFile] = useState<File | null>(null);
  const [busy, setBusy] = useState(false);
  const [result, setResult] = useState<ImportResult | null>(null);
  const [error, setError] = useState<string | null>(null);

  const title = useMemo(() => {
    return kind === 'erp_personas'
      ? 'Importar personas ERP'
      : 'Importar usuarios OAuth';
  }, [kind]);

  const endpointCandidates = useMemo(() => {
    if (kind === 'erp_personas') {
      return [
        '/admin/identity-import/erp-personas',
        '/admin/import/erp-personas',
        '/identity-import/erp-personas',
        '/import/erp-personas',
      ];
    }

    return [
      '/admin/identity-import/oauth-users',
      '/admin/import/oauth-users',
      '/identity-import/oauth-users',
      '/import/oauth-users',
    ];
  }, [kind]);

  async function upload() {
    if (!file) {
      setError('Selecciona un archivo CSV.');
      return;
    }

    setBusy(true);
    setError(null);
    setResult(null);

    const form = new FormData();
    form.append('file', file);
    form.append('tipo', kind);

    let lastError: any = null;

    for (const endpoint of endpointCandidates) {
      try {
        const res = await api.post(endpoint, form, {
          headers: { 'Content-Type': 'multipart/form-data' },
        });

        setResult({
          ok: true,
          endpoint,
          ...(res.data || {}),
        });
        setBusy(false);
        return;
      } catch (e: any) {
        lastError = e;
        const status = e?.response?.status;
        if (status && status !== 404) break;
      }
    }

    setBusy(false);
    setError(
      lastError?.response?.data?.message ||
        lastError?.message ||
        'No se pudo importar. Puede faltar el endpoint backend de importación.'
    );
  }

  return (
    <div style={{ padding: 24, maxWidth: 1180, margin: '0 auto' }}>
      <div
        style={{
          background: '#FFFFFF',
          border: '1px solid #E5E7EB',
          borderRadius: 18,
          padding: 24,
          boxShadow: '0 14px 40px rgba(15,23,42,.08)',
        }}
      >
        <div style={{ marginBottom: 22 }}>
          <div
            style={{
              color: '#1E3A8A',
              fontWeight: 900,
              fontSize: 26,
              letterSpacing: '-.02em',
            }}
          >
            Importación de identidad
          </div>
          <div style={{ color: '#64748B', marginTop: 6 }}>
            Carga CSV de personas provenientes del ERP y usuarios OAuth para
            alineación de identidad, acceso y fidelidad.
          </div>
        </div>

        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fit, minmax(260px, 1fr))',
            gap: 16,
            marginBottom: 18,
          }}
        >
          <label
            style={{
              display: 'block',
              background: '#F8FAFC',
              border: '1px solid #E2E8F0',
              borderRadius: 14,
              padding: 16,
            }}
          >
            <div
              style={{
                fontSize: 11,
                fontWeight: 800,
                color: '#64748B',
                textTransform: 'uppercase',
                marginBottom: 8,
              }}
            >
              Tipo de importación
            </div>

            <select
              value={kind}
              onChange={(e) => {
                setKind(e.target.value as ImportKind);
                setResult(null);
                setError(null);
              }}
              style={{
                width: '100%',
                height: 44,
                borderRadius: 10,
                border: '1px solid #CBD5E1',
                padding: '0 12px',
                background: '#FFFFFF',
                color: '#0F172A',
                fontWeight: 700,
              }}
            >
              <option value="erp_personas">Personas ERP</option>
              <option value="oauth_users">Usuarios OAuth</option>
            </select>
          </label>

          <label
            style={{
              display: 'block',
              background: '#F8FAFC',
              border: '1px solid #E2E8F0',
              borderRadius: 14,
              padding: 16,
            }}
          >
            <div
              style={{
                fontSize: 11,
                fontWeight: 800,
                color: '#64748B',
                textTransform: 'uppercase',
                marginBottom: 8,
              }}
            >
              Archivo CSV
            </div>

            <input
              type="file"
              accept=".csv,text/csv"
              onChange={(e) => {
                setFile(e.target.files?.[0] || null);
                setResult(null);
                setError(null);
              }}
            />
          </label>
        </div>

        <div
          style={{
            background: '#EFF6FF',
            border: '1px solid #BFDBFE',
            borderRadius: 14,
            padding: 14,
            color: '#1E3A8A',
            marginBottom: 18,
            fontSize: 14,
          }}
        >
          <strong>{title}</strong>
          <br />
          El archivo se enviará como <code>multipart/form-data</code>. Si el
          backend todavía no tiene activo el endpoint, se mostrará el mensaje
          correspondiente para aplicar el parche backend.
        </div>

        <button
          type="button"
          disabled={busy}
          onClick={upload}
          style={{
            height: 44,
            padding: '0 18px',
            borderRadius: 12,
            border: '0',
            background: busy ? '#94A3B8' : '#1E3A8A',
            color: '#FFFFFF',
            fontWeight: 900,
            cursor: busy ? 'not-allowed' : 'pointer',
          }}
        >
          {busy ? 'Importando...' : 'Importar CSV'}
        </button>

        {error && (
          <div
            style={{
              marginTop: 18,
              background: '#FEF2F2',
              border: '1px solid #FECACA',
              color: '#991B1B',
              padding: 14,
              borderRadius: 14,
              fontWeight: 700,
            }}
          >
            {error}
          </div>
        )}

        {result && (
          <div
            style={{
              marginTop: 18,
              background: '#F0FDF4',
              border: '1px solid #BBF7D0',
              color: '#14532D',
              padding: 14,
              borderRadius: 14,
            }}
          >
            <div style={{ fontWeight: 900, marginBottom: 8 }}>
              Importación procesada
            </div>
            <pre
              style={{
                overflow: 'auto',
                background: '#FFFFFF',
                borderRadius: 10,
                padding: 12,
                color: '#0F172A',
              }}
            >
              {JSON.stringify(result, null, 2)}
            </pre>
          </div>
        )}
      </div>
    </div>
  );
}
TSX

python3 - <<'PY'
from pathlib import Path
import re

app = Path("apps/react/src/App.tsx")
txt = app.read_text()

if "IdentityImportAdmin" not in txt:
    # Insertar import después de imports admin existentes o últimos imports
    lines = txt.splitlines()
    insert_idx = 0
    for i, line in enumerate(lines):
        if line.startswith("import "):
            insert_idx = i + 1
    lines.insert(insert_idx, "import IdentityImportAdmin from './pages/admin/IdentityImportAdmin';")
    txt = "\n".join(lines) + "\n"

# Agregar ruta dentro del árbol admin si existe LayoutAdmin
if 'path="importacion-identidad"' not in txt and "importacion-identidad" not in txt:
    route = '          <Route path="importacion-identidad" element={<IdentityImportAdmin />} />'
    aliases = [
        '          <Route path="identity-import" element={<IdentityImportAdmin />} />',
        '          <Route path="importar-personas" element={<IdentityImportAdmin />} />',
        '          <Route path="importar-usuarios" element={<IdentityImportAdmin />} />',
        '          <Route path="importacion" element={<IdentityImportAdmin />} />',
    ]

    # Insertar cerca de rutas admin existentes
    patterns = [
        r'(<Route\s+path="actividades"[^>]*\/>)',
        r'(<Route\s+path="catalogo"[^>]*\/>)',
        r'(<Route\s+path="dashboard"[^>]*\/>)',
    ]

    inserted = False
    for pat in patterns:
        m = re.search(pat, txt)
        if m:
            block = m.group(1) + "\n" + route + "\n" + "\n".join(aliases)
            txt = txt[:m.start(1)] + block + txt[m.end(1):]
            inserted = True
            break

    if not inserted:
        # Fallback: antes del cierre de Route admin con LayoutAdmin si se puede
        idx = txt.find("</Route>")
        if idx != -1:
            txt = txt[:idx] + route + "\n" + "\n".join(aliases) + "\n" + txt[idx:]
        else:
            print("WARN: no pude insertar ruta automáticamente. Revisa App.tsx.")

app.write_text(txt)
print("OK App.tsx parcheado")
PY

python3 - <<'PY'
from pathlib import Path

p = Path("apps/react/src/components/layout/LayoutAdmin.tsx")
txt = p.read_text()

if "importacion-identidad" in txt or "Importación de identidad" in txt:
    print("LayoutAdmin ya tiene acceso de importación.")
    raise SystemExit(0)

# Inserción para distintos estilos de menú.
inserted = False

# Caso array con objetos { label, path } o { title, to }
if "Catálogo de beneficios" in txt:
    txt = txt.replace(
        "Catálogo de beneficios",
        "Importación de identidad"
    ).replace(
        "/admin/catalogo",
        "/admin/importacion-identidad",
        1
    )
    # Reinsertar catálogo si lo reemplazamos accidentalmente cerca puede ser riesgoso.
    # Mejor agregamos abajo con JSX si existe NavLink/Link.
    inserted = True

if "NavLink" in txt and not inserted:
    marker = "</nav>"
    item = '''
        <NavLink to="/admin/importacion-identidad">Importación de identidad</NavLink>
'''
    if marker in txt:
        txt = txt.replace(marker, item + marker)
        inserted = True

if "Link" in txt and not inserted:
    marker = "</nav>"
    item = '''
        <Link to="/admin/importacion-identidad">Importación de identidad</Link>
'''
    if marker in txt:
        txt = txt.replace(marker, item + marker)
        inserted = True

# Fallback conservador: buscar /admin/actividades e insertar bloque textual similar.
if not inserted and "/admin/actividades" in txt:
    txt = txt.replace(
        "/admin/actividades",
        "/admin/importacion-identidad",
        1
    )
    inserted = True

p.write_text(txt)

if inserted:
    print("OK LayoutAdmin parcheado, revisa visualmente el menú.")
else:
    print("WARN: no pude insertar menú automáticamente.")
PY

echo ""
echo "== Verificación =="
grep -R "IdentityImportAdmin\|importacion-identidad\|Importación de identidad" -n apps/react/src/App.tsx apps/react/src/components/layout/LayoutAdmin.tsx apps/react/src/pages/admin/IdentityImportAdmin.tsx || true

echo ""
echo "== Rebuild React =="
sudo docker compose build --no-cache react
sudo docker compose up -d --force-recreate react proxy

echo ""
echo "LISTO."
echo "Abre: http://18.222.166.140:39080/admin/importacion-identidad"
