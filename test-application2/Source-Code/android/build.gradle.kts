allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val customBuildDir = System.getenv("BB_ANDROID_BUILD_DIR")?.takeIf { it.isNotBlank() }
val newBuildDir: Directory = if (customBuildDir != null) {
    rootProject.layout.projectDirectory.dir(customBuildDir)
} else {
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
}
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
