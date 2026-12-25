import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    namespace = "com.myarc.my_arc"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.myarc.my_arc"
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
        // Redirect scheme for Google sign-in (reverse of the Android OAuth client id).
        // Automatically reads GOOGLE_ANDROID_CLIENT_ID from ../google_oauth.json locally,
        // or from -PgoogleAndroidClientId / ORG_GRADLE_PROJECT_googleAndroidClientId in CI.
        val googleClientId = (project.findProperty("googleAndroidClientId") as String?)
            ?.takeIf { it.isNotBlank() }
            ?: run {
                val oauthFile = rootProject.file("../google_oauth.json")
                if (oauthFile.exists()) {
                    Regex("\"GOOGLE_ANDROID_CLIENT_ID\"\\s*:\\s*\"([^\"]+)\"")
                        .find(oauthFile.readText())
                        ?.groupValues?.get(1)
                        ?.trim()
                } else null
            }
            ?: ""
        manifestPlaceholders["appAuthRedirectScheme"] =
            if (googleClientId.isNotEmpty())
                "com.googleusercontent.apps." + googleClientId.removeSuffix(".apps.googleusercontent.com")
            else "com.myarc.my_arc.unconfigured"
    }

    signingConfigs {
        if (keyProps.containsKey("storeFile")) {
            create("release") {
                storeFile = file(keyProps["storeFile"] as String)
                storePassword = keyProps["storePassword"] as String
                keyAlias = keyProps["keyAlias"] as String
                keyPassword = keyProps["keyPassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
    }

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
