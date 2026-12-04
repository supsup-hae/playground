import java.io.File
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing key (decisions D5): read from a key.properties kept outside
// the repository, by default ~/.recipe-slot-manager/key.properties, or the
// file named by RSM_KEY_PROPERTIES. Without it, release builds keep the debug
// key so they still build here and in CI. See docs/release-signing.md.
val keyPropertiesFile = File(
    System.getenv("RSM_KEY_PROPERTIES")
        ?: "${System.getProperty("user.home")}/.recipe-slot-manager/key.properties",
)
val keyProperties = Properties().apply {
    if (keyPropertiesFile.isFile) FileInputStream(keyPropertiesFile).use { load(it) }
}
val hasReleaseKey = !keyProperties.isEmpty

android {
    namespace = "dev.supsuphae.recipe_slot_manager"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "dev.supsuphae.recipe_slot_manager"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
                storePassword = keyProperties.getProperty("storePassword")
                // A relative path is taken from the key.properties folder.
                storeFile = keyPropertiesFile.parentFile.resolve(
                    keyProperties.getProperty("storeFile"),
                )
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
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
    // 이미지 글자 인식 (한국어 모델, 라틴 글자 포함)
    implementation("com.google.mlkit:text-recognition-korean:16.0.1")
}
