/// <summary>Verursacher eines reihenfolgeabhängigen Fehlschlags durch Halbieren der Vorgänger finden, ohne VCL und
/// Windows.</summary>
/// <remarks>
/// Verursacher eines reihenfolgeabhängigen Fehlschlags finden (#2400), ohne VCL, Windows und Open Tools API, auch
/// unter FPC prüfbar: Ein Test ist allein grün, im Gesamtlauf rot, weil ein Test davor Zustand hinterlässt (Unit-
/// Variable, Singleton, Datei). Die Suche halbiert die Menge der Vorgänger:
/// - DUnitX führt jede Teilmenge in derselben festen Reihenfolge aus (Fixtures nach Namen, Tests in der Reihenfolge der
///   Deklaration); die Reihenfolge muss darum nicht erzwungen werden. Jeder Lauf nennt eine Menge von Vorgängern und
///   den Zieltest; nur dessen Ergebnis zählt (rot oder nicht).
/// - Vorprüfung: Der Zieltest allein muss grün sein (sonst kein Reihenfolgeproblem: FailsAlone) und mit allen
/// Vorgängern
///   rot (sonst NotReproducible). War die Reihenfolge im Bericht nicht die des Laufs, kommen einmal die Tests nach dem
///   Zieltest hinzu (Widened).
/// - Halbieren: Ist die erste Hälfte mit dem Zieltest rot, bleibt sie, sonst gilt die zweite als Hälfte des einzelnen
///   Verursachers, ohne sie zu laufen (ein Lauf je Stufe, bei 2 000 Vorgängern 11). Die Gegenprobe des einen
///   übrigen Tests bestätigt es (Culprit).
/// - Fällt die Gegenprobe grün aus, wirken mehrere Tests zusammen: die vollständige Suche nach der kleinsten Gruppe
///   (Atlas.IDE.Tests.Testing.Internals.BisectGroup), mit allen bisherigen Ergebnissen.
/// - Wiederholung je Schritt (1 bis cMaxRepeats): Ein Schritt ist rot, sobald ein Lauf rot war; so findet die Suche
///   auch einen Verursacher, der nur manchmal wirkt.
/// Der Aufrufer fragt NextNames, führt den Lauf aus und meldet das Ergebnis mit Report.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Bisect;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Tests.Testing.Internals.BisectGroup;

