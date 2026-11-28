# ECORUTAS - Aplicación Móvil (`ecorutas`)

Aplicación móvil multiplataforma (Android e iOS) desarrollada en Flutter para ciudadanos, conductores y personal operativo de ECORUTAS.

## Requisitos previos

- **Git** instalado.
- **Flutter SDK** compatible con Dart `^3.12.0` (verifica tu instalación con `flutter doctor`).
- **Para Android:**
  - Android Studio / Android SDK y Java 17.
  - Dispositivo Android con **Depuración por USB** activada (o un emulador).
- **Para iOS:**
  - Equipo con **macOS** y **Xcode** instalado.
  - **CocoaPods** (`pod --version`).
  - Cuenta Apple ID configurada en Xcode.
  - Dispositivo físico con **iOS 15.0 o superior**.

## Paso 1: Clonar el Repositorio

```bash
git clone https://github.com/Chinchay1108/ecorutas.git
cd ecorutas
```

## Paso 2: Limpiar y restaurar dependencias

Antes de compilar o cuando cambies de rama, limpia compilaciones previas y reinstala dependencias:

```bash
flutter clean
flutter pub get
```

### Limpieza adicional en iOS (CocoaPods, solo en macOS)

Si vas a compilar para iOS o tienes errores de pods/targets nativos:

```bash
cd ios
rm -rf Pods Podfile.lock
pod install --repo-update
cd ..
```

### Limpieza adicional en Android (Gradle, opcional)

Si tienes errores de caché en compilaciones Android:

```bash
cd android
./gradlew clean
cd ..
```

## Paso 3: Instalar en un dispositivo físico Android

1. En el teléfono Android, activa **Opciones de desarrollador** y habilita **Depuración por USB**.
2. Conecta el dispositivo por cable USB a tu computadora y acepta la solicitud de confianza en la pantalla del teléfono.
3. Verifica que Flutter reconozca el dispositivo:

```bash
flutter devices
```

4. Compila e instala la aplicación indicando el ID del dispositivo:

```bash
# Modo release (recomendado para usar la app desconectada del cable)
flutter run --release -d <ID_DEL_DISPOSITIVO>

# O en modo debug (para desarrollo con hot reload)
flutter run -d <ID_DEL_DISPOSITIVO>
```

### Generar un archivo APK para distribución

```bash
flutter build apk --release
```

El archivo generado quedará en:

```text
build/app/outputs/flutter-apk/app-release.apk
```

## Paso 4: Instalar en un dispositivo físico iOS (macOS)

1. Conecta el iPhone al Mac mediante cable USB, desbloquéalo y pulsa **Confiar**.
2. En el iPhone, activa **Ajustes > Privacidad y seguridad > Modo de desarrollador** (el equipo puede pedir reinicio).
3. Abre el workspace de Xcode (usa `.xcworkspace`, no `.xcodeproj`):

```bash
open ios/Runner.xcworkspace
```

4. En Xcode, selecciona el target **Runner** y entra a la pestaña **Signing & Capabilities**:
   - Activa **Automatically manage signing**.
   - Selecciona tu **Team** (Apple ID).
   - Selecciona el iPhone conectado como destino y acepta **Register Device** si aparece.
5. Desde la raíz del proyecto, lista el ID del dispositivo e instala en modo release:

```bash
flutter devices
flutter run --release -d <ID_DEL_IPHONE>
```

6. Si al abrir la app aparece un aviso de desarrollador no confiable, autorízalo en el iPhone desde **Ajustes > General > VPN y gestión de dispositivos**.

### Consideraciones importantes en iOS

- La versión mínima soportada es **iOS 15.0**.
- Si el iPhone ya tenía instalada una copia firmada con otro equipo/Apple ID, desinstala primero la app anterior por completo antes de volver a instalar (de lo contrario iOS rechazará la actualización por conflicto de firma).
- Con una cuenta gratuita de Apple, el perfil de firma caduca a los 7 días y será necesario volver a compilar e instalar.

## Instalación si ya cuentas con un archivo APK (Android)

Si ya tienes el archivo `.apk` compilado (por ejemplo, `app-release.apk`), no necesitas Flutter ni compilar el código fuente. Puedes instalarlo de dos maneras:

### Opción A: Instalación directa desde el teléfono

1. Transfiere o descarga el archivo `.apk` en el dispositivo Android (por cable USB, Google Drive, correo o mensajería).
2. Abre el archivo desde el gestor de archivos del teléfono.
3. Si Android lo solicita, habilita la opción **Instalar apps desconocidas** para la aplicación desde la que abriste el archivo.
4. Pulsa **Instalar** y espera a que termine el proceso.

### Opción B: Instalación desde la computadora con ADB

1. Conecta el dispositivo Android por cable USB con la **Depuración por USB** activada.
2. Verifica la conexión e instala el APK:

```bash
adb devices
adb install -r ruta/al/archivo/app-release.apk
```

> La opción `-r` permite actualizar la app conservando los datos si ya existía una versión previa con la misma firma.

Si falla por conflicto de firma con una instalación anterior, desinstala la app previa y vuelve a instalar:

```bash
adb uninstall com.ecorutas.ecorutas
adb install ruta/al/archivo/app-release.apk
```

## Configuración de conexión con el backend

La configuración de endpoints se encuentra en `lib/core/config/api_config.dart`:

- En modo **release**, la app apunta automáticamente al servidor de producción (`https://freelance-ecorutas.jikwha.easypanel.host/api/v1`).
- En modo **debug**, el entorno activo está definido por `ApiConfig.currentEnvironment` (actualmente `ApiEnvironment.production`). Si deseas probar contra un backend local, cambia esa constante a `localAndroidEmulator`, `localIosSimulator` o `localLan`.
