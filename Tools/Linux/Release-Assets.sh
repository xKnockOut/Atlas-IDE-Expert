#!/usr/bin/env bash
# Gemeinsame Hilfen der Linux-Skripte für das Vorab-Release "cloud-linux" (#2995). Wird mit `source` eingebunden und
# ist kein eigenes Programm: Build-AtlasServer.sh lädt damit den Server und FPC, Fetch-IndexCache.sh den Index-Cache.
#
# Der Aufrufer setzt vorher REPO (Wurzelordner des Repositorys), RELEASE_TAG, DOWNLOAD (1 = Laden erlaubt) und
# definiert die Funktion log.
#   Umgebung: ATLAS_GITHUB_REPO (owner/repo des Releases, sonst aus origin),
#   ATLAS_ASSET_DIR (Release-Dateien aus diesem Ordner statt von GitHub), GH_TOKEN bzw. GITHUB_TOKEN

# owner/repo für die Release-Dateien: ATLAS_GITHUB_REPO, sonst aus der Adresse von origin.
github_repo() {
  if [ -n "${ATLAS_GITHUB_REPO:-}" ]; then
    echo "$ATLAS_GITHUB_REPO"
    return
  fi
  git -C "$REPO" remote get-url origin 2>/dev/null |
    sed -nE 's#^.*github\.com[:/]+([^/]+/[^/]+)$#\1#p' | sed 's#\.git$##' | head -1
}

# Lädt die Datei $1 des Releases RELEASE_TAG nach $2. In Cloud-Sitzungen meldet der Proxy die Sitzung bei
# GitHub an; in der CI und lokal gilt GH_TOKEN bzw. GITHUB_TOKEN, falls gesetzt.
fetch_asset() {
  local name="$1" target="$2" repo auth=() id
  [ "$DOWNLOAD" -eq 1 ] || return 1
  # ATLAS_ASSET_DIR: Release-Dateien aus einem Ordner statt von GitHub (Test, Rechner ohne Netz).
  if [ -n "${ATLAS_ASSET_DIR:-}" ]; then
    [ -f "$ATLAS_ASSET_DIR/$name" ] && cp "$ATLAS_ASSET_DIR/$name" "$target"
    return
  fi
  command -v curl >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1 || return 1
  repo="$(github_repo)"
  [ -n "$repo" ] || return 1
  if [ -n "${GH_TOKEN:-${GITHUB_TOKEN:-}}" ]; then
    auth=(-H "Authorization: Bearer ${GH_TOKEN:-${GITHUB_TOKEN:-}}")
  fi
  id="$(curl -sSLf "${auth[@]}" -H "Accept: application/vnd.github+json" \
    "https://api.github.com/repos/$repo/releases/tags/$RELEASE_TAG" 2>/dev/null |
    python3 -I -c 'import json, sys
name = sys.argv[1]
for asset in json.load(sys.stdin).get("assets", []):
    if asset.get("name") == name:
        print(asset["id"])
        break' "$name" 2>/dev/null)" || return 1
  [ -n "$id" ] || return 1
  log "Lade $name aus dem Release $RELEASE_TAG von $repo"
  curl -sSLf "${auth[@]}" -H "Accept: application/octet-stream" \
    "https://api.github.com/repos/$repo/releases/assets/$id" -o "$target" 2>/dev/null
}
