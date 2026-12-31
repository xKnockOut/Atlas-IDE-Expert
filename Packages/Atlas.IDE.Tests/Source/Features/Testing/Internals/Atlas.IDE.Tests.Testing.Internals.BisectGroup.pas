/// <summary>Bausteine der Suche nach dem Verursacher: Mengen von Testnamen und die Suche nach der kleinsten
/// Gruppe.</summary>
/// <remarks>
/// Bausteine der Suche nach dem Verursacher eines reihenfolgeabhängigen Fehlschlags (#2400), ohne VCL, Windows und Open
/// Tools API, auch unter FPC prüfbar:
/// - TAtlasBisectSets: Mengen von Testnamen (eindeutig, in gleich große Teile, ohne Teilmenge, Schlüssel für die
///   Ergebnisse, Zahl der Halbierungen).
/// - TAtlasBisectGroup: die vollständige Suche nach der kleinsten Gruppe, wenn kein einzelner Test genügt (ddmin: Teile
///   der Menge und ihre Ergänzungen, immer feiner), mit allen schon bekannten Ergebnissen. Eine Gruppe von mehreren
///   Tests bestätigt ein weiterer Lauf; fällt er grün aus, gilt die Suche als nicht stabil (Unstable).
/// Der Aufrufer fragt Next, führt den Lauf aus und meldet das Ergebnis mit Report.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BisectGroup;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
{$SCOPEDENUMS ON}
  /// <summary>Ausgang der Suche.</summary>
  TAtlasBisectOutcome = (
    /// <summary>Die Suche läuft noch.</summary>
    Running,
    /// <summary>Ein einzelner Test davor macht den Zieltest rot.</summary>
    Culprit,
    /// <summary>Mehrere Tests wirken zusammen: die kleinste gefundene Gruppe.</summary>
    Group,
    /// <summary>Der Zieltest ist auch allein rot: kein Reihenfolgeproblem.</summary>
    FailsAlone,
    /// <summary>Mit allen Vorgängern bleibt der Zieltest grün.</summary>
    NotReproducible,
    /// <summary>Keine Tests vor dem Zieltest.</summary>
    NoPredecessors,
    /// <summary>Die gefundene Gruppe macht den Zieltest bei der Gegenprobe nicht mehr rot.</summary>
    Unstable,
    /// <summary>Abgebrochen.</summary>
    Cancelled);
{$SCOPEDENUMS OFF}

  /// <summary>Mengen von Testnamen; die Reihenfolge der Namen bleibt immer die des Laufs.</summary>
  TAtlasBisectSets = class
  public
    /// <summary>Die Namen in ihrer Reihenfolge, ohne Doppelte und ohne die in AExcept.</summary>
    class function Unique(const ANames, AExcept: TArray<string>): TArray<string>; static;
    /// <summary>Teil AIndex (ab 0) der Namen in ACount gleich großen Teilen; die ersten sind die größeren.</summary>
    class function Chunk(const ANames: TArray<string>; ACount, AIndex: Integer): TArray<string>; static;
    /// <summary>Die Namen ohne die in AParts.</summary>
    class function Without(const ANames, AParts: TArray<string>): TArray<string>; static;
    /// <summary>Schlüssel für das Ergebnis dieser Menge: Zusammenschieben von Namen ergibt keinen gleichen.</summary>
    class function KeyOf(const ANames: TArray<string>): string; static;
    /// <summary>Wie oft sich ACount Namen halbieren lassen, bis einer bleibt (aufgerundet).</summary>
    class function HalvingsOf(ACount: Integer): Integer; static;
  end;

  /// <summary>Vollständige Suche nach der kleinsten Gruppe in einer Menge von Kandidaten, unter denen der Zieltest rot
  /// ist.</summary>
  TAtlasBisectGroup = class
  private const
    cHalves = 2;
  private
    /// <summary>Ergebnis je Menge (True = der Zieltest war rot); gehört dem Aufrufer und wird hier ergänzt.</summary>
    FResults: TDictionary<string, Boolean>;
    /// <summary>Menge, von der die Suche weiß, dass der Zieltest mit ihr rot ist.</summary>
    FCandidates: TArray<string>;
    FCurrent: TArray<string>;
    FCulprits: TArray<string>;
    FOutcome: TAtlasBisectOutcome;
    FConfirming: Boolean;
    FGranularity: Integer;
    FTrial: Integer;
    /// <summary>Anzahl der Versuche bei der aktuellen Feinheit: die Teile und, ab drei Teilen, ihre
    /// Ergänzungen.</summary>
    function TrialCount: Integer;
    /// <summary>Tests des Versuchs AIndex: ein Teil oder, ab AIndex = Feinheit, seine Ergänzung.</summary>
    function TrialSet(AIndex: Integer): TArray<string>;
    /// <summary>Ergebnis ARed des Versuchs übernehmen: rot verkleinert die Kandidaten, grün geht zum nächsten
    /// Versuch.</summary>
    procedure ApplyTrial(ARed: Boolean);
    /// <summary>Suche beenden: ein Kandidat ist ein Verursacher, mehrere sind eine Gruppe.</summary>
    procedure Finish;
    /// <summary>Zum nächsten Versuch weitergehen und bei Bedarf die Feinheit verdoppeln; ohne Versuch die Suche
    /// beenden.</summary>
    procedure Advance;
  public
    /// <summary>AResults nimmt die Ergebnisse auf und liefert bekannte; ACandidates sind die Kandidaten in ihrer
    /// Reihenfolge, mit denen der Zieltest rot ist.</summary>
    constructor Create(AResults: TDictionary<string, Boolean>; const ACandidates: TArray<string>);
    /// <summary>Die Kandidaten für den nächsten Lauf. False, wenn die Suche beendet ist.</summary>
    function Next(out ASet: TArray<string>): Boolean;
    /// <summary>Ergebnis des letzten Laufs: war der Zieltest rot?</summary>
    procedure Report(ARed: Boolean);
    /// <summary>Ist der nächste Lauf die Gegenprobe der gefundenen Gruppe?</summary>
    property Confirming: Boolean read FConfirming;
    /// <summary>Running, solange die Suche läuft, dann Culprit, Group oder Unstable.</summary>
    property Outcome: TAtlasBisectOutcome read FOutcome;
    /// <summary>Der Verursacher bzw. die gefundene Gruppe.</summary>
    property Culprits: TArray<string> read FCulprits;
  end;

