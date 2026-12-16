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
