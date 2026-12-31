/// <summary>Marke „getestet von“ hinter dem Kopf jeder Methode und „n von m Methoden getestet“ an der Unit.</summary>
/// <remarks>
/// Marke „getestet von“ (#1778) hinter dem Kopf jeder Methode einer normalen
/// Unit: „3 Tests · bestanden“ (IAtlasTestsLensModel; die Ansicht zeichnet sie).
/// - Fragen: Der Takt der Ansicht meldet den oberen Editor. Nach einer Tipp-Pause
///   fragt der Ablauf den laufenden Server im Hintergrund (atlas/coveredBy mit dem
///   Text des Editors, Tiefe tests.coveredBy.depth, private Methoden nach
///   tests.coveredBy.private). Testunits (DUnitX-Fixtures, lokal erkannt)
///   fragt er nicht. Ohne laufenden Server versucht er es später erneut.
/// - Beschriften: hinter dem Ende der Kopfzeile der Stand wie bei der Test-Lens
///   (#69, #1762): grün erst, wenn jeder Test bestand, gelb bei Teilstand,
///   rot bei einem Fehlschlag; ohne Test grau „kein Test · Test anlegen“.
///   Stößt der Server an eine Grenze, steht „(unvollständig)“ dabei. Wurde
///   ein Test seit seinem Lauf geändert (tests.stale, #1770), zeigt die Marke
///   den alten Stand grau und kursiv mit „(veraltet)“ wie die Test-Lens.
/// - Klick: Linksklick führt genau diese Tests aus (--run); ohne Test öffnet
///   bzw. legt er die Testunit an („Zur Testunit wechseln“ von Base).
///   Strg+Klick zeigt die Tests als Liste; ein Eintrag springt zum Test.
/// Abschaltbar über codeLens.coveredBy und „Tests ausführen“ (TestRun);
/// Anker für das Ausblenden am Element (#628) ist der Name der Methode.
/// Dieselbe Antwort trägt die Marke „n von m Methoden getestet“ an der
/// unit-Zeile (#1783, TAtlasTestsUntestedMarks, codeLens.untested): gelb unter
/// tests.untested.warnPercent, sonst grau; ein Klick zeigt ein Menü mit den
/// ungetesteten Methoden (Eintrag springt zum Kopf) und „Test anlegen“. Gezählt
/// werden Methoden, die ein Test aufruft; das sagt der Hinweis im Menü, es ist
/// keine Abdeckungsmessung. Anker ist der Name der Unit. Die Anfrage läuft,
/// solange eine der beiden Marken an ist.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.CoveredByMarks;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tests.Testing.Contract.Lens,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.CoveredBy,
  Atlas.IDE.Tests.Testing.Internals.Runner;

