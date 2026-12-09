# Firma de la versión release (Android)

Android solo instala una actualización encima de la app ya instalada si las dos están firmadas
con **la misma clave**. Por eso la versión que se instala en los celulares de la planta se firma
con una clave propia del proyecto y no con la de depuración de cada computador.

- Identificador de la app: `co.edu.sena.ptap_lasalada` (en `frontend/android/app/build.gradle.kts`).
  No se cambia: otro identificador es otra app y obliga a desinstalar la anterior, con lo que se
  pierden los registros guardados sin conexión que no se hayan subido.
- Versión: `version:` en `frontend/pubspec.yaml` (`nombre+número`). Suba el número (`+3`, `+4`…)
  en cada APK que se instale, o Android no la acepta como actualización.

## 1. Crear la clave (una sola vez, la hace una persona del equipo)

`keytool` viene con el JDK de Android Studio:

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkey -v -keystore "$env:USERPROFILE\claves-ptap\ptap-release.jks" -keyalg RSA -keysize 2048 -validity 10000 -alias ptap
```

Antes cree la carpeta `claves-ptap`. El comando pide las contraseñas y los datos del certificado.

**Guarde el `.jks` y sus contraseñas en un lugar seguro y con copia** (por ejemplo, un gestor de
contraseñas del equipo). Si se pierde, ninguna versión nueva podrá instalarse encima de la actual.
Nunca lo suba a git ni lo comparta por WhatsApp.

## 2. Configurar cada computador que compila la versión release

```powershell
cd frontend\android
copy key.properties.example key.properties
```

Edite `key.properties` con la ruta del `.jks` y las contraseñas. `key.properties`, `*.jks` y
`*.keystore` están en `.gitignore`.

## 3. Compilar

```powershell
cd frontend
flutter build apk --release
```

El APK queda en `frontend/build/app/outputs/flutter-apk/app-release.apk`.

Si `key.properties` no existe, la compilación avisa y firma con la clave de depuración (así sigue
funcionando en el CI). Ese APK sirve para probar, no para instalar en los celulares de la planta.

## Paso de la versión anterior

Los celulares que tienen la app con el identificador viejo (`com.example.planta_agua`) deben
**subir primero todos los registros pendientes** (con señal, hasta que no quede nada por
sincronizar), desinstalar esa app e instalar la nueva. Esto se hace una sola vez.
