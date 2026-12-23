plugins {
    id("com.android.application") version "8.13.2"
    id("org.jetbrains.kotlin.android") version "2.1.21"
    id("org.jetbrains.kotlin.plugin.compose") version "2.1.21"
}

android {
    namespace = "com.example.gpu_demo"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.example.gpu_demo"
        minSdk = 28
        targetSdk = 36
        // `tepui package --build-number --version` give these. Google Play wants a higher code each time.
        versionCode = providers.gradleProperty("tepui.versionCode").orNull?.toInt() ?: 1
        versionName = providers.gradleProperty("tepui.versionName").orNull ?: "1.0"
        ndk {
            // Names in the crash reports of Google Play. They are not part of the download.
            debugSymbolLevel = "SYMBOL_TABLE"
            // Those that `tepui` has just built.
            abiFilters += providers.gradleProperty("tepuiAbis").orNull?.split(",") ?: listOf("arm64-v8a", "x86_64")
        }
    }

    // Given by `tepui package --keystore`, or set these yourself.
    val keystore = providers.gradleProperty("tepui.keystore").orNull
    if (keystore != null) {
        signingConfigs.create("release") {
            storeFile = file(keystore)
            storePassword = System.getenv("TEPUI_KEYSTORE_PASSWORD")
            keyAlias = providers.gradleProperty("tepui.keyAlias").orNull
            keyPassword = System.getenv("TEPUI_KEY_PASSWORD") ?: storePassword
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
                // `tepui run -c release`, for a device of your own.
                ?: signingConfigs.getByName("debug").takeIf { providers.gradleProperty("tepui.debugSigned").isPresent }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2025.02.00"))
    implementation("androidx.compose.ui:ui")
    implementation("dev.tepui:tepui-android:0.1.0")
}
