allprojects {
    repositories {
        google()
        mavenCentral()
        maven { url = uri("https://maven.razorpay.com/releases") }
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    // START: Fix for missing namespace in older plugins
    // Do not force evaluation of all subprojects (can break non-android modules).
    val fixNamespace = {
        val androidExt = project.extensions.findByName("android")
        if (androidExt != null) {
            val android = project.extensions.getByName("android") as com.android.build.gradle.BaseExtension
            if (android.namespace == null || android.namespace.toString().isEmpty()) {
                val assumedNamespace = "com.example.${project.name.replace("-", "_") }"
                println("Setting namespace for ${project.name} to $assumedNamespace")
                android.namespace = assumedNamespace
            }
        }
    }

    if (project.state.executed) {
        fixNamespace()
    } else {
        afterEvaluate { fixNamespace() }
    }
    // END: Fix for missing namespace
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}