type
{$SCOPEDENUMS ON}
  /// <summary>Wozu der nächste Lauf dient.</summary>
  TAtlasBisectStep = (
    /// <summary>Zieltest allein.</summary>
    Alone,
    /// <summary>Alle Vorgänger und der Zieltest.</summary>
    Everything,
    /// <summary>Erste Hälfte der Kandidaten.</summary>
    Narrow,
    /// <summary>Der eine übrige Test.</summary>
    Verify,
    /// <summary>Vollständige Suche nach der kleinsten Gruppe.</summary>
    Search,
    /// <summary>Gegenprobe der Gruppe.</summary>
    Confirm,
    /// <summary>Beendet.</summary>
    Done);
{$SCOPEDENUMS OFF}

  TAtlasTestBisect = class
  public const
    /// <summary>Höchstens so viele Läufe je Schritt.</summary>
    cMaxRepeats = 3;
  private const
    cHalves = 2;
  private
    FTarget: string;
    FAfter: TArray<string>;
    FRepeats: Integer;
    FStep: TAtlasBisectStep;
    FOutcome: TAtlasBisectOutcome;
    /// <summary>Kandidaten der Suche: die Vorgänger, nach dem Verbreitern auch die Tests nach dem Zieltest.</summary>
    FAll: TArray<string>;
    FWidened: Boolean;
    /// <summary>Menge, von der die Suche weiß, dass der Zieltest mit ihr rot ist.</summary>
    FCandidates: TArray<string>;
    /// <summary>Kandidaten des laufenden Schritts (ohne Zieltest).</summary>
    FCurrent: TArray<string>;
    FCulprits: TArray<string>;
    /// <summary>Läufe des laufenden Schritts, die schon grün waren.</summary>
    FGreenRuns: Integer;
    FRuns: Integer;
    /// <summary>Ergebnis je Menge von Kandidaten (True = der Zieltest war rot).</summary>
    FResults: TDictionary<string, Boolean>;
    /// <summary>Die vollständige Suche nach der kleinsten Gruppe, sobald sie nötig ist.</summary>
    FGroup: TAtlasBisectGroup;
    /// <summary>Suche mit dem Ausgang AOutcome beenden.</summary>
    procedure Finish(AOutcome: TAtlasBisectOutcome);
    /// <summary>Schritt AStep mit den Tests ANames als nächsten Lauf merken.</summary>
    procedure Remember(AStep: TAtlasBisectStep; const ANames: TArray<string>);
    /// <summary>Ergebnis ARed des letzten Laufs nach dem aktuellen Schritt auswerten.</summary>
    procedure Conclude(ARed: Boolean);
    /// <summary>Ergebnis des Laufs „Zieltest allein“: rot heißt, er scheitert auch allein; sonst alle Vorgänger
    /// mitlaufen lassen.</summary>
    procedure ConcludeAlone(ARed: Boolean);
    /// <summary>Ergebnis des Laufs mit allen Vorgängern: rot startet das Halbieren, grün beendet die Suche ohne
    /// Verursacher.</summary>
    procedure ConcludeEverything(ARed: Boolean);
    /// <summary>Ergebnis eines Laufs mit einer Hälfte: rot behält sie, grün die andere; dann weiter
    /// halbieren.</summary>
    procedure ConcludeNarrow(ARed: Boolean);
    /// <summary>Ergebnis der Gegenprobe: rot bestätigt die Verursacher, sonst folgt die Suche nach einer
    /// Gruppe.</summary>
    procedure ConcludeVerify(ARed: Boolean);
    /// <summary>Ergebnis eines Laufs der Gruppensuche melden und die Suche fortsetzen.</summary>
    procedure ConcludeSearch(ARed: Boolean);
    /// <summary>Nach dem roten Lauf mit allen Kandidaten: halbieren; bei einem Kandidaten gleich der Verursacher.
    /// </summary>
    procedure StartNarrowing;
    /// <summary>Der nächste Lauf der Gruppensuche, oder ihr Ende.</summary>
    procedure ContinueSearch;
  public
    /// <summary>ATarget ist der Zieltest (voller Name wie für --run), ABefore die Tests vor ihm im roten Lauf in
    /// dessen Reihenfolge, AAfter die danach; ARepeats Läufe je Schritt (1 bis cMaxRepeats).</summary>
    constructor Create(const ATarget: string; const ABefore, AAfter: TArray<string>; ARepeats: Integer);
    destructor Destroy; override;
    /// <summary>Namen für --run im nächsten Lauf: die Kandidaten in ihrer Reihenfolge, der Zieltest zuletzt. False,
    /// wenn die Suche beendet ist.</summary>
    function NextNames(out ANames: TArray<string>): Boolean;
    /// <summary>Ergebnis des letzten Laufs: war der Zieltest rot? Nach dem Ende ohne Wirkung.</summary>
    procedure Report(ATargetFailed: Boolean);
    /// <summary>Suche abbrechen; sie lässt nichts zurück.</summary>
    procedure Cancel;
    /// <summary>Ist die Suche beendet?</summary>
    function Finished: Boolean;
    /// <summary>Voller Name des Zieltests.</summary>
    property Target: string read FTarget;
    /// <summary>Ausgang der Suche; gilt, sobald Finished.</summary>
    property Outcome: TAtlasBisectOutcome read FOutcome;
    /// <summary>Verursacher bzw. gefundene Gruppe, in der Reihenfolge der Läufe; leer ohne.</summary>
    property Culprits: TArray<string> read FCulprits;
    /// <summary>Wozu der nächste Lauf dient.</summary>
    property Step: TAtlasBisectStep read FStep;
    /// <summary>Ausgeführte Läufe.</summary>
    property Runs: Integer read FRuns;
    /// <summary>Läufe, die insgesamt zu erwarten sind (ohne Wiederholungen): bisherige und noch nötige.</summary>
    function Planned: Integer;
    /// <summary>Kandidaten, unter denen der Verursacher gesucht wird.</summary>
    function Candidates: Integer;
    /// <summary>Kandidaten im nächsten Lauf (ohne den Zieltest).</summary>
    function CurrentCount: Integer;
    /// <summary>Kamen die Tests nach dem Zieltest hinzu (die Reihenfolge im Bericht stimmte nicht)?</summary>
    property Widened: Boolean read FWidened;
  end;

