pluginManagement {
    repositories {
        gradlePluginPortal()
        mavenCentral()
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.PREFER_SETTINGS)
    repositories {
        mavenCentral()
        gradlePluginPortal()
        maven { url = uri("https://raw.githubusercontent.com/a092devs/NexFusion/maven") }
    }
    versionCatalogs {
        create("libs") {
            from(files("converter/gradle/libs.versions.toml"))
        }
    }
}

rootProject.name = "morphe-to-nexfusion"

include("converter")