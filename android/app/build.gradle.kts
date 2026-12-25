import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 本地签名配置：key.properties 不入库，CI 中由 release.yml 生成。
// 文件缺失或字段不全时，release 构建回退 debug 签名（与未配置 keystore 的现状一致），
// 不阻断本地开发；CI 侧由 release.yml 前置校验保证密钥必然存在。
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

fun releaseSigningConfigured(): Boolean {
    return keystorePropertiesFile.exists() &&
        listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
            .all { !keystoreProperties.getProperty(it).isNullOrBlank() }
}

android {
    namespace = "icu.namophice.littlememe"
    // 前台服务类型统一为 specialUse（API 34+，D-UX29）。这里显式抬到 36，
    // 与根 build.gradle.kts 把库模块抬到 36 保持一致（覆盖依赖对更高
    // compileSdk 的要求），不再针对任何 longRunning 常量（该类型不存在）。
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "icu.namophice.littlememe"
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
        if (releaseSigningConfigured()) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // 正式签名：本地读取 key.properties，文件与字段齐全时用 release 签名；
            // 否则回退 debug 签名（本地开发不受影响）。CI 侧密钥缺失时在
            // release.yml「配置签名」步骤显式失败，不会静默产出 debug 签名的 Release APK。
            if (releaseSigningConfigured()) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                println("key.properties 缺失或不完整，release 构建回退 debug 签名。")
                signingConfig = signingConfigs.getByName("debug")
            }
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
