import java.io.File
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing key (decisions D5). GitHub Actions passes the key in
// RSM_KEYSTORE_FILE / RSM_KEYSTORE_PASSWORD / RSM_KEY_PASSWORD / RSM_KEY_ALIAS
// (see .github/workflows/recipe-slot-manager-release.yml). On the Mac it is read from a
// key.properties kept outside the repository, by default
// ~/.recipe-slot-manager/key.properties, or the file named by
// RSM_KEY_PROPERTIES. Without either, release builds keep the debug key so
// they still build in the cloud. See docs/release-signing.md.
data class ReleaseKey(
    val storeFile: File,
    val storePassword: String,
    val keyAlias: String,
    val keyPassword: String,
)

fun envOrNull(name: String): String? = System.getenv(name)?.takeIf { it.isNotEmpty() }

val releaseKey: ReleaseKey? = envOrNull("RSM_KEYSTORE_FILE")?.let { path ->
    val storePassword = envOrNull("RSM_KEYSTORE_PASSWORD").orEmpty()
    ReleaseKey(
        storeFile = File(path),
        storePassword = storePassword,
        keyAlias = envOrNull("RSM_KEY_ALIAS") ?: "upload",
        // PKCS12 keystores (keytool default) use one password for both.
        keyPassword = envOrNull("RSM_KEY_PASSWORD") ?: storePassword,
    )
} ?: run {
    val file = File(
        envOrNull("RSM_KEY_PROPERTIES")
            ?: "${System.getProperty("user.home")}/.recipe-slot-manager/key.properties",
    )
    if (!file.isFile) return@run null
    val props = Properties().apply { FileInputStream(file).use { load(it) } }
    ReleaseKey(
        // A relative path is taken from the key.properties folder.
        storeFile = file.parentFile.resolve(props.getProperty("storeFile")),
        storePassword = props.getProperty("storePassword"),
        keyAlias = props.getProperty("keyAlias"),
        keyPassword = props.getProperty("keyPassword"),
    )
}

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
        releaseKey?.let { key ->
            create("release") {
                storeFile = key.storeFile
                storePassword = key.storePassword
                keyAlias = key.keyAlias
                keyPassword = key.keyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (releaseKey != null) "release" else "debug")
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