implementation

uses
  System.Math;

{ TAtlasTestBisect }

constructor TAtlasTestBisect.Create(const ATarget: string; const ABefore, AAfter: TArray<string>; ARepeats: Integer);
begin
  inherited Create;
  FTarget := ATarget;
  FRepeats := EnsureRange(ARepeats, 1, cMaxRepeats);
  FResults := TDictionary<string, Boolean>.Create;
  FAll := TAtlasBisectSets.Unique(ABefore, TArray<string>.Create(ATarget));
  FAfter := TAtlasBisectSets.Unique(AAfter, FAll + [ATarget]);
  FOutcome := TAtlasBisectOutcome.Running;
  FStep := TAtlasBisectStep.Alone;
  if (Length(FAll) = 0) and (Length(FAfter) = 0) then
  begin
    Finish(TAtlasBisectOutcome.NoPredecessors);
    Exit;
  end;
  if Length(FAll) = 0 then
  begin
    // Laut Bericht lief nichts vor dem Zieltest: gleich mit den Tests danach suchen.
    FAll := FAfter;
    FAfter := nil;
    FWidened := True;
  end;
end;

destructor TAtlasTestBisect.Destroy;
begin
  FGroup.Free;
  FResults.Free;
  inherited Destroy;
end;

procedure TAtlasTestBisect.Finish(AOutcome: TAtlasBisectOutcome);
begin
  FOutcome := AOutcome;
  FStep := TAtlasBisectStep.Done;
  FCurrent := nil;
end;

procedure TAtlasTestBisect.Remember(AStep: TAtlasBisectStep; const ANames: TArray<string>);
begin
  FStep := AStep;
  FCurrent := ANames;
  FGreenRuns := 0;
end;

function TAtlasTestBisect.NextNames(out ANames: TArray<string>): Boolean;
begin
  ANames := nil;
  Result := FStep <> TAtlasBisectStep.Done;
  if not Result then
  begin
    Exit;
  end;
  if FStep = TAtlasBisectStep.Alone then
  begin
    FCurrent := nil;
  end;
  ANames := FCurrent + [FTarget];
end;

procedure TAtlasTestBisect.Report(ATargetFailed: Boolean);
begin
  if FStep = TAtlasBisectStep.Done then
  begin
    Exit;
  end;
  Inc(FRuns);
  if not ATargetFailed and (FGreenRuns + 1 < FRepeats) then
  begin
    // Noch ein Lauf desselben Schritts.
    Inc(FGreenRuns);
    Exit;
  end;
  FGreenRuns := 0;
  Conclude(ATargetFailed);
end;

procedure TAtlasTestBisect.Cancel;
begin
  if FStep <> TAtlasBisectStep.Done then
  begin
    Finish(TAtlasBisectOutcome.Cancelled);
  end;
end;

function TAtlasTestBisect.Finished: Boolean;
begin
  Result := FStep = TAtlasBisectStep.Done;
end;

procedure TAtlasTestBisect.Conclude(ARed: Boolean);
begin
  case FStep of
    TAtlasBisectStep.Alone:
      ConcludeAlone(ARed);
    TAtlasBisectStep.Everything:
      ConcludeEverything(ARed);
    TAtlasBisectStep.Narrow:
      ConcludeNarrow(ARed);
    TAtlasBisectStep.Verify:
      ConcludeVerify(ARed);
    TAtlasBisectStep.Search,
    TAtlasBisectStep.Confirm:
      ConcludeSearch(ARed);
    TAtlasBisectStep.Done:
      ;
  end;
end;

procedure TAtlasTestBisect.ConcludeAlone(ARed: Boolean);
begin
  if ARed then
  begin
    Finish(TAtlasBisectOutcome.FailsAlone);
    Exit;
  end;
  Remember(TAtlasBisectStep.Everything, FAll);
end;

