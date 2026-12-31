/// <summary>Spuren der Tests in der IDE: Läufe mit Stand davor und danach, Fenster und Entfernen.</summary>
/// <remarks>
/// Spuren der Tests außerhalb des Testordners in der IDE (#2625, tests.traces.*):
/// - „Mit Spurensuche ausführen“ steht im Kontextmenü des Fensters „Atlas-Tests“ (je Fixture ein Lauf bzw. ein Lauf
///   für die ganze Auswahl) und in der Palette (die Fixtures der Testunit am Cursor, je Fixture ein Lauf). Der Lauf
///   geht über den Weg der Serien (Testing.Internals.SeriesRun: der erste Start baut, die übrigen nehmen
///   dieselbe EXE; „Testserie abbrechen“ gilt auch hier).
/// - Vor dem ersten, zwischen den Starts und nach dem letzten nimmt ein Arbeiter den Stand der überwachten Orte
///   (Testing.Internals.Traces über die Quellen für Dateien und Registry, mit Obergrenze für Zahl und Zeit):
///   Dateien lesen und die Registry durchlaufen kann dauern.
/// - Am Ende vergleicht der Ablauf je Schritt zwei Stände und zeigt die Liste im Fenster „Spuren der Tests“ (je
///   Fixture neue, geänderte und gelöschte Einträge; „Zur Fixture“ springt). „Spuren entfernen …“ löscht nach
///   Rückfrage mit der Liste die neu angelegten Einträge.
/// Nur im Hauptthread (die Arbeiter lesen nichts davon außer ihrem Auftrag).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.TracesRun;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tests.Testing.Internals.Series,
  Atlas.IDE.Tests.Testing.Internals.SeriesRun,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Internals.Runner;

type
  TAtlasIdeTestTraces = class
  private type
    /// <summary>Lebt, solange der Ablauf lebt; der Arbeiter und die Rückrufe prüfen es.</summary>
    TAlive = class(TInterfacedObject)
    public
      Alive: Boolean;
    end;
    /// <summary>Stand und Ergebnis des laufenden bzw. letzten Laufs.</summary>
    TRun = record
      Scope: TAtlasTraceScope;
      /// <summary>Schritte je Fixture; leer bei einem Lauf für das Ganze.</summary>
      Steps: TArray<TAtlasTraceStep>;
      /// <summary>Stand vor dem ersten Start, dann nach jedem.</summary>
      Snapshots: TArray<TAtlasTraceSnapshot>;
      Changes: TArray<TAtlasTraceChange>;
      View: TAtlasTraceView;
      Caption: string;
    end;
  private
    FTests: TAtlasIdeTests;
    FSeries: TAtlasIdeTestSeries;
    FSources: TArray<IAtlasTraceSource>;
    FAlive: TAlive;
    FAliveRef: IInterface;
    FWorkers: TAtlasWorkerSlot;
    FRun: TRun;
    /// <summary>Haken der Serie: Stand nehmen, dann fortsetzen (Hauptthread).</summary>
    procedure Between(const ASeries: TAtlasTestSeries; const AProceed: TProc);
    /// <summary>Ort des Laufs aus Projekt und atlas.json; False (mit Meldung) ohne überwachte Orte.</summary>
    function BeginRun(const AProject: string): Boolean;
    /// <summary>Stand AIndex der Orte im Hintergrund aufnehmen und danach AProceed ausführen.</summary>
    procedure TakeSnapshot(AIndex: Integer; const AProceed: TProc);
    /// <summary>Aufgenommenen Stand ASnapshot unter AIndex merken und AProceed ausführen.</summary>
    procedure Taken(AIndex: Integer; const ASnapshot: TAtlasTraceSnapshot; const AProceed: TProc);
    /// <summary>Die Serie ist vollständig gelaufen: vergleichen und anzeigen.</summary>
    procedure Finished(const ASeries: TAtlasTestSeries);
    /// <summary>Stände der ersten AStarts Läufe vergleichen und die Änderungen sammeln.</summary>
    procedure Compare(AStarts: Integer);
    /// <summary>Fenster nach dem Ende der Serie zeigen (es ist modal).</summary>
    procedure ShowLater;
    /// <summary>Fenster mit den Spuren zeigen.</summary>
    procedure ShowView;
    /// <summary>Neue Einträge nach Rückfrage entfernen; liefert die neue Ansicht.</summary>
    function RemoveTraces: TAtlasTraceView;
    /// <summary>Rückfrage mit den ersten Pfaden der Einträge AEntries.</summary>
    function ConfirmText(const AEntries: TArray<TAtlasTraceEntry>): string;
    /// <summary>Anzahl der Änderungen der Art AKind.</summary>
    function Counted(AKind: TAtlasTraceChangeKind): Integer;
  public
    /// <summary>ATests und ASeries gehören dem Aufrufer und leben länger; ASources sind die Quellen der Einträge
    /// (Dateien, Registry), die die Composition anlegt.</summary>
    constructor Create(ATests: TAtlasIdeTests; ASeries: TAtlasIdeTestSeries;
      const ASources: TArray<IAtlasTraceSource>);
    destructor Destroy; override;
    /// <summary>Texte der Liste in der Sprache der Oberfläche.</summary>
    class function Texts: TAtlasTraceTexts; static;
    /// <summary>Fenster „Atlas-Tests“: AGroups (Namen je Schritt) für ASubject ausführen; ASteps (je Fixture einer)
    /// für die Zeilen, leer bei einem Lauf für das Ganze (dann nur eine Gruppe).</summary>
    procedure TraceNames(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
      const ASteps: TArray<TAtlasTraceStep>; const AGroups: TArray<TArray<string>>);
    /// <summary>Befehl: die Fixtures der Testunit am Cursor je Fixture mit Spurensuche ausführen.</summary>
    procedure TraceAtCursor;
    /// <summary>Läuft die Spurensuche?</summary>
    function Busy: Boolean;
  end;

