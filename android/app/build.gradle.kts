plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Staging and production supply their own Firebase Android registration.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
}

android {
    namespace = "in.ac.vnit.collegebuddy.college_buddy"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures { buildConfig = true }

    defaultConfig {
        buildConfigField("int", "BASE_VERSION_CODE", flutter.versionCode.toString())
        applicationId = "in.ac.vnit.collegebuddy.college_buddy"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val releaseKey = System.getenv("KEYSTORE_PATH")?.takeIf { it.isNotBlank() }?.let { file(it) }
    val releaseSigning = signingConfigs.create("release") {
        storeFile = releaseKey
        storePassword = System.getenv("KEYSTORE_PASSWORD")
        keyAlias = System.getenv("KEY_ALIAS")
        keyPassword = System.getenv("KEY_PASSWORD")
    }
    buildTypes.getByName("release").signingConfig = releaseSigning
    val hasReleaseKey = releaseKey?.isFile == true &&
        listOf(releaseSigning.storePassword, releaseSigning.keyAlias, releaseSigning.keyPassword)
            .all { !it.isNullOrBlank() }
    tasks.matching { it.name == "preReleaseBuild" }.configureEach {
        doFirst {
            check(hasReleaseKey) {
                "Release signing requires KEYSTORE_PATH, KEYSTORE_PASSWORD, KEY_ALIAS and KEY_PASSWORD. Use a debug build for local testing."
            }
        }
    }
}

dependencies {
    if (file("google-services.json").exists()) {
        implementation(platform("com.google.firebase:firebase-bom:35.2.0"))
        implementation("com.google.firebase:firebase-crashlytics")
    }
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
