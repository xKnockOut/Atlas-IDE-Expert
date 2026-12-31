/// <summary>Suche nach dem Verursacher eines reihenfolgeabhängigen Fehlschlags in der IDE: Befehl, Läufe und
/// Ergebnis.</summary>
/// <remarks>
/// Suche nach dem Verursacher eines reihenfolgeabhängigen Fehlschlags (#2400) in der IDE:
/// - Befehl „Verursacher des Fehlschlags suchen …“ (Palette: Test am Cursor; Kontextmenü des Fensters „Atlas-Tests“:
///   die gewählten Tests; tests.bisect). Zieltest ist der erste der Tests, der in einem gemerkten Lauf dieser Sitzung
///   rot war (Atlas.IDE.Tests.Testing.Internals.BisectRuns); seine Vorgänger sind die Tests vor ihm in diesem Lauf.
/// - Ablauf: Testprojekt wie beim Ausführen (ResolveProject, fragt bei mehreren einmal), dann die Läufe der Suche
///   (Atlas.IDE.Tests.Testing.Internals.Bisect) nacheinander im Hintergrund ohne Spuren (TAtlasIdeTests.RunSilent): Ein
/// Lauf mit
///   Teilmenge der Tests verfälscht weder Ergebnisse, Verlauf noch Probleme. Nur der erste Lauf baut, die übrigen
/// nehmen
///   dieselbe EXE. Je Lauf eine Zeile in der Meldungsansicht (Atlas.IDE.Tests.Testing.Internals.BisectTexts).
/// - Abbrechen wie eine Testserie (TAtlasIdeTestStop): Der laufende Prozess endet sofort, die Suche lässt nichts zurück
///   (die Läufe haben nichts verändert); ebenso endet sie, wenn ein Lauf keinen Bericht liefert.
/// - Ergebnis: eine Zeile in der Meldungsansicht, bei einem Verursacher oder einer Gruppe das Fenster mit „Zum
///   Verursacher“ und „Beide Tests im Debugger“ (Zieltest und Verursacher in einem Lauf, Haltepunkt am Zieltest).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BisectRun;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.Bisect,
  Atlas.IDE.Tests.Testing.Internals.BisectRuns,
  Atlas.IDE.Tests.Testing.Contract.Bisect,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Output,
  Atlas.IDE.Tests.Testing.Internals.SeriesRun;

type
  TAtlasIdeTestBisect = class
  private type
    /// <summary>Lebt, solange die Suche lebt; die Wahl des Testprojekts in der Palette prüft es.</summary>
    TAlive = class(TInterfacedObject)
    public
      Alive: Boolean;
    end;
  private
    FAlive: TAlive;
    FAliveRef: IInterface;
    FTests: TAtlasIdeTests;
    FOutput: TAtlasIdeTestsOutput;
    FStop: TAtlasIdeTestStop;
    FDebugger: TAtlasIdeTestDebugger;
    FRuns: TAtlasTestBisectRuns;
    FSearch: TAtlasTestBisect;
    FProject: string;
    FRunning: Boolean;
    FStartedAt: UInt64;
    /// <summary>Zeile, mit der die Suche vorzeitig endet (Lauf ohne Bericht, Zieltest fehlt); '' sonst.</summary>
    FEndText: string;
    FWidenedSaid: Boolean;
    /// <summary>Suche für die Tests ANames aus AFileName starten, wenn tests.bisect an ist und Tests laufen
    /// dürfen.</summary>
    procedure Launch(const AFileName: string; const ANames: TArray<string>);
    /// <summary>Suche für ANames im Projekt AProject beginnen; läuft schon etwas, nur eine Meldung.</summary>
    procedure Search(const AProject: string; const ANames: TArray<string>);
    /// <summary>Nächsten Lauf der Suche starten; ohne weiteren Lauf die Suche beenden.</summary>
    procedure Step;
    /// <summary>Ende eines Laufs auswerten: abgebrochen, fehlgeschlagen oder Ergebnis für die Suche.</summary>
    procedure Ended(const AEnd: TAtlasTestsQuietEnd);
    /// <summary>Suche beenden: Ergebnis in der Meldungsansicht und bei einem Verursacher das Fenster zeigen.</summary>
    procedure Finish;
    /// <summary>Fenster mit dem Ergebnis; danach springen oder debuggen.</summary>
    procedure Present(const ATarget: string; const AInfo: TAtlasBisectInfo);
    /// <summary>Test AFullName im Editor öffnen.</summary>
    procedure Open(const AFullName: string);
  public
    /// <summary>Alle Übergebenen gehören dem Aufrufer und leben länger; ARuns merkt die Läufe der Sitzung.</summary>
    constructor Create(ATests: TAtlasIdeTests; AOutput: TAtlasIdeTestsOutput; AStop: TAtlasIdeTestStop;
      ADebugger: TAtlasIdeTestDebugger; ARuns: TAtlasTestBisectRuns);
    destructor Destroy; override;
    /// <summary>Befehl: Verursacher für den Test (die Fixture) am Cursor suchen.</summary>
    procedure StartAtCursor;
    /// <summary>Verursacher für den ersten der Tests ANames suchen, der rot war (Testunit AFileName für das
    /// Testprojekt; Fenster „Atlas-Tests“).</summary>
    procedure StartNames(const AFileName: string; const ANames: TArray<string>);
    /// <summary>Laufende Suche abbrechen.</summary>
    procedure Cancel;
    /// <summary>Läuft gerade eine Suche?</summary>
    function Running: Boolean;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.BisectTexts,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.TestNavigation,
  Atlas.IDE.Tests.Testing.Internals.Texts;