type
  /// <summary>Scope des Moduls für Serveranfragen; nil, solange es nicht angemeldet ist.</summary>
  TAtlasCoveredByScopeFunc = reference to function: IAtlasModuleScope;

  TAtlasTestsCoveredByMarks = class(TInterfacedObject, IAtlasTestsLensModel)
  private type
    /// <summary>Lebt, solange der Ablauf lebt; Antwort und eingereihter Klick prüfen es. Generation zählt jede
    /// Anfrage: eine ältere Antwort zählt nicht mehr.</summary>
    TState = class(TInterfacedObject)
    public
      Alive: Boolean;
      Generation: Integer;
    end;
    /// <summary>Datei und Text, zu denen Covered gehört.</summary>
    TShown = record
      FileName: string;
      Text: string;
      Covered: TAtlasCoveredUnit;
    end;
  private const
    cQuietMs = 800;
    cTimeoutMs = 20000;
    /// <summary>Kopf des Menüs der ungetesteten Methoden: Überschrift, Hinweis, Trennlinie.</summary>
    cUntestedHead = 3;
  private
    FTests: TAtlasIdeTests;
    FScopeOf: TAtlasCoveredByScopeFunc;
    FRepaint: TProc;
    /// <summary>Veraltete Tests einer Testunit (#1770) und deren Schlüssel für die gezeigte Unit.</summary>
    FStaleKeys: TAtlasTestStaleKeys;
    FStale: TArray<string>;
    FState: TState;
    FStateRef: IInterface;
    FFileName: string;
    FText: string;
    FChangedAt: UInt64;
    FAsked: TAtlasCoveredByAsked;
    /// <summary>Gezeigter Stand: Datei, Text und die Antwort dazu.</summary>
    FShown: TShown;
    FVersion: Integer;
    FShowing: Boolean;
    /// <summary>Ungetestete Methoden des letzten Menüs (#1783).</summary>
    FListed: TArray<TAtlasCoveredMethod>;
    /// <summary>Tests des letzten Menüs „getestet von“.</summary>
    FListedTests: TArray<TAtlasCoveredTest>;
    /// <summary>Server fragen, wenn sich Datei, Text oder Einstellungen geändert haben.</summary>
    procedure AskIfChanged(const ASettings: TAtlasPluginSettings);
    /// <summary>Server im Hintergrund nach den Tests der Methoden des gemerkten Texts fragen.</summary>
    procedure Ask(const ASettings: TAtlasPluginSettings);
    /// <summary>Antwort AJson der Anfrage AGeneration für AFileName und AText übernehmen; veraltete Antworten
    /// verfallen.</summary>
    procedure Answered(AGeneration: Integer; const AFileName, AText, AJson: string);
    /// <summary>Gezeigte Marken vergessen und neu zeichnen lassen.</summary>
    procedure Clear;
    /// <summary>Veraltete Ergebnisse (#1770) der Tests aller Marken neu bestimmen; nicht während eines Laufs.
    /// </summary>
    procedure UpdateStale;
    /// <summary>Beschriftung der Marke von AMethod mit Farbe ATone; AStale: ein Ergebnis ist veraltet.</summary>
    function Caption(const AMethod: TAtlasCoveredMethod; out ATone: TAtlasTestLensTone; out AStale: Boolean): string;
    /// <summary>Stand der Tests ATests aus den Ergebnissen der Läufe zusammenzählen.</summary>
    function TallyOf(const ATests: TArray<TAtlasCoveredTest>): TAtlasTestTally;
    /// <summary>Klick auf die Marke AMethod (eingereiht, nach dem Mausereignis).</summary>
    procedure Clicked(const AMethod: TAtlasCoveredMethod; AList: Boolean; const AAt: TPoint);
    /// <summary>Gewählten Test AIndex aus der Liste öffnen; Eintrag 0 ist die Überschrift.</summary>
    procedure TestChosen(AIndex: Integer);
    /// <summary>Gewählte Methode AIndex aus der Liste der ungetesteten öffnen.</summary>
    procedure UntestedChosen(AIndex: Integer);
    /// <summary>Menü der ungetesteten Methoden an AAt (#1783).</summary>
    procedure ShowUntested(const AAt: TPoint);
    /// <summary>AAction nach dem Mausereignis, solange der Ablauf lebt.</summary>
    procedure Queue(const AAction: TProc);
  public
    /// <summary>ATests gehört dem Aufrufer und lebt länger als dieser Ablauf; AScopeOf liefert den Scope des Moduls,
    /// AStaleKeys die Tests mit veraltetem Ergebnis (#1770, nil = keine), ARepaint lässt den oberen Editor neu
    /// zeichnen.</summary>
    constructor Create(ATests: TAtlasIdeTests; const AScopeOf: TAtlasCoveredByScopeFunc;
      const AStaleKeys: TAtlasTestStaleKeys; const ARepaint: TProc);
    destructor Destroy; override;
    /// <summary>Server fragen? codeLens.coveredBy oder codeLens.untested, TestRun und Code Lens nicht gesperrt.
    /// </summary>
    class function AskWanted(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <inheritdoc/>
    procedure Tick(const AFileName, AText: string);
    /// <inheritdoc/>
    function Wanted: Boolean;
    /// <inheritdoc/>
    function Showing: Boolean;
    /// <inheritdoc/>
    function FileName: string;
    /// <inheritdoc/>
    function Count: Integer;
    /// <inheritdoc/>
    function ItemAt(ALine: Integer; const ALineText: string): Integer;
    /// <inheritdoc/>
    function Item(AIndex: Integer): TAtlasTestLensItem;
    /// <inheritdoc/>
    procedure Click(AIndex: Integer; AButton: TAtlasTestLensButton; AList: Boolean; const AAt: TPoint);
    /// <summary>Marke „n von m Methoden getestet“ (#1783) derselben Antwort.</summary>
    function UntestedModel: IAtlasTestsLensModel;
  end;

  /// <summary>Marke „n von m Methoden getestet“ an der unit-Zeile (#1783): eine Marke aus der Antwort von
  /// TAtlasTestsCoveredByMarks; ihr Takt tut nichts (fragen tut die Marke „getestet von“).</summary>
  TAtlasTestsUntestedMarks = class(TInterfacedObject, IAtlasTestsLensModel)
  private
    FOwner: TAtlasTestsCoveredByMarks;
    FOwnerRef: IAtlasTestsLensModel;
    /// <summary>Zeile der Marke „n von m Methoden getestet“; -1, wenn sie nicht gezeigt wird.</summary>
    function UnitLine: Integer;
  public
    /// <summary>Marke an AOwner anlegen; sie hält den Ablauf „getestet von“, solange sie lebt.</summary>
    constructor Create(AOwner: TAtlasTestsCoveredByMarks);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Tick(const AFileName, AText: string);
    /// <inheritdoc/>
    function Wanted: Boolean;
    /// <inheritdoc/>
    function Showing: Boolean;
    /// <inheritdoc/>
    function FileName: string;
    /// <inheritdoc/>
    function Count: Integer;
    /// <inheritdoc/>
    function ItemAt(ALine: Integer; const ALineText: string): Integer;
    /// <inheritdoc/>
    function Item(AIndex: Integer): TAtlasTestLensItem;
    /// <inheritdoc/>
    procedure Click(AIndex: Integer; AButton: TAtlasTestLensButton; AList: Boolean; const AAt: TPoint);
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Untested,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Texts;

const
  cSwitchTestUnit = 'Atlas.SwitchTestUnit';

{ Hilfen }

function UriToPath(AUri: string): string;
begin
  Result := TLspSessionJson.UriToPath(AUri);
end;

/// <summary>Abbruch der Anfrage: Ablauf weg oder eine neuere Anfrage gestellt; eigene Routine, damit die Referenz
/// nur AState und AGeneration einfängt.</summary>
function CancelledFor(const AState: IInterface; AGeneration: Integer): TFunc<Boolean>;
var
  mState: IInterface;
  mGeneration: Integer;
begin
  mState := AState;
  mGeneration := AGeneration;
  Result :=
    function: Boolean
    var
      mObject: TObject;
    begin
      mObject := mState as TObject;
      Result := not TAtlasTestsCoveredByMarks.TState(mObject).Alive or
        (TAtlasTestsCoveredByMarks.TState(mObject).Generation <> mGeneration);
    end;
end;

/// <summary>AAction nach dem Mausereignis, solange AState lebt; eigene Routine, damit die Referenz nur ihre
/// Parameter einfängt.</summary>
procedure QueueWhileAlive(const AState: IInterface; const AAction: TProc);
var
  mState: IInterface;
  mAction: TProc;
begin
  mState := AState;
  mAction := AAction;
  TAtlasMainThread.ForceQueue(TAtlasFeature.CodeLens,
    procedure
    begin
      if TAtlasTestsCoveredByMarks.TState(mState as TObject).Alive then
      begin
        mAction();
      end;
    end);
end;

{ TAtlasTestsCoveredByMarks }

constructor TAtlasTestsCoveredByMarks.Create(ATests: TAtlasIdeTests; const AScopeOf: TAtlasCoveredByScopeFunc;
  const AStaleKeys: TAtlasTestStaleKeys; const ARepaint: TProc);
begin
  inherited Create;
  FTests := ATests;
  FScopeOf := AScopeOf;
  FStaleKeys := AStaleKeys;
  FRepaint := ARepaint;
  FState := TState.Create;
  FState.Alive := True;
  FStateRef := FState;
  FVersion := -1;
end;

destructor TAtlasTestsCoveredByMarks.Destroy;
begin
  FState.Alive := False;
  FStateRef := nil;
  FScopeOf := nil;
  FStaleKeys := nil;
  FRepaint := nil;
  FListed := nil;
  FListedTests := nil;
  inherited Destroy;
end;

class function TAtlasTestsCoveredByMarks.AskWanted(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := (TAtlasCoveredBy.Wanted(ASettings) or TAtlasUntested.Wanted(ASettings)) and
    not TAtlasGuard.Disabled(TAtlasFeature.CodeLens);
end;

procedure TAtlasTestsCoveredByMarks.Tick(const AFileName, AText: string);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  if not AskWanted(mSettings) then
  begin
    Inc(FState.Generation);
    FAsked.FileName := '';
    Clear;
    Exit;
  end;
  if not SameText(ExtractFileExt(AFileName), '.pas') then
  begin
    Exit;
  end;
  if not TPathKeys.Same(FFileName, AFileName) or (FText <> AText) then
  begin
    // Zurück in der gezeigten Unit: Tests können inzwischen geändert sein (#1770).
    if not TPathKeys.Same(FFileName, AFileName) and TPathKeys.Same(AFileName, FShown.FileName) then
    begin
      UpdateStale;
      TAtlasCalls.Call(FRepaint);
    end;
    FFileName := AFileName;
    FText := AText;
    FChangedAt := TAtlasTicks.Now;
  end
  else if TAtlasTicks.Since(FChangedAt) >= cQuietMs then
  begin
    AskIfChanged(mSettings);
  end;
  // Lauf begonnen oder beendet: Stand neu zeichnen.
  if FShowing and (FTests.Version <> FVersion) then
  begin
    FVersion := FTests.Version;
    UpdateStale;
    TAtlasCalls.Call(FRepaint);
  end;
end;

procedure TAtlasTestsCoveredByMarks.AskIfChanged(const ASettings: TAtlasPluginSettings);
var
  mTesting: TAtlasTestingValues;
  mKey: string;
  mStep: TAtlasCoveredByAsk;
begin
  mTesting := TAtlasTestingSettings.From(ASettings);
  mKey := TAtlasCoveredBy.AskKey(mTesting.TestsCoveredByDepth, mTesting.TestsCoveredByPrivate);
  mStep := TAtlasCoveredBy.AskStep(FAsked, FFileName, FText, mKey, TAtlasTicks.Since(FAsked.At));
  if mStep in [TAtlasCoveredByAsk.Skip, TAtlasCoveredByAsk.Wait] then
  begin
    Exit;
  end;
  FAsked.At := TAtlasTicks.Now;
  // Testunits bekommen keine Marken (dort zeigt die Test-Lens den Stand): ohne Anfrage.
  if mStep = TAtlasCoveredByAsk.TestUnit then
  begin
    FAsked.FileName := FFileName;
    FAsked.Text := FText;
    FAsked.Key := mKey;
    Inc(FState.Generation);
    Clear;
    Exit;
  end;
  Ask(ASettings);
  if FAsked.FileName <> '' then
  begin
    FAsked.Key := mKey;
  end;
end;

procedure TAtlasTestsCoveredByMarks.Ask(const ASettings: TAtlasPluginSettings);
var
  mTesting: TAtlasTestingValues;
  mGeneration: Integer;
  mFileName, mText: string;
  mSelf: TAtlasTestsCoveredByMarks;
  mState: IInterface;
begin
  mTesting := TAtlasTestingSettings.From(ASettings);
  FAsked.FileName := '';
  if not Assigned(FScopeOf) then
  begin
    Exit;
  end;
  Inc(FState.Generation);
  mGeneration := FState.Generation;
  mFileName := FFileName;
  mText := FText;
  mSelf := Self;
  mState := FStateRef;
  if TAtlasTestsHost.RunRequestAsync(FScopeOf(), TAtlasFeature.CodeLens,
    TAtlasTestsServerRequest.Create(TAtlasCoveredBy.cMethod,
    TAtlasCoveredBy.Params(TLspSessionJson.PathToUri(mFileName), FText, mTesting.TestsCoveredByDepth,
    mTesting.TestsCoveredByPrivate), cTimeoutMs, CancelledFor(mState, mGeneration)),
    procedure(AJson: string)
    begin
      // Der Ablauf kann vor der Antwort gehen (Tests ausführen aus): dann nichts mehr anfassen (Regel 3).
      if TState(mState as TObject).Alive then
      begin
        mSelf.Answered(mGeneration, mFileName, mText, AJson);
      end;
    end) then
  begin
    FAsked.FileName := FFileName;
    FAsked.Text := FText;
  end;
end;

procedure TAtlasTestsCoveredByMarks.Answered(AGeneration: Integer; const AFileName, AText, AJson: string);
var
  mUnit: TAtlasCoveredUnit;
begin
  if AGeneration <> FState.Generation then
  begin
    Exit;
  end;
  // Keine Antwort (Zeitgrenze, Fehler): lieber keine Marke als eine falsche; der nächste Text fragt neu.
  if (AJson = '') or not TAtlasCoveredBy.FromJson(AJson, UriToPath, mUnit) or mUnit.IsTestUnit then
  begin
    Clear;
    Exit;
  end;
  FShown.FileName := AFileName;
  FShown.Text := AText;
  FShown.Covered := mUnit;
  FShowing := Length(mUnit.Methods) > 0;
  FVersion := FTests.Version;
  UpdateStale;
  TAtlasCalls.Call(FRepaint);
end;

procedure TAtlasTestsCoveredByMarks.Clear;
begin
  FShown.Covered := Default(TAtlasCoveredUnit);
  FStale := nil;
  FShown.FileName := '';
  FShown.Text := '';
  if FShowing then
  begin
    FShowing := False;
    TAtlasCalls.Call(FRepaint);
  end;
end;

function TAtlasTestsCoveredByMarks.TallyOf(const ATests: TArray<TAtlasCoveredTest>): TAtlasTestTally;
var
  mTests: TAtlasIdeTests;
  mStale: TArray<string>;
begin
  mTests := FTests;
  mStale := FStale;
  Result := TAtlasCoveredBy.TallyOf(ATests,
    function(const AUnitName, AFixture, AMethod: string): TAtlasTestTally
    var
      mKey: TAtlasTestKey;
    begin
      mKey := Default(TAtlasTestKey);
      mKey.Method := AMethod;
      Result := mTests.Report.TallyOf(AUnitName, AFixture, TArray<TAtlasTestKey>.Create(mKey),
        TAtlasTestRun.StaleOf(mStale, AUnitName, AFixture));
    end);
end;

procedure TAtlasTestsCoveredByMarks.UpdateStale;
begin
  FStale := nil;
  if not Assigned(FStaleKeys) or not FShowing or FTests.Busy then
  begin
    Exit;
  end;
  FStale := TAtlasCoveredBy.StaleKeysOf(FShown.Covered.AllTests, TAtlasIdeFiles.LineReader(), FStaleKeys);
end;

/// <summary>Beschriftung ACount mit dem Stand ATally; ATone wird grün, rot oder gelb, ohne Ergebnis bleibt sie.
/// </summary>
function WithStatus(const ACount: string; const ATally: TAtlasTestTally; var ATone: TAtlasTestLensTone): string;
begin
  Result := ACount;
  // Grün, rot, gelb bei Teilstand (#1762), grau bei veraltetem Ergebnis (#1770).
  ATone := TAtlasCoveredBy.ToneOf(ATone, ATally);
  if ATally.Shown = TAtlasTestStatus.Failed then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoveredByFailed, [ACount]);
  end
  else if ATally.Shown = TAtlasTestStatus.Passed then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoveredByPassed, [ACount]);
  end
  else if ATally.Shown = TAtlasTestStatus.Partial then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoveredByPartial, [ACount, ATally.FreshPassed, ATally.Total]);
  end;
  if ATally.IsStale then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsLensStale, [Result]);
  end;
