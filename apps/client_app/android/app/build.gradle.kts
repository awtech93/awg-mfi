import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Optional compile-time google-services.json support (if bundled in CI), while
// AwgApplication + Dart runtime bootstrap support dynamic FI-Portal config too.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

val dartDefinesMap: Map<String, String> = if (project.hasProperty("dart-defines")) {
    (project.property("dart-defines") as String)
        .split(",")
        .mapNotNull { encoded ->
            try {
                val decoded = String(Base64.getDecoder().decode(encoded), Charsets.UTF_8)
                val parts = decoded.split("=", limit = 2)
                if (parts.size == 2) parts[0] to parts[1] else null
            } catch (_: Exception) {
                null
            }
        }
        .toMap()
} else {
    emptyMap()
}

val fiPartnerSlug = (dartDefinesMap["FI_PARTNER"] ?: "awg").lowercase().trim()
val resolvedApplicationId = when (fiPartnerSlug) {
    "", "awg" -> "com.alphawolfgoals.app"
    "gwa", "godway", "godwayadvisor" -> "com.alphawolfgoals.gwa_wealth"
    else -> "com.alphawolfgoals.${fiPartnerSlug.replace(Regex("[^a-z0-9_]"), "_")}_wealth"
}

android {
    namespace = "com.alphawolfgoals.awg_flutter_client_portal"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = resolvedApplicationId
        minSdk = flutter.minSdkVersion ?: 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        val keystorePath = System.getenv("ANDROID_KEYSTORE_PATH")
        val keystorePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
        val keyAliasVal = System.getenv("ANDROID_KEY_ALIAS")
        val keyPasswordVal = System.getenv("ANDROID_KEY_PASSWORD")
        if (!keystorePath.isNullOrBlank() &&
            file(keystorePath).exists() &&
            !keystorePassword.isNullOrBlank() &&
            !keyAliasVal.isNullOrBlank() &&
            !keyPasswordVal.isNullOrBlank()
        ) {
            create("release") {
                storeFile = file(keystorePath)
                storePassword = keystorePassword
                keyAlias = keyAliasVal
                keyPassword = keyPasswordVal
            }
        }
    }

    buildTypes {
        release {
            val releaseConfig = signingConfigs.findByName("release")
            signingConfig = releaseConfig ?: signingConfigs.getByName("debug")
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("androidx.appcompat:appcompat:1.7.0")
    implementation(platform("com.google.firebase:firebase-bom:33.7.0"))
    implementation("com.google.firebase:firebase-common")
}