const
  cMsPerSecond = 1000;

{ TAtlasIdeTestBisect }

constructor TAtlasIdeTestBisect.Create(ATests: TAtlasIdeTests; AOutput: TAtlasIdeTestsOutput;
  AStop: TAtlasIdeTestStop; ADebugger: TAtlasIdeTestDebugger; ARuns: TAtlasTestBisectRuns);
begin
  inherited Create;
  FTests := ATests;
  FOutput := AOutput;
  FStop := AStop;
  FDebugger := ADebugger;
  FRuns := ARuns;
  FAlive := TAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
end;

destructor TAtlasIdeTestBisect.Destroy;
begin
  FAlive.Alive := False;
  if FRunning then
  begin
    // Das Ende des laufenden Laufs darf dieses Objekt nicht mehr erreichen; der Prozess endet mit dem Läufer.
    FOutput.SendNextEndTo(nil);
    FStop.Requested := True;
  end;
  FreeAndNil(FSearch);
  FAliveRef := nil;
  inherited Destroy;
end;

procedure TAtlasIdeTestBisect.StartAtCursor;
var
  mFileName: string;
  mSelection: TAtlasTestSelection;
begin
  if FDebugger.AtCursor(mFileName, mSelection) then
  begin
    Launch(mFileName, mSelection.Names);
  end;
end;

procedure TAtlasIdeTestBisect.StartNames(const AFileName: string; const ANames: TArray<string>);
begin
  Launch(AFileName, ANames);
end;

procedure TAtlasIdeTestBisect.Launch(const AFileName: string; const ANames: TArray<string>);
var
  mNames: TArray<string>;
  mAlive: TAlive;
  mKeep: IInterface;
begin
  if (Length(ANames) = 0) or not TAtlasTestingSettings.Current.TestsBisect then
  begin
    Exit;
  end;
  if not TAtlasTestDebug.RunWanted(TAtlasSettings.Current) then
  begin
    FTests.Say(TAtlasStrings.Text(TAtlasTextId.TestsRunOff));
    Exit;
  end;
  mNames := ANames;
  mAlive := FAlive;
  mKeep := FAliveRef;
  FTests.ResolveProject(AFileName,
    procedure(const AProject: string)
    begin
      // Keep hält den Merker am Leben, auch wenn die Suche schon frei ist (Wahl in der Palette).
      if (mKeep = nil) or not mAlive.Alive then
      begin
        Exit;
      end;
      Search(AProject, mNames);
    end);
end;

procedure TAtlasIdeTestBisect.Search(const AProject: string; const ANames: TArray<string>);
var
  mTarget: string;
  mFound: TAtlasBisectCandidates;
begin
  if FRunning or FTests.Busy then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBusy));
    Exit;
  end;
  mTarget := FRuns.FirstFailed(AProject, ANames);
  if (mTarget = '') or not FRuns.Find(AProject, mTarget, mFound) then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectNoRun, [ANames[0]]));
    Exit;
  end;
  FreeAndNil(FSearch);
  FSearch := TAtlasTestBisect.Create(mTarget, mFound.Before, mFound.After,
    TAtlasTestingSettings.Current.TestsBisectRepeats);
  FProject := AProject;
  FRunning := True;
  FEndText := '';
  FWidenedSaid := False;
  FStop.Requested := False;
  FStartedAt := TAtlasTicks.Now;
  FTests.Say(TAtlasBisectTexts.Started(FSearch));
  Step;