end;

function TAtlasTestsCoveredByMarks.Caption(const AMethod: TAtlasCoveredMethod; out ATone: TAtlasTestLensTone;
  out AStale: Boolean): string;
var
  mTally: TAtlasTestTally;
  mCount: TAtlasCoveredByCount;
begin
  AStale := False;
  mCount := TAtlasCoveredBy.CountOf(Length(AMethod.Tests));
  if mCount = TAtlasCoveredByCount.None then
  begin
    ATone := TAtlasTestLensTone.Muted;
    Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.CoveredByNone);
  end
  else
  begin
    ATone := TAtlasTestLensTone.Accent;
    if mCount = TAtlasCoveredByCount.One then
    begin
      Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.CoveredByOne);
    end
    else
    begin
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoveredByMany, [Length(AMethod.Tests)]);
    end;
    // Während eines Laufs nur die Zahl: der Stand kommt danach.
    if not FTests.Busy then
    begin
      mTally := TallyOf(AMethod.Tests);
      AStale := mTally.IsStale;
      Result := WithStatus(Result, mTally, ATone);
    end;
  end;
  if FShown.Covered.Incomplete then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoveredByIncomplete, [Result]);
  end;
end;

function TAtlasTestsCoveredByMarks.Wanted: Boolean;
begin
  Result := TAtlasCoveredBy.Wanted(TAtlasSettings.Current) and AskWanted(TAtlasSettings.Current);
