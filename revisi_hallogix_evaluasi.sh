#!/usr/bin/env bash
set -euo pipefail

# Jalankan dari root project (folder yang berisi src/App.tsx).
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

if [[ ! -f src/App.tsx || ! -f src/components/WarehouseDigitalTwin.tsx ]]; then
  echo "ERROR: Simpan script ini di root folder project HalalLogix, sejajar dengan package.json."
  exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP=".backup-revisi-$STAMP"
mkdir -p "$BACKUP"
for f in src/App.tsx src/components/WarehouseDigitalTwin.tsx src/components/TelemetryIoTView.tsx src/components/WarehouseCctvLiveFeed.tsx src/index.css; do
  cp "$f" "$BACKUP/$(basename "$f")"
done

python3 <<'PY'
from pathlib import Path

def patch(file, old, new, label):
    p = Path(file)
    text = p.read_text()
    if new in text:
        print(f"[SKIP] {label}: sudah diterapkan")
    elif old not in text:
        print(f"[WARNING] {label}: pola tidak ditemukan, tidak diubah")
    else:
        p.write_text(text.replace(old, new, 1))
        print(f"[OK] {label}")

# EVALUASI 1: tombol anomali dari Gudang Digital jangan melempar pengguna ke tab IoT.
patch("src/App.tsx",
      "const handleTriggerAnomaly = (type: 'COLD_CHAIN' | 'QUARANTINE_SPILL' | 'EXPIRED_CERT') => {",
      "const handleTriggerAnomaly = (type: 'COLD_CHAIN' | 'QUARANTINE_SPILL' | 'EXPIRED_CERT', navigateToModule: boolean = true) => {",
      "Parameter navigasi anomali")
patch("src/App.tsx",
      "      setActiveTab('telemetry');\n    } else if (type === 'QUARANTINE_SPILL') {",
      "      if (navigateToModule) setActiveTab('telemetry');\n    } else if (type === 'QUARANTINE_SPILL') {",
      "Navigasi cold-chain bersyarat")
patch("src/App.tsx",
      "      setActiveTab('warehouse');\n    }\n  };\n\n  const handleResetSensors",
      "      if (navigateToModule) setActiveTab('warehouse');\n    }\n  };\n\n  const handleResetSensors",
      "Navigasi karantina bersyarat")
patch("src/App.tsx",
      "            onTriggerAnomaly={handleTriggerAnomaly}\n            simulationRunning={simulationRunning}",
      "            onTriggerAnomaly={(type) => handleTriggerAnomaly(type, false)}\n            simulationRunning={simulationRunning}",
      "Aksi anomali Gudang tetap pada tab aktif")

# EVALUASI 2: tombol Pause/Play untuk membaca Live Activity Log.
patch("src/components/WarehouseDigitalTwin.tsx",
      "  const [eventLogs, setEventLogs] = useState<Array<{ id: string; time: string; text: string; type: 'success' | 'info' | 'warning' }>>([",
      "  const [isActivityLogPaused, setIsActivityLogPaused] = useState<boolean>(false);\n  const [eventLogs, setEventLogs] = useState<Array<{ id: string; time: string; text: string; type: 'success' | 'info' | 'warning' }>>([",
      "State pause Live Activity Log")
patch("src/components/WarehouseDigitalTwin.tsx",
      '            <span className="text-[10px] text-slate-400 font-mono">Auto-scrolling telemetry</span>',
      '''            <button type="button" onClick={() => setIsActivityLogPaused(prev => !prev)}
              className="px-2 py-1 rounded border border-slate-700 bg-slate-900 text-[10px] font-semibold text-slate-200 hover:bg-slate-800"
              aria-label={isActivityLogPaused ? "Lanjutkan log" : "Jeda log"}>
              {isActivityLogPaused ? "▶ Lanjutkan Log" : "Ⅱ Jeda Log"}
            </button>''',
      "Tombol Pause/Play Live Activity Log")
patch("src/components/WarehouseDigitalTwin.tsx",
      '<div className="space-y-1.5 font-mono text-xs max-h-36 overflow-y-auto">',
      '''<div className="space-y-1.5 font-mono text-xs max-h-36 overflow-y-auto"
            aria-live="polite" data-log-paused={isActivityLogPaused}
            onMouseEnter={() => setIsActivityLogPaused(true)}
            onMouseLeave={() => setIsActivityLogPaused(false)}
            onTouchStart={() => setIsActivityLogPaused(true)}>''',
      "Pause log saat pointer/touch membaca")

# Optimasi kontrol sentuh dan teks pada layar kecil.
patch("src/index.css",
      "/* Realistic CCTV & AI Vision Animations */",
      '''/* Revisi evaluasi: optimasi kontrol layar sentuh dan layout mobile */
input[type="range"], button, [role="button"] { touch-action: manipulation; }
input[type="range"] { min-height: 28px; cursor: pointer; }
@media (max-width: 640px) {
  .mobile-stat-stack { display:flex; flex-direction:column; align-items:flex-start; gap:.35rem; min-width:0; }
  .mobile-stat-stack > * { max-width:100%; overflow-wrap:anywhere; }
}

/* Realistic CCTV & AI Vision Animations */''',
      "CSS responsif dan touch")
PY

echo
echo "Menjalankan build untuk memeriksa hasil revisi..."
if [[ -f package-lock.json ]]; then npm ci; fi
npm run build

echo
echo "SELESAI. Backup file asli tersimpan di: $BACKUP"
echo "Jalankan aplikasi dengan: npm run dev"
