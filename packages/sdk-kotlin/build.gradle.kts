plugins {
    kotlin("jvm") version "2.1.0"
    `java-library`
    `maven-publish`
}

group = "hot.stablecoin"
version = "0.1.0"

repositories {
    mavenCentral()
}

dependencies {
    testImplementation(kotlin("test"))
}

kotlin {
    jvmToolchain(17)
    explicitApiWarning()
    compilerOptions {
        allWarningsAsErrors.set(true)
    }
}

java {
    withSourcesJar()
    withJavadocJar()
}

publishing {
    publications {
        create<MavenPublication>("maven") {
            artifactId = "submit-sdk-kotlin"
            from(components["java"])
            pom {
                name.set("stablecoin.hot Submit SDK for Kotlin")
                description.set("Submit stablecoin businesses and products to the stablecoin.hot directory using an API token.")
                url.set("https://stablecoin.hot")
                licenses {
                    license {
                        name.set("MIT License")
                        url.set("https://opensource.org/licenses/MIT")
                    }
                }
                developers {
                    developer {
                        name.set("stablecoin.hot")
                        email.set("support@stablecoin.hot")
                        url.set("https://stablecoin.hot")
                    }
                }
                scm {
                    url.set("https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot")
                    connection.set("scm:git:https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot.git")
                }
                issueManagement {
                    system.set("GitLab")
                    url.set("https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot/-/issues")
                }
            }
        }
    }
}

tasks.test {
    useJUnitPlatform()
}