end;

function TAtlasTestsCoveredByMarks.Showing: Boolean;
begin
  Result := FShowing;
end;

function TAtlasTestsCoveredByMarks.FileName: string;
begin
  Result := FShown.FileName;
end;

function TAtlasTestsCoveredByMarks.Count: Integer;
begin
  Result := Length(FShown.Covered.Methods);
end;

function TAtlasTestsCoveredByMarks.ItemAt(ALine: Integer; const ALineText: string): Integer;
begin
  Result := FShown.Covered.MethodAt(ALine);
  // Text seit der Antwort verschoben: keine Marke an einer Zeile ohne den Namen der Methode.
  if (Result >= 0) and not TAtlasCoveredBy.HeaderShows(FShown.Covered.Methods[Result].Name, ALineText) then
  begin
    Result := -1;
  end;
end;

function TAtlasTestsCoveredByMarks.Item(AIndex: Integer): TAtlasTestLensItem;
var
  mTone: TAtlasTestLensTone;
  mStale: Boolean;
begin
  Result := Default(TAtlasTestLensItem);
  if (AIndex < 0) or (AIndex > High(FShown.Covered.Methods)) then
  begin
    Exit;
  end;
  Result.Line := FShown.Covered.Methods[AIndex].Line;
  Result.Anchor := FShown.Covered.Methods[AIndex].Name;
  Result.Pills[TAtlasTestLensButton.Run].Caption := Caption(FShown.Covered.Methods[AIndex], mTone, mStale);
  Result.Pills[TAtlasTestLensButton.Run].Tone := mTone;
  // Veraltet (#1770): kursiv wie die Test-Lens.
  Result.Italic := mStale;
