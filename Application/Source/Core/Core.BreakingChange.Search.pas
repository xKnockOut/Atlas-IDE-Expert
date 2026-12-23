/// <summary>Suche von find_breaking_change: kleinste Menge lokaler Änderungen, die einen Test rot macht (ddmin).
/// </summary>
/// <remarks>
/// Host-Rolle Core: Suche von find_breaking_change (#4003) nach dem Delta-Debugging von Andreas Zeller (ddmin), ohne
/// Dateien, Bau und Testlauf. Die Kandidaten sind die Gruppen gekoppelter Änderungsblöcke (Core.BreakingChange.Blocks),
/// numeriert ab 0. Jeder Lauf (Probe) bekommt die Gruppen, die in der Arbeitskopie stehen bleiben; alle anderen sind
/// zurückgenommen. Zuerst läuft der Test zweimal mit allen Änderungen (er muss stabil rot sein) und einmal ohne sie (er
/// muss grün sein, sonst liegt die Ursache nicht unter den Änderungen). Dann teilt ddmin die rote Menge in Teile und
/// prüft die Teile und, ab drei Teilen, ihre Ergänzungen; ist einer rot, geht es mit ihm weiter, sonst wird feiner
/// geteilt. Eine Teilmenge, die nicht übersetzt (Unresolved), zählt weder als rot noch als grün: Sie führt nie zu einer
/// Ursache, die Suche teilt dann anders. Keine Teilmenge läuft zweimal, auch keine aus einer früheren Suche (AKnown);
/// eine solche zählt nicht als Lauf.</remarks>
unit Core.BreakingChange.Search;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Ergebnis eines Laufs: Test grün, rot oder unbestimmt (Teilmenge übersetzt nicht).</summary>
  TBreakingChangeOutcome = (Green, Red, Unresolved);
  /// <summary>Wie die Suche endet: Ursache gefunden, keine Änderungen, jetziger Stand nicht rot oder nicht stabil rot,
  /// Ausgangsstand nicht grün (Ursache nicht unter den Änderungen), Höchstzahl der Läufe erreicht, abgebrochen.
  /// </summary>
  TBreakingChangeEnd = (Found, NoChanges, NotRed, Flaky, BaseNotGreen, RunLimit, Cancelled);
{$SCOPEDENUMS OFF}

  /// <summary>Stellt die Arbeitskopie mit den Gruppen AKept (aufsteigend) her, baut und lässt den Test laufen.
  /// </summary>
  TBreakingChangeProbe = reference to function(const AKept: TArray<Integer>): TBreakingChangeOutcome;

  /// <summary>Ergebnis AOutcome für die Gruppen AKept aus einer früheren Suche; False, wenn es keines gibt.</summary>
  TBreakingChangeKnown = reference to function(const AKept: TArray<Integer>; out AOutcome: TBreakingChangeOutcome):
    Boolean;

  /// <summary>Ein Lauf: behaltene Gruppen und Ergebnis.</summary>
  TBreakingChangeRun = record
    /// <summary>Behaltene Gruppen, aufsteigend.</summary>
    Kept: TArray<Integer>;
    /// <summary>Ergebnis des Testlaufs.</summary>
    Outcome: TBreakingChangeOutcome;
  end;

  /// <summary>Ergebnis der Suche.</summary>
  TBreakingChangeResult = record
    /// <summary>Wie die Suche endete.</summary>
    Ending: TBreakingChangeEnd;
    /// <summary>Kleinste bekannte rote Menge von Gruppen; bei Found die Ursache.</summary>
    Culprits: TArray<Integer>;
    /// <summary>Alle Läufe in ihrer Reihenfolge.</summary>
    Runs: TArray<TBreakingChangeRun>;
  end;

  /// <summary>Sucht unter Gruppen von Blöcken die kleinste rote Menge (ddmin nach Zeller).</summary>
  TBreakingChangeSearch = class
  public
    /// <summary>Sucht unter ACount Gruppen; AMaxRuns 0 = ohne Grenze; ACancelled nil = ohne Abbruch.</summary>
    class function Run(ACount, AMaxRuns: Integer; const AProbe: TBreakingChangeProbe;
      const ACancelled: TFunc<Boolean>): TBreakingChangeResult; static;
    /// <summary>Wie Run nach einer früheren Suche; was AKnown schon kennt (nil = nichts), läuft nicht noch
    /// einmal und zählt weder für AMaxRuns noch zu den Läufen.</summary>
    class function Resume(ACount, AMaxRuns: Integer; const AProbe: TBreakingChangeProbe;
      const AKnown: TBreakingChangeKnown; const ACancelled: TFunc<Boolean>): TBreakingChangeResult; static;
  end;

