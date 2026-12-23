/// <summary>Leiste mit den Befundzahlen einer Unit oben im Editor, die Entscheidung ohne VCL und Open Tools
/// API.</summary>
/// <remarks>
/// Leiste mit den Befundzahlen einer Unit oben im Editor (#2571), die Entscheidung ohne VCL und Open Tools API.
/// - Wann sie erscheint (TAtlasUnitSummaryPlan.Shown): mit problems.unitSummary, erst nach der ersten vollständigen
///   Prüfung der Unit (ein Teilergebnis des Servers zählt nicht), nur wenn es etwas zu sagen gibt (Zahl der Befunde,
///   Hinweise mitgezählt, mindestens problems.unitSummaryMin) und nicht, nachdem der Benutzer sie für diese Unit
///   geschlossen hat.
/// - Was sie zeigt (TAtlasUnitSummaryView): die Zahlen der Fehler, Warnungen und Hinweise aus der Diagnose
///   (TAtlasInlineDiagnostics.Counts, wie die Statusleiste) und die zwei Zahlen des Servers (TAtlasUnitFacts: sicher
///   behebbar, in der Baseline).
/// - Wohin ein Klick auf eine Zahl im Editor springt (TargetOf): zum obersten Befund, den sie zählt.
/// - Geschlossene Leisten (TAtlasUnitSummaryDismissed) gelten je Unit bis zum Ende der Sitzung.
/// Mit problems.update save oder manual wirkt sie wie die Statusleiste: Sie zeigt den Stand der letzten Prüfung.
/// </remarks>
unit Atlas.Plugin.Problems.UnitSummary;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Lsp.UnitSummary,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.InlineHints;

type
  /// <summary>Stand der Leiste: Zahlen der Diagnose und was der Server weiß.</summary>
  TAtlasUnitSummaryView = record
    Counts: TAtlasProblemCounts;
    Facts: TAtlasUnitFacts;
    /// <summary>Kann die Sammelkorrektur gestartet werden (Modul Prüfregeln läuft, fix.bulk an)? Setzt, wer die
    /// Leiste zeigt; ohne gibt es den Knopf „Alle behebbaren beheben“ nicht.</summary>
    FixOffered: Boolean;
    /// <summary>Stand aus den Zahlen der Diagnose ACounts und dem Wissen des Servers AFacts, ohne
    /// Sammelkorrektur.</summary>
    class function Create(const ACounts: TAtlasProblemCounts; const AFacts: TAtlasUnitFacts): TAtlasUnitSummaryView;
      static;
    /// <summary>Haben beide Stände dieselben Zahlen? (Dann zeichnet die Leiste nicht neu.)</summary>
    function SameAs(const AOther: TAtlasUnitSummaryView): Boolean;
  end;

  TAtlasUnitSummaryPlan = class
  public const
    /// <summary>Endung der Ergebnis-Id eines Teilergebnisses des Servers (Lsp.PullDiagnostics).</summary>
    cPartialSuffix = ':partial';
  public
    /// <summary>Ist AResultId die einer vollständigen Prüfung (nicht leer, kein Teilergebnis)?</summary>
    class function Complete(const AResultId: string): Boolean; static;
    /// <summary>Soll die Leiste erscheinen? AEnabled: problems.unitSummary und die Probleme sind an; AMin:
    /// problems.unitSummaryMin; AChecked: erste vollständige Prüfung der Unit liegt vor; ADismissed: vom Benutzer
    /// geschlossen.</summary>
    class function Shown(AEnabled: Boolean; AMin: Integer; AChecked, ADismissed: Boolean;
      const AView: TAtlasUnitSummaryView): Boolean; static;
    /// <summary>Gibt es den Knopf „Alle behebbaren beheben“ (Sammelkorrektur angeboten, der Server kennt behebbare
    /// Befunde)?</summary>
    class function CanFix(const AView: TAtlasUnitSummaryView): Boolean; static;
    /// <summary>Zahl der Befunde der Art AKind in AView (Info sind die Hinweise).</summary>
    class function CountOf(const AView: TAtlasUnitSummaryView; AKind: TAtlasFindingKind): Integer; static;
    /// <summary>Ziel eines Klicks auf die Zahl der Art AKind: der oberste Befund aus AProblems (alle Einträge der
    /// Datei), den die Leiste unter dieser Art zählt; False ohne.</summary>
    class function TargetOf(const AProblems: TArray<TAtlasProblem>; AKind: TAtlasFindingKind;
      out ATarget: TAtlasProblem): Boolean; static;
  end;

  /// <summary>Die Zahlen des Servers je Datei und für welche Prüfung (Ergebnis-Id) sie schon gefragt wurden, damit
  /// eine Antwort „noch nicht bereit“ nicht jeden Takt neu gefragt wird.</summary>
  TAtlasUnitFactsLedger = class
  private
    FFacts: TDictionary<string, TAtlasUnitFacts>;
    FAsked: TDictionary<string, string>;
  public
    /// <summary>Leere Ablage.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Antwort zur Prüfung AResultId von AFileName. AWanted: problems.unitSummary war an, als sie
    /// angefordert wurde (sonst vergisst die Ablage die Datei, ihre Zahlen wären nach der Änderung veraltet);
    /// AUnchanged: der Bericht war unverändert (eine Antwort ohne Zahlen lässt die alten stehen).</summary>
    procedure Take(const AFileName, AResultId: string; AWanted, AUnchanged: Boolean; const AFacts: TAtlasUnitFacts);
    /// <summary>Zahlen zu AFileName; Known = False ohne.</summary>
    function Facts(const AFileName: string): TAtlasUnitFacts;
    /// <summary>Gilt AResultId als vollständige Prüfung, zu der der Server noch nicht gefragt wurde?</summary>
    function Due(const AFileName, AResultId: string): Boolean;
    /// <summary>Vergisst Zahlen und Anfrage von AFileName.</summary>
    procedure Forget(const AFileName: string);
    /// <summary>Vergisst alle Dateien.</summary>
    procedure Clear;
  end;

  /// <summary>Units, deren Leiste der Benutzer geschlossen hat; gilt bis zum Ende der Sitzung.</summary>
  TAtlasUnitSummaryDismissed = class
  private
    FFiles: TDictionary<string, Boolean>;
  public
    /// <summary>Keine geschlossenen Leisten.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Merkt, dass der Benutzer die Leiste von AFileName geschlossen hat.</summary>
    procedure Dismiss(const AFileName: string);
    /// <summary>Hat der Benutzer die Leiste von AFileName geschlossen?</summary>
    function Contains(const AFileName: string): Boolean;
    /// <summary>Vergisst alle geschlossenen Leisten.</summary>
    procedure Clear;
  end;

