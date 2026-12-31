unit Atlas.IDE.Debugger.Debug.Internals.RuntimeIssue.Tests;

// Tests für „Issue anlegen …“ im Laufzeitbericht (#2643), Seite des Debuggers: welche Stapel einen Eintrag bekommen
// (nur mit Anbieter), die Angaben aus Absturz und Leck und der Vertrag IAtlasIssueDrafts mit einem gefälschten Tracker.
// Die Seite des Trackers prüft Atlas.IDE.Tracker.Adapters.IssueDrafts.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasRuntimeIssueTests = class
  public
    [Test]
    procedure NoEntriesWithoutProvider;
    [Test]
    procedure CrashOffersCrashedThreadOnly;
    [Test]
    procedure CrashWithoutStacksStillOffersIssue;
    [Test]
    procedure LeaksOfferGroupsWithOwnSite;
    [Test]
    procedure CrashDraftCarriesExceptionStackAndBuild;
    [Test]
    procedure LeakDraftNamesBlockAndCount;
    [Test]
    procedure OpenAsksProviderAgain;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.IssueDrafts.Contract,
  Atlas.IDE.Base.Foundation.IssueDrafts,
  Atlas.IDE.Debugger.Debug.Contract.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Internals.RuntimeIssue;

type
  /// <summary>Tracker zum Schein: merkt sich die geöffneten Entwürfe.</summary>
  TFakeIssueDrafts = class(TInterfacedObject, IAtlasIssueDrafts)
  private
    FEnabled: Boolean;
    FOpened: Integer;
    FLast: TAtlasIssueDraftSource;
  public
    /// <summary>Wert von IsOn.</summary>
    function Enabled: Boolean;
    /// <summary>Merkt ASource.</summary>
    procedure OpenBugDraft(const ASource: TAtlasIssueDraftSource);
    /// <summary>issues.create.fromCrash an?</summary>
    property IsOn: Boolean read FEnabled write FEnabled;
    /// <summary>Anzahl der Aufrufe von OpenBugDraft.</summary>
    property Opened: Integer read FOpened;
    /// <summary>Angaben des letzten Aufrufs.</summary>
    property Last: TAtlasIssueDraftSource read FLast;
  end;

{ TFakeIssueDrafts }

function TFakeIssueDrafts.Enabled: Boolean;
begin
  Result := FEnabled;
end;

procedure TFakeIssueDrafts.OpenBugDraft(const ASource: TAtlasIssueDraftSource);
begin
  Inc(FOpened);
  FLast := ASource;
end;

/// <summary>Angemeldeter Tracker mit eingeschalteter Funktion.</summary>
function Provider: IAtlasIssueDrafts;
var
  mFake: TFakeIssueDrafts;
begin
  mFake := TFakeIssueDrafts.Create;
  Result := mFake;
  mFake.IsOn := True;
end;

function Frame(const AAddress, AUnit, ARoutine, AFileName: string; ALine: Integer): TAtlasRuntimeFrame;
begin
  Result := Default(TAtlasRuntimeFrame);
  Result.Address := AAddress;
  Result.Module := 'Kunden.exe';
  Result.UnitName := AUnit;
  Result.Routine := ARoutine;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

function Stack(const AName: string; ACrashed: Boolean; ASite: Integer): TAtlasRuntimeStack;
begin
  Result := Default(TAtlasRuntimeStack);
  Result.Name := AName;
  Result.Crashed := ACrashed;
  Result.Site := ASite;
  Result.Count := 3;
  SetLength(Result.Frames, 2);
  Result.Frames[0] := Frame('$00401112', 'System.SysUtils', 'RaiseIt', '', 900);
  Result.Frames[1] := Frame('', 'Kunden.Liste', 'TKundenListe.Lade', 'C:\P\Kunden.Liste.pas', 42);
end;

function Report(AKind: TAtlasRuntimeReportKind; const AStacks: TArray<TAtlasRuntimeStack>): TAtlasRuntimeReport;
begin
  Result := Default(TAtlasRuntimeReport);
  Result.Kind := AKind;
  Result.Stacks := AStacks;
  if AKind = TAtlasRuntimeReportKind.Crash then
  begin
    Result.ExceptionClass := 'EAccessViolation';
    Result.ExceptionMessage := 'Zugriff';
  end;