implementation

uses
  System.Math,
  System.Generics.Collections;

const
  /// <summary>Feinheit, mit der ddmin beginnt und nach jeder Verkleinerung wieder anfängt.</summary>
  cHalves = 2;

type
  /// <summary>Ein Lauf der Suche mit den bekannten Ergebnissen.</summary>
  TBreakingChangeSearchRun = class
  private
    /// <summary>Zahl der Gruppen.</summary>
    FCount: Integer;
    /// <summary>Höchstzahl der Läufe; 0 = ohne Grenze.</summary>
    FMaxRuns: Integer;
    /// <summary>Baut und testet eine Menge.</summary>
    FProbe: TBreakingChangeProbe;
    /// <summary>Ergebnisse einer früheren Suche; nil = keine.</summary>
    FEarlier: TBreakingChangeKnown;
    /// <summary>Abbruchwunsch; nil = ohne.</summary>
    FCancelled: TFunc<Boolean>;
    /// <summary>Ergebnis, füllt sich während der Suche.</summary>
    FResult: TBreakingChangeResult;
    /// <summary>Ergebnisse nach dem Schlüssel der Menge.</summary>
    FKnown: TDictionary<string, TBreakingChangeOutcome>;
    /// <summary>Höchstzahl erreicht oder abgebrochen? Dann steht das Ende im Ergebnis.</summary>
    function Stopped: Boolean;
    /// <summary>Hat der Aufrufer abgebrochen? Dann steht das Ende im Ergebnis.</summary>
    function Cancelled: Boolean;
    /// <summary>Ein Lauf mit AKept oder sein Ergebnis aus der früheren Suche; False, wenn die Suche vorher endet oder
    /// der Lauf abgebrochen wurde: Er sagt dann nichts und steht nicht in den Läufen.</summary>
    function Probe(const AKept: TArray<Integer>; out AOutcome: TBreakingChangeOutcome): Boolean;
    /// <summary>Wie Probe, aber ein schon bekanntes Ergebnis ohne neuen Lauf.</summary>
    function Test(const AKept: TArray<Integer>; out AOutcome: TBreakingChangeOutcome): Boolean;
    /// <summary>Jetziger Stand stabil rot, Ausgangsstand grün? Sonst steht das Ende im Ergebnis.</summary>
    function Prepare: Boolean;
    /// <summary>Teil oder Ergänzung von FResult.Culprits bei AParts Teilen, der rot ist; False, wenn keiner oder die
    /// Suche endet (AStopped).</summary>
    function Reduce(AParts: Integer; AComplements: Boolean; out ARed: TArray<Integer>; out AStopped: Boolean):
      Boolean;
    /// <summary>ddmin über FResult.Culprits, bis keine Teilmenge mehr rot ist.</summary>
    procedure Minimize;
  public
    /// <summary>Parameter wie bei TBreakingChangeSearch.Run.</summary>
    constructor Create(ACount, AMaxRuns: Integer; const AProbe: TBreakingChangeProbe;
      const AKnown: TBreakingChangeKnown; const ACancelled: TFunc<Boolean>);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Führt die Suche aus.</summary>
    function Execute: TBreakingChangeResult;
  end;