implementation

{ TAtlasUnitSummaryView }

class function TAtlasUnitSummaryView.Create(const ACounts: TAtlasProblemCounts;
  const AFacts: TAtlasUnitFacts): TAtlasUnitSummaryView;
begin
  Result.Counts := ACounts;
  Result.Facts := AFacts;
  Result.FixOffered := False;
end;

function TAtlasUnitSummaryView.SameAs(const AOther: TAtlasUnitSummaryView): Boolean;
begin
  Result := (Counts.Errors = AOther.Counts.Errors) and (Counts.Warnings = AOther.Counts.Warnings) and
    (Counts.Hints = AOther.Counts.Hints) and (Facts.Known = AOther.Facts.Known) and
    (Facts.Fixable = AOther.Facts.Fixable) and (Facts.Baselined = AOther.Facts.Baselined) and
    (FixOffered = AOther.FixOffered);
end;

{ TAtlasUnitSummaryPlan }

class function TAtlasUnitSummaryPlan.Complete(const AResultId: string): Boolean;
begin
  Result := (AResultId <> '') and not AResultId.EndsWith(cPartialSuffix);
end;

class function TAtlasUnitSummaryPlan.Shown(AEnabled: Boolean; AMin: Integer; AChecked, ADismissed: Boolean;
  const AView: TAtlasUnitSummaryView): Boolean;
begin
  if AMin < 1 then
  begin
    AMin := 1;
  end;
  Result := AEnabled and AChecked and not ADismissed and (AView.Counts.Total >= AMin);
end;

class function TAtlasUnitSummaryPlan.CanFix(const AView: TAtlasUnitSummaryView): Boolean;
begin
  Result := AView.FixOffered and AView.Facts.Known and (AView.Facts.Fixable > 0);
end;