end;

/// <summary>Indizes als Text „0,2“.</summary>
function Joined(const AIndexes: TArray<Integer>): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mParts, Length(AIndexes));
  for mIndex := 0 to High(AIndexes) do
  begin
    mParts[mIndex] := IntToStr(AIndexes[mIndex]);
  end;
  Result := string.Join(',', mParts);
end;

{ TAtlasRuntimeIssueTests }

procedure TAtlasRuntimeIssueTests.NoEntriesWithoutProvider;
var
  mReport: TAtlasRuntimeReport;
  mOff: IAtlasIssueDrafts;
begin
  mReport := Report(TAtlasRuntimeReportKind.Crash, [Stack('main', True, 1)]);
  Assert.AreEqual('', Joined(TAtlasRuntimeIssues.Stacks(nil, mReport)), 'Modul Tracker nicht angemeldet');
  mOff := TFakeIssueDrafts.Create;
  Assert.AreEqual('', Joined(TAtlasRuntimeIssues.Stacks(mOff, mReport)), 'abgeschaltet');
  Assert.AreEqual('0', Joined(TAtlasRuntimeIssues.Stacks(Provider(), mReport)), 'angemeldet');
end;

procedure TAtlasRuntimeIssueTests.CrashOffersCrashedThreadOnly;
begin
  Assert.AreEqual('1', Joined(TAtlasRuntimeIssues.Stacks(Provider(), Report(TAtlasRuntimeReportKind.Crash,
    [Stack('worker', False, -1), Stack('main', True, 1), Stack('timer', False, 1)]))));
  Assert.AreEqual('0', Joined(TAtlasRuntimeIssues.Stacks(Provider(), Report(TAtlasRuntimeReportKind.Crash,
    [Stack('worker', False, -1), Stack('main', False, 1)]))), 'kein Thread als abgestürzt markiert: der erste');
end;

procedure TAtlasRuntimeIssueTests.CrashWithoutStacksStillOffersIssue;
begin
  Assert.AreEqual('-1', Joined(TAtlasRuntimeIssues.Stacks(Provider(), Report(TAtlasRuntimeReportKind.Crash, nil))));
  Assert.AreEqual('', Joined(TAtlasRuntimeIssues.Stacks(Provider(), Report(TAtlasRuntimeReportKind.Leaks, nil))));
  Assert.AreEqual('', Joined(TAtlasRuntimeIssues.Stacks(Provider(), Report(TAtlasRuntimeReportKind.None, nil))));
end;

procedure TAtlasRuntimeIssueTests.LeaksOfferGroupsWithOwnSite;
begin
  // Site 0 zeigt auf einen Rahmen ohne Datei: eine Unit der VCL oder einer Komponente, nicht das Projekt.
  Assert.AreEqual('0,3', Joined(TAtlasRuntimeIssues.Stacks(Provider(), Report(TAtlasRuntimeReportKind.Leaks,
    [Stack('TStringList', False, 1), Stack('TFont', False, -1), Stack('TBitmap', False, 0),
    Stack('TKunde', False, 1)]))));
  Assert.AreEqual('0', Joined(TAtlasRuntimeIssues.Stacks(Provider(), Report(TAtlasRuntimeReportKind.Leaks,
    [Stack('TStringList', False, -1), Stack('TFont', False, 0)]))), 'ohne eigene Stelle: die erste Gruppe');
  Assert.AreEqual('0', Joined(TAtlasRuntimeIssues.Stacks(Provider(), Report(TAtlasRuntimeReportKind.Leaks,
    [Stack('TStringList', False, 0), Stack('TFont', False, 2)]))), 'Stelle hinter den Rahmen');
end;

procedure TAtlasRuntimeIssueTests.CrashDraftCarriesExceptionStackAndBuild;
var
  mBuild: TAtlasRuntimeBuildState;
  mSource: TAtlasIssueDraftSource;