implementation

uses
  System.Classes,
  System.Math,
  System.Diagnostics,
  Atlas.Text.DUnitX,
  Atlas.Text.Lines,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Tests.Testing.Internals.Approval,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Traces,
  Atlas.IDE.Tests.Testing.Internals.Texts;

const
  /// <summary>Höchstens so viele Einträge in der Rückfrage zum Entfernen.</summary>
  cConfirmLines = 12;

/// <summary>Uhr für die Obergrenze der Zeit: Millisekunden seit einem beliebigen Anfang.</summary>
function Clock: TFunc<Int64>;
begin
  Result :=
    function: Int64
    begin
      Result := TStopwatch.GetTimeStamp * 1000 div TStopwatch.Frequency;
    end;
end;

/// <summary>Wert der Umgebungsvariable AName; '' ohne.</summary>
function Environment: TFunc<string, string>;
begin
  Result :=
    function(AName: string): string
    begin
      Result := GetEnvironmentVariable(AName);
    end;
end;

{ TAtlasIdeTestTraces }

constructor TAtlasIdeTestTraces.Create(ATests: TAtlasIdeTests; ASeries: TAtlasIdeTestSeries;
  const ASources: TArray<IAtlasTraceSource>);
begin
  inherited Create;
  FTests := ATests;
  FSeries := ASeries;
  FSources := ASources;
  FAlive := TAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
end;

destructor TAtlasIdeTestTraces.Destroy;
begin
  // Rückrufe des Arbeiters und der Serie erreichen dieses Objekt nicht mehr.
  FAlive.Alive := False;
  FWorkers.Stop(TAtlasShutdown.cStopMs);
  FWorkers.Free;
  FSources := nil;
  FRun := Default(TRun);
  FAliveRef := nil;
  inherited Destroy;
end;

class function TAtlasIdeTestTraces.Texts: TAtlasTraceTexts;
begin
  Result := Default(TAtlasTraceTexts);
  Result.Run := TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesRowRun);
  Result.AddedFile := TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesRowAddedFile);
  Result.AddedKey := TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesRowAddedKey);
  Result.Changed := TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesRowChanged);
  Result.Removed := TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesRowRemoved);
  Result.TitleSteps := TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesTitleSteps);
  Result.TitleRun := TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesTitleRun);
  Result.NoTraces := TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesNoTraces);
  Result.NoteTruncated := TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesNoteTruncated);
  Result.NoteNotRemoved := TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesNoteNotRemoved);
end;

function TAtlasIdeTestTraces.Busy: Boolean;
begin
  Result := FSeries.Running;
end;

procedure TAtlasIdeTestTraces.TraceNames(const AFileName: string; const ASubject: TAtlasTestSeriesSubject;
  const ASteps: TArray<TAtlasTraceStep>; const AGroups: TArray<TArray<string>>);
var
  mAlive: TAlive;
  mKeep: IInterface;
  mBetween: TAtlasTestSeriesBetween;
  mFinished: TAtlasTestSeriesFinished;
