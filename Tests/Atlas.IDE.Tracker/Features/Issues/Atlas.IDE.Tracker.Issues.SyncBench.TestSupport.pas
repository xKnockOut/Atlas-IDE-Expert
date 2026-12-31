/// <summary>Prüfbank für das Nachführen im Tracker ohne Dialoge: TAtlasIdeTrackerSync gegen TScriptedTracker, dazu eine
/// Versionsverwaltung mit einem Commit.</summary>
unit Atlas.IDE.Tracker.Issues.SyncBench.TestSupport;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.ScriptedTracker.TestSupport,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Null;

type
  /// <summary>Arbeitskopie mit einem Commit zu ATL-7 gegenüber main.</summary>
  TOneCommitVcs = class(TAtlasNullVersionControl, IAtlasVersionControl, IAtlasVcsLocalWork)
  public
    /// <inheritdoc/>
    function Branches(out ABranches: TArray<TAtlasVcsBranch>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Stashes(out AStashes: TArray<TAtlasVcsStash>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Remotes(out ANames: TArray<string>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Outgoing(const ABranch, AUpstream: string; AMax: Integer;
      out ACommits: TArray<TAtlasVcsCommit>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function ChangesIn(const ARevision: string; out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <inheritdoc/>
    function Push(const ABranch, ARemote, ARemoteRef: string; ASetUpstream: Boolean): TAtlasVcsOutcome;
  end;

  /// <summary>Dienst, der sofort antwortet und immer TOneCommitVcs liefert.</summary>
  TOneCommitService = class(TAtlasNullVcsService, IAtlasVcsService)
  public
    /// <inheritdoc/>
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
    /// <inheritdoc/>
    function Run(const AWork, ADone: TProc): Boolean;
  end;

  /// <summary>Gemeinsamer Aufbau: YouTrack mit Token, issues.syncState an, Texte auf Deutsch.</summary>
  TTrackerSyncBench = class
  protected const
    /// <summary>Kennung des Issues der Tests.</summary>
    cKey = 'ATL-7';
    /// <summary>„In Arbeit“ in den Tests.</summary>
    cInProgress = 'In Progress';
  protected
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Einstellungen vor dem Test.</summary>
    FSource: TAtlasSettingsSource;
    /// <summary>Tracker mit festen Antworten; lebt mit FProvider.</summary>
    FTracker: TScriptedTracker;
    /// <summary>Anbieter der Tests.</summary>
    FProvider: IAtlasTrackerProvider;
    /// <summary>Anmeldung am Tracker; nil = kein Token.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Prüfling bzw. sein Schreibweg.</summary>
    FSync: TAtlasIdeTrackerSync;
    /// <summary>Meldungen, je mit „|“ abgeschlossen.</summary>
    FSaid: string;
    /// <summary>Rückrufe bisher.</summary>
    FAnswers: Integer;
    /// <summary>Ergebnis des letzten Rückrufs.</summary>
    FResult: TAtlasTrackerWriteResult;
    /// <summary>Einstellungen der Tests: „Beginnen“ setzt AState ('' = nicht) und weist zu.</summary>
    class function Values(const AState: string): TAtlasPluginSettings; static;
    /// <summary>Rückruf, der das Ergebnis merkt.</summary>
    function Done: TAtlasTrackerSendDone;
    /// <summary>Wartet auf den ACount-ten Rückruf.</summary>
    procedure Await(ACount: Integer);
    /// <summary>Nachführung mit Token anlegen.</summary>
    procedure Open;
    /// <summary>Anhalten, Einstellungen und Sprache zurück.</summary>
    procedure Close;
  end;

implementation

uses
  System.Classes,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.Wait,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

{ TOneCommitVcs }

function TOneCommitVcs.Branches(out ABranches: TArray<TAtlasVcsBranch>): TAtlasVcsOutcome;
begin
  ABranches := nil;
  Result := TAtlasVcsOutcome.Ok;
end;

function TOneCommitVcs.Stashes(out AStashes: TArray<TAtlasVcsStash>): TAtlasVcsOutcome;
begin
  AStashes := nil;
  Result := TAtlasVcsOutcome.Ok;
end;

function TOneCommitVcs.Remotes(out ANames: TArray<string>): TAtlasVcsOutcome;
begin
  ANames := nil;
  Result := TAtlasVcsOutcome.Ok;
end;

function TOneCommitVcs.Outgoing(const ABranch, AUpstream: string; AMax: Integer;
  out ACommits: TArray<TAtlasVcsCommit>): TAtlasVcsOutcome;
begin
  SetLength(ACommits, 1);
  ACommits[0] := Default(TAtlasVcsCommit);
  ACommits[0].Hash := '0123456789';
  ACommits[0].Summary := 'ATL-7: Parser';
  Result := TAtlasVcsOutcome.Ok;
end;

function TOneCommitVcs.ChangesIn(const ARevision: string; out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
begin
  AChanges := nil;
  Result := TAtlasVcsOutcome.Ok;
end;

function TOneCommitVcs.Push(const ABranch, ARemote, ARemoteRef: string; ASetUpstream: Boolean): TAtlasVcsOutcome;
begin
  Result := TAtlasVcsOutcome.Ok;
end;

{ TOneCommitService }

function TOneCommitService.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  Result := TOneCommitVcs.Create;
end;

function TOneCommitService.Run(const AWork, ADone: TProc): Boolean;
begin
  AWork();
  ADone();
  Result := True;
end;

{ TTrackerSyncBench }

class function TTrackerSyncBench.Values(const AState: string): TAtlasPluginSettings;
begin
  Result := TAtlasPluginSettings.Defaults;
  PutSetting(Result, 'IssuesSyncState', True);
  PutSetting(Result, 'IssuesStartState', AState);
  PutSetting(Result, 'IssuesAssignOnStart', True);
  PutSetting(Result, 'IssuesStartComment', '');
  PutSetting(Result, 'IssuesEndTime', True);
  PutSetting(Result, 'IssuesEndFields', 'Version');
  PutSetting(Result, 'IssuesEndComment', '{commits}');
end;

procedure TTrackerSyncBench.Open;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FSource := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(Values(cInProgress)));
  FTracker := TScriptedTracker.Create;
  FProvider := FTracker;
  FTransport := TNotFoundTransport.Create;
  FSaid := '';
  FAnswers := 0;
  FResult := TAtlasTrackerWriteResult.Ok;
  FSync := TAtlasIdeTrackerSync.Create(
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FTransport;
    end,
    procedure(AText: string)
    begin
      FSaid := FSaid + AText + '|';
    end, TTrackerTestEnvironment.Current);
end;

procedure TTrackerSyncBench.Close;
begin
  FSync.Free;
  FSync := nil;
  FTracker := nil;
  FProvider := nil;
  FTransport := nil;
  FSaid := '';
  FResult := TAtlasTrackerWriteResult.Ok;
  // Abgemeldete Aufträge lassen die leere Warteschlange des Hauptthreads stehen; erst das Abarbeiten gibt sie frei.
  CheckSynchronize;
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  TAtlasStrings.Language := FLanguage;
end;

function TTrackerSyncBench.Done: TAtlasTrackerSendDone;
begin
  Result :=
    procedure(const AResult: TAtlasTrackerWriteResult)
    begin
      Inc(FAnswers);
      FResult := AResult;
    end;
end;

procedure TTrackerSyncBench.Await(ACount: Integer);
begin
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      Result := FAnswers >= ACount;
    end), 'Antwort im Hauptthread');
  Assert.AreEqual(ACount, FAnswers, 'genau einmal');
end;

end.
