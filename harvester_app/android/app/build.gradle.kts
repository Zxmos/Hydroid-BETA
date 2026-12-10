plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val hydroReapApplicationId = providers.environmentVariable("HYDROREAP_APPLICATION_ID")
    .orElse(providers.gradleProperty("hydroreapApplicationId"))
    .orElse("com.example.harvester_app")
    .get()
val releaseStoreFile = providers.environmentVariable("HYDROREAP_UPLOAD_STORE_FILE").orNull
val releaseStorePassword = providers.environmentVariable("HYDROREAP_UPLOAD_STORE_PASSWORD").orNull
val releaseKeyAlias = providers.environmentVariable("HYDROREAP_UPLOAD_KEY_ALIAS").orNull
val releaseKeyPassword = providers.environmentVariable("HYDROREAP_UPLOAD_KEY_PASSWORD").orNull
val allowLocalTestCleartext =
    providers.environmentVariable("HYDROREAP_LOCAL_TEST_ALLOW_CLEARTEXT").orNull == "true"

android {
    namespace = "com.example.harvester_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = hydroReapApplicationId
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["hydroReapAllowCleartext"] = allowLocalTestCleartext.toString()
    }

    signingConfigs {
        create("release") {
            if (releaseStoreFile != null) {
                storeFile = file(releaseStoreFile)
            }
            if (releaseStorePassword != null) {
                storePassword = releaseStorePassword
            }
            if (releaseKeyAlias != null) {
                keyAlias = releaseKeyAlias
            }
            if (releaseKeyPassword != null) {
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

gradle.taskGraph.whenReady {
    val buildsRelease = allTasks.any {
        it.project == project &&
            it.name in setOf("assembleRelease", "bundleRelease", "packageRelease", "installRelease")
    }
    if (buildsRelease) {
        val missing = buildList {
            val validApplicationId =
                Regex("^[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z][A-Za-z0-9_]*)+$")
                    .matches(hydroReapApplicationId)
            if (!validApplicationId || hydroReapApplicationId.startsWith("com.example.")) {
                add("HYDROREAP_APPLICATION_ID (a valid package ID owned by your organization)")
            }
            if (releaseStoreFile.isNullOrBlank()) add("HYDROREAP_UPLOAD_STORE_FILE")
            if (releaseStorePassword.isNullOrBlank()) add("HYDROREAP_UPLOAD_STORE_PASSWORD")
            if (releaseKeyAlias.isNullOrBlank()) add("HYDROREAP_UPLOAD_KEY_ALIAS")
            if (releaseKeyPassword.isNullOrBlank()) add("HYDROREAP_UPLOAD_KEY_PASSWORD")
            if (!releaseStoreFile.isNullOrBlank() && !file(releaseStoreFile).isFile) {
                add("an existing keystore at HYDROREAP_UPLOAD_STORE_FILE")
            }
        }
        if (missing.isNotEmpty()) {
            throw GradleException(
                "Production release requires ${missing.joinToString()}. " +
                    "Configure them as environment variables; never commit signing credentials."
            )
        }
    }
}

flutter {
    source = "../.."
}