begin
  if Length(AGroups) = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesNoFixture));
    Exit;
  end;
  if Busy or FTests.Busy then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBusy));
    Exit;
  end;
  FRun := Default(TRun);
  FRun.Steps := ASteps;
  FRun.Caption := ASubject.Caption;
  if FRun.Caption = '' then
  begin
    FRun.Caption := ASubject.UnitName;
  end;
  if Length(ASteps) > 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TracesStartedSteps, [FRun.Caption, Length(ASteps)]));
  end
  else
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TracesStartedRun, [FRun.Caption]));
  end;
  mAlive := FAlive;
  mKeep := FAliveRef;
  mBetween :=
    procedure(const ASeries: TAtlasTestSeries; const AProceed: TProc)
    begin
      // Die Serie gehört dem Ablauf der Serien; bis dahin kann dieser Ablauf freigegeben sein.
      if (mKeep <> nil) and mAlive.Alive then
      begin
        Between(ASeries, AProceed);
      end;
    end;
  mFinished :=
    procedure(const ASeries: TAtlasTestSeries)
    begin
      if (mKeep <> nil) and mAlive.Alive then
      begin
        Finished(ASeries);
      end;
    end;
  FSeries.Trace(AFileName, ASubject, AGroups, mBetween, mFinished);
end;

procedure TAtlasIdeTestTraces.TraceAtCursor;
var
  mFileName: string;
  mLine: Integer;
  mUnit: TDUnitXUnit;
  mSteps: TArray<TAtlasTraceStep>;
  mGroups: TArray<TArray<string>>;
begin
  if not TAtlasTestsHost.Ide.TopEditor(mFileName, mLine) or not SameText(ExtractFileExt(mFileName), '.pas') then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoTestAtCursor));
    Exit;
  end;
  mUnit := TDUnitXSource.Scan(TTextLines.SplitLines(TAtlasTestsHost.CurrentText(mFileName)));
  TAtlasTraceTargets.Add(mUnit, mFileName, -1, mSteps, mGroups);
  TraceNames(mFileName, TAtlasTestSeriesSubject.Make(mUnit.UnitName, '', '', ''), mSteps, mGroups);
end;

function TAtlasIdeTestTraces.BeginRun(const AProject: string): Boolean;
begin
  FRun.Scope := TAtlasTraceScopes.ScopeOf(TAtlasTraceScopes.ConfigOfFile(AProject), ExtractFilePath(AProject),
    TAtlasTestApproval.FolderOf(AProject), Environment());
  Result := Length(FRun.Scope.Roots) > 0;
  if not Result then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesNoRoots));
  end;
end;

procedure TAtlasIdeTestTraces.Between(const ASeries: TAtlasTestSeries; const AProceed: TProc);
begin
  if ASeries.Done = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TracesTaking));
    if not BeginRun(ASeries.Project) then
    begin
      // Ohne überwachte Orte lohnt kein Lauf: die Serie endet als abgebrochen.
      FSeries.Cancel;
      AProceed();
      Exit;
    end;
  end;
  TakeSnapshot(ASeries.Done, AProceed);
end;

procedure TAtlasIdeTestTraces.TakeSnapshot(AIndex: Integer; const AProceed: TProc);
var
  mScope: TAtlasTraceScope;
  mSources: TArray<IAtlasTraceSource>;
  mAlive: TAlive;
  mKeep: IInterface;
  mProceed: TProc;
begin
  mScope := FRun.Scope;
  mSources := FSources;
  mAlive := FAlive;
  mKeep := FAliveRef;
  mProceed := AProceed;
  // Dateien lesen und die Registry durchlaufen dauert: ein Arbeiter nimmt den Stand, die Serie wartet.
  FWorkers.Start(TThread.CreateAnonymousThread(
    procedure
    var
      mSnapshot: TAtlasTraceSnapshot;
    begin
      mSnapshot := TAtlasTraceMonitor.Take(mScope, mSources, Clock());
      TAtlasMainThread.Queue(TAtlasFeature.Build,
        procedure
        begin
          if (mKeep <> nil) and mAlive.Alive then
          begin
            Taken(AIndex, mSnapshot, mProceed);
          end;
        end);
    end));
end;

procedure TAtlasIdeTestTraces.Taken(AIndex: Integer; const ASnapshot: TAtlasTraceSnapshot; const AProceed: TProc);
begin
  if AIndex >= Length(FRun.Snapshots) then
  begin
    SetLength(FRun.Snapshots, AIndex + 1);
  end;
  FRun.Snapshots[AIndex] := ASnapshot;
  AProceed();
end;

function TAtlasIdeTestTraces.Counted(AKind: TAtlasTraceChangeKind): Integer;
var
  mChange: TAtlasTraceChange;
begin
  Result := 0;
  for mChange in FRun.Changes do
  begin
    if mChange.Kind = AKind then
    begin
      Inc(Result);
    end;
  end;
end;

procedure TAtlasIdeTestTraces.Compare(AStarts: Integer);
var
  mIndex, mStep, mEntries: Integer;
  mTruncated: Boolean;
begin
  FRun.Changes := nil;
  mTruncated := False;
  mEntries := 0;
  for mIndex := 0 to Min(AStarts, Length(FRun.Snapshots) - 1) - 1 do
  begin
    // Je Fixture ein Schritt; ohne Schritte (ein Lauf) heißt der Schritt -1.
    mStep := -1;
    if Length(FRun.Steps) > 0 then
    begin
      mStep := mIndex;
    end;
    FRun.Changes := FRun.Changes + TAtlasTraceMonitor.Compare(FRun.Snapshots[mIndex], FRun.Snapshots[mIndex + 1],
      mStep);
  end;
  for mIndex := 0 to High(FRun.Snapshots) do
  begin
    mTruncated := mTruncated or FRun.Snapshots[mIndex].Truncated;
    mEntries := Max(mEntries, Length(FRun.Snapshots[mIndex].Entries));
  end;
  FRun.View := TAtlasTraceReports.ViewOf(FRun.Changes, FRun.Steps, mTruncated, mEntries, Texts);
end;

procedure TAtlasIdeTestTraces.Finished(const ASeries: TAtlasTestSeries);
begin
  Compare(ASeries.Total);
  if Length(FRun.Changes) = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TracesNone, [FRun.Caption]));
    Exit;
  end;
  FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TracesFinished, [FRun.Caption, Counted(
    TAtlasTraceChangeKind.Added), Counted(TAtlasTraceChangeKind.Changed), Counted(TAtlasTraceChangeKind.Removed)]));
  ShowLater;
end;

procedure TAtlasIdeTestTraces.ShowLater;
var
  mAlive: TAlive;
  mKeep: IInterface;
begin
  mAlive := FAlive;
  mKeep := FAliveRef;
  // Das Fenster ist modal: erst nach dem Ende der Serie, nicht mitten in ihrem Rückruf.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if (mKeep <> nil) and mAlive.Alive then
      begin
        ShowView;
      end;
    end);
end;

procedure TAtlasIdeTestTraces.ShowView;
var
  mRemove: TAtlasTraceRemoveFunc;
  mRow: Integer;
begin
  mRemove :=
    function: TAtlasTraceView
    begin
      Result := RemoveTraces;
    end;
  mRow := TAtlasTestsHost.Dialogs.Traces(FRun.View, mRemove);
  // Der Sprung folgt dem Fenster, nicht mitten darin (der Editor öffnet erst nach dem modalen Fenster).
  if (mRow >= 0) and (mRow <= High(FRun.View.Rows)) and (FRun.View.Rows[mRow].FileName <> '') then
  begin
    TAtlasIdeNavigation.GoToLocation(FRun.View.Rows[mRow].FileName, Max(FRun.View.Rows[mRow].Line, 0), 0);
  end;
end;

function TAtlasIdeTestTraces.ConfirmText(const AEntries: TArray<TAtlasTraceEntry>): string;
var
  mIndex: Integer;
  mList: TStringBuilder;
begin
  mList := TStringBuilder.Create;
  try
    for mIndex := 0 to Min(High(AEntries), cConfirmLines - 1) do
    begin
      mList.Append(sLineBreak).Append(AEntries[mIndex].Path);
    end;
    if Length(AEntries) > cConfirmLines then
    begin
      mList.Append(sLineBreak).Append(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TracesConfirmMore,
        [Length(AEntries) - cConfirmLines]));
    end;
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TracesConfirm, [Length(AEntries), sLineBreak + mList.ToString]);
  finally
    mList.Free;
  end;
end;

function TAtlasIdeTestTraces.RemoveTraces: TAtlasTraceView;
var
  mEntries: TArray<TAtlasTraceEntry>;
  mRemoval: TAtlasTraceRemoval;
begin
  Result := FRun.View;
  mEntries := TAtlasTraceReports.Removable(FRun.Changes);
  if (Length(mEntries) = 0) or not TAtlasTestsHost.Ide.Confirm(ConfirmText(mEntries)) then
  begin
    Exit;
  end;
  mRemoval := TAtlasTraceReports.Remove(FRun.Changes, FSources);
  FRun.Changes := TAtlasTraceReports.Without(FRun.Changes, mRemoval.Removed);
  FRun.View := TAtlasTraceReports.ViewOf(FRun.Changes, FRun.Steps, False, 0, Texts);
  if Length(mRemoval.Failed) > 0 then
  begin
    FRun.View.Notes := FRun.View.Notes + [Format(Texts.NoteNotRemoved, [Length(mRemoval.Failed)])];
  end;
  FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TracesRemoved, [Length(mRemoval.Removed)]));
  Result := FRun.View;
end;

end.
