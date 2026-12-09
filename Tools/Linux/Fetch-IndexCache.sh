#!/usr/bin/env bash
# Index-Cache von main für frische Cloud-Umgebungen (#2995), nach Build-AtlasServer.sh aufzurufen.
#
# Aufruf: Tools/Linux/Fetch-IndexCache.sh [--cache-dir <Ordner>] [--force]
#         Tools/Linux/Fetch-IndexCache.sh --pack <Cache-Ordner> <Zielordner> [--root <Ordner>]
#         Tools/Linux/Fetch-IndexCache.sh --format-version
#
# Ein frischer Checkout baut den Symbolindex des Repositorys von vorn auf (etwa 90 s je Plugin-Package). Der Workflow
# linux-server.yml legt bei jedem Push auf main den fertigen Index als Datei des Vorab-Releases "cloud-linux" ab
# (AtlasIndex-f<Format>-x86_64-linux.tar.xz); dieses Skript lädt ihn in den Cache-Ordner des Servers. Danach liest
# AtlasServer nur die Units neu, deren Inhalt sich gegenüber main geändert hat (Zeitstempel oder Hash).
# Geteilt wird nur der Ausgangsstand: Jede Umgebung arbeitet danach mit ihrer eigenen Kopie.
#
#   (ohne Option)       lädt den Index-Cache zur Formatversion des Quelltexts (Atlas.Common.Index.Cache) nach
#                       <Cache-Ordner>/Index; vorhandene Caches bleiben, außer mit --force
#   --cache-dir <Ordner>  Cache-Ordner des Servers (Standard: ATLAS_INDEX_CACHE, sonst
#                       ${XDG_CACHE_HOME:-~/.cache}/Atlas, wie AtlasServer ohne --index-cache)
#   --force             überschreibt vorhandene Caches
#   --pack <Cache-Ordner> <Zielordner>  packt den Cache-Ordner als AtlasIndex-f<Format>-x86_64-linux.tar.xz für das
#                       Release (CI, Job bauen); --root nennt den Ordner, unter dem der Index gebaut wurde
#                       (Standard: Wurzelordner dieses Repositorys)
#   --format-version    gibt die Formatversion des Index-Caches aus (für Schlüssel von Zwischenspeichern)
#   --help              diese Hilfe
#
#   Umgebung: ATLAS_INDEX_CACHE, ATLAS_GITHUB_REPO (owner/repo des Releases, sonst aus origin), ATLAS_ASSET_DIR
#   (Release-Dateien aus diesem Ordner statt von GitHub), GH_TOKEN bzw. GITHUB_TOKEN
#
# Der Index nennt Dateien mit absolutem Pfad, auch im Schlüssel des Projekt-Caches (TIndexProjectFiles.Signature).
# Er gilt deshalb nur unter dem Ordner, unter dem er gebaut wurde: Das Paket enthält path.txt, der Workflow baut ihn
# unter dem Ordner der Cloud-Umgebungen (ATLAS_CLOUD_ROOT, ein Verweis auf den Checkout). Liegt dieser Checkout woanders,
# lässt das Skript den Cache aus und sagt es; der Server baut dann wie bisher selbst auf.
#
# Nie ein Fehler für den Aufrufer: Ohne Netz, ohne Datei im Release, bei anderer Formatversion, fremdem Pfad oder
# beschädigtem Paket endet das Skript mit Exit-Code 0 und lässt alles beim Alten. Diagnose nur auf stderr.

set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CACHE_SOURCE="$REPO/Packages/Atlas.Common/Source/Index/Atlas.Common.Index.Cache.pas"
CACHE_DIR="${ATLAS_INDEX_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/Atlas}"
RELEASE_TAG=cloud-linux
DOWNLOAD=1
FORCE=0
PACK_FROM=""
PACK_DIR=""
PACK_ROOT="$REPO"

log() { echo "[Fetch-IndexCache] $*" >&2; }

# Hilfen für das Release "cloud-linux": github_repo, fetch_asset.
# shellcheck source=Release-Assets.sh
source "$(dirname "${BASH_SOURCE[0]}")/Release-Assets.sh"

# Formatversion aus der Quelltext-Konstante TIndexCache.cFormatVersion.
format_version() {
  tr -d '\r' <"$CACHE_SOURCE" 2>/dev/null |
    sed -nE 's/^[[:space:]]*const cFormatVersion = ([0-9]+);.*$/\1/p' | head -1
}

usage() {
  sed -n '2,/^$/p' "${BASH_SOURCE[0]}" | sed -E 's/^# ?//'
}