procedure TAtlasTestBisect.ConcludeEverything(ARed: Boolean);
begin
  FResults.AddOrSetValue(TAtlasBisectSets.KeyOf(FCurrent), ARed);
  if ARed then
  begin
    StartNarrowing;
    Exit;
  end;
  if not FWidened and (Length(FAfter) > 0) then
  begin
    // Die Reihenfolge im Bericht war nicht die des Laufs: noch einmal mit den Tests nach dem Zieltest.
    FAll := FAll + FAfter;
    FAfter := nil;
    FWidened := True;
    Remember(TAtlasBisectStep.Everything, FAll);
    Exit;
  end;
  Finish(TAtlasBisectOutcome.NotReproducible);
end;

procedure TAtlasTestBisect.StartNarrowing;
begin
  FCandidates := FAll;
  if Length(FCandidates) = 1 then
  begin
    // Der Lauf mit allen Vorgängern war schon der mit dem einen Test.
    FCulprits := FCandidates;
    Finish(TAtlasBisectOutcome.Culprit);
    Exit;
  end;
  Remember(TAtlasBisectStep.Narrow, TAtlasBisectSets.Chunk(FCandidates, cHalves, 0));
end;

procedure TAtlasTestBisect.ConcludeNarrow(ARed: Boolean);
begin
  FResults.AddOrSetValue(TAtlasBisectSets.KeyOf(FCurrent), ARed);
  if ARed then
  begin
    FCandidates := FCurrent;
  end
  else
  begin
    // Ein einzelner Verursacher liegt dann in der zweiten Hälfte; geprüft wird er am Ende.
    FCandidates := TAtlasBisectSets.Chunk(FCandidates, cHalves, 1);
  end;
  if Length(FCandidates) > 1 then
  begin
    Remember(TAtlasBisectStep.Narrow, TAtlasBisectSets.Chunk(FCandidates, cHalves, 0));
    Exit;
  end;
  Remember(TAtlasBisectStep.Verify, FCandidates);
end;

procedure TAtlasTestBisect.ConcludeVerify(ARed: Boolean);
begin
  FResults.AddOrSetValue(TAtlasBisectSets.KeyOf(FCurrent), ARed);
  if ARed then
  begin
    FCulprits := FCurrent;
    Finish(TAtlasBisectOutcome.Culprit);
    Exit;
  end;
  // Der Test allein genügt nicht: mehrere Tests wirken zusammen.
  FreeAndNil(FGroup);
  FGroup := TAtlasBisectGroup.Create(FResults, FAll);
  ContinueSearch;
end;

procedure TAtlasTestBisect.ConcludeSearch(ARed: Boolean);
begin
  FGroup.Report(ARed);
  ContinueSearch;
end;

procedure TAtlasTestBisect.ContinueSearch;
var
  mNames: TArray<string>;
begin
  if not FGroup.Next(mNames) then
  begin
    FCulprits := FGroup.Culprits;
    Finish(FGroup.Outcome);
    Exit;
  end;
  if FGroup.Confirming then
  begin
    Remember(TAtlasBisectStep.Confirm, mNames);
    Exit;
  end;
  Remember(TAtlasBisectStep.Search, mNames);
end;

function TAtlasTestBisect.Planned: Integer;
var
  mRemaining: Integer;
begin
  mRemaining := 0;
  case FStep of
    TAtlasBisectStep.Alone:
      mRemaining := 2 + TAtlasBisectSets.HalvingsOf(Length(FAll)) + 1;
    TAtlasBisectStep.Everything:
      mRemaining := 1 + TAtlasBisectSets.HalvingsOf(Length(FAll)) + 1;
    TAtlasBisectStep.Narrow:
      mRemaining := TAtlasBisectSets.HalvingsOf(Length(FCandidates)) + 1;
    TAtlasBisectStep.Verify,
    TAtlasBisectStep.Search,
    TAtlasBisectStep.Confirm:
      mRemaining := 1;
    TAtlasBisectStep.Done:
      ;
  end;
  Result := FRuns + mRemaining;
end;

function TAtlasTestBisect.Candidates: Integer;
begin
  Result := Length(FAll);
end;

function TAtlasTestBisect.CurrentCount: Integer;
begin
  Result := Length(FCurrent);
  if FStep = TAtlasBisectStep.Alone then
  begin
    Result := 0;
  end;
end;

end.