end;

procedure TAtlasTestsCoveredByMarks.Queue(const AAction: TProc);
begin
  QueueWhileAlive(FStateRef, AAction);
end;

procedure TAtlasTestsCoveredByMarks.Click(AIndex: Integer; AButton: TAtlasTestLensButton; AList: Boolean;
  const AAt: TPoint);
var
  mSelf: TAtlasTestsCoveredByMarks;
  mMethod: TAtlasCoveredMethod;
  mList: Boolean;
  mAt: TPoint;
begin
  if (AIndex < 0) or (AIndex > High(FShown.Covered.Methods)) or not Wanted then
  begin
    Exit;
  end;
  mSelf := Self;
  mMethod := FShown.Covered.Methods[AIndex];
  mList := AList;
  mAt := AAt;
  // Erst nach dem Mausereignis: der Editor setzt sonst den Cursor danach.
  Queue(
    procedure
    begin
      mSelf.Clicked(mMethod, mList, mAt);
    end);
end;

procedure TAtlasTestsCoveredByMarks.Clicked(const AMethod: TAtlasCoveredMethod; AList: Boolean; const AAt: TPoint);
var
  mTests: TAtlasIdeTests;
  mFileName: string;
  mNames, mCaptions: TArray<string>;
  mEnabled: TArray<Boolean>;
  mIndex: Integer;
