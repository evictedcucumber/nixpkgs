bats_require_minimum_version 1.5.0

# The sample configs are in modules/checks.nix.

@test "the NixOS module writes policies and extensions" {
  jq -e '. == {
    ExtensionInstallForcelist: ["dbepggeogbaibhgnhhndojpepiihcmeb"],
    PasswordManagerEnabled: false
  }' "$POLICIES"
}

@test "the home-manager module installs Helium with its flags" {
  grep -F -- --enable-wayland-ime "$GENERATION/home-path/bin/helium"
}

@test "the installed Helium starts" {
  run -0 "$GENERATION/home-path/bin/helium" --version
  [[ $output == *Helium* ]]
}

@test "the home-manager module links dictionaries and native messaging hosts" {
  config=$GENERATION/home-files/.config/net.imput.helium
  [[ -n $(find "$config/Dictionaries/" -name 'en-US*.bdic') ]]
  [[ -x $(jq -r .path "$config/NativeMessagingHosts/org.keepassxc.keepassxc_browser.json") ]]
}