end;

procedure TAtlasIdeTestBisect.Step;
var
  mNames: TArray<string>;
  mReason: string;
begin
  if not FSearch.NextNames(mNames) then
  begin
    Finish;
    Exit;
  end;
  FTests.Say(TAtlasBisectTexts.StepLine(FSearch));
  FOutput.SendNextEndTo(Ended);
  // Nur der erste Lauf baut; die übrigen nehmen dieselbe EXE. Bricht ein Lauf sofort ab, meldet Ended das Ende schon
  // während RunSilent: danach darf Step die Suche nicht mehr anfassen.
  if not FTests.RunSilent(FProject, mNames, mReason, FSearch.Runs = 0) then
  begin
    FOutput.SendNextEndTo(nil);
    FEndText := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectStopped, [FSearch.Runs, mReason]);
    FSearch.Cancel;
    Finish;
  end;
end;

procedure TAtlasIdeTestBisect.Ended(const AEnd: TAtlasTestsQuietEnd);
var
  mVerdict: TAtlasBisectVerdict;
  mReason: string;
begin
  if not FRunning then
  begin
    Exit;
  end;
  if FStop.Requested then
  begin
    FSearch.Cancel;
    Finish;
    Exit;
  end;
  mVerdict := TAtlasBisectVerdict.Missing;
  if AEnd.Reported then
  begin
    mVerdict := TAtlasTestBisectRuns.VerdictOf(AEnd.Run, FSearch.Target);
    if mVerdict = TAtlasBisectVerdict.Missing then
    begin
      FEndText := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectTargetMissing, [FSearch.Target]);
    end;
  end
  else
  begin
    // Ohne Bericht (Build abgelehnt, EXE fehlt, Zeitlimit, Hänger): Die übrigen Läufe endeten genauso.
    mReason := AEnd.Text;
    if mReason = '' then
    begin
      mReason := '?';
    end;
    FEndText := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectStopped, [FSearch.Runs, mReason]);
  end;
  if FEndText <> '' then
  begin
    FSearch.Cancel;
    Finish;
    Exit;
  end;
  FSearch.Report(mVerdict = TAtlasBisectVerdict.Red);
  if FSearch.Widened and not FWidenedSaid then
  begin
    FWidenedSaid := True;
    FTests.Say(TAtlasBisectTexts.WidenedLine(FSearch.Target));
  end;
  if FSearch.Finished then
  begin
    Finish;
  end
  else
  begin
    Step;
  end;
end;

procedure TAtlasIdeTestBisect.Finish;
var
  mReport: TAtlasBisectReport;
  mTarget: string;
begin
  mTarget := FSearch.Target;
  mReport := Default(TAtlasBisectReport);
  if FEndText <> '' then
  begin
    mReport.Line := FEndText;
  end
  else
  begin
    mReport := TAtlasBisectTexts.Report(FSearch, Integer(TAtlasTicks.Since(FStartedAt) div cMsPerSecond));
  end;
  FRunning := False;
  FStop.Requested := False;
  FreeAndNil(FSearch);
  FTests.Say(mReport.Line);
  FOutput.ShowView;
  if mReport.HasWindow then
  begin
    Present(mTarget, mReport.Info);
  end;
end;

procedure TAtlasIdeTestBisect.Present(const ATarget: string; const AInfo: TAtlasBisectInfo);
var
  mCulprit: Integer;
  mReason: string;
begin
  mCulprit := 0;
  case TAtlasTestsHost.Dialogs.Bisect(AInfo, mCulprit) of
    TAtlasBisectChoice.GoToCulprit:
      Open(AInfo.Culprits[EnsureRange(mCulprit, 0, High(AInfo.Culprits))]);
    TAtlasBisectChoice.DebugBoth:
      begin
        if not FDebugger.DebugByNameWith(FProject, ATarget, AInfo.Culprits, mReason) then
        begin
          FTests.Say(mReason);
        end;
      end;
  end;
end;

procedure TAtlasIdeTestBisect.Open(const AFullName: string);
begin
  TAtlasIdeTestNavigation.Open(FTests, FProject, AFullName);
end;

procedure TAtlasIdeTestBisect.Cancel;
begin
  FStop.Cancel(FRunning, FTests);
end;

function TAtlasIdeTestBisect.Running: Boolean;
begin
  Result := FRunning;
end;

end.