begin
  case TAtlasCoveredBy.ClickOf(Length(AMethod.Tests), AList) of
    TAtlasCoveredByClick.SwitchTestUnit:
      // Kein Test: Testunit öffnen bzw. anlegen wie „Zur Testunit wechseln“.
      TAtlasTestsHost.ExecuteCommand(cSwitchTestUnit);
    TAtlasCoveredByClick.List:
      begin
        // Liste der Tests (Strg+Klick): Überschrift und je Test ein Eintrag, der zum Kopf der Testmethode springt.
        FListedTests := AMethod.Tests;
        SetLength(mCaptions, Length(AMethod.Tests) + 1);
        SetLength(mEnabled, Length(mCaptions));
        mCaptions[0] := TAtlasTestsStrings.Text(TAtlasTestsTextId.CoveredByListTitle);
        mEnabled[0] := False;
        for mIndex := 0 to High(AMethod.Tests) do
        begin
          mCaptions[mIndex + 1] := AMethod.Tests[mIndex].Name;
          mEnabled[mIndex + 1] := True;
        end;
        TAtlasTestsHost.Dialogs.PopupMenu(AAt, mCaptions, mEnabled, TestChosen);
      end;
  else
    mTests := FTests;
    mFileName := AMethod.Tests[0].FileName;
    mNames := TAtlasCoveredBy.RunNames(AMethod.Tests);
    TAtlasGuard.Run(TAtlasFeature.Build,
      procedure
      begin
        mTests.RunTests(mFileName, mNames, False);
      end);
  end;
