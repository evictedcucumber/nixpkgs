# Evaluate each module with a sample config and build what it generates.
{
  self,
  nixpkgs,
  home-manager,
  pkgs,
}:
let
  inherit (nixpkgs) lib;

  nixosWith =
    programs:
    lib.nixosSystem {
      modules = [
        self.nixosModules.default
        {
          nixpkgs.hostPlatform = pkgs.stdenv.hostPlatform.system;
          boot.isContainer = true;
          system.stateVersion = "26.05";
          programs.helium = {
            enable = true;
          }
          // programs;
        }
      ];
    };

  nixos = nixosWith {
    extensions = [ "dbepggeogbaibhgnhhndojpepiihcmeb" ];
    policies.PasswordManagerEnabled = false;
  };

  acceptsExtension =
    extension:
    (builtins.tryEval (
      builtins.deepSeq (nixosWith { extensions = [ extension ]; }).config.programs.helium.extensions null
    )).success;

  homeWith =
    programs:
    home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        self.homeModules.default
        {
          home = {
            username = "test";
            homeDirectory = "/home/test";
            stateVersion = "26.05";
          };
          programs.helium = {
            enable = true;
          }
          // programs;
        }
      ];
    };

  home = homeWith {
    commandLineArgs = [
      "--enable-wayland-ime"
      "--user-agent=Foo Bar"
    ];
    nativeMessagingHosts = [ pkgs.keepassxc ];
    dictionaries = [ pkgs.hunspellDictsChromium.en_US ];
  };

  homeNoPackage = homeWith { package = null; };
  homeFlagsNoPackage = homeWith {
    package = null;
    commandLineArgs = [ "--enable-wayland-ime" ];
  };
  # home-manager throws on failed assertions as soon as config is read.
  assertionsPass = home: (builtins.tryEval (builtins.seq home.config null)).success;

  files = home.config.home.file;
  dictionary = "${home.config.xdg.configHome}/net.imput.helium/Dictionaries/${pkgs.hunspellDictsChromium.en_US.passthru.dictFileName}";
  nativeMessagingHosts = "${home.config.xdg.configHome}/net.imput.helium/NativeMessagingHosts";
in
{
  helium-nixos-module =
    assert acceptsExtension "dbepggeogbaibhgnhhndojpepiihcmeb;https://example.com/update.xml";
    assert !acceptsExtension "not-an-extension-id";
    pkgs.runCommand "helium-nixos-module-check"
      {
        nativeBuildInputs = [ pkgs.jq ];
        policy = nixos.config.environment.etc."chromium/policies/managed/helium.json".source;
      }
      ''
        jq -e '.ExtensionInstallForcelist | map(startswith("dbepggeogbaibhgnhhndojpepiihcmeb")) | any' "$policy"
        jq -e '.PasswordManagerEnabled == false' "$policy"
        touch $out
      '';

  helium-home-module =
    pkgs.runCommand "helium-home-module-check"
      {
        files = home.activationPackage;
        package = home.config.programs.helium.finalPackage;
      }
      ''
        test -e "$files/home-files/${files.${dictionary}.target}"
        test -e "$files/home-files/${files.${nativeMessagingHosts}.target}"
        grep -F -e "--enable-wayland-ime" "$package/bin/helium"
        grep -F -e "'--user-agent=Foo Bar'" "$package/bin/helium"
        touch $out
      '';

  helium-home-module-no-package =
    assert homeNoPackage.config.programs.helium.finalPackage == null;
    assert assertionsPass homeNoPackage;
    assert !assertionsPass homeFlagsNoPackage;
    pkgs.emptyFile;
}
