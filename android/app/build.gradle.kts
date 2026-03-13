import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// --- THIS IS THE KOTLIN-SYNTAX FOR LOADING THE KEY ---
// We now use the imported "Properties" and "FileInputStream"
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
// --- END KOTLIN-SYNTAX ---

android {
    namespace = "com.example.smart_trip"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.example.smart_trip"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // --- THIS IS THE KOTLIN-SYNTAX FOR SIGNINGCONFIGS ---
    signingConfigs {
        create("release") {
            if (keystoreProperties.getProperty("storeFile") != null) {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }
    // --- END KOTLIN-SYNTAX ---

    // --- THIS IS THE KOTLIN-SYNTAX FOR BUILDTYPES ---
    buildTypes {
        getByName("release") {
            // This tells the "release" build type to use the "release" signing config we just made.
            signingConfig = signingConfigs.getByName("release")
        }
    }
    // --- END KOTLIN-SYNTAX ---
}

flutter {
    source = "../.."
}

dependencies {
    // You can leave this section as-is
}