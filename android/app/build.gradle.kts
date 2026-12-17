plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// NAFAS_PREVIEW=1 builds a preview that installs next to the real app (its own id and name),
// so trying it never touches the real app's data.
val preview = System.getenv("NAFAS_PREVIEW") == "1"

// Every build is signed with the app's one key (signing/nafas.keystore), so a new APK installs
// over the old one, the WebView version included. Never change or delete that key.
val nafasKey = rootProject.file("../signing/nafas.keystore")

android {
    namespace = "com.nafas.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        getByName("debug") {
            storeFile = nafasKey
            storePassword = "nafas-app"
            keyAlias = "nafas"
            keyPassword = "nafas-app"
        }
        create("nafas") {
            storeFile = nafasKey
            storePassword = "nafas-app"
            keyAlias = "nafas"
            keyPassword = "nafas-app"
        }
    }

    buildFeatures {
        resValues = true
    }

    defaultConfig {
        applicationId = "com.nafas.app"
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        if (preview) applicationIdSuffix = ".preview"
        resValue("string", "app_name", if (preview) "Nafas Flutter" else "Nafas")
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("nafas")
        }
        getByName("debug") {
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
