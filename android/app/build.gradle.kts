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

// Native code only for the ABIs Flutter builds its own code for (`flutter build apk --target-platform ...`; the
// APKs people install are ARM only, see tools/check_apk.sh). A plugin's library for one more ABI would make a
// device of that ABI pick it, then find no Flutter there.
val flutterAbis = mapOf("android-arm" to "armeabi-v7a", "android-arm64" to "arm64-v8a", "android-x64" to "x86_64")
val targetAbis = (findProperty("target-platform") as String?)?.split(",")?.mapNotNull(flutterAbis::get).orEmpty()

android {
    namespace = "com.nafas.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // The notifications plugin is built with newer Java APIs than Android 8 has: desugaring brings them.
        isCoreLibraryDesugaringEnabled = true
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

    // Native code goes in the APK compressed: about half the download (the APK is installed from a link),
    // and Android unpacks it once at install. tools/check_apk.sh checks it.
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    defaultConfig {
        applicationId = "com.nafas.app"
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        if (preview) applicationIdSuffix = ".preview"
        resValue("string", "app_name", if (preview) "Nafas Flutter" else "Nafas")
        if (targetAbis.isNotEmpty()) {
            ndk {
                abiFilters.clear()
                abiFilters += targetAbis
            }
        }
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    // The JVM tests of the Kotlin code (android/app/src/test, ./gradlew :app:testDebugUnitTest).
    testImplementation("junit:junit:4.13.2")
    // The real org.json: android.jar's copy only throws on the JVM.
    testImplementation("org.json:json:20261213")
}

// WidgetTextTest reads the vectors that test/widget_card_test.dart writes: a new file runs it again.
tasks.withType<Test>().configureEach {
    inputs.file("../../test/fixtures/widget_vectors.json")
}

flutter {
    source = "../.."
}
