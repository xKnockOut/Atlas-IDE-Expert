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
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
{$SCOPEDENUMS ON}
  /// <summary>Was in hooks/prepare-commit-msg liegt.</summary>
  TAtlasCommitHookState = (Missing, Own, Foreign);
{$SCOPEDENUMS OFF}

  TAtlasCommitHook = class
  public
    /// <summary>Zustand des Hooks im Ordner AHooksDir.</summary>
    class function State(const AFiles: IAtlasTrackerFiles; const AHooksDir: string): TAtlasCommitHookState; static;
    /// <summary>Eigenen Hook anlegen (Ordner falls nötig); ein fremder bleibt. True, wenn danach der eigene dort
    /// liegt.</summary>
    class function Install(const AFiles: IAtlasTrackerFiles; const AHooksDir: string; AEnglish: Boolean): Boolean;
      static;
    /// <summary>Eigenen Hook entfernen; einen fremden nie. True, wenn danach kein eigener mehr dort liegt.</summary>
    class function Uninstall(const AFiles: IAtlasTrackerFiles; const AHooksDir: string): Boolean; static;
    /// <summary>Präfix für den Hook schreiben; leer = Datei entfernen. False bei Fehler.</summary>
    class function WritePrefix(const AFiles: IAtlasTrackerFiles; const AGitDir, APrefix: string): Boolean; static;
    /// <summary>Gespeicherter Präfix; '' ohne.</summary>
    class function ReadPrefix(const AFiles: IAtlasTrackerFiles; const AGitDir: string): string; static;
  end;

implementation

uses
  Atlas.VersionControl.GitDir.CommitPrefix;

/// <summary>Höchstens AMax Bytes vom Anfang als UTF-8. Ein BOM bleibt Teil des Texts: Der Hook liest die Datei
/// roh mit cat, ein Präfix mit BOM gilt deshalb als anderer, und das Plugin schreibt die Datei ohne BOM neu.
/// </summary>
function ReadText(const AFiles: IAtlasTrackerFiles; const AFileName: string; AMax: Integer; out AText: string): Boolean;
var
  mBytes: TBytes;
begin
  AText := '';
  Result := AFiles.ReadHead(AFileName, AMax, mBytes);
  if Result then
  begin
    AText := TEncoding.UTF8.GetString(mBytes);
  end;
end;

function WriteText(const AFiles: IAtlasTrackerFiles; const AFileName, AText: string): Boolean;
begin
  Result := AFiles.WriteBytes(AFileName, TAtlasCommitPrefix.Encode(AText));
end;

{ TAtlasCommitHook }

class function TAtlasCommitHook.State(const AFiles: IAtlasTrackerFiles; const AHooksDir: string): TAtlasCommitHookState;
var
  mHook, mContent: string;
begin
  mHook := TAtlasCommitPrefix.HookFile(AHooksDir);
  if (AHooksDir = '') or not AFiles.FileExists(mHook) then
  begin
    Exit(TAtlasCommitHookState.Missing);
  end;
  if ReadText(AFiles, mHook, TAtlasCommitPrefix.cMaxHookBytes, mContent) and TAtlasCommitPrefix.IsOwn(mContent) then
  begin
    Result := TAtlasCommitHookState.Own;
  end
  else
  begin
    Result := TAtlasCommitHookState.Foreign;
  end;
end;

class function TAtlasCommitHook.Install(const AFiles: IAtlasTrackerFiles; const AHooksDir: string;
  AEnglish: Boolean): Boolean;
var
  mHook: string;
begin
  Result := False;
  if AHooksDir = '' then
  begin
    Exit;
  end;
  mHook := TAtlasCommitPrefix.HookFile(AHooksDir);
  case State(AFiles, AHooksDir) of
    TAtlasCommitHookState.Own:
      // Neu schreiben: eine ältere Fassung des Skripts wird so ersetzt.
      Result := WriteText(AFiles, mHook, TAtlasCommitPrefix.Script(AEnglish));
    TAtlasCommitHookState.Missing:
      Result := AFiles.ForceFolder(AHooksDir) and
        WriteText(AFiles, mHook, TAtlasCommitPrefix.Script(AEnglish));
  end;
end;

class function TAtlasCommitHook.Uninstall(const AFiles: IAtlasTrackerFiles; const AHooksDir: string): Boolean;
begin
  case State(AFiles, AHooksDir) of
    TAtlasCommitHookState.Own:
      Result := AFiles.DeleteFile(TAtlasCommitPrefix.HookFile(AHooksDir));
  else
    Result := True;
  end;
end;

class function TAtlasCommitHook.WritePrefix(const AFiles: IAtlasTrackerFiles; const AGitDir, APrefix: string): Boolean;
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
    Exit(AFiles.DeleteFile(mFileName));
  end;
  Result := WriteText(AFiles, mFileName, APrefix);
end;

class function TAtlasCommitHook.ReadPrefix(const AFiles: IAtlasTrackerFiles; const AGitDir: string): string;
var
  mFileName: string;
begin
  Result := '';
  mFileName := TAtlasCommitPrefix.FileOf(AGitDir);
  if (AGitDir = '') or not AFiles.FileExists(mFileName) then
  begin
    Exit;
  end;
  if not ReadText(AFiles, mFileName, TAtlasCommitPrefix.cMaxBytes, Result) then
  begin
    Result := '';
  end;
end;

end.
