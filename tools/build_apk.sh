#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-${HOME}/.local/bin/godot}"
APK_PATH="${APK_PATH:-${PROJECT_DIR}/releases/downloads/CoffeeShopSimulator.apk}"
if [[ ! -x "${GODOT_BIN}" ]] && command -v godot >/dev/null; then
  GODOT_BIN="$(command -v godot)"
fi
if [[ ! -x "${GODOT_BIN}" ]]; then
  echo "Godot 4.3 was not found. Run tools/setup_godot_android.sh first." >&2
  exit 1
fi
GODOT_VERSION="$("${GODOT_BIN}" --version)"
ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
PRESET_FILE="${PROJECT_DIR}/export_presets.cfg"
PRESET_BACKUP="$(mktemp)"
PROJECT_FILE="${PROJECT_DIR}/project.godot"
PROJECT_BACKUP="$(mktemp)"
cp "${PRESET_FILE}" "${PRESET_BACKUP}"
cp "${PROJECT_FILE}" "${PROJECT_BACKUP}"
TEMP_DIR=""
restore_preset() {
  cp "${PRESET_BACKUP}" "${PRESET_FILE}"
  rm -f "${PRESET_BACKUP}"
  cp "${PROJECT_BACKUP}" "${PROJECT_FILE}"
  rm -f "${PROJECT_BACKUP}"
  if [[ -n "${TEMP_DIR}" ]]; then
    rm -rf "${TEMP_DIR}"
  fi
}
trap restore_preset EXIT
export ANDROID_SDK_ROOT

if [[ "${GODOT_VERSION}" != 4.3* ]]; then
  echo "Godot 4.3 is required; found ${GODOT_VERSION}." >&2
  exit 1
fi
if [[ -z "${ANDROID_SDK_ROOT}" || ! -d "${ANDROID_SDK_ROOT}" ]]; then
  echo "Set ANDROID_SDK_ROOT to the existing Android SDK directory." >&2
  exit 1
fi
if [[ ! -d "${HOME}/.local/share/godot/export_templates/4.3.stable" ]]; then
  echo "Godot 4.3 export templates are missing. Run tools/setup_godot_android.sh." >&2
  exit 1
fi

export PATH="${ANDROID_SDK_ROOT}/platform-tools:${PATH}"
mkdir -p "$(dirname "${APK_PATH}")" "${PROJECT_DIR}/assets/models" "${PROJECT_DIR}/build"

BUILD_CODE="${ANDROID_VERSION_CODE:-$(date -u +%s)}"
if [[ ! "${BUILD_CODE}" =~ ^[1-9][0-9]*$ ]] || ((BUILD_CODE > 2100000000)); then
  echo "ANDROID_VERSION_CODE must be an integer from 1 to 2100000000." >&2
  exit 1
fi
sed -i "s|^version/code=.*|version/code=${BUILD_CODE}|" "${PRESET_FILE}"
if ! grep -q '^config/version_code=' "${PROJECT_FILE}"; then
  echo "Project is missing config/version_code; cannot embed the build version for the updater." >&2
  exit 1
fi
sed -i "s|^config/version_code=.*|config/version_code=${BUILD_CODE}|" "${PROJECT_FILE}"

TEMP_DIR="$(mktemp -d "${PROJECT_DIR}/build/.godot-apk.XXXXXX")"
EXPORT_MODE="--export-debug"
RELEASE_SIGNING_CONFIGURED=0
for variable in GODOT_ANDROID_RELEASE_KEYSTORE GODOT_ANDROID_RELEASE_ALIAS GODOT_ANDROID_RELEASE_KEY_PASSWORD GODOT_ANDROID_RELEASE_STORE_PASSWORD; do
  if [[ -n "${!variable:-}" ]]; then
    RELEASE_SIGNING_CONFIGURED=1
  fi
