plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "ci.smartagri.smartagri"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Identifiant de l'application sur Google Play : il ne peut plus changer après la première publication.
        applicationId = "ci.smartagri.smartagri"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Numéro de version repris de pubspec.yaml (version: 2.0.0+2).
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // Signature de test. Avant une publication sur Google Play, créez une clé de signature
            // et déclarez-la ici (https://docs.flutter.dev/deployment/android#sign-the-app).
            signingConfig = signingConfigs.getByName("debug")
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