implementation

uses
  System.Math;

const
  cKeySeparator = #1;

{ TAtlasBisectSets }

class function TAtlasBisectSets.Unique(const ANames, AExcept: TArray<string>): TArray<string>;
var
  mName, mKnown: string;
  mSeen: Boolean;
begin
  Result := nil;
  for mName in ANames do
  begin
    mSeen := False;
    for mKnown in Result do
    begin
      mSeen := mSeen or (mKnown = mName);
    end;
    for mKnown in AExcept do
    begin
      mSeen := mSeen or (mKnown = mName);
    end;
    if not mSeen then
    begin
      Result := Result + [mName];
    end;
  end;
end;

class function TAtlasBisectSets.Chunk(const ANames: TArray<string>; ACount, AIndex: Integer): TArray<string>;
var
  mBase, mRest, mFirst, mSize: Integer;
begin
  mBase := Length(ANames) div ACount;
  mRest := Length(ANames) mod ACount;
  mFirst := AIndex * mBase + Min(AIndex, mRest);
  mSize := mBase;
  if AIndex < mRest then
  begin
    Inc(mSize);
  end;
  Result := Copy(ANames, mFirst, mSize);
end;

class function TAtlasBisectSets.Without(const ANames, AParts: TArray<string>): TArray<string>;
begin
  Result := Unique(ANames, AParts);
end;

