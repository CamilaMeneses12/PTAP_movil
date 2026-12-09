import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Clave de firma de la versión release. Se lee de android/key.properties, que NO se sube a git
// (ver android/key.properties.example y docs/FIRMA_ANDROID.md). Si el archivo no existe, por
// ejemplo en el CI o en el computador de alguien que solo prueba, se firma con la clave de
// depuración para que `flutter build apk --release` siga funcionando.
val propiedadesFirma = Properties()
val archivoFirma = rootProject.file("key.properties")
val hayClaveRelease = archivoFirma.exists()
if (hayClaveRelease) {
    archivoFirma.inputStream().use { propiedadesFirma.load(it) }
}

android {
    namespace = "com.example.planta_agua"
    compileSdk = 37
    buildToolsVersion = "37.0.0"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Identificador único de la app en Android. No cambiarlo: un id distinto es otra app y
        // obliga a desinstalar la anterior (se pierden los registros guardados sin conexión).
        applicationId = "co.edu.sena.ptap_lasalada"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hayClaveRelease) {
            create("release") {
                storeFile = rootProject.file(propiedadesFirma.getProperty("storeFile"))
                storePassword = propiedadesFirma.getProperty("storePassword")
                keyAlias = propiedadesFirma.getProperty("keyAlias")
                keyPassword = propiedadesFirma.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hayClaveRelease) {
                signingConfigs.getByName("release")
            } else {
                logger.warn("android/key.properties no existe: la versión release se firma con la clave de depuración.")
                signingConfigs.getByName("debug")
            }
            // Reglas para que R8 no falle con ML Kit, TensorFlow Lite y MediaPipe.
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
