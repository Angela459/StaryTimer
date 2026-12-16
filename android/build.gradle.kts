val localFlutterEngine = rootProject.file(".stary-engine-maven")

allprojects {
    repositories {
        if (localFlutterEngine.isDirectory) {
            maven {
                name = "staryTimerLocalFlutterEngine"
                url = uri(localFlutterEngine)
                content {
                    includeModule("io.flutter", "arm64_v8a_debug")
                    includeModule("io.flutter", "flutter_embedding_debug")
                }
            }
        }
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