/// <summary>Schlüssel einer Menge: die Gruppen durch Komma getrennt.</summary>
function KeyOf(const AKept: TArray<Integer>): string;
var
  mBuilder: TStringBuilder;
  mIndex: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mIndex := 0 to High(AKept) do
    begin
      if mIndex > 0 then
      begin
        mBuilder.Append(',');
      end;
      mBuilder.Append(AKept[mIndex]);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

/// <summary>Teil AIndex (ab 0) von AValues in AParts gleich großen Teilen; die ersten sind die größeren.</summary>
function PartOf(const AValues: TArray<Integer>; AParts, AIndex: Integer): TArray<Integer>;
var
  mSize: Integer;
  mRest: Integer;
  mStart: Integer;
begin
  mSize := Length(AValues) div AParts;
  mRest := Length(AValues) mod AParts;
  mStart := AIndex * mSize + Min(AIndex, mRest);
  if AIndex < mRest then
  begin
    Inc(mSize);
  end;
  Result := Copy(AValues, mStart, mSize);
end;

/// <summary>AValues ohne Teil AIndex von AParts Teilen.</summary>
function WithoutPart(const AValues: TArray<Integer>; AParts, AIndex: Integer): TArray<Integer>;
var
  mPart: Integer;
begin
  Result := nil;
  for mPart := 0 to AParts - 1 do
  begin
    if mPart <> AIndex then
    begin
      Result := Result + PartOf(AValues, AParts, mPart);
    end;
  end;
end;

{ TBreakingChangeSearchRun }

constructor TBreakingChangeSearchRun.Create(ACount, AMaxRuns: Integer; const AProbe: TBreakingChangeProbe;
  const AKnown: TBreakingChangeKnown; const ACancelled: TFunc<Boolean>);
begin
  inherited Create;
  FCount := ACount;
  FMaxRuns := AMaxRuns;
  FProbe := AProbe;
  FEarlier := AKnown;
  FCancelled := ACancelled;
  FKnown := TDictionary<string, TBreakingChangeOutcome>.Create;
  FResult := Default(TBreakingChangeResult);
end;

destructor TBreakingChangeSearchRun.Destroy;
begin
  FKnown.Free;
  inherited;
end;

function TBreakingChangeSearchRun.Cancelled: Boolean;
begin
  Result := Assigned(FCancelled) and FCancelled();
  if Result then
  begin
    FResult.Ending := TBreakingChangeEnd.Cancelled;
  end;
end;

function TBreakingChangeSearchRun.Stopped: Boolean;
begin
  Result := Cancelled;
  if not Result and (FMaxRuns > 0) and (Length(FResult.Runs) >= FMaxRuns) then
  begin
    FResult.Ending := TBreakingChangeEnd.RunLimit;
    Result := True;
  end;
end;

function TBreakingChangeSearchRun.Probe(const AKept: TArray<Integer>; out AOutcome: TBreakingChangeOutcome): Boolean;
var
  mRun: TBreakingChangeRun;
begin
  if Assigned(FEarlier) and FEarlier(AKept, AOutcome) then
  begin
    FKnown.AddOrSetValue(KeyOf(AKept), AOutcome);
    Exit(True);
  end;
  AOutcome := TBreakingChangeOutcome.Unresolved;
  Result := not Stopped;
  if Result then
  begin
    AOutcome := FProbe(AKept);
    Result := not Cancelled;
  end;
  if Result then
  begin
    mRun.Kept := AKept;
    mRun.Outcome := AOutcome;
    FResult.Runs := FResult.Runs + [mRun];
    FKnown.AddOrSetValue(KeyOf(AKept), AOutcome);
  end;
end;

function TBreakingChangeSearchRun.Test(const AKept: TArray<Integer>; out AOutcome: TBreakingChangeOutcome): Boolean;
begin
  Result := FKnown.TryGetValue(KeyOf(AKept), AOutcome) or Probe(AKept, AOutcome);
end;

function TBreakingChangeSearchRun.Prepare: Boolean;
var
  mAll: TArray<Integer>;
  mIndex: Integer;
  mOutcome: TBreakingChangeOutcome;