# Packt <Cache-Ordner>/Index (ohne Sperrdateien) samt path.txt, format.txt und commit.txt nach
# $PACK_DIR/AtlasIndex-f<Format>-x86_64-linux.tar.xz.
pack() {
  local format work target
  format="$(format_version)"
  [ -n "$format" ] || { echo "Formatversion nicht gefunden: $CACHE_SOURCE" >&2; return 2; }
  [ -d "$PACK_FROM/Index" ] || { echo "Kein Index-Cache unter $PACK_FROM" >&2; return 2; }
  work="$(mktemp -d)"
  mkdir -p "$work/paket"
  cp -a "$PACK_FROM/Index" "$work/paket/Index"
  find "$work/paket/Index" -name '*.lock' -delete
  find "$work/paket/Index" -name '*.prozesse' -type d -prune -exec rm -rf {} +
  printf '%s\n' "$PACK_ROOT" >"$work/paket/path.txt"
  printf '%s\n' "$format" >"$work/paket/format.txt"
  git -C "$REPO" rev-parse HEAD >"$work/paket/commit.txt" 2>/dev/null || echo unbekannt >"$work/paket/commit.txt"
  mkdir -p "$PACK_DIR"
  target="$PACK_DIR/AtlasIndex-f$format-x86_64-linux.tar.xz"
  tar cJf "$target" -C "$work/paket" .
  local rc=$?
  rm -rf "$work"
  [ "$rc" -eq 0 ] && log "Paket $target (Format $format, Wurzel $PACK_ROOT)"
  return "$rc"
}

# Übernimmt die Cache-Ordner (Ordner mit index-*.atlasidx) des entpackten Index aus $1 nach $CACHE_DIR/Index und
# gibt ihre Zahl aus. Vorhandene Ordner bleiben (außer mit --force). Die Marke der letzten Benutzung wird erneuert,
# damit das Aufräumen (index.cacheMaxAgeDays) den frisch geladenen Cache nicht sofort wieder löscht.
install_index() {
  local source="$1" target="$CACHE_DIR/Index" folder name count=0
  mkdir -p "$target" || return 1
  while IFS= read -r folder; do
    name="${folder#"$source/Index/"}"
    if [ -e "$target/$name" ] && [ "$FORCE" -eq 0 ]; then
      continue
    fi
    mkdir -p "$(dirname "$target/$name")" || return 1
    rm -rf "${target:?}/$name"
    cp -a "$folder" "$target/$name" || return 1
    touch "$target/$name/benutzt.stamp"
    count=$((count + 1))
  done < <(find "$source/Index" -name 'index-*.atlasidx' -printf '%h\n' | sort -u)
  echo "$count"
}

fetch() {
  local format asset work reported root count commit size
  format="$(format_version)"
  if [ -z "$format" ]; then
    log "Formatversion des Index-Caches nicht gefunden; nichts geladen"
    return 0
  fi
  asset="AtlasIndex-f$format-x86_64-linux.tar.xz"
  work="$(mktemp -d)"
  if ! fetch_asset "$asset" "$work/index.tar.xz"; then
    log "Kein Index-Cache $asset verfügbar; der Server baut den Index selbst auf"
    rm -rf "$work"
    return 0
  fi
  mkdir -p "$work/paket"
  if ! tar xJf "$work/index.tar.xz" -C "$work/paket" 2>/dev/null || [ ! -d "$work/paket/Index" ]; then
    log "Index-Cache beschädigt; der Server baut den Index selbst auf"
    rm -rf "$work"
    return 0
  fi
  reported="$(tr -d '\r' <"$work/paket/format.txt" 2>/dev/null)"
  if [ "$reported" != "$format" ]; then
    log "Index-Cache hat Format ${reported:-?} statt $format; nicht übernommen"
    rm -rf "$work"
    return 0
  fi
  root="$(tr -d '\r' <"$work/paket/path.txt" 2>/dev/null)"
  if [ "$root" != "$REPO" ]; then
    log "Index-Cache gilt für den Ordner ${root:-?}, dieser Checkout liegt unter $REPO; nicht übernommen"
    rm -rf "$work"
    return 0
  fi
  if ! count="$(install_index "$work/paket")"; then
    log "Index-Cache lässt sich nicht nach $CACHE_DIR ablegen; der Server baut den Index selbst auf"
    rm -rf "$work"
    return 0
  fi
  commit="$(tr -d '\r' <"$work/paket/commit.txt" 2>/dev/null | cut -c1-9)"
  size="$(du -sh "$work/paket/Index" | cut -f1)"
  if [ "$count" -eq 0 ]; then
    log "Index-Cache von main $commit: alle Caches unter $CACHE_DIR/Index schon vorhanden (--force überschreibt)"
  else
    log "Index-Cache von main $commit (Format $format, $size) geladen: $count Caches nach $CACHE_DIR/Index"
  fi
  rm -rf "$work"
  return 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --cache-dir) CACHE_DIR="${2:?--cache-dir braucht einen Ordner}"; shift 2 ;;
    --force) FORCE=1; shift ;;
    --pack)
      PACK_FROM="${2:?--pack braucht Cache-Ordner und Zielordner}"
      PACK_DIR="${3:?--pack braucht Cache-Ordner und Zielordner}"
      shift 3 ;;
    --root) PACK_ROOT="${2:?--root braucht einen Ordner}"; shift 2 ;;
    --format-version) format_version; exit 0 ;;
    --help | -h) usage; exit 0 ;;
    *) echo "Unbekannte Option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [ -n "$PACK_FROM" ]; then
  pack
  exit $?
fi

fetch
exit 0
