import React, { useEffect, useMemo, useState } from 'react';
import api from '../../services/api';

type Batch = {
  id: number;
  tipo: string;
  status: string;
  original_filename?: string;
  total_rows?: number;
  processed_rows?: number;
  inserted_rows?: number;
  updated_rows?: number;
  skipped_rows?: number;
  error_rows?: number;
  error_message?: string;
  created_at?: string;
};

type JobRow = {
  id: number;
  queue?: string;
  attempts?: number;
  name?: string;
  status?: string;
  created_at?: string;
  failed_at?: string;
  exception?: string;
};

export default function IdentityImportAdmin() {
  const [tipo, setTipo] = useState('erp_personas');
  const [file, setFile] = useState<File | null>(null);
  const [batches, setBatches] = useState<Batch[]>([]);
  const [jobs, setJobs] = useState<JobRow[]>([]);
  const [failedJobs, setFailedJobs] = useState<JobRow[]>([]);
  const [selected, setSelected] = useState<any | null>(null);
  const [oauthCandidates, setOauthCandidates] = useState<any[]>([]);
  const [busy, setBusy] = useState(false);
  const [loading, setLoading] = useState(false);
  const [msg, setMsg] = useState<string | null>(null);
  const [err, setErr] = useState<string | null>(null);

  const hasRunning = useMemo(() => batches.some((b) => ['PENDING', 'RUNNING'].includes(b.status)), [batches]);

  async function refresh() {
    setLoading(true);
    try {
      const [bRes, jRes, oRes] = await Promise.all([
        api.get('/admin/identity-import'),
        api.get('/admin/identity-import/jobs-table'),
        api.get('/admin/identity-import/detect-oauth'),
      ]);
      setBatches(bRes.data?.batches || []);
      setJobs(jRes.data?.jobs || []);
      setFailedJobs(jRes.data?.failed_jobs || []);
      setOauthCandidates(oRes.data?.candidates || []);
    } catch (e: any) {
      setErr(e?.response?.data?.message || e.message || 'No se pudo cargar importaciones.');
    } finally {
      setLoading(false);
    }
  }

  async function upload() {
    if (!file) {
      setErr('Selecciona un archivo CSV.');
      return;
    }
    setBusy(true);
    setErr(null);
    setMsg(null);
    const form = new FormData();
    form.append('tipo', tipo);
    form.append('file', file);
    try {
      const res = await api.post('/admin/identity-import/upload', form, { headers: { 'Content-Type': 'multipart/form-data' } });
      setMsg(res.data?.message || 'CSV enviado al worker.');
      setFile(null);
      await refresh();
    } catch (e: any) {
      setErr(e?.response?.data?.message || e.message || 'No se pudo subir el CSV.');
    } finally {
      setBusy(false);
    }
  }

  async function openBatch(id: number) {
    try {
      const res = await api.get(`/admin/identity-import/${id}`);
      setSelected(res.data);
    } catch (e: any) {
      setErr(e?.response?.data?.message || e.message || 'No se pudo abrir el detalle.');
    }
  }

  useEffect(() => {
    refresh();
    const timer = window.setInterval(refresh, 2500);
    return () => window.clearInterval(timer);
  }, []);

  return (
    <div style={s.page}>
      <section style={s.card}>
        <div style={s.head}>
          <div>
            <h1 style={s.title}>Importación CSV de identidad</h1>
            <p style={s.sub}>Personas ERP y usuarios OAuth procesados por Job Laravel + worker con polling.</p>
          </div>
          <button style={s.refresh} onClick={refresh} disabled={loading}>{loading ? 'Actualizando...' : 'Actualizar'}</button>
        </div>

        <div style={s.grid}>
          <label style={s.field}>
            <span style={s.label}>Tipo de importación</span>
            <select value={tipo} onChange={(e) => setTipo(e.target.value)} style={s.input}>
              <option value="erp_personas">Personas ERP</option>
              <option value="oauth_users">Usuarios OAuth</option>
            </select>
          </label>

          <label style={s.field}>
            <span style={s.label}>Archivo CSV</span>
            <input type="file" accept=".csv,text/csv" onChange={(e) => setFile(e.target.files?.[0] || null)} style={s.input} />
          </label>

          <div style={{ display: 'flex', alignItems: 'end' }}>
            <button onClick={upload} disabled={busy} style={s.primary}>{busy ? 'Enviando...' : 'Importar CSV'}</button>
          </div>
        </div>

        {msg && <div style={s.ok}>{msg}</div>}
        {err && <div style={s.error}>{err}</div>}

        <div style={s.kpis}>
          <div style={s.kpi}><b>{batches.length}</b><span>Importaciones</span></div>
          <div style={s.kpi}><b>{batches.filter((b) => b.status === 'RUNNING').length}</b><span>En proceso</span></div>
          <div style={s.kpi}><b>{jobs.length}</b><span>Jobs pendientes</span></div>
          <div style={s.kpi}><b>{failedJobs.length}</b><span>Jobs fallidos</span></div>
        </div>

        {hasRunning && <div style={s.polling}>Polling activo cada 2.5s.</div>}
        <div style={s.note}><b>OAuth detectado:</b> {oauthCandidates.length > 0 ? oauthCandidates.map((x) => x.table_name).join(', ') : 'No se detectó tabla OAuth con username/password en esta BD.'}</div>
      </section>

      <section style={s.card}>
        <h2 style={s.sectionTitle}>Tabla de importaciones</h2>
        <div style={s.tableWrap}>
          <table style={s.table}>
            <thead><tr><th style={s.th}>ID</th><th style={s.th}>Tipo</th><th style={s.th}>Archivo</th><th style={s.th}>Estado</th><th style={s.th}>Progreso</th><th style={s.th}>Insert.</th><th style={s.th}>Actual.</th><th style={s.th}>Skip</th><th style={s.th}>Errores</th><th style={s.th}>Acción</th></tr></thead>
            <tbody>
              {batches.map((b) => {
                const total = Number(b.total_rows || 0);
                const processed = Number(b.processed_rows || 0);
                const pct = total > 0 ? Math.min(100, Math.round((processed / total) * 100)) : 0;
                return <tr key={b.id}>
                  <td style={s.td}>{b.id}</td><td style={s.td}>{b.tipo}</td><td style={s.td}>{b.original_filename}</td><td style={s.td}><span style={badge(b.status)}>{b.status}</span></td>
                  <td style={s.td}><div style={s.progressOuter}><div style={{ ...s.progressInner, width: `${pct}%` }} /></div><small>{processed}/{total} · {pct}%</small></td>
                  <td style={s.td}>{b.inserted_rows || 0}</td><td style={s.td}>{b.updated_rows || 0}</td><td style={s.td}>{b.skipped_rows || 0}</td><td style={s.td}>{b.error_rows || 0}</td>
                  <td style={s.td}><button style={s.linkBtn} onClick={() => openBatch(b.id)}>Detalle</button></td>
                </tr>;
              })}
              {batches.length === 0 && <tr><td style={s.empty} colSpan={10}>Sin importaciones registradas.</td></tr>}
            </tbody>
          </table>
        </div>
      </section>

      <section style={s.card}>
        <h2 style={s.sectionTitle}>Jobs pendientes</h2>
        <div style={s.tableWrap}>
          <table style={s.table}>
            <thead><tr><th style={s.th}>ID</th><th style={s.th}>Queue</th><th style={s.th}>Job</th><th style={s.th}>Intentos</th><th style={s.th}>Estado</th><th style={s.th}>Creado</th></tr></thead>
            <tbody>
              {jobs.map((j) => <tr key={j.id}><td style={s.td}>{j.id}</td><td style={s.td}>{j.queue}</td><td style={s.td}>{shortName(j.name)}</td><td style={s.td}>{j.attempts}</td><td style={s.td}><span style={badge(j.status || 'PENDING')}>{j.status || 'PENDING'}</span></td><td style={s.td}>{fmt(j.created_at)}</td></tr>)}
              {jobs.length === 0 && <tr><td style={s.empty} colSpan={6}>No hay jobs pendientes.</td></tr>}
            </tbody>
          </table>
        </div>
      </section>

      {failedJobs.length > 0 && <section style={s.card}><h2 style={s.sectionTitle}>Jobs fallidos</h2><pre style={s.pre}>{JSON.stringify(failedJobs, null, 2)}</pre></section>}
      {selected && <section style={s.card}><h2 style={s.sectionTitle}>Detalle batch #{selected.batch?.id}</h2><pre style={s.pre}>{JSON.stringify(selected.batch, null, 2)}</pre><h3 style={s.sectionTitle}>Errores de filas</h3><pre style={s.pre}>{JSON.stringify(selected.errors || [], null, 2)}</pre></section>}
    </div>
  );
}

function shortName(name?: string) { if (!name) return '-'; return name.split('\\').pop() || name; }
function fmt(value?: string) { if (!value) return '-'; try { return new Date(value).toLocaleString(); } catch { return value; } }
function badge(status: string): React.CSSProperties {
  const base: React.CSSProperties = { display: 'inline-block', padding: '4px 9px', borderRadius: 999, fontSize: 11, fontWeight: 900, letterSpacing: '.03em' };
  if (status === 'COMPLETED') return { ...base, background: '#DCFCE7', color: '#166534' };
  if (status === 'RUNNING') return { ...base, background: '#DBEAFE', color: '#1E40AF' };
  if (status === 'FAILED') return { ...base, background: '#FEE2E2', color: '#991B1B' };
  return { ...base, background: '#FEF3C7', color: '#92400E' };
}
const s: Record<string, React.CSSProperties> = {
  page: { display: 'grid', gap: 18 },
  card: { background: '#FFFFFF', border: '1px solid #E5E7EB', borderRadius: 18, padding: 22, boxShadow: '0 14px 34px rgba(15,23,42,.06)' },
  head: { display: 'flex', justifyContent: 'space-between', gap: 16, alignItems: 'start' },
  title: { margin: 0, color: '#0C2340', fontSize: 26, fontWeight: 900 },
  sub: { margin: '6px 0 0', color: '#64748B' },
  grid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(240px,1fr))', gap: 14, marginTop: 18 },
  field: { display: 'grid', gap: 7 }, label: { fontSize: 11, fontWeight: 900, color: '#64748B', textTransform: 'uppercase' },
  input: { minHeight: 42, border: '1px solid #CBD5E1', borderRadius: 10, padding: '8px 10px', background: '#FFFFFF' },
  primary: { height: 42, border: 0, borderRadius: 10, background: '#1E3A8A', color: '#FFFFFF', padding: '0 18px', fontWeight: 900 },
  refresh: { border: '1px solid #CBD5E1', borderRadius: 10, background: '#FFFFFF', color: '#1E3A8A', padding: '9px 12px', fontWeight: 800 },
  ok: { marginTop: 14, background: '#ECFDF5', border: '1px solid #A7F3D0', color: '#065F46', padding: 12, borderRadius: 12, fontWeight: 700 },
  error: { marginTop: 14, background: '#FEF2F2', border: '1px solid #FECACA', color: '#991B1B', padding: 12, borderRadius: 12, fontWeight: 700 },
  polling: { marginTop: 14, background: '#EFF6FF', border: '1px solid #BFDBFE', color: '#1D4ED8', padding: 12, borderRadius: 12, fontWeight: 700 },
  note: { marginTop: 14, background: '#F8FAFC', border: '1px solid #E2E8F0', color: '#334155', padding: 12, borderRadius: 12 },
  kpis: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(160px,1fr))', gap: 12, marginTop: 18 },
  kpi: { background: '#F8FAFC', border: '1px solid #E2E8F0', borderRadius: 14, padding: 14, display: 'grid', gap: 4 },
  sectionTitle: { margin: '0 0 12px', color: '#0F172A', fontSize: 18 }, tableWrap: { overflowX: 'auto' }, table: { width: '100%', borderCollapse: 'collapse', fontSize: 13 },
  th: { textAlign: 'left', padding: 10, borderBottom: '1px solid #E2E8F0', color: '#475569', background: '#F8FAFC' },
  td: { padding: 10, borderBottom: '1px solid #F1F5F9', verticalAlign: 'top' }, empty: { padding: 18, textAlign: 'center', color: '#64748B' },
  linkBtn: { border: '1px solid #CBD5E1', borderRadius: 8, background: '#FFFFFF', color: '#1E3A8A', padding: '6px 10px', fontWeight: 800 },
  progressOuter: { width: 140, height: 8, background: '#E2E8F0', borderRadius: 999, overflow: 'hidden', marginBottom: 4 }, progressInner: { height: '100%', background: '#1E3A8A', borderRadius: 999 },
  pre: { background: '#0F172A', color: '#E2E8F0', padding: 14, borderRadius: 12, overflowX: 'auto', fontSize: 12 },
};
