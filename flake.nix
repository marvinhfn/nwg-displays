{
  description = "An output management utility for the sway Wayland compositor, inspired by wdisplays and wlay.";
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs = inputs@{ self, flake-parts, nixpkgs, ...  }:
    flake-parts.lib.mkFlake {inherit inputs;} {
      # TODO: This probably works on more linux architectures but I haven't tested them
      systems = ["x86_64-linux"];
      imports = [];

      perSystem = { config, inputs', pkgs, system, ... }:
        {
          packages = rec {
            default = nwg-displays;
            nwg-displays = pkgs.python3Packages.buildPythonApplication
            rec {
              pname = "nwg-displays";
              version = "0.1.4";
              pyproject = true;
              doCheck = false;
              src = self;

              build-system = [
                pkgs.python3Packages.setuptools
              ];

              nativeBuildInputs = [
                pkgs.wrapGAppsHook3
                pkgs.gobject-introspection
                pkgs.python3Packages.setuptools
              ];

              buildInputs = with pkgs; [
                gtk3
              ];

              propagatedBuildInputs = with pkgs; [
                pango
                gtk-layer-shell
                gdk-pixbuf
                atk
                python3Packages.i3ipc
                python3Packages.pygobject3
                python3Packages.gst-python
              ];

              dontWrapGApps = true;

              preFixup = ''
                makeWrapperArgs+=("''${gappsWrapperArgs[@]}");
              '';

              postInstall = ''
                install -Dm644 ${self}/nwg-displays.desktop $out/share/applications/nwg-displays.desktop
                install -Dm644 ${self}/nwg-displays.svg $out/share/icons/hicolor/scalable/apps/nwg-displays.svg
              '';
            };
          };
        };
      };
}
