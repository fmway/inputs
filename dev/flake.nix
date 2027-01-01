{
  description = "fmway/inputs dev flake — owns the collected input pins and the update tooling";

  inputs = {
    # core inputs
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
    flake-compat.url = "github:nixos/flake-compat";
    flake-compat.flake = false;
    fmway-parser.url = "github:fmway/parser";
    fmway-lib.url = "github:fmway/lib";
    fmway-lib.inputs.nixpkgs.follows = "nixpkgs";
    fmway-lib.inputs.fmway-parser.follows = "fmway-parser";
    rust-overlay.url = "github:oxalica/rust-overlay";
    rust-overlay.inputs.nixpkgs.follows = "nixpkgs";
    crane.url = "github:ipetkov/crane/v0.24.0";

    llm-agents.url = "github:numtide/llm-agents.nix";
    selector4nix.url = "github:StarryReverie/selector4nix";
    chaotic.url = "github:chaotic-cx/nyx";
    lanzaboote.url = "github:nix-community/lanzaboote/v1.2.0";
    direnv-instant.url = "github:Mic92/direnv-instant/1.3.0";
    daeuniverse.url = "github:daeuniverse/flake.nix";
    iets.url = "github:numtide/iets";
    fix.url = "github:psyclyx/fix";
    fix.flake = false;
    noctalia-shell.url = "github:noctalia-dev/noctalia/a5444b9a2c2bc7c1aed5c59298a268e45de14055";
    umbriel.url = "github:noctalia-dev/umbriel/89aa49b28e6d9b8744a72d83717bf0ae1634a117";
    evix.url = "github:manic-systems/evix/v3.1.1";
    evix.inputs.nixpkgs.follows = "nixpkgs";
    droidloom.url = "github:denialwm/droidloom";
    droidloom.flake = false;
    bootvine.url = "git+https://codeberg.org/wvhulle/bootvine";
    bootvine.inputs.nixpkgs.follows = "nixpkgs";
    bootvine.inputs.crane.follows = "crane";
    bootvine.inputs.rust-overlay.follows = "rust-overlay";
    yami.url = "github:Trendorin/yami/9d7bef5551944d76d7d4abdd89cd288f4a76c0f3";
    yami.inputs.nixpkgs.follows = "nixpkgs";
    winc.url = "github:deeix-ai/winc/v0.4.408";
    winc.flake = false;

    # artcraft
    cadcraft.url = "github:storytold/cadcraft/v0.22.1";
    cadcraft.flake = false;
    deckcraft.url = "github:storytold/deckcraft/v0.21.0";
    deckcraft.flake = false;
    designcraft.url = "github:storytold/designcraft/v0.23.0";
    designcraft.flake = false;
    effectcraft.url = "github:storytold/effectcraft/v0.27.0";
    effectcraft.flake = false;
    figcraft.url = "github:storytold/figcraft/v0.21.0";
    figcraft.flake = false;
    filmcraft.url = "github:storytold/filmcraft/v0.21.1";
    filmcraft.flake = false;
    gridcraft.url = "github:storytold/gridcraft/v0.20.0";
    gridcraft.flake = false;
    lightcraft.url = "github:storytold/lightcraft/v0.24.0";
    lightcraft.flake = false;
    pdfcraft.url = "github:storytold/pdfcraft/v0.23.2";
    pdfcraft.flake = false;
    photocraft.url = "github:storytold/photocraft/v0.25.0";
    photocraft.flake = false;
    soundcraft.url = "github:storytold/soundcraft/v0.21.0";
    soundcraft.flake = false;
  };

  outputs =
    { self, nixpkgs, rust-overlay, ... } @ inputs:
    let
      overrideInput = {
        chaotic = { self, ... }: {
          packages = self.unrestrictedPackages;
        };

        noctalia-shell = { orig, ... }: {
          packages = builtins.mapAttrs (_: p: { shell = p.default; }) orig.packages;
        };

        umbriel = { orig, ... }: {
          packages = builtins.mapAttrs (_: lib.mapAttrs' (pkgName: pkg: {
            name = if pkgName == "default" then "umbriel" else pkgName;
            value = pkg;
          })) orig.packages;
        };

        fix = { orig, ... }:
        {
          packages = lib.genAttrs collectionsByInput.fix.systems (system: {
            fix = nixpkgs.legacyPackages.${system}.callPackage "${orig}/nix/fix.nix" {};
          });
        };

        daeuniverse = { orig, ... }:
        {
          packages = builtins.mapAttrs (system: builtins.mapAttrs (packageName: pkg:
            if lib.hasPrefix "honk" packageName then
              # just want to add --features native-ui
              pkg.override (o: {
                craneLib = o.craneLib // {
                  overrideToolchain = x: let c = o.craneLib.overrideToolchain x; in c // {
                    buildPackage = { pname, ... } @ args:
                      if pname == "honk" then
                        c.buildPackage (args // {
                          cargoExtraArgs = args.cargoExtraArgs + " --features native-ui";
                          HONK_DOONA_DIR = "${lib.cleanSourceWith {
                            src = "${nixpkgs.legacyPackages.${system}.callPackage doona-package {}}/share/doona";
                            filter = p: t: t != "directory" || baseNameOf p != "fonts";
                          }}";
                        })
                      else c.buildPackage args;
                  };
                };
              })
            else pkg
          )) orig.packages;
        };
      };

      builders = {
        # default builder, only reroute to the regular packages
        __functor = _: system: { inputName, ... }:
          removeAttrs patchedInput.${inputName}.packages.${system} [ "default" ];

        virtualisation.droidloom = callPackageFor' ./builder/droidloom.nix;

        editors.winc = system: { inputName, ... }: let
          # follow upstream's pinned toolchain (channel + profile)
          toolchain = (fromTOML (builtins.readFile "${inputs.winc}/rust-toolchain.toml")).toolchain;
        in callPackageFor' ./builder/winc.nix system {
          inherit inputName;
          craneLib = (craneLibFor system).overrideToolchain
            (p: (rust-overlay.lib.mkRustBin {} p).fromRustupToolchain {
              inherit (toolchain) channel;
              profile = toolchain.profile or "minimal";
            });
        };

        artcraft = {
          __functor = _: callPackageFor' ./builder/artcraft.nix;

          pdfcraft = system: { inputName, ... }: let
            pkgs = pkgsFor system;
            craneLib = # need latest rustc in x86_64-linux
              if system == "x86_64-linux" then
                (inputs.crane.mkLib pkgs).overrideToolchain (p:
                  (rust-overlay.lib.mkRustBin {} p).fromRustupToolchain { channel = "stable"; })
              else craneLibFor system;
            self = builders.artcraft system { inherit inputName craneLib; };
          in self.overrideAttrs (old: let
              attributions = fromTOML (builtins.readFile "${old.src}/ATTRIBUTION.toml");
            in {
              postInstall = old.postInstall or "" + lib.concatMapStrings (x: /* sh */ ''
                install -Dm644 "${builtins.fetchurl { inherit (x) url sha256; }}" "$out/share/$pname/${x.file}"
                install -Dm644 "${builtins.fetchurl {
                  url = x.license_url or x.licence_url;
                  sha256 = x.license_sha256 or x.licence_sha256;
                }}" "$out/share/$pname/${x.file}.LICENSE.txt"
              '') (builtins.filter (x: x.kind == "model") attributions.fetched);
            });

          filmcraft = system: { inputName, ... }:
            (builders.artcraft system { inherit inputName; }).overrideAttrs (o: {
              postPatch = ''
                substituteInPlace "apps/filmcraft/src/main.rs" \
                  --replace-warn "dev_icon::ensure_dev_desktop_entry();" "();"
              '';
              runtimeDependencies = [
                (pkgsFor system).libva
              ];
             });
        };
      };
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      # { <namespace> = unique <systems>; }
      namespaces = lib.select "(**(namespace)).*.**1.systems.**" collections;
      forAllSystems = lib.genAttrs systems;
      collections = builtins.fromJSON (builtins.readFile ./collections.json);
      collectionsByInput = lib.mapAttrs' (name: v: {
        name = v.inputName;
        value = v // { inherit name; };
      }) collections;
      lib = nixpkgs.lib.extend inputs.fmway-lib.overlays.default;
      flake = {
        description = "fmway/inputs — clean, input-less flake rerouting collected flake inputs through fake derivations";

        inputs.__doc = [
          "Empty by design: the ./dev flake owns every pin and its lock is resolved"
          "into inputs here at eval time, so this flake never writes a flake.lock."
        ];
        outputs.__raw = "inputs: import ./default.nix";
        nixConfig = builtins.zipAttrsWith (_: v: lib.unique (builtins.concatLists v))
          ((lib.select "**.??extraCaches.{?substituters:extra-substituters,?trusted-public-keys:extra-trusted-public-keys}" collections) ++ [
            {
              extra-trusted-substituters = [
                "https://fmcachix.cachix.org"
              ];
              extra-trusted-public-keys = [
                "fmcachix.cachix.org-1:Z5j9jk83ctoCK22EWrbQL6AAP3CTYnZ/PHljlYSakrw="
              ];
            }
          ]);
      };
      parseInput = inputName: source:
        lib.fix (self: source // overrideInput.${inputName} or (_: {}) ({ inherit self; orig = source; } // (source.inputs or {})));

      pins = import "${inputs.fmway-lib}/sources/mkSource.nix" (builtins.fromJSON (builtins.readFile ./pin.json));
      patchedInput = builtins.mapAttrs parseInput inputs;

      # TODO: autofetch by the latest release
      doona-package = builtins.toFile "package.nix" (builtins.replaceStrings [
        "sha256-jCfYFevZBqVFnFurGXcDFzivFoqAEw1H80TRr+pfNto="
        "sha256-YHbu57umZzGT+RMV3uAO/AI9pvB/lV2jzE7UPM+gH/E="
      ] [
        "sha256-FOeFh4BxnuFUv+eiS3JBeFGUd71Z6E4rfVLvq6nSvCc="
        "sha256-rj0n7xMEkbm+0hfjkuRhNkwXKFqQRHJFkYrZ/UAGpSc="
      ] (builtins.readFile pins.doona-package));

      pkgsFor = system:
        nixpkgs.legacyPackages.${system};
      craneLibFor = system:
        inputs.crane.mkLib (pkgsFor system);
      callPackageFor = system: p: { inputName, ... } @ args:
        (pkgsFor system).callPackage p ({
          inherit parseYaml;
          name = args.name or inputName;
          craneLib = craneLibFor system;
          source = inputs.${inputName};
        } // args);
      callPackageFor' =
        lib.flip callPackageFor;
      parseYaml = file:
          lib.yaml.parse {} (builtins.readFile file);
    in {
      inherit collections namespaces;
      inputs =
        patchedInput
        //
        builtins.mapAttrs (namespace: systems: let
          filteredCollections = lib.filterAttrs (_: v: v.namespace or "" == namespace) collections;
          collect = fn:
            lib.foldlAttrs (a: k: v: let r = fn k v; in
              lib.recursiveUpdate a (if lib.types.package.check r then { ${k} = r; } else r)) {};
        in {
          packages = lib.genAttrs systems (system:
            collect (name: x:
              builders.${namespace}.${name} or builders.${namespace} or builders system x
            ) filteredCollections
          );
        }) namespaces
        ;
      apps = forAllSystems (system: let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [ inputs.fmway-lib.overlays.updater ];
        };
      in {
        update-pin.type = "app";
        update-pin.program = "${pkgs.writeShellApplication {
          name = "update-pin";
          runtimeInputs = [ pkgs.fetch-sources ];
          text = /* sh */ ''
            out="''${1:-/dev/stdout}"
            fetch-sources "${./pin.json}" > "$out"
          '';
        }}/bin/update-pin";

        refresh.type = "app";
        refresh.program = let
          pkg = pkgs.writeShellApplication {
            name = "refresh";
            runtimeInputs = with pkgs; [ jq nix-eval-jobs ];
            text = "exec \"${./scripts/refresh.sh}\"";
          };
        in "${pkg}/bin/refresh";

        publish.type = "app";
        publish.program = let
          pkg = pkgs.writeShellApplication {
            name = "publish";
            runtimeInputs = with pkgs; [ jq gh ];
            text = "exec \"${./scripts/publish.sh}\"";
          };
        in "${pkg}/bin/publish";

        readme.type = "app";
        readme.program = "${lib.template.v2.mkScript pkgs rec {
          file = ../README.md;
          scope = {
            inherit collections namespaces lib systems;
            inputs = self.outputs.inputs;
            markdowns = import ./markdowns.nix scope;
          };
        }}";

        flake.type = "app";
        flake.program = "${lib.fmway.genNix.mkScript pkgs flake}";
      });

      devShells = forAllSystems (
        system:
        {
          default = nixpkgs.legacyPackages.${system}.mkShell {
            packages = with nixpkgs.legacyPackages.${system}; [
              jq
              nix-eval-jobs
              nix
            ];
          };
        }
      );
    };
}
