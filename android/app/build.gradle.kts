import org.jetbrains.kotlin.konan.properties.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("org.jetbrains.kotlin.plugin.compose")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val advancedBuild = rootProject.file("../advanced_build.txt").readText().trim()
val advancedBuildNumber = Regex("""ADVANCED_BUILD_NUMBER\s*=\s*([1-9][0-9]*)""")
    .matchEntire(advancedBuild)?.groupValues?.get(1)?.toInt()
    ?: error("Invalid ADVANCED_BUILD_NUMBER in advanced_build.txt")

val keystorePropertiesFile: File = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.cielseventh.chaldeaadvanced"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        compose = true
        viewBinding = true
        resValues = true
    }

    packaging {
        jniLibs.useLegacyPackaging = true
    }

    flavorDimensions += "app"
    productFlavors {
        create("github") {
            dimension = "app"
            isDefault = true
        }
        create("play") {
            dimension = "app"
        }
        create("fdroid") {
            dimension = "app"
            applicationIdSuffix = ".fdroid"
        }
    }

    defaultConfig {
        applicationId = "com.cielseventh.chaldeaadvanced"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = advancedBuildNumber
        versionName = flutter.versionName
        multiDexEnabled = true

        resValue("string", "app_name", "Chaldea Advanced")
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            register("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        all {
            signingConfig = signingConfigs.getByName("release")
        }
        release {
            ndk {
                debugSymbolLevel = "FULL"
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
        // create("profile") {
        //     applicationIdSuffix = ".profile"
        //     resValue("string", "app_name", "Chaldea Advanced Profile")
        // }
        debug {
            applicationIdSuffix = ".debug"
            resValue("string", "app_name", "Chaldea Advanced Debug")
        }
    }
    lint {
        checkReleaseBuilds = false
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

afterEvaluate {
    // Fix command without flavor
    listOf("debug", "release", "profile").forEach { buildType ->
        val taskName = "assemble${buildType.replaceFirstChar { it.uppercase() }}"

        tasks.matching { it.name == taskName }.configureEach {
            doLast {
                // default flavor (github) APK path
                val sourceApk = layout.buildDirectory
                    .file("outputs/apk/github/$buildType/app-github-$buildType.apk")
                    .get().asFile

                if (sourceApk.exists()) {
                    // copy to Flutter CLI required path
                    val targetDir = layout.buildDirectory
                        .dir("outputs/flutter-apk")
                        .get().asFile
                    targetDir.mkdirs()

                    sourceApk.copyTo(
                        target = File(targetDir, "app-$buildType.apk"),
                        overwrite = true
                    )
                    println("✅ Copied app-github-$buildType.apk → app-$buildType.apk")
                }
            }
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("androidx.glance:glance-appwidget:1.1.1")
    // JVM unit tests: real org.json replaces the android.jar stubs for
    // XapkCore manifest parsing tests
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20240303")
}
