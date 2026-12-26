import re
from pathlib import Path

PATH = Path("android/app/build.gradle.kts")


def patch_build_gradle_kts(text: str) -> str:
    # 1. Core library desugaring (wymagane przez flutter_local_notifications v19+)
    if "isCoreLibraryDesugaringEnabled" not in text:
        text = re.sub(
            r"(compileOptions\s*\{)",
            r"\1\n        isCoreLibraryDesugaringEnabled = true",
            text,
            count=1,
        )

    if "coreLibraryDesugaring(" not in text:
        text += (
            '\ndependencies {\n'
            '    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n'
            '}\n'
        )

    # 2. Opcjonalny stały podpis release z android/key.properties
    if "key.properties" not in text and "buildTypes {" in text:
        text = (
            "import java.io.FileInputStream\n"
            "import java.util.Properties\n\n"
            + text
        )

        # W Kotlin Gradle DSL bloki val/signingConfigs umieszczamy wewnątrz android {},
        # nigdy przed plugins {}!
        release_signing_block = (
            'val keystoreProperties = Properties()\n'
            '    val keystorePropertiesFile = rootProject.file("key.properties")\n'
            '    if (keystorePropertiesFile.exists()) {\n'
            '        FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }\n'
            '    }\n\n'
            '    signingConfigs {\n'
            '        if (keystorePropertiesFile.exists()) {\n'
            '            create("release") {\n'
            '                keyAlias = keystoreProperties.getProperty("keyAlias")\n'
            '                keyPassword = keystoreProperties.getProperty("keyPassword")\n'
            '                storeFile = file(keystoreProperties.getProperty("storeFile"))\n'
            '                storePassword = keystoreProperties.getProperty("storePassword")\n'
            '            }\n'
            '        }\n'
            '    }\n\n    buildTypes {'
        )
        text = text.replace("buildTypes {", release_signing_block, 1)
        text = re.sub(
            r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
            'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")',
            text,
        )

    return text


def main() -> None:
    if not PATH.exists():
        raise FileNotFoundError(f"Nie znaleziono pliku {PATH}")
    original = PATH.read_text(encoding="utf-8")
    updated = patch_build_gradle_kts(original)
    PATH.write_text(updated, encoding="utf-8")
    print("Zmodyfikowano android/app/build.gradle.kts pomyślnie.")


if __name__ == "__main__":
    main()