done
if (( RELEASE_SIGNING_CONFIGURED )); then
  for required in GODOT_ANDROID_RELEASE_KEYSTORE GODOT_ANDROID_RELEASE_ALIAS GODOT_ANDROID_RELEASE_KEY_PASSWORD GODOT_ANDROID_RELEASE_STORE_PASSWORD; do
    if [[ -z "${!required:-}" ]]; then
      echo "Release signing needs ${required}." >&2
      exit 1
    fi
  done
  if [[ ! -f "${GODOT_ANDROID_RELEASE_KEYSTORE}" ]]; then
    echo "Release keystore file was not found." >&2
    exit 1
  fi
  if ! command -v keytool >/dev/null || ! command -v openssl >/dev/null; then
    echo "Release export needs keytool and openssl to prepare a temporary Godot-compatible keystore." >&2
    exit 1
  fi
  if ! SOURCE_KEYSTORE_TYPE="$(keytool -list \
    -keystore "${GODOT_ANDROID_RELEASE_KEYSTORE}" \
    -storepass:env GODOT_ANDROID_RELEASE_STORE_PASSWORD 2>/dev/null |
    sed -n 's/^Keystore type: //p' | head -n 1)"; then
    echo "Could not read the release keystore; check its format and store password." >&2
    exit 1
  fi
  if [[ "${SOURCE_KEYSTORE_TYPE}" != "JKS" && "${SOURCE_KEYSTORE_TYPE}" != "PKCS12" ]]; then
    echo "Release keystore must be a readable JKS or PKCS12 keystore." >&2
    exit 1
  fi
  if [[ "${SOURCE_KEYSTORE_TYPE}" == "PKCS12" && "${GODOT_ANDROID_RELEASE_KEY_PASSWORD}" != "${GODOT_ANDROID_RELEASE_STORE_PASSWORD}" ]]; then
    echo "PKCS12 keystores require matching key and store passwords with this JDK; use a JKS release keystore for separate passwords." >&2
    exit 1
  fi
  GODOT_TEMP_KEYSTORE="${TEMP_DIR}/godot-release.jks"
  GODOT_TEMP_KEY_PASSWORD="$(openssl rand -hex 24)"
  keytool -importkeystore -noprompt \
    -srckeystore "${GODOT_ANDROID_RELEASE_KEYSTORE}" \
    -srcstoretype "${SOURCE_KEYSTORE_TYPE}" \
    -srcstorepass:env GODOT_ANDROID_RELEASE_STORE_PASSWORD \
    -srcalias "${GODOT_ANDROID_RELEASE_ALIAS}" \
    -srckeypass:env GODOT_ANDROID_RELEASE_KEY_PASSWORD \
    -destkeystore "${GODOT_TEMP_KEYSTORE}" \
    -deststoretype JKS \
    -deststorepass "${GODOT_TEMP_KEY_PASSWORD}" \
    -destalias "${GODOT_ANDROID_RELEASE_ALIAS}" \
    -destkeypass "${GODOT_TEMP_KEY_PASSWORD}" >/dev/null
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${GODOT_TEMP_KEYSTORE}"
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER="${GODOT_ANDROID_RELEASE_ALIAS}"
  export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${GODOT_TEMP_KEY_PASSWORD}"
  EXPORT_MODE="--export-release"
fi

if command -v blender >/dev/null && [[ "${BUILD_BLENDER_ASSETS:-1}" == "1" ]]; then
  blender --background --python "${PROJECT_DIR}/tools/blender_scripts/build_blender53_suite.py"
  blender --background --python "${PROJECT_DIR}/tools/blender_scripts/build_cafe_furniture.py"
  blender --background --python "${PROJECT_DIR}/tools/blender_scripts/build_furniture.py"
fi

run_godot() {
  if command -v xvfb-run >/dev/null; then
    xvfb-run -a "${GODOT_BIN}" --headless "$@"
  else
    "${GODOT_BIN}" --headless "$@"
  fi
}

run_godot --editor --path "${PROJECT_DIR}" --import --quit
run_godot --path "${PROJECT_DIR}" "${EXPORT_MODE}" Android "${APK_PATH}"

if (( RELEASE_SIGNING_CONFIGURED )); then
  APKSIGNER="${ANDROID_SDK_ROOT}/build-tools/34.0.0/apksigner"
  if [[ ! -x "${APKSIGNER}" ]]; then
    echo "Android apksigner was not found at ${APKSIGNER}." >&2
    exit 1
  fi
  "${APKSIGNER}" verify --verbose "${APK_PATH}"
fi

if command -v adb >/dev/null && [[ "${INSTALL_APK:-1}" != "0" ]]; then
  if timeout 10s adb get-state >/dev/null 2>&1; then
    adb install -r "${APK_PATH}"
  else
    echo "No Android device is connected; APK build succeeded without installation."
  fi
fi

echo "Build succeeded: ${APK_PATH}"
