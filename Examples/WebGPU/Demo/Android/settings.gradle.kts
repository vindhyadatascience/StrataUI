pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "GPUDemo"
include(":app")

// TepUI's Android library is part of its Swift package, which SwiftPM has downloaded.
val tepui = listOfNotNull(
    providers.gradleProperty("tepuiCheckout").orNull,
    "../../../..",
    "../.build/checkouts/TepUI",
).map { file("$it/Sources/TepAndroid/Android") }.firstOrNull { it.isDirectory }
    ?: error("TepUI is not downloaded yet. Run `swift package resolve` in the folder above, or `tepui run --target android`.")
includeBuild(tepui)
