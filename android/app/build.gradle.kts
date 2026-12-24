import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val localKeys = rootProject.file("key.properties")
val ciKeys = mapOf(
    "storeFile" to "ANDROID_KEYSTORE_PATH",
    "storePassword" to "ANDROID_KEYSTORE_PASSWORD",
    "keyAlias" to "ANDROID_KEY_ALIAS",
    "keyPassword" to "ANDROID_KEY_PASSWORD",
)
val signingKeys = when {
    ciKeys.values.any { System.getenv(it) != null } ->
        ciKeys.mapValues { (_, name) -> System.getenv(name) }
    localKeys.exists() -> Properties().apply {
        localKeys.inputStream().use { load(it) }
    }.let { props -> ciKeys.mapValues { (key, _) -> props.getProperty(key) } }
    else -> null
}

android {
    namespace = "com.yuri.dearly"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.yuri.dearly"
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

    signingKeys?.let { keys ->
        signingConfigs.create("release") {
            fun credential(key: String): String = requireNotNull(
                keys.getValue(key)?.takeIf { it.isNotBlank() }
            ) { "Missing release signing credential: $key" }

            storeFile = file(credential("storeFile"))
            storePassword = credential("storePassword")
            keyAlias = credential("keyAlias")
            keyPassword = credential("keyPassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (signingKeys == null) "debug" else "release")
        }
    }

    // Work around AGP 9.3.1 internal AndroidLintWorkAction crash (CommentDetector/JavaDocParser
    // calling Java 21's List.removeLast() while analyzing :image_picker_android on JDK 17).
    lint {
        checkReleaseBuilds = false
        abortOnError = false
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
}
