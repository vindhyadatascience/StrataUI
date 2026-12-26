plugins {
    id("com.android.application") version "8.13.2"
    id("org.jetbrains.kotlin.android") version "2.1.21"
    id("org.jetbrains.kotlin.plugin.compose") version "2.1.21"
}

android {
    namespace = "dev.tepui.demo"
    compileSdk = 36

    defaultConfig {
        applicationId = "dev.tepui.demo"
        minSdk = 28
        targetSdk = 36
        versionCode = providers.gradleProperty("tepui.versionCode").orNull?.toInt() ?: 1
        versionName = providers.gradleProperty("tepui.versionName").orNull ?: "0.1.0"

        ndk {
            val abisProp = providers.gradleProperty("tepuiAbis").orNull
            val abis = abisProp?.split(",")?.map { it.trim() }?.filter { it.isNotEmpty() }
                ?: listOf("arm64-v8a", "x86_64")
            abiFilters.addAll(abis)
        }
    }

    // Given by `tepui package --keystore`.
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
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    buildFeatures {
        compose = true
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
    implementation("dev.tepui:tepui-android:0.1.0")
    implementation("androidx.activity:activity-compose:1.10.0")
    implementation("androidx.lifecycle:lifecycle-viewmodel-ktx:2.8.7")
    implementation(platform("androidx.compose:compose-bom:2025.07.00"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.foundation:foundation")
}
