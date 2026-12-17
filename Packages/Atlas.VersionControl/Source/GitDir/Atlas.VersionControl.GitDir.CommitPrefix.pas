/// <summary>Format des Commit-Präfixes für den Git-Hook prepare-commit-msg, ohne VCL, Open Tools API und
/// Plattenzugriff.</summary>
/// <remarks>
/// Format des Commit-Präfixes für den Git-Hook prepare-commit-msg (#765, #3092), ohne VCL, Open Tools API und
/// Plattenzugriff. Das Plugin (Modul Tracker, Atlas.IDE.Tracker.Issues.CommitHook) legt den Hook an und schreibt den
/// Präfix, der Server liest ihn für prepare_commit (Mcp.Tools.Changes):
/// - Den Präfix des aktiven Issues enthält &lt;gitdir&gt;/atlas-commit-prefix (UTF-8 ohne BOM, ohne Zeilenende); ohne
///   aktives Issue fehlt die Datei, und der Hook tut nichts. Bei Worktrees ist &lt;gitdir&gt; der eigene Ordner des
///   Worktrees.
/// - Den eigenen Hook &lt;hooks&gt;/prepare-commit-msg erkennt Atlas an der Marke in der zweiten Zeile; ein fremder
/// wird
///   nie überschrieben.
/// - Der Hook lässt Merge-, Squash- und Amend-Nachrichten (Quelle "merge", "squash", "commit") unverändert, ebenso
///   Nachrichten, die schon mit dem Präfix beginnen.
/// Grenze: Beginnt der Präfix mit dem Kommentarzeichen von Git („#753 “) und wird die Nachricht im Editor
/// geschrieben, entfernt Git die Zeile als Kommentar; mit „git commit -m“ und in der VCS der IDE bleibt sie. Für
/// GitHub ist deshalb ein Muster wie "{kennung}: " oder "[{kennung}] " sicherer.</remarks>
unit Atlas.VersionControl.GitDir.CommitPrefix;

interface

uses
  System.SysUtils;

type
  TAtlasCommitPrefix = class
  public const
    cHookName = 'prepare-commit-msg';
    cFileName = 'atlas-commit-prefix';
    /// <summary>Zweite Zeile des eigenen Hooks.</summary>
    cMarker = '# atlas-commit-prefix (#765)';
    /// <summary>So viel wird vom Hook gelesen; die Marke steht in den ersten Zeilen.</summary>
    cMaxHookBytes = 4096;
    /// <summary>So lang ist die Datei des Präfixes höchstens; eine längere gilt als fehlend.</summary>
    cMaxBytes = 1024;
  public
    /// <summary>Inhalt des Hooks, Zeilenende LF (sh von Git für Windows); die Kommentarzeilen in der Sprache der
    /// Oberfläche (AEnglish, #1458).</summary>
    class function Script(AEnglish: Boolean): string; static;
    /// <summary>Eigener Hook: die Marke steht in den ersten Zeilen.</summary>
    class function IsOwn(const AContent: string): Boolean; static;
    /// <summary>Datei des Hooks im Ordner AHooksDir.</summary>
    class function HookFile(const AHooksDir: string): string; static;
    /// <summary>Datei des Präfixes im Ordner AGitDir.</summary>
    class function FileOf(const AGitDir: string): string; static;
    /// <summary>Bytes der Datei des Präfixes bzw. des Hooks: UTF-8 ohne BOM, weil sh und cat von Git die Bytes
    /// unverändert lesen.</summary>
    class function Encode(const AText: string): TBytes; static;
  end;

implementation

uses
  Atlas.VersionControl.GitDir.Files;

const
  cLf = #10;
  /// <summary>So weit vorn sucht IsOwn die Marke.</summary>
  cMarkerSearchLength = 200;
  /// <summary>Kommentar des Hooks je Sprache (False deutsch, True englisch).</summary>
  cHookComment: array[Boolean, 0..1] of string = (
    ('# Von Atlas angelegt: setzt den Präfix des aktiven Issues an den Anfang der Commit-Nachricht.', // german-ok
     '# Ohne aktives Issue tut der Hook nichts. Entfernen: diese Datei löschen.'), // german-ok
    ('# Created by Atlas: puts the prefix of the active issue at the start of the commit message.',
     '# Without an active issue the hook does nothing. To remove it, delete this file.'));

{ TAtlasCommitPrefix }

class function TAtlasCommitPrefix.Script(AEnglish: Boolean): string;
const
  /// <summary>Befehle des Hooks nach Kennzeile und Kommentar.</summary>
  cBody: array[0..10] of string = (
    'case "$2" in merge|squash|commit) exit 0 ;; esac',
    'dir=$(git rev-parse --git-dir 2>/dev/null) || exit 0',
    'file="$dir/' + cFileName + '"',
    '[ -f "$file" ] || exit 0',
    'prefix=$(cat "$file")',
    '[ -n "$prefix" ] || exit 0',
    'bare=$(printf ''%s'' "$prefix" | sed ''s/[[:space:]]*$//'')',
    'first=$(head -n 1 "$1")',
    'case "$first" in "$bare"*) exit 0 ;; esac',
    '{ printf ''%s'' "$prefix"; cat "$1"; } > "$1.atlas" && mv "$1.atlas" "$1"',
    'exit 0');
begin
  Result := '#!/bin/sh' + cLf + cMarker + cLf + cHookComment[AEnglish, 0] + cLf + cHookComment[AEnglish, 1] + cLf +
    string.Join(cLf, cBody) + cLf;
end;

class function TAtlasCommitPrefix.IsOwn(const AContent: string): Boolean;
begin
  Result := Pos(cMarker, Copy(AContent, 1, cMarkerSearchLength)) > 0;
end;

class function TAtlasCommitPrefix.HookFile(const AHooksDir: string): string;
begin
  Result := TAtlasGitDirFiles.FileOf(AHooksDir, cHookName);
end;

class function TAtlasCommitPrefix.FileOf(const AGitDir: string): string;
begin
  Result := TAtlasGitDirFiles.FileOf(AGitDir, cFileName);
end;

class function TAtlasCommitPrefix.Encode(const AText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(AText);
end;

end.
