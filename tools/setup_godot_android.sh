#!/usr/bin/env bash
set -euo pipefail

GODOT_VERSION="4.3"
GODOT_RELEASE="4.3-stable"
GODOT_HOME="${HOME}/.local/opt/godot-${GODOT_VERSION}"
GODOT_BIN="${HOME}/.local/bin/godot"
TEMPLATE_DIR="${HOME}/.local/share/godot/export_templates/${GODOT_VERSION}.stable"
ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-${HOME}/Android/Sdk}}"
JAVA_HOME="${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")}"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

if [[ "$(uname -s)" != "Linux" ]]; then
  echo "This setup helper targets Linux; run it on the Linux build server." >&2
  exit 1
fi

if ! command -v curl >/dev/null || ! command -v unzip >/dev/null; then
  echo "Install curl and unzip before running this setup helper." >&2
  exit 1
fi

if [[ ! -x "${ANDROID_SDK_ROOT}/cmdline-tools/latest/bin/sdkmanager" ]]; then
  echo "Android SDK command-line tools were not found at ${ANDROID_SDK_ROOT}." >&2
  exit 1
fi

curl --fail --location --silent --show-error \
  "https://github.com/godotengine/godot/releases/download/${GODOT_RELEASE}/Godot_v${GODOT_RELEASE}_linux.x86_64.zip" \
  --output "${WORK_DIR}/godot.zip"
unzip -q "${WORK_DIR}/godot.zip" -d "${WORK_DIR}/godot"
mkdir -p "${GODOT_HOME}" "${HOME}/.local/bin"
install -m 0755 "${WORK_DIR}/godot/Godot_v${GODOT_RELEASE}_linux.x86_64" "${GODOT_HOME}/godot"
ln -sfn "${GODOT_HOME}/godot" "${GODOT_BIN}"

curl --fail --location --silent --show-error \
  "https://github.com/godotengine/godot/releases/download/${GODOT_RELEASE}/Godot_v${GODOT_RELEASE}_export_templates.tpz" \
  --output "${WORK_DIR}/templates.tpz"
mkdir -p "${WORK_DIR}/templates" "${TEMPLATE_DIR}"
unzip -q "${WORK_DIR}/templates.tpz" -d "${WORK_DIR}/templates"
cp -a "${WORK_DIR}/templates/templates/." "${TEMPLATE_DIR}/"

"${ANDROID_SDK_ROOT}/cmdline-tools/latest/bin/sdkmanager" \
  --sdk_root="${ANDROID_SDK_ROOT}" \
  "platform-tools" \
  "build-tools;34.0.0" \
  "platforms;android-34" \
  "cmake;3.10.2.4988404" \
  "ndk;23.2.8568313"

DEBUG_KEYSTORE="${HOME}/.android/debug.keystore"
if [[ ! -f "${DEBUG_KEYSTORE}" ]]; then
  mkdir -p "$(dirname "${DEBUG_KEYSTORE}")"
  keytool -genkeypair -noprompt -keyalg RSA -keysize 2048 \
    -alias androiddebugkey -keypass android \
    -keystore "${DEBUG_KEYSTORE}" -storepass android \
    -dname "CN=Android Debug,O=Android,C=US" -validity 9999
fi

SETTINGS_FILE="${HOME}/.config/godot/editor_settings-${GODOT_VERSION}.tres"
mkdir -p "$(dirname "${SETTINGS_FILE}")"
"${GODOT_BIN}" --headless --editor --quit
if [[ ! -s "${SETTINGS_FILE}" ]]; then
  printf '[gd_resource type="EditorSettings" format=3]\n\n' >"${SETTINGS_FILE}"
fi
set_setting() {
  local key="$1"
  local value="$2"
  if grep -q "^${key} =" "${SETTINGS_FILE}"; then
    sed -i "s|^${key} = .*|${key} = \"${value}\"|" "${SETTINGS_FILE}"
  else
    printf '%s = "%s"\n' "${key}" "${value}" >>"${SETTINGS_FILE}"
  fi
}
set_setting "export/android/java_sdk_path" "${JAVA_HOME}"
set_setting "export/android/android_sdk_path" "${ANDROID_SDK_ROOT}"
set_setting "export/android/debug_keystore" "${DEBUG_KEYSTORE}"
set_setting "export/android/debug_keystore_user" "androiddebugkey"
set_setting "export/android/debug_keystore_pass" "android"

echo "Godot ${GODOT_VERSION} and Android export templates are ready."
echo "SDK: ${ANDROID_SDK_ROOT}"
echo "Java: ${JAVA_HOME}"
