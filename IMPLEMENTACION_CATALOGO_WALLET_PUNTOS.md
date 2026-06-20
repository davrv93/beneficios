# Implementación: Catálogo inteligente, Wallet y Sistema de puntos

## Objetivo

Se implementó una capa funcional para:

- Catálogo inteligente por categorías: Alimentación, Salud, Educación y Tecnología.
- Geolocalización para priorizar beneficios cercanos al campus o al usuario.
- Wallet con saldo, historial, próximos vencimientos y recompensas de la universidad.
- Sistema de puntos por interacción con el ecosistema UPeU, no solo por compras.
- Caducidad semestral de puntos para evitar inflación.

## No pérdida de datos

Las migraciones nuevas son no destructivas:

- Solo agregan columnas con `ADD COLUMN IF NOT EXISTS`.
- Crean tablas nuevas si no existen.
- No hacen `DROP`, `TRUNCATE` ni `DELETE` en datos existentes.
- Los seeders usan `updateOrCreate`/`updateOrInsert` para no duplicar registros.

Antes de aplicar en tu entorno local/servidor, ejecuta:

```bash
bash scripts/apply-intelligent-catalog-wallet-points.sh
```

El script crea backup en:

```txt
backups/<fecha>/postgres_full.dump
backups/<fecha>/identity_imported_data.sql
backups/<fecha>/counts_before.txt
backups/<fecha>/counts_after.txt
```

## Backend agregado

### Migración

```txt
apps/laravel/database/migrations/2026_06_19_000030_intelligent_catalog_wallet_gamification.php
```

### Modelos

```txt
apps/laravel/app/Models/AccionPuntos.php
apps/laravel/app/Models/EventoPuntos.php
apps/laravel/app/Models/BeneficioReview.php
```

### Servicio

```txt
apps/laravel/app/Services/EngagementPointsService.php
```

### Controlador

```txt
apps/laravel/app/Http/Controllers/Api/Points/PointsActionController.php
```

### Endpoints nuevos

```txt
GET  /api/catalog/inteligente
GET  /api/catalog/recompensas-universidad
GET  /api/wallet/recompensas
GET  /api/points/actions
POST /api/points/claim
POST /api/points/check-in
POST /api/points/review-benefit
POST /api/points/qr-event
POST /api/points/wellness-steps
POST /api/points/recycling
```

## Acciones de puntos sembradas

```txt
checkin_diario
feedback_comercio
perfil_completo
asistencia_evento_qr
biblioteca_puntual
voluntariado_hora
reto_pasos
reciclaje_qr
```

## Frontend React

Se actualizaron:

```txt
apps/react/src/pages/user/Catalogo.tsx
apps/react/src/pages/user/Wallet.tsx
apps/react/src/pages/user/Logros.tsx
```

Ahora el catálogo muestra filtros por grupo, búsqueda, geolocalización, descuentos cercanos y recompensas UPeU. Wallet muestra saldo, historial, vencimiento semestral y recompensas internas.

## Flutter

Se actualizaron:

```txt
apps/flutter/lib/screens/catalog/catalog_screen.dart
apps/flutter/lib/screens/wallet/wallet_screen.dart
apps/flutter/lib/screens/gamification/achievements_screen.dart
```

El Flutter usa `geolocator` para catálogo cercano, consume recompensas de Wallet y muestra acciones para ganar puntos.

## Ejecutar Flutter

Desde la raíz del proyecto:

```bash
cd apps/flutter
flutter clean
flutter pub get
flutter devices
```

Para iOS simulator:

```bash
open -a Simulator
flutter run -d ios
```

Para Chrome/Web:

```bash
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:39080
```

Para Android emulator:

```bash
flutter emulators
flutter emulators --launch <ID_EMULADOR>
flutter run -d android --dart-define=API_BASE_URL=http://10.0.2.2:39080
```

Para iOS simulator en Mac normalmente puedes usar localhost:

```bash
flutter run -d ios --dart-define=API_BASE_URL=http://localhost:39080
```

## Validación API

```bash
curl -i http://localhost:39080/api/health
curl -i http://localhost:39080/api/catalog/inteligente -H "Authorization: Bearer <TOKEN>"
curl -i http://localhost:39080/api/wallet/recompensas -H "Authorization: Bearer <TOKEN>"
curl -i http://localhost:39080/api/points/actions -H "Authorization: Bearer <TOKEN>"
```
