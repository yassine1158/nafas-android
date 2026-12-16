plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.nafas.app"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.nafas.app"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "1.0"
    }

    // One fixed key for every build (GitHub Actions and Android Studio), so a new Nafas.apk installs
    // over the old one and the phone keeps its data. Without it each CI runner makes a fresh debug key
    // and Android refuses the update. The repo is private: before making it public, move this key to
    // GitHub secrets (anyone holding it can sign an update that reads the app's data).
    signingConfigs {
        getByName("debug") {
            storeFile = rootProject.file("signing/nafas.keystore")
            storePassword = "nafas-app"
            keyAlias = "nafas"
            keyPassword = "nafas-app"
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    // the web app's files are served as they are
    androidResources { noCompress += listOf("html", "js", "css", "jpg") }
}

dependencies {
    implementation("androidx.webkit:webkit:1.12.1")
}
