plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.routeriot.route_riot"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    val appTarget = project.findProperty("target") as String? ?: ""
    val isAppAdmin = project.hasProperty("adminApp") || appTarget.contains("main_admin")

    defaultConfig {
        applicationId = if (isAppAdmin) "com.bmtc.routeriot.admin" else "com.bmtc.routeriot.passenger"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = if (isAppAdmin) "Route Riot Admin" else "Route Riot Commuter"
        manifestPlaceholders["appIcon"] = if (isAppAdmin) "@mipmap/ic_launcher_admin" else "@mipmap/ic_launcher"
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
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