begin
  SetLength(mAll, FCount);
  for mIndex := 0 to FCount - 1 do
  begin
    mAll[mIndex] := mIndex;
  end;
  FResult.Culprits := mAll;
  Result := False;
  if not Probe(mAll, mOutcome) then
  begin
    Exit;
  end;
  FResult.Ending := TBreakingChangeEnd.NotRed;
  if mOutcome <> TBreakingChangeOutcome.Red then
  begin
    Exit;
  end;
  // Zweiter Lauf auf demselben Stand: Ein flackernder Test ergäbe sonst eine falsche Ursache.
  FResult.Ending := TBreakingChangeEnd.Flaky;
  if not Probe(mAll, mOutcome) or (mOutcome <> TBreakingChangeOutcome.Red) then
  begin
    Exit;
  end;
  FResult.Ending := TBreakingChangeEnd.BaseNotGreen;
  if not Probe(nil, mOutcome) then
  begin
    Exit;
  end;
  Result := mOutcome = TBreakingChangeOutcome.Green;
  if not Result then
  begin
    FResult.Culprits := nil;
  end;
end;

function TBreakingChangeSearchRun.Reduce(AParts: Integer; AComplements: Boolean; out ARed: TArray<Integer>;
  out AStopped: Boolean): Boolean;
var
  mIndex: Integer;
  mOutcome: TBreakingChangeOutcome;
begin
  Result := False;
  AStopped := False;
  for mIndex := 0 to AParts - 1 do
  begin
    if AComplements then
    begin
      ARed := WithoutPart(FResult.Culprits, AParts, mIndex);
    end
    else
    begin
      ARed := PartOf(FResult.Culprits, AParts, mIndex);
    end;
    AStopped := not Test(ARed, mOutcome);
    if AStopped or (mOutcome = TBreakingChangeOutcome.Red) then
    begin
      Exit(not AStopped);
    end;
  end;
end;

procedure TBreakingChangeSearchRun.Minimize;
var
  mParts: Integer;
  mRed: TArray<Integer>;
  mStopped: Boolean;
begin
  mParts := cHalves;
  mStopped := False;
  while Length(FResult.Culprits) >= cHalves do
  begin
    if Reduce(mParts, False, mRed, mStopped) then
    begin
      FResult.Culprits := mRed;
      mParts := cHalves;
    end
    // Bei zwei Teilen ist die Ergänzung des einen der andere Teil.
    else if not mStopped and (mParts > cHalves) and Reduce(mParts, True, mRed, mStopped) then
    begin
      FResult.Culprits := mRed;
      mParts := Max(mParts - 1, cHalves);
    end
    else if mStopped or (mParts >= Length(FResult.Culprits)) then
    begin
      Break;
    end
    else
    begin
      mParts := Min(mParts * cHalves, Length(FResult.Culprits));
    end;
  end;
  if not mStopped then
  begin
    FResult.Ending := TBreakingChangeEnd.Found;
  end;
end;

function TBreakingChangeSearchRun.Execute: TBreakingChangeResult;
begin
  if FCount = 0 then
  begin
    FResult.Ending := TBreakingChangeEnd.NoChanges;
  end
  else if Prepare then
  begin
    Minimize;
  end;
  Result := FResult;
end;

{ TBreakingChangeSearch }

class function TBreakingChangeSearch.Run(ACount, AMaxRuns: Integer; const AProbe: TBreakingChangeProbe;
  const ACancelled: TFunc<Boolean>): TBreakingChangeResult;
begin
  Result := Resume(ACount, AMaxRuns, AProbe, nil, ACancelled);
end;

class function TBreakingChangeSearch.Resume(ACount, AMaxRuns: Integer; const AProbe: TBreakingChangeProbe;
  const AKnown: TBreakingChangeKnown; const ACancelled: TFunc<Boolean>): TBreakingChangeResult;
var
  mRun: TBreakingChangeSearchRun;
begin
  mRun := TBreakingChangeSearchRun.Create(ACount, AMaxRuns, AProbe, AKnown, ACancelled);
  try
    Result := mRun.Execute;
  finally
    mRun.Free;
  end;
end;

end.