class function TAtlasBisectSets.KeyOf(const ANames: TArray<string>): string;
begin
  Result := string.Join(cKeySeparator, ANames);
end;

class function TAtlasBisectSets.HalvingsOf(ACount: Integer): Integer;
var
  mRest: Integer;
begin
  Result := 0;
  mRest := 1;
  while mRest < ACount do
  begin
    mRest := mRest * 2;
    Inc(Result);
  end;
end;

{ TAtlasBisectGroup }

constructor TAtlasBisectGroup.Create(AResults: TDictionary<string, Boolean>; const ACandidates: TArray<string>);
begin
  inherited Create;
  FResults := AResults;
  FCandidates := ACandidates;
  FOutcome := TAtlasBisectOutcome.Running;
  FGranularity := cHalves;
  Advance;
end;

function TAtlasBisectGroup.Next(out ASet: TArray<string>): Boolean;
begin
  ASet := nil;
  Result := FOutcome = TAtlasBisectOutcome.Running;
  if Result then
  begin
    ASet := FCurrent;
  end;
end;

procedure TAtlasBisectGroup.Report(ARed: Boolean);
begin
  if FOutcome <> TAtlasBisectOutcome.Running then
  begin
    Exit;
  end;
  if FConfirming then
  begin
    FOutcome := TAtlasBisectOutcome.Unstable;
    if ARed then
    begin
      FOutcome := TAtlasBisectOutcome.Group;
    end;
    Exit;
  end;
  FResults.AddOrSetValue(TAtlasBisectSets.KeyOf(FCurrent), ARed);
  ApplyTrial(ARed);
  Advance;
end;

function TAtlasBisectGroup.TrialCount: Integer;
begin
  Result := FGranularity;
  if FGranularity > cHalves then
  begin
    // Bei zwei Teilen sind die Ergänzungen die Teile selbst.
    Result := FGranularity * cHalves;
  end;
end;

function TAtlasBisectGroup.TrialSet(AIndex: Integer): TArray<string>;
begin
  Result := TAtlasBisectSets.Chunk(FCandidates, FGranularity, AIndex mod FGranularity);
  if AIndex >= FGranularity then
  begin
    Result := TAtlasBisectSets.Without(FCandidates, Result);
  end;
end;

procedure TAtlasBisectGroup.ApplyTrial(ARed: Boolean);
begin
  if not ARed then
  begin
    Inc(FTrial);
    Exit;
  end;
  // Rot mit einem Teil: nur noch er. Rot ohne einen Teil: die Ergänzung, in gröberen Teilen.
  if FTrial < FGranularity then
  begin
    FGranularity := cHalves;
  end
  else
  begin
    FGranularity := Max(FGranularity - 1, cHalves);
  end;
  FCandidates := FCurrent;
  FTrial := 0;
end;

procedure TAtlasBisectGroup.Finish;
begin
  FCulprits := FCandidates;
  if Length(FCandidates) = 1 then
  begin
    FOutcome := TAtlasBisectOutcome.Culprit;
    Exit;
  end;
  // Eine Gruppe bestätigt ein weiterer Lauf, auch wenn das Ergebnis schon bekannt ist.
  FConfirming := True;
  FCurrent := FCandidates;
end;

procedure TAtlasBisectGroup.Advance;
var
  mRed: Boolean;
begin
  repeat
    if (Length(FCandidates) <= 1) or ((FTrial >= TrialCount) and (FGranularity >= Length(FCandidates))) then
    begin
      Finish;
      Exit;
    end;
    if FTrial >= TrialCount then
    begin
      // Alles grün: feinere Teile.
      FGranularity := Min(Length(FCandidates), FGranularity * cHalves);
      FTrial := 0;
      Continue;
    end;
    FCurrent := TrialSet(FTrial);
    if not FResults.TryGetValue(TAtlasBisectSets.KeyOf(FCurrent), mRed) then
    begin
      Exit;
    end;
    ApplyTrial(mRed);
  until False;
end;

end.
