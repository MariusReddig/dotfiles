# MHGURecomp writes mhgurecomp.ini/log.txt next to its own executable, so it can't
# run straight out of the read-only Nix store. Each activation re-syncs the patched
# release into a writable directory under ~/.local/share.
#
# The game's own files (exefs/romfs) are copyrighted and never redistributed by this
# module - point `programs.mhgurecomp.gameDataDir` at wherever you keep your own dump.
# If that directory doesn't have exefs/romfs yet and you also set `baseNsp`, `updateNsp`
# and `keysFile`, activation decrypts and extracts them there for you. Updates shipped
# as Nintendo's newer "DeltaFragment" patch format can't be reconstructed by hactool/
# nstool (no offline tool handles it correctly as of writing) - when that happens this
# falls back to the base game's unpatched romfs and tells you to extract a patched one
# via Ryujinx/Eden's GUI ("right-click the title -> Extract Data -> RomFS") and drop it
# at `gameDataDir` instead.
{ moduleWithSystem, ... }:
{
  flake.homeModules.mhgurecomp = moduleWithSystem (
    { self', ... }:
    { config, lib, pkgs, ... }:
    let
      inherit (lib) mkEnableOption mkOption mkIf types;
      cfg = config.programs.mhgurecomp;

      installDir = "${config.home.homeDirectory}/.local/share/mhgurecomp";

      mhgurecomp = pkgs.writeShellScriptBin "mhgurecomp" ''
        cd "${installDir}/app" && exec ./mhgurecomp "$@"
      '';

      extractDump = pkgs.writeShellScript "mhgurecomp-extract-dump" ''
        set -u
        BASE_NSP=${lib.escapeShellArg cfg.baseNsp}
        UPDATE_NSP=${lib.escapeShellArg cfg.updateNsp}
        KEYS=${lib.escapeShellArg cfg.keysFile}
        OUT=${lib.escapeShellArg cfg.gameDataDir}

        if [ ! -f "$BASE_NSP" ] || [ ! -f "$UPDATE_NSP" ] || [ ! -f "$KEYS" ]; then
          echo "mhgurecomp: baseNsp/updateNsp/keysFile not all reachable (drive unplugged?) - skipping dump extraction" >&2
          exit 0
        fi

        WORK="$(mktemp -d)"
        trap 'rm -rf "$WORK"' EXIT
        mkdir -p "$WORK/base" "$WORK/update"

        programIdFromCnmt() {
          ${pkgs.gnused}/bin/sed -n '/<Type>Program<\/Type>/{n;s/.*<Id>\(.*\)<\/Id>.*/\1/p}' "$1"
        }

        ${pkgs.hactool}/bin/hactool -t pfs0 -x --outdir="$WORK/base" --keyset="$KEYS" "$BASE_NSP" >/dev/null
        ${pkgs.hactool}/bin/hactool -t pfs0 -x --outdir="$WORK/update" --keyset="$KEYS" "$UPDATE_NSP" >/dev/null

        base_cnmt=$(find "$WORK/base" -maxdepth 1 -name '*.cnmt.xml' | head -1)
        update_cnmt=$(find "$WORK/update" -maxdepth 1 -name '*.cnmt.xml' | head -1)
        base_nca="$WORK/base/$(programIdFromCnmt "$base_cnmt").nca"
        update_nca="$WORK/update/$(programIdFromCnmt "$update_cnmt").nca"
        base_tik=$(find "$WORK/base" -maxdepth 1 -name '*.tik' | head -1)
        base_cert=$(find "$WORK/base" -maxdepth 1 -name '*.cert' | head -1)
        update_tik=$(find "$WORK/update" -maxdepth 1 -name '*.tik' | head -1)
        update_cert=$(find "$WORK/update" -maxdepth 1 -name '*.cert' | head -1)

        if [ ! -f "$base_nca" ] || [ ! -f "$update_nca" ]; then
          echo "mhgurecomp: couldn't identify the Program content in $BASE_NSP / $UPDATE_NSP - skipping dump extraction" >&2
          exit 0
        fi

        base_key=$(
          ${pkgs.nstool}/bin/nstool -t nca --showkeys --tik "$base_tik" --cert "$base_cert" -k "$KEYS" "$base_nca" 2>/dev/null \
            | ${pkgs.gnugrep}/bin/grep -A1 'NCA Content Key' | ${pkgs.gnugrep}/bin/grep 'AES-CTR Key' | ${pkgs.gawk}/bin/awk '{print $NF}'
        )
        ${pkgs.hactool}/bin/hactool -t nca --keyset="$KEYS" --titlekey="$base_key" --plaintext="$WORK/base_plain.nca" "$base_nca" >/dev/null

        mkdir -p "$OUT"
        rm -rf "$OUT/exefs" "$OUT/romfs"
        ${pkgs.nstool}/bin/nstool -t nca --basenca "$WORK/base_plain.nca" --tik "$update_tik" --cert "$update_cert" -k "$KEYS" \
          -x /0 "$OUT/exefs" -x /1 "$OUT/romfs" "$update_nca" >/dev/null 2>&1 || true

        if [ ! -d "$OUT/romfs" ] || [ -z "$(ls -A "$OUT/romfs" 2>/dev/null)" ]; then
          echo "mhgurecomp: couldn't auto-apply the update's romfs patch (likely a fragment-based update - no offline tool handles those yet)." >&2
          echo "mhgurecomp: falling back to the base game's unpatched romfs. For the real 1.4.0 romfs, extract it via Ryujinx/Eden's GUI" >&2
          echo "mhgurecomp: (right-click the title -> Extract Data -> RomFS) and point programs.mhgurecomp.gameDataDir at that output." >&2
          ${pkgs.nstool}/bin/nstool -t nca -x /1 "$OUT/romfs" --tik "$base_tik" --cert "$base_cert" -k "$KEYS" "$base_nca"
        fi

        if [ ! -d "$OUT/exefs" ] || [ -z "$(ls -A "$OUT/exefs" 2>/dev/null)" ]; then
          echo "mhgurecomp: exefs extraction failed - check the log above" >&2
        fi
      '';
    in
    {
      options.programs.mhgurecomp = {
        enable = mkEnableOption "MHGU Recomp, a native PC port of Monster Hunter Generations Ultimate";

        gameDataDir = mkOption {
          type = types.str;
          default = "${config.xdg.dataHome}/mhgurecomp/gamedata";
          description = ''
            Where the decrypted `exefs`/`romfs` for your own MHGU dump live.
            If it already contains them (e.g. extracted via Ryujinx/Eden), they're used
            as-is. Otherwise, set `baseNsp`/`updateNsp`/`keysFile` to have them extracted
            here automatically.
          '';
        };

        baseNsp = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "Path to your base-game MHGU .nsp dump.";
        };

        updateNsp = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "Path to the 1.4.0 update/patch .nsp for MHGU.";
        };

        keysFile = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = ''
            Path to your Switch `prod.keys` (e.g. from Ryujinx/Eden/yuzu's keys folder).
            Only used to decrypt your own dump into `gameDataDir`; never bundled or shared.
          '';
        };

        saveDir = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = ''
            A directory containing a `system`/`system_backup` save pair (as exported from
            Ryujinx/Eden) to seed MHGURecomp's save with on first run. Files that already
            exist in the save are never overwritten.
          '';
        };
      };

      config = mkIf cfg.enable {
        home.packages = [ mhgurecomp ];

        xdg.desktopEntries.mhgurecomp = {
          name = "MHGU Recomp";
          genericName = "Monster Hunter Generations Ultimate";
          exec = "mhgurecomp";
          icon = "applications-games";
          terminal = false;
          categories = [ "Game" ];
        };

        home.activation.installMhgurecomp = config.lib.dag.entryAfter [ "writeBoundary" ] ''
          $DRY_RUN_CMD mkdir -p "${installDir}/app"
          $DRY_RUN_CMD ${pkgs.rsync}/bin/rsync -a --chmod=u+w \
            "${self'.packages.mhgurecomp}/share/mhgurecomp/" "${installDir}/app/"
          $DRY_RUN_CMD mkdir -p "${installDir}/app/data"

          ${lib.optionalString (cfg.baseNsp != null && cfg.updateNsp != null && cfg.keysFile != null) ''
            if [ ! -d "${cfg.gameDataDir}/exefs" ] || [ ! -d "${cfg.gameDataDir}/romfs" ]; then
              $DRY_RUN_CMD ${extractDump}
            fi
          ''}

          if [ -d "${cfg.gameDataDir}/exefs" ] && [ -d "${cfg.gameDataDir}/romfs" ]; then
            $DRY_RUN_CMD ln -sfn "${cfg.gameDataDir}/exefs" "${installDir}/app/data/exefs"
            $DRY_RUN_CMD ln -sfn "${cfg.gameDataDir}/romfs" "${installDir}/app/data/romfs"
          else
            echo "mhgurecomp: ${cfg.gameDataDir} has no exefs/romfs yet (drive unplugged, or set baseNsp/updateNsp/keysFile) - skipping game data symlinks" >&2
          fi

          ${lib.optionalString (cfg.saveDir != null) ''
            SAVE_0="${config.home.homeDirectory}/.local/share/MHGURecomp/save/save_0"
            $DRY_RUN_CMD mkdir -p "$SAVE_0"
            for f in system system_backup; do
              if [ -f ${lib.escapeShellArg cfg.saveDir}/"$f" ] && [ ! -f "$SAVE_0/$f" ]; then
                $DRY_RUN_CMD cp ${lib.escapeShellArg cfg.saveDir}/"$f" "$SAVE_0/$f"
              fi
            done
          ''}
        '';
      };
    }
  );
}
