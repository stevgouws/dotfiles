#!/usr/bin/env bash
# Installs this extension in every VS Code profile, since each one has its own extensions. Run it again after
# changing the extension or adding a profile, then reload VS Code's windows.
set -euo pipefail

source_folder=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT

mkdir "$build/extension"
cp "$source_folder"/{package.json,extension.js} "$build/extension"

field() { jq -er ".$1" "$source_folder/package.json"; }
name=$(field name) version=$(field version) publisher=$(field publisher) display_name=$(field displayName)

# A .vsix file is a zip with these two files next to the extension.
cat >"$build/[Content_Types].xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="json" ContentType="application/json"/>
  <Default Extension="js" ContentType="application/javascript"/>
  <Default Extension="vsixmanifest" ContentType="text/xml"/>
</Types>
XML
cat >"$build/extension.vsixmanifest" <<XML
<?xml version="1.0" encoding="utf-8"?>
<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011">
  <Metadata>
    <Identity Language="en-US" Id="$name" Version="$version" Publisher="$publisher"/>
    <DisplayName>$display_name</DisplayName>
  </Metadata>
  <Installation><InstallationTarget Id="Microsoft.VisualStudio.Code"/></Installation>
  <Assets><Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true"/></Assets>
</PackageManifest>
XML

(cd "$build" && zip -qr review-order.vsix extension extension.vsixmanifest '[Content_Types].xml')
code --install-extension "$build/review-order.vsix" --force

profiles_file="$HOME/Library/Application Support/Code/User/globalStorage/storage.json"
[[ -f "$profiles_file" ]] || exit 0
jq -r '.userDataProfiles[]?.name' "$profiles_file" | while read -r profile; do
  echo "Profile: $profile"
  code --install-extension "$build/review-order.vsix" --force --profile "$profile" </dev/null
done