end;

procedure TAtlasTestsCoveredByMarks.TestChosen(AIndex: Integer);
begin
  // Eintrag 0 ist die Überschrift.
  if (AIndex >= 1) and (AIndex - 1 <= High(FListedTests)) then
  begin
    TAtlasIdeNavigation.GoToLocation(FListedTests[AIndex - 1].FileName, FListedTests[AIndex - 1].Line, 0);
  end;
end;

procedure TAtlasTestsCoveredByMarks.ShowUntested(const AAt: TPoint);
var
  mMethod: TAtlasCoveredMethod;
  mCaptions: TArray<string>;
  mEnabled: TArray<Boolean>;
  mIndex: Integer;
begin
  FListed := nil;
  for mMethod in FShown.Covered.Methods do
  begin
    if Length(mMethod.Tests) = 0 then
    begin
      FListed := FListed + [mMethod];
    end;
  end;
  mCaptions := TArray<string>.Create(TAtlasTestsStrings.Text(TAtlasTestsTextId.UntestedListTitle),
    TAtlasTestsStrings.Text(TAtlasTestsTextId.UntestedListNote), '-');
  mEnabled := TArray<Boolean>.Create(False, False, False);
  for mIndex := 0 to High(FListed) do
  begin
    mCaptions := mCaptions + [FListed[mIndex].Name];
    mEnabled := mEnabled + [True];
  end;
  if Length(FListed) > 0 then
  begin
    mCaptions := mCaptions + ['-'];
    mEnabled := mEnabled + [False];
  end;
  mCaptions := mCaptions + [TAtlasTestsStrings.Text(TAtlasTestsTextId.UntestedCreateTest)];
  mEnabled := mEnabled + [True];
  TAtlasTestsHost.Dialogs.PopupMenu(AAt, mCaptions, mEnabled, UntestedChosen);
end;

procedure TAtlasTestsCoveredByMarks.UntestedChosen(AIndex: Integer);
var
  mMethod: Integer;
begin
  mMethod := AIndex - cUntestedHead;
  if (mMethod >= 0) and (mMethod <= High(FListed)) then
  begin
    TAtlasIdeNavigation.GoToLocation(FShown.FileName, FListed[mMethod].Line, FListed[mMethod].Character);
  end
  else if AIndex > cUntestedHead then
  begin
    // Letzter Eintrag: Testunit öffnen bzw. anlegen wie „Zur Testunit wechseln“.
    TAtlasTestsHost.ExecuteCommand(cSwitchTestUnit);
  end;
