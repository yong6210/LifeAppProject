import java.io.FileInputStream
import java.time.Duration
import java.time.Instant
import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.ymcompany.lifeapp"

    // flutter.compileSdkVersion이 정의돼 있으면 그 값을, 없으면 36 사용
    compileSdk = 36

    // Flutter 플러그인이 노출하는 ndkVersion을 그대로 사용(필요 시)
    ndkVersion = flutter.ndkVersion

    val env = System.getenv()
    val versionCodeOverride =
        (project.findProperty("LIFEAPP_VERSION_CODE") ?: env["LIFEAPP_VERSION_CODE"])
            ?.toString()
            ?.toIntOrNull()
    val versionNameOverride =
        (project.findProperty("LIFEAPP_VERSION_NAME") ?: env["LIFEAPP_VERSION_NAME"])
            ?.toString()
            ?.takeIf { it.isNotBlank() }
    // 2020-01-01(UTC) 이후 지난 분(分). 빌드마다 1분 단위로 달라 같은 시간에 다시 올려도
    // 겹치지 않고, 예전 방식(100000 + yyMMdd, 최대 약 109만)보다 항상 크다.
    // 직접 정하려면 LIFEAPP_VERSION_CODE를 준다.
    val minutesSince2020 = Duration.between(
        Instant.parse("2020-01-01T00:00:00Z"),
        Instant.now(),
    ).toMinutes().toInt()
    val defaultVersionCode = minutesSince2020
    // 버전 이름은 pubspec.yaml의 version을 따른다.
    val defaultVersionName = flutter.versionName

    defaultConfig {
        applicationId = "com.ymcompany.lifeapp"

        // Android 8.0 (API 26) 이상 공식 지원 (health 플러그인 요구사항)
        minSdk = 26
        targetSdk = 36
        versionCode = versionCodeOverride ?: defaultVersionCode
        versionName = versionNameOverride ?: defaultVersionName

        vectorDrawables.useSupportLibrary = true
    }

    flavorDimensions += "environment"

    productFlavors {
        register("dev") {
            dimension = "environment"
            applicationId = "com.ymcompany.lifeapp.dev"
        }
        register("staging") {
            dimension = "environment"
            applicationId = "com.ymcompany.lifeapp.staging"
        }
        register("prod") {
            dimension = "environment"
            applicationId = "com.ymcompany.lifeapp"
        }
    }

    // 중복 금지: compileOptions 블록은 한 번만!
    compileOptions {
        // Java 17로 통일 (Java 8 obsolete 경고 제거)
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // JDK API desugaring (java.time 등)
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = "17"
        freeCompilerArgs += listOf("-Xjvm-default=all") // 선택: 인터페이스 default methods 호환
    }

    // 릴리즈 서명 설정. rootProject는 저장소 루트가 아니라 android/ 폴더라서
    // android/key.properties는 rootProject.file("key.properties")로 찾아야 한다.
    // (예전 경로 "android/key.properties"는 android/android/를 가리켜 항상 실패했음)
    val releaseSigning by signingConfigs.creating {
        val keystorePropsFile = rootProject.file("key.properties")
        if (keystorePropsFile.exists()) {
            val props = Properties().apply {
                FileInputStream(keystorePropsFile).use { load(it) }
            }
            val store = props.getProperty("storeFile")?.let { rootProject.file(it) }
            if (store != null && store.exists()) {
                storeFile = store
            }
            storePassword = props.getProperty("storePassword")
            keyAlias = props.getProperty("keyAlias")
            keyPassword = props.getProperty("keyPassword")
        }

        val env = System.getenv()
        val envStorePath = env["ANDROID_KEYSTORE_PATH"]?.takeIf { it.isNotBlank() }
        if (storeFile == null && envStorePath != null) {
            val envStore = rootProject.file(envStorePath)
            if (envStore.exists()) {
                storeFile = envStore
            }
        }

        if (storePassword.isNullOrEmpty()) {
            storePassword = env["ANDROID_KEYSTORE_PASSWORD"]
        }
        if (keyAlias.isNullOrEmpty()) {
            keyAlias = env["ANDROID_KEY_ALIAS"]
        }
        if (keyPassword.isNullOrEmpty()) {
            keyPassword = env["ANDROID_KEY_PASSWORD"]
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true          // ← 코드 축소 ON (R8)
            isShrinkResources = true        // ← 리소스 축소 ON
            // 키가 없을 때 debug 서명은 CI 확인용으로만 허용한다.
            // 아래 taskGraph 검사가 키 없는 릴리즈 빌드를 막는다.
            signingConfig = if (releaseSigning.storeFile != null) {
                releaseSigning
            } else {
                signingConfigs.getByName("debug")
            }
        }
        debug {
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }

    // (선택) 패키징 충돌 방지
    packaging {
        resources {
            excludes += setOf(
                "META-INF/AL2.0",
                "META-INF/LGPL2.1"
            )
        }
    }

    // (선택) Lint 설정
    lint {
        abortOnError = false
    }
}

// 릴리즈 키 없이 만든 번들은 Play Console이 받지 않는다.
// 예전에는 조용히 debug 키로 서명됐기 때문에, 이제는 빌드를 멈추고 이유를 알려 준다.
// CI처럼 서명 없이 빌드만 확인할 때는 LIFEAPP_ALLOW_DEBUG_SIGNED_RELEASE=true를 준다.
gradle.taskGraph.whenReady {
    val buildsRelease = allTasks.any { task ->
        task.project == project &&
            (task.name.startsWith("bundle") || task.name.startsWith("assemble")) &&
            task.name.endsWith("Release")
    }
    val hasReleaseKey = android.signingConfigs.getByName("releaseSigning").storeFile != null
    val allowDebugSigned = System.getenv("LIFEAPP_ALLOW_DEBUG_SIGNED_RELEASE") == "true"
    if (buildsRelease && !hasReleaseKey && !allowDebugSigned) {
        throw GradleException(
            "Release signing key not found. Create android/key.properties " +
                "(see android/key.properties.example) or set ANDROID_KEYSTORE_PATH, " +
                "ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS and ANDROID_KEY_PASSWORD."
        )
    }
}

// Flutter 모듈 소스 경로
flutter {
    source = "../.."
}

dependencies {
    // AndroidX 최신 정렬 (lStar 리소스 관련 링크 실패 예방에 도움)
    implementation("androidx.core:core-ktx:1.17.0")
    implementation("androidx.appcompat:appcompat:1.7.1")
    implementation("com.google.android.material:material:1.13.0")

    // JDK API desugaring
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
