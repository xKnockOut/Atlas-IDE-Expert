/// <summary>Commit-Präfix des aktiven Issues über den Git-Hook prepare-commit-msg, ohne VCL.</summary>
/// <remarks>
/// Commit-Präfix des aktiven Issues über den Git-Hook prepare-commit-msg
/// (#765), ohne VCL und Open Tools API. Nur nach Zustimmung im Projekt legt
/// Atlas den Hook an (ein fremder wird nie überschrieben, Atlas fragt dann
/// nicht wieder) und schreibt den Präfix nach &lt;gitdir&gt;/atlas-commit-prefix.
/// Format von Hook und Präfix-Datei liegen in
/// Atlas.VersionControl.GitDir.CommitPrefix, weil der Server den Präfix für
/// prepare_commit liest; hier nur der Plattenzugriff über den Dateizugriff des
/// Moduls (TAtlasTrackerFiles), der nach dem Abmelden nichts mehr erreicht.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CommitHook;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Was in hooks/prepare-commit-msg liegt.</summary>
  TAtlasCommitHookState = (Missing, Own, Foreign);
{$SCOPEDENUMS OFF}

  TAtlasCommitHook = class
  public
    /// <summary>Zustand des Hooks im Ordner AHooksDir.</summary>
    class function State(const AHooksDir: string): TAtlasCommitHookState; static;
    /// <summary>Eigenen Hook anlegen (Ordner falls nötig); ein fremder bleibt. True, wenn danach der eigene dort
    /// liegt.</summary>
    class function Install(const AHooksDir: string; AEnglish: Boolean): Boolean; static;
    /// <summary>Eigenen Hook entfernen; einen fremden nie. True, wenn danach kein eigener mehr dort liegt.</summary>
    class function Uninstall(const AHooksDir: string): Boolean; static;
    /// <summary>Präfix für den Hook schreiben; leer = Datei entfernen. False bei Fehler.</summary>
    class function WritePrefix(const AGitDir, APrefix: string): Boolean; static;
    /// <summary>Gespeicherter Präfix; '' ohne.</summary>
    class function ReadPrefix(const AGitDir: string): string; static;
  end;

implementation

uses
  Atlas.VersionControl.GitDir.CommitPrefix,
  Atlas.IDE.Tracker.Issues.Internals.Files;

/// <summary>Höchstens AMax Bytes vom Anfang als UTF-8. Ein BOM bleibt Teil des Texts: Der Hook liest die Datei
/// roh mit cat, ein Präfix mit BOM gilt deshalb als anderer, und das Plugin schreibt die Datei ohne BOM neu.
/// </summary>
function ReadText(const AFileName: string; AMax: Integer; out AText: string): Boolean;
var
  mBytes: TBytes;
begin
  AText := '';
  Result := TAtlasTrackerFiles.Files.ReadHead(AFileName, AMax, mBytes);
  if Result then
  begin
    AText := TEncoding.UTF8.GetString(mBytes);
  end;
end;

function WriteText(const AFileName, AText: string): Boolean;
begin
  Result := TAtlasTrackerFiles.Files.WriteBytes(AFileName, TAtlasCommitPrefix.Encode(AText));
end;

{ TAtlasCommitHook }

class function TAtlasCommitHook.State(const AHooksDir: string): TAtlasCommitHookState;
var
  mHook, mContent: string;
begin
  mHook := TAtlasCommitPrefix.HookFile(AHooksDir);
  if (AHooksDir = '') or not TAtlasTrackerFiles.Files.FileExists(mHook) then
  begin
    Exit(TAtlasCommitHookState.Missing);
  end;
  if ReadText(mHook, TAtlasCommitPrefix.cMaxHookBytes, mContent) and TAtlasCommitPrefix.IsOwn(mContent) then
  begin
    Result := TAtlasCommitHookState.Own;
  end
  else
  begin
    Result := TAtlasCommitHookState.Foreign;
  end;
end;

class function TAtlasCommitHook.Install(const AHooksDir: string; AEnglish: Boolean): Boolean;
var
  mHook: string;
begin
  Result := False;
  if AHooksDir = '' then
  begin
    Exit;
  end;
  mHook := TAtlasCommitPrefix.HookFile(AHooksDir);
  case State(AHooksDir) of
    TAtlasCommitHookState.Own:
      // Neu schreiben: eine ältere Fassung des Skripts wird so ersetzt.
      Result := WriteText(mHook, TAtlasCommitPrefix.Script(AEnglish));
    TAtlasCommitHookState.Missing:
      Result := TAtlasTrackerFiles.Files.ForceFolder(AHooksDir) and
        WriteText(mHook, TAtlasCommitPrefix.Script(AEnglish));
  end;
end;

class function TAtlasCommitHook.Uninstall(const AHooksDir: string): Boolean;
begin
  case State(AHooksDir) of
    TAtlasCommitHookState.Own:
      Result := TAtlasTrackerFiles.Files.DeleteFile(TAtlasCommitPrefix.HookFile(AHooksDir));
  else
    Result := True;
  end;
end;

class function TAtlasCommitHook.WritePrefix(const AGitDir, APrefix: string): Boolean;
var
  mFileName: string;
begin
  Result := False;
  if AGitDir = '' then
  begin
    Exit;
  end;
  mFileName := TAtlasCommitPrefix.FileOf(AGitDir);
  if APrefix = '' then
  begin
    Exit(TAtlasTrackerFiles.Files.DeleteFile(mFileName));
  end;
  Result := WriteText(mFileName, APrefix);
end;

class function TAtlasCommitHook.ReadPrefix(const AGitDir: string): string;
var
  mFileName: string;
begin
  Result := '';
  mFileName := TAtlasCommitPrefix.FileOf(AGitDir);
  if (AGitDir = '') or not TAtlasTrackerFiles.Files.FileExists(mFileName) then
  begin
    Exit;
  end;
  if not ReadText(mFileName, TAtlasCommitPrefix.cMaxBytes, Result) then
  begin
    Result := '';
  end;
end;

end.
