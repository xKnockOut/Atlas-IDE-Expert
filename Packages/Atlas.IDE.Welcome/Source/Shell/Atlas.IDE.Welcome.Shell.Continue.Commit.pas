/// <summary>Klick auf einen eingehenden Commit: Dateien des Commits im Fenster „Atlas-Ergebnisse“.</summary>
/// <remarks>
/// Klick auf einen eingehenden Commit im Bereich „Weiterarbeiten“ (#571):
/// listet seine Dateien im Fenster „Atlas-Ergebnisse“ (#400), die eigenen
/// zuerst. Ohne Dateiliste (etwa bei einem Merge) fragt es den Anbieter der
/// Versionsverwaltung im Ordner des Projekts im Hintergrund (TAtlasIdeVcs.Run)
/// und meldet einen Fehler in der Meldungsansicht.</remarks>
unit Atlas.IDE.Welcome.Shell.Continue.Commit;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Welcome.Page.Contract;

type
  TAtlasIdeContinueCommit = record
  public
    /// <summary>Dateien von ACommit im Ergebnisfenster zeigen; ohne Dateiliste beim Anbieter im Ordner von
    /// AProject nachfragen. AAlive: Ist der Bereich noch da, wenn die Antwort kommt (sonst geschieht nichts)?
    /// AMessage: Zeile in die Meldungsansicht, wenn die Abfrage scheitert.</summary>
    class procedure Show(const AProject: string; const ACommit: TAtlasContinueCommit; const AAlive: TFunc<Boolean>;
      const AMessage: TAtlasMessageSink); static;
  end;

implementation

uses
  Atlas.Plugin.Results.Model,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Welcome.Shell.Texts,
  Atlas.ToolsApi.Results.Window,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Welcome.Page.Contract.Work,
  Atlas.IDE.Welcome.Shell.PageAccess;

/// <summary>Einträge für „Atlas-Ergebnisse“: die Dateien des Commits, die eigenen zuerst.</summary>
function CommitEntries(const ACommit: TAtlasContinueCommit; const AFiles: TArray<string>): TArray<TAtlasResultEntry>;
var
  mFileName: string;
  mEntry: TAtlasResultEntry;
begin
  Result := nil;
  for mFileName in TAtlasPageRules.Steps.OwnFirst(ACommit.Files, AFiles) do
  begin
    mEntry := TAtlasResultEntry.Create(mFileName, 0, 0);
    mEntry.Text := TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeContinueCommitFile,
      [ACommit.Commit.ShortHash]);
    Result := Result + [mEntry];
  end;
end;

procedure ShowEntries(const ACommit: TAtlasContinueCommit; const AFiles: TArray<string>);
var
  mCommit: TAtlasContinueCommit;
  mEntries: TArray<TAtlasResultEntry>;
begin
  mCommit := ACommit;
  mEntries := CommitEntries(ACommit, AFiles);
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      TAtlasIdeResultsWindow.ShowEntries(TAtlasWelcomeShellStrings.Fmt(
        TAtlasWelcomeShellTextId.WelcomeContinueCommitTitle,
        [mCommit.Commit.ShortHash, mCommit.Commit.Summary, mCommit.Commit.Author, Length(mEntries)]), mEntries);
    end);
end;

/// <summary>Im Hintergrund: Dateien des Commits AHash beim Anbieter im Ordner ADir.</summary>
function CommitFiles(const ADir, AHash: string; out AFiles: TArray<string>): TAtlasVcsOutcome;
var
  mLocal: IAtlasVcsLocalWork;
  mChanges: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
begin
  AFiles := nil;
  Result := TAtlasVcsOutcome.Failed;
  if not Supports(TAtlasIdeVcs.ForFolder(ADir, cAtlasContinueFetchTimeoutMs), IAtlasVcsLocalWork,
    mLocal) then
  begin
    Exit;
  end;
  Result := mLocal.ChangesIn(AHash, mChanges);
  for mChange in mChanges do
  begin
    AFiles := AFiles + [mChange.Path];
  end;
end;

{ TAtlasIdeContinueCommit }

class procedure TAtlasIdeContinueCommit.Show(const AProject: string; const ACommit: TAtlasContinueCommit;
  const AAlive: TFunc<Boolean>; const AMessage: TAtlasMessageSink);
var
  mCommit: TAtlasContinueCommit;
  mAlive: TFunc<Boolean>;
  mMessage: TAtlasMessageSink;
  mDir: string;
  mFiles: TArray<string>;
  mOutcome: TAtlasVcsOutcome;
begin
  if Length(ACommit.Commit.Files) > 0 then
  begin
    ShowEntries(ACommit, ACommit.Commit.Files);
    Exit;
  end;
  mCommit := ACommit;
  mAlive := AAlive;
  mMessage := AMessage;
  mDir := ExtractFileDir(AProject);
  mFiles := nil;
  mOutcome := TAtlasVcsOutcome.Failed;
  TAtlasIdeVcs.Run(
    procedure
    begin
      mOutcome := CommitFiles(mDir, mCommit.Commit.Hash, mFiles);
    end,
    procedure
    begin
      if not mAlive() then
      begin
        Exit;
      end;
      if mOutcome <> TAtlasVcsOutcome.Ok then
      begin
        mMessage.Say(TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeContinueCommitFailed,
          [mCommit.Commit.ShortHash, AtlasVcsOutcomeName(mOutcome)]));
        Exit;
      end;
      ShowEntries(mCommit, mFiles);
    end);
end;

end.
