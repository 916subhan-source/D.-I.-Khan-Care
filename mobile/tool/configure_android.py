"""Configure generated Flutter Android project for Google Play Store builds."""

from __future__ import annotations

import argparse
import base64
import os
import re
import subprocess
import sys
from pathlib import Path

ROLE_CONFIG = {
    "patient": {
        "package_id": "io.dikhancare.app",
        "app_label": "DIK Care",
    },
    "doctor": {
        "package_id": "io.dikhancare.doctor",
        "app_label": "DIK Doctor",
    },
    "assistant": {
        "package_id": "io.dikhancare.assistant",
        "app_label": "DIK Assist",
    },
}


def ensure_pillow():
    """Import PIL.Image, installing Pillow inside a temporary venv if missing."""
    try:
        from PIL import Image

        return Image
    except ImportError:
        venv_dir = Path("/tmp/dikhan_pyvenv")
        if not venv_dir.exists():
            subprocess.check_call([sys.executable, "-m", "venv", str(venv_dir)])
        pip_bin = venv_dir / "bin" / "pip"
        py_bin = venv_dir / "bin" / "python"
        subprocess.check_call([str(pip_bin), "install", "--quiet", "pillow"])
        os.execv(str(py_bin), [str(py_bin), __file__, *sys.argv[1:]])


def configure_manifest(manifest_path: Path, app_label: str) -> None:
    """Update app label, INTERNET permission, and HTTPS URL-launcher queries."""
    content = manifest_path.read_text(encoding="utf-8")
    content = re.sub(
        r'android:label="[^"]+"', f'android:label="{app_label}"', content
    )
    if "android.permission.INTERNET" not in content:
        content = content.replace(
            "<application",
            '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
            1,
        )
    if 'android:scheme="https"' not in content:
        https_query = (
            "        <intent>\n"
            '            <action android:name="android.intent.action.VIEW" />\n'
            '            <data android:scheme="https" />\n'
            "        </intent>\n"
        )
        if "<queries>" in content:
            content = content.replace("<queries>", "<queries>\n" + https_query, 1)
        else:
            content = content.replace(
                "<application",
                "<queries>\n" + https_query + "    </queries>\n    <application",
                1,
            )
    manifest_path.write_text(content, encoding="utf-8")


def configure_gradle(app_dir: Path, package_id: str, has_keystore: bool) -> None:
    """Set Play Store package id, minSdk 24, and optional release keystore."""
    kts_path = app_dir / "build.gradle.kts"
    groovy_path = app_dir / "build.gradle"

    if kts_path.exists():
        g = kts_path.read_text(encoding="utf-8")
        g = re.sub(
            r'applicationId\s*=\s*"[^"]+"', f'applicationId = "{package_id}"', g
        )
        g = re.sub(r"minSdk\s*=\s*[^\s]+", "minSdk = 24", g)
        if has_keystore:
            signing_block = """
    signingConfigs {
        create("release") {
            storeFile = file("release-keystore.jks")
            storePassword = System.getenv("KEYSTORE_PASS")
            keyAlias = System.getenv("KEY_ALIAS")
            keyPassword = System.getenv("KEY_PASS")
        }
    }
"""
            g = g.replace("buildTypes {", signing_block + "\n    buildTypes {", 1)
            g, n_subs = re.subn(
                r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
                'signingConfig = signingConfigs.getByName("release")',
                g,
            )
            if n_subs == 0:
                raise RuntimeError(
                    "Could not replace debug signingConfig in build.gradle.kts"
                )
        kts_path.write_text(g, encoding="utf-8")
    elif groovy_path.exists():
        g = groovy_path.read_text(encoding="utf-8")
        g = re.sub(r'applicationId\s+"[^"]+"', f'applicationId "{package_id}"', g)
        g = re.sub(r"minSdk(?:Version)?\s*=?\s*[^\s]+", "minSdk = 24", g)
        if has_keystore:
            signing_block = """
    signingConfigs {
        release {
            storeFile file("release-keystore.jks")
            storePassword System.getenv("KEYSTORE_PASS")
            keyAlias System.getenv("KEY_ALIAS")
            keyPassword System.getenv("KEY_PASS")
        }
    }
"""
            g = g.replace("buildTypes {", signing_block + "\n    buildTypes {", 1)
            g = re.sub(
                r"signingConfig\s*=?\s*signingConfigs\.debug",
                "signingConfig signingConfigs.release",
                g,
            )
        groovy_path.write_text(g, encoding="utf-8")
    else:
        raise FileNotFoundError(
            f"Neither build.gradle.kts nor build.gradle found in {app_dir}"
        )


def generate_icons(icon_src: Path, res_dir: Path, image_cls) -> None:
    """Generate mipmap launcher icons from the 512px web app icon."""
    if not icon_src.exists():
        print(f"Icon source not found at {icon_src}; keeping default launcher icons.")
        return
    img = image_cls.open(icon_src).convert("RGBA")
    lanczos = getattr(getattr(image_cls, "Resampling", image_cls), "LANCZOS")
    sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, px in sizes.items():
        out_dir = res_dir / folder
        out_dir.mkdir(parents=True, exist_ok=True)
        img.resize((px, px), lanczos).save(out_dir / "ic_launcher.png")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--role",
        choices=sorted(ROLE_CONFIG.keys()),
        default="patient",
    )
    args = parser.parse_args()
    cfg = ROLE_CONFIG[args.role]

    image_cls = ensure_pillow()

    repo_root = Path.cwd()
    app_dir = repo_root / "mobile" / "android" / "app"
    manifest_path = app_dir / "src" / "main" / "AndroidManifest.xml"
    res_dir = app_dir / "src" / "main" / "res"
    icon_src = repo_root / "frontend" / "public" / "icon-512.png"

    keystore_b64 = os.environ.get("KEYSTORE_B64", "").strip()
    keystore_pass = os.environ.get("KEYSTORE_PASS", "").strip()
    key_alias = os.environ.get("KEY_ALIAS", "").strip()
    key_pass = os.environ.get("KEY_PASS", "").strip()
    has_keystore = bool(keystore_b64 and keystore_pass and key_alias and key_pass)

    if has_keystore:
        (app_dir / "release-keystore.jks").write_bytes(base64.b64decode(keystore_b64))

    configure_manifest(manifest_path, app_label=cfg["app_label"])
    configure_gradle(app_dir, package_id=cfg["package_id"], has_keystore=has_keystore)
    generate_icons(icon_src, res_dir, image_cls)

    github_env = os.environ.get("GITHUB_ENV")
    if github_env:
        with open(github_env, "a", encoding="utf-8") as f:
            f.write(f"signed={'true' if has_keystore else 'false'}\n")

    print(
        f"Configured {args.role} Android build ({cfg['package_id']}, label='{cfg['app_label']}', signed={has_keystore})."
    )


if __name__ == "__main__":
    main()
