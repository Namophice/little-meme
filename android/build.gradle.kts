import javax.inject.Inject
import org.gradle.process.ExecOperations
import org.gradle.process.ExecResult

allprojects {
    repositories {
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
    afterEvaluate {
        extensions.findByType(com.android.build.api.dsl.LibraryExtension::class.java)?.let { lib ->
            if ((lib.compileSdk ?: 0) < 36) {
                lib.compileSdk = 36
            }
        }
    }
}

// cargokit（irondash_engine_context 与 super_native_extensions 各内置一份）
// 在任务执行时调用 project.exec{}，Gradle 9 已删除该方法。
// 这里把 exec 作为“存有 Groovy 闭包的 extra property”补回所有子项目，
// 内部走 ExecOperations。cargokit 上游归档后无新版可升，等它迁移后可整块删除。
interface ExecOperationsProvider {
    @get:Inject val execOperations: ExecOperations
}
subprojects {
    val subproject = this
    val execOperations = objects.newInstance<ExecOperationsProvider>().execOperations
    extra["exec"] = object : groovy.lang.Closure<ExecResult>(subproject) {
        @Suppress("unused")
        fun doCall(configure: groovy.lang.Closure<*>): ExecResult =
            execOperations.exec { subproject.configure(this, configure) }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}