end;

function TAtlasTestsCoveredByMarks.UntestedModel: IAtlasTestsLensModel;
begin
  Result := TAtlasTestsUntestedMarks.Create(Self);
end;

{ TAtlasTestsUntestedMarks }

constructor TAtlasTestsUntestedMarks.Create(AOwner: TAtlasTestsCoveredByMarks);
begin
  inherited Create;
  FOwner := AOwner;
  // Hält den Ablauf „getestet von“, solange diese Marke lebt.
  FOwnerRef := AOwner;
end;

destructor TAtlasTestsUntestedMarks.Destroy;
begin
  FOwner := nil;
  FOwnerRef := nil;
  inherited Destroy;
end;

function TAtlasTestsUntestedMarks.UnitLine: Integer;
begin
  Result := -1;
  if TAtlasUntested.Wanted(TAtlasSettings.Current) and
    TAtlasUntested.Shown(FOwner.FShown.Covered.HasTestUnit, Length(FOwner.FShown.Covered.Methods)) then
  begin
    Result := TAtlasUntested.UnitLine(FOwner.FShown.Text);
  end;
end;

procedure TAtlasTestsUntestedMarks.Tick(const AFileName, AText: string);
begin
  // Fragen tut die Marke „getestet von“.
end;

function TAtlasTestsUntestedMarks.Wanted: Boolean;
begin
  Result := TAtlasUntested.Wanted(TAtlasSettings.Current) and
    TAtlasTestsCoveredByMarks.AskWanted(TAtlasSettings.Current);
end;

function TAtlasTestsUntestedMarks.Showing: Boolean;
begin
  Result := FOwner.FShowing;
end;

function TAtlasTestsUntestedMarks.FileName: string;
begin
  Result := FOwner.FShown.FileName;
end;

function TAtlasTestsUntestedMarks.Count: Integer;
begin
  Result := Ord(UnitLine >= 0);
end;

function TAtlasTestsUntestedMarks.ItemAt(ALine: Integer; const ALineText: string): Integer;
begin
  Result := -1;
  // Text seit der Antwort verschoben: keine Marke an einer Zeile ohne „unit“.
  if (ALine >= 0) and (ALine = UnitLine) and (Pos('unit', LowerCase(ALineText)) > 0) then
  begin
    Result := 0;
  end;
end;

function TAtlasTestsUntestedMarks.Item(AIndex: Integer): TAtlasTestLensItem;
var
  mTested, mTotal: Integer;
  mText: string;
begin
  Result := Default(TAtlasTestLensItem);
  Result.Line := UnitLine;
  Result.Anchor := FOwner.FShown.Covered.UnitName;
  mTested := FOwner.FShown.Covered.Tested;
  mTotal := Length(FOwner.FShown.Covered.Methods);
  mText := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.UntestedMark, [mTested, mTotal]);
  if FOwner.FShown.Covered.Incomplete then
  begin
    mText := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoveredByIncomplete, [mText]);
  end;
  Result.Pills[TAtlasTestLensButton.Run].Caption := mText;
  Result.Pills[TAtlasTestLensButton.Run].Tone := TAtlasTestLensTone.Muted;
  if TAtlasUntested.Warn(mTested, mTotal, TAtlasTestingSettings.Current.TestsUntestedWarnPercent) then
  begin
    Result.Pills[TAtlasTestLensButton.Run].Tone := TAtlasTestLensTone.Warn;
  end;
end;

procedure TAtlasTestsUntestedMarks.Click(AIndex: Integer; AButton: TAtlasTestLensButton; AList: Boolean;
  const AAt: TPoint);
var
  mOwner: TAtlasTestsCoveredByMarks;
  mAt: TPoint;
begin
  if (AIndex <> 0) or not Wanted or (UnitLine < 0) then
  begin
    Exit;
  end;
  mOwner := FOwner;
  mAt := AAt;
  // Erst nach dem Mausereignis: der Editor setzt sonst den Cursor danach.
  FOwner.Queue(
    procedure
    begin
      mOwner.ShowUntested(mAt);
    end);
end;

end.