begin
  mBuild := Default(TAtlasRuntimeBuildState);
  mBuild.Project := 'C:\P\Kunden.dproj';
  mBuild.Platform := 'Win64';
  mBuild.Branch := 'main';
  mBuild.Commit := 'abc123';
  mSource := TAtlasRuntimeIssues.SourceOf(Report(TAtlasRuntimeReportKind.Crash, [Stack('main', True, 1)]), 0, mBuild);
  Assert.AreEqual('C:\P\Kunden.dproj', mSource.Project);
  Assert.AreEqual('EAccessViolation', mSource.ExceptionClass);
  Assert.AreEqual('Zugriff', mSource.ExceptionMessage);
  Assert.AreEqual('', mSource.LeakName);
  Assert.AreEqual(0, mSource.LeakCount);
  Assert.AreEqual('Win64 main abc123', mSource.Platform + ' ' + mSource.Branch + ' ' + mSource.Commit);
  Assert.IsFalse(mSource.Dirty, 'eingecheckter Stand');
  mBuild.Dirty := True;
  Assert.IsTrue(TAtlasRuntimeIssues.SourceOf(Report(TAtlasRuntimeReportKind.Crash, nil), -1, mBuild).Dirty,
    'mit Änderungen gebaut');
  Assert.AreEqual(2, Integer(Length(mSource.Frames)), 'voller Stapel');
  Assert.IsTrue(mSource.Frames[0].Address = $00401112, 'Adresse');
  Assert.AreEqual('Kunden.exe', mSource.Frames[0].Module);
  Assert.AreEqual('System.SysUtils', mSource.Frames[0].UnitName);
  Assert.IsFalse(mSource.Frames[0].Own, 'RTL');
  Assert.IsTrue(mSource.Frames[1].Address = 0, 'ohne Adresse');
  Assert.IsTrue(mSource.Frames[1].Own, 'Datei im Projekt');
  Assert.AreEqual('TKundenListe.Lade', mSource.Frames[1].Routine);
  Assert.AreEqual('C:\P\Kunden.Liste.pas', mSource.Frames[1].FileName);
  Assert.AreEqual(42, mSource.Frames[1].Line);
  mSource := TAtlasRuntimeIssues.SourceOf(Report(TAtlasRuntimeReportKind.Crash, nil), -1, mBuild);
  Assert.AreEqual('EAccessViolation', mSource.ExceptionClass);
  Assert.AreEqual(0, Integer(Length(mSource.Frames)), 'Bericht ohne Stapel');
end;

procedure TAtlasRuntimeIssueTests.LeakDraftNamesBlockAndCount;
var
  mSource: TAtlasIssueDraftSource;
begin
  mSource := TAtlasRuntimeIssues.SourceOf(Report(TAtlasRuntimeReportKind.Leaks, [Stack('TStringList', False, 1)]), 0,
    Default(TAtlasRuntimeBuildState));
  Assert.AreEqual('TStringList', mSource.LeakName);
  Assert.AreEqual(3, mSource.LeakCount);
  Assert.AreEqual('', mSource.ExceptionClass);
  Assert.AreEqual(2, Integer(Length(mSource.Frames)));
end;

procedure TAtlasRuntimeIssueTests.OpenAsksProviderAgain;
var
  mFake: TFakeIssueDrafts;
  mDrafts: IAtlasIssueDrafts;
  mReport: TAtlasRuntimeReport;
begin
  mFake := TFakeIssueDrafts.Create;
  mDrafts := mFake;
  mReport := Report(TAtlasRuntimeReportKind.Crash, [Stack('main', True, 1)]);
  TAtlasRuntimeIssues.Open(nil, mReport, 0, Default(TAtlasRuntimeBuildState));
  TAtlasRuntimeIssues.Open(mDrafts, mReport, 0, Default(TAtlasRuntimeBuildState));
  Assert.AreEqual(0, mFake.Opened, 'inzwischen abgeschaltet');
  mFake.IsOn := True;
  TAtlasRuntimeIssues.Open(mDrafts, mReport, 0, Default(TAtlasRuntimeBuildState));
  Assert.AreEqual(1, mFake.Opened);
  Assert.AreEqual('EAccessViolation', mFake.Last.ExceptionClass);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuntimeIssueTests);

end.
