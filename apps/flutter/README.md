# UPeU Fidelidad — App Móvil (Flutter)

App móvil del Programa de Fidelidad UPeU: billetera de puntos en tiempo
real (socket + polling), catálogo de beneficios, canje con QR offline,
gamificación y notificaciones push.

Flutter **no corre dentro de Docker** (no tiene sentido contenedorizar
un build móvil); este directorio se compila localmente con el SDK de
Flutter, apuntando al backend que sí levanta `docker compose up`.

## Requisitos

- Flutter SDK 3.3+ (`flutter --version`)
- Android Studio / Xcode según la plataforma destino
- El stack backend corriendo (`docker compose up -d` en la raíz del proyecto)

## Configuración de entorno

La app apunta al proxy nginx del stack (puerto `39080` por defecto).
Pasa la URL base en tiempo de compilación con `--dart-define`:

```bash
# Emulador Android (10.0.2.2 = alias del host desde el emulador)
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:39080

# Dispositivo físico en la misma red Wi-Fi que el servidor
flutter run --dart-define=API_BASE_URL=http://192.168.1.50:39080

# iOS simulator (localhost funciona directo)
flutter run --dart-define=API_BASE_URL=http://localhost:39080
```

## Instalación

```bash
cd apps/flutter
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:39080
```

## Build de producción

```bash
# Android (APK)
flutter build apk --release --dart-define=API_BASE_URL=https://fidelidad.upeu.edu.pe

# Android (App Bundle, para Play Store)
flutter build appbundle --release --dart-define=API_BASE_URL=https://fidelidad.upeu.edu.pe

# iOS
flutter build ios --release --dart-define=API_BASE_URL=https://fidelidad.upeu.edu.pe
```

## Notificaciones push (Firebase)

El proyecto incluye `firebase_messaging` como dependencia, pero requiere
que agregues tus propios archivos de configuración (no incluidos por
seguridad):

- Android: `android/app/google-services.json`
- iOS: `ios/Runner/GoogleService-Info.plist`

Después de agregarlos, sigue la guía oficial de FlutterFire
(`flutterfire configure`) para completar la integración. El backend
Laravel ya expone `POST /api/notifications/dispositivos` para registrar
el push token de cada instalación.

## Estructura

```
lib/
  config.dart              ← URLs base del backend
  main.dart                ← punto de entrada + AuthGate
  models/                  ← modelos de datos (Usuario, etc)
  providers/                ← estado global (Auth, Wallet) con Provider
  services/                  ← API client (Dio), Socket.IO, almacenamiento seguro
  screens/
    auth/                   ← login
    wallet/                 ← billetera de puntos
    catalog/                ← catálogo de beneficios
    redemption/             ← canje + mis cupones + QR
    gamification/           ← niveles y misiones
    notifications/          ← centro de notificaciones
  theme/                    ← paleta visual (espejo del frontend web)
```
