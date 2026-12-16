import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

val dartDefines: Map<String, String> = run {
    val raw = project.findProperty("dart-defines") as String? ?: ""
    raw.split(",")
        .filter { it.isNotBlank() }
        .mapNotNull { encoded ->
            val decoded = String(Base64.getDecoder().decode(encoded))
            val idx = decoded.indexOf('=')
            if (idx > 0) decoded.substring(0, idx) to decoded.substring(idx + 1) else null
        }
        .toMap()
}

val appEnv = dartDefines["APP_ENV"] ?: "demo"
val configuredAppId = (project.findProperty("applicationId") as String?)
    ?: dartDefines["APP_ID"]
    ?: when (appEnv) {
        "demo" -> "in.ubtpay.app.demo"
        "sandbox" -> "in.ubtpay.app.sandbox"
        else -> "in.ubtpay.app"
    }
val configuredAppName = dartDefines["APP_NAME"] ?: "UBT Pay"

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(keystorePropertiesFile.inputStream())
}

val releaseStoreFile = System.getenv("UBTPAY_KEYSTORE_PATH")
    ?: keystoreProperties.getProperty("storeFile")
val releaseStorePassword = System.getenv("UBTPAY_STORE_PASSWORD")
    ?: keystoreProperties.getProperty("storePassword")
val releaseKeyAlias = System.getenv("UBTPAY_KEY_ALIAS")
    ?: keystoreProperties.getProperty("keyAlias")
val releaseKeyPassword = System.getenv("UBTPAY_KEY_PASSWORD")
    ?: keystoreProperties.getProperty("keyPassword")

val hasReleaseSigning = !releaseStoreFile.isNullOrBlank() &&
    !releaseStorePassword.isNullOrBlank() &&
    !releaseKeyAlias.isNullOrBlank() &&
    !releaseKeyPassword.isNullOrBlank()

android {
    namespace = "in.ubtpay.ubtpay"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = configuredAppId
        minSdk = flutter.minSdkVersion
        targetSdk = 35
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appName"] = configuredAppName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseStoreFile!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            }
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

gradle.taskGraph.whenReady {
    val buildingRelease = allTasks.any {
        it.name.contains("Release", ignoreCase = true) &&
            (it.name.startsWith("assemble") || it.name.startsWith("bundle") || it.name.startsWith("package"))
    }
    if (buildingRelease && !hasReleaseSigning) {
        throw GradleException(
            "Release signing credentials are missing! Provide android/key.properties or UBTPAY_KEYSTORE_PATH/UBTPAY_STORE_PASSWORD/UBTPAY_KEY_ALIAS/UBTPAY_KEY_PASSWORD. Debug signing fallback is disabled for release builds."
        )
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
