plugins {
    kotlin("jvm")
    kotlin("plugin.serialization")
}
kotlin { jvmToolchain(21) }
dependencies {
    testImplementation(kotlin("test"))
    testImplementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.7.3")
}
tasks.test {
    useJUnitPlatform()
    systemProperty("vectors.dir", rootProject.projectDir.resolve("../shared/test-vectors").absolutePath)
}
