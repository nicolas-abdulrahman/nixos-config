{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  nodejs_24,
  python3,
}:

buildNpmPackage (finalAttrs: {
  pname = "chartdb";
  version = "1.20.1"; # https://github.com/chartdb/chartdb/releases

  src = fetchFromGitHub {
    owner = "chartdb";
    repo = "chartdb";
    rev = "v${finalAttrs.version}";
    hash = "sha256-eC/pwuNwYzpt45W0tJAZSvltp6e5cOZ85iVuypa0UlM=";
  };

  nodejs = nodejs_24; # https://github.com/chartdb/chartdb/blob/fb19a7ac2f8e5270c1c1dfdc0e32e5004327bc68/package.json#L88

  npmDepsHash = "sha256-uh8cp+BVcSwUQOht88KQ631OXV7gPKPhQmZRCgqgVOM=";

  NODE_OPTIONS = "--max-old-space-size=4096"; # Increase heap size to prevent OOM during the Vite build/minification phase

  VITE_HIDE_CHARTDB_CLOUD = "true"; # See https://github.com/search?type=code&q=repo:chartdb/chartdb+HIDE_CHARTDB_CLOUD

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/chartdb $out/bin
    cp -r dist/* $out/share/chartdb

    cat <<EOF > $out/bin/chartdb
#!/usr/bin/env bash
PORT="\''${PORT:-8080}"
echo "Serving ChartDB at http://localhost:\$PORT"
if command -v xdg-open >/dev/null 2>&1; then
  (sleep 1 && xdg-open "http://localhost:\$PORT" >/dev/null 2>&1) &
fi
exec ${python3}/bin/python3 -m http.server "\$PORT" --directory "$out/share/chartdb"
EOF
    chmod +x $out/bin/chartdb
    runHook postInstall
  '';

  meta = {
    description = "Open-source database diagrams editor";
    longDescription = "Database diagrams editor that allows you to visualize and design your DB with a single query";
    homepage = "https://chartdb.io/";
    license = lib.licenses.agpl3Only;
    maintainers = with lib.maintainers; [
      malix
    ];
    platforms = lib.platforms.all;
  };
})
