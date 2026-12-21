import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
// Keep the college demo buildable before the Firebase account is configured.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

fun signingValue(property: String, environment: String): String? =
    System.getenv(environment)?.takeIf { it.isNotBlank() }
        ?: keystoreProperties.getProperty(property)?.takeIf { it.isNotBlank() }

android {
    namespace = "edu.kkwagh.campus_kart"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "edu.kkwagh.campus_kart"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            val configuredAlias = signingValue("keyAlias", "CAMPUSKART_SIGNING_KEY_ALIAS")
            require(configuredAlias?.equals("androiddebugkey", ignoreCase = true) != true) {
                "The Android debug key cannot sign CampusKart release builds."
            }
            keyAlias = configuredAlias
            keyPassword = signingValue("keyPassword", "CAMPUSKART_SIGNING_KEY_PASSWORD")
            val configuredStore = signingValue("storeFile", "CAMPUSKART_SIGNING_STORE_FILE")
            require(configuredStore?.replace('\\', '/')?.endsWith("/debug.keystore", ignoreCase = true) != true) {
                "The Android debug keystore cannot sign CampusKart release builds."
            }
            storeFile = configuredStore?.let { file(it) }
            storePassword = signingValue("storePassword", "CAMPUSKART_SIGNING_STORE_PASSWORD")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

flutter {
    source = "../.."
}