class function TAtlasUnitSummaryPlan.CountOf(const AView: TAtlasUnitSummaryView; AKind: TAtlasFindingKind): Integer;
begin
  case AKind of
    TAtlasFindingKind.Error:
      Result := AView.Counts.Errors;
    TAtlasFindingKind.Warning:
      Result := AView.Counts.Warnings;
  else
    Result := AView.Counts.Hints;
  end;
end;

class function TAtlasUnitSummaryPlan.TargetOf(const AProblems: TArray<TAtlasProblem>; AKind: TAtlasFindingKind;
  out ATarget: TAtlasProblem): Boolean;
var
  mProblem: TAtlasProblem;
  mOne: TAtlasUnitSummaryView;
  mCounted: TList<TAtlasProblem>;
begin
  mOne := Default(TAtlasUnitSummaryView);
  mCounted := TList<TAtlasProblem>.Create;
  try
    for mProblem in AProblems do
    begin
      // Dieselbe Zählung wie die Leiste: Wohin der Klick springt, steht auch in ihrer Zahl.
      mOne.Counts := TAtlasInlineDiagnostics.Counts(TArray<TAtlasProblem>.Create(mProblem));
      if CountOf(mOne, AKind) > 0 then
      begin
        mCounted.Add(mProblem);
      end;
    end;
    // Vor der ersten Zeile beginnen: Der nächste Befund ist der oberste.
    Result := TAtlasInlineDiagnostics.Next(mCounted.ToArray, -1, 0, True, ATarget);
  finally
    mCounted.Free;
  end;
end;

{ TAtlasUnitFactsLedger }

constructor TAtlasUnitFactsLedger.Create;
begin
  inherited Create;
  FFacts := TDictionary<string, TAtlasUnitFacts>.Create;
  FAsked := TDictionary<string, string>.Create;
end;

destructor TAtlasUnitFactsLedger.Destroy;
begin
  FreeAndNil(FAsked);
  FreeAndNil(FFacts);
  inherited Destroy;
end;

procedure TAtlasUnitFactsLedger.Take(const AFileName, AResultId: string; AWanted, AUnchanged: Boolean;
  const AFacts: TAtlasUnitFacts);
var
  mKey: string;
begin
  mKey := AnsiLowerCase(AFileName);
  if not AWanted then
  begin
    Forget(AFileName);
    Exit;
  end;
  FAsked.AddOrSetValue(mKey, AResultId);
  if AFacts.Known then
  begin
    FFacts.AddOrSetValue(mKey, AFacts);
  end
  else if not AUnchanged then
  begin
    FFacts.Remove(mKey);
  end;
end;

function TAtlasUnitFactsLedger.Facts(const AFileName: string): TAtlasUnitFacts;
begin
  if not FFacts.TryGetValue(AnsiLowerCase(AFileName), Result) then
  begin
    Result := Default(TAtlasUnitFacts);
  end;
end;

function TAtlasUnitFactsLedger.Due(const AFileName, AResultId: string): Boolean;
var
  mAsked: string;
begin
  Result := TAtlasUnitSummaryPlan.Complete(AResultId) and not FFacts.ContainsKey(AnsiLowerCase(AFileName)) and
    not (FAsked.TryGetValue(AnsiLowerCase(AFileName), mAsked) and (mAsked = AResultId));
end;

procedure TAtlasUnitFactsLedger.Forget(const AFileName: string);
begin
  FFacts.Remove(AnsiLowerCase(AFileName));
  FAsked.Remove(AnsiLowerCase(AFileName));
end;

procedure TAtlasUnitFactsLedger.Clear;
begin
  FFacts.Clear;
  FAsked.Clear;
end;

{ TAtlasUnitSummaryDismissed }

constructor TAtlasUnitSummaryDismissed.Create;
begin
  inherited Create;
  FFiles := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasUnitSummaryDismissed.Destroy;
begin
  FreeAndNil(FFiles);
  inherited Destroy;
end;

procedure TAtlasUnitSummaryDismissed.Dismiss(const AFileName: string);
begin
  FFiles.AddOrSetValue(AnsiLowerCase(AFileName), True);
end;

function TAtlasUnitSummaryDismissed.Contains(const AFileName: string): Boolean;
begin
  Result := FFiles.ContainsKey(AnsiLowerCase(AFileName));
end;

procedure TAtlasUnitSummaryDismissed.Clear;
begin
  FFiles.Clear;
end;

end.
