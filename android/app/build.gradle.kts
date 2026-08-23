plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "com.vedarya.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    // AGP disables generated resValue()s by default; the per-flavor
    // "app_name" below needs this on.
    buildFeatures {
        resValues = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.vedarya.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // Three separately installable apps built from this one codebase — pick
    // the flavor with `flutter run --flavor <name> -t lib/main_<name>.dart`
    // (admin uses the default lib/main.dart). Each flavor's applicationId
    // must have a matching entry in google-services.json or the Gradle
    // `processGoogleServices` task fails the build; only "admin" has one
    // registered today.
    flavorDimensions += "app"
    productFlavors {
        create("admin") {
            dimension = "app"
            applicationId = "com.vedarya.app"
            resValue("string", "app_name", "Vedarya Admin")
        }
        create("distributor") {
            dimension = "app"
            applicationId = "com.vedarya.app.distributor"
            resValue("string", "app_name", "Vedarya Distributor")
        }
        create("dealer") {
            dimension = "app"
            applicationId = "com.vedarya.app.dealer"
            resValue("string", "app_name", "Vedarya Dealer")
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.2")
}
