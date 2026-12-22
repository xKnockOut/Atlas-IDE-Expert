/// <summary>Was ein Eintrag des Befund-Caches zum jetzigen Stand des Projekts taugt und welche Regeln dafür neu
/// rechnen.</summary>
/// <remarks>
/// Entscheidung über Treffer im Befund-Cache (#3957), gleich für --check und die Projektprüfung des Servers. Ablage und
/// Format in Atlas.Common.Checks.FindingsCache, die Schlüssel bildet der Host, die Reichweite der Regeln
/// (TRuleReach) kommt von den Prüfregeln (Rules.Scopes).
/// - Complete: Datei, Hülle und Projekt gleich, alle Befunde gelten.
/// - BodiesOnly: Im Projekt haben sich nur Rümpfe geändert. Neu rechnen nur die Regeln, die fremde Rümpfe lesen
///   (TRuleReach.Bodies).
/// - UnitOnly: Auch Deklarationen haben sich geändert. Neu rechnen alle projektweiten Regeln.
/// - None: Datei, Formular oder Hülle geändert, oder kein Eintrag: ganz prüfen.
/// Stellen in anderen Units (weitere Stellen, Weg, Korrekturen) trägt ein Befund mit Zeile und Spalte. Ändert sich dort
/// nur ein Rumpf, gilt der Befund weiter, die Stelle darunter kann sich aber verschoben haben. Ein Eintrag mit solchen
/// Stellen einer Regel, die bei BodiesOnly nicht neu rechnet, taugt deshalb nur UnitOnly.
/// Liefern die neu gerechneten Regeln dieselben Befunde wie im Cache, bleibt der ganze Eintrag; sonst prüft der
/// Aufrufer die Datei ganz. Dateien mit Unterdrückungen prüft er immer ganz (RechecksAlone).</remarks>
unit Atlas.Common.Checks.FindingsReuse;

interface

uses
  Atlas.Common.Findings.Contract,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Checks.FindingsCache;

type
{$SCOPEDENUMS ON}
  /// <summary>Was ein Eintrag im Cache für eine Datei taugt; jede Stufe schließt die vorigen ein.</summary>
  TFindingsCacheHit = (
    /// <summary>Ganz prüfen.</summary>
    None,
    /// <summary>Die unit-lokalen Befunde gelten, die projektweiten Regeln rechnen neu.</summary>
    UnitOnly,
    /// <summary>Nur die Regeln, die fremde Rümpfe lesen, rechnen neu.</summary>
    BodiesOnly,
    /// <summary>Alle Befunde gelten.</summary>
    Complete);
{$SCOPEDENUMS OFF}

  TFindingsReuse = record
  public
    /// <summary>Was AEntry für die Datei AFileName (absolut) zum Stand ANow taugt; AReachOf nil = jede Regel liest
    /// fremde Rümpfe.</summary>
    class function HitOf(const AFileName: string; const AEntry: TFindingsCacheEntry;
      const ANow: TFindingsCacheState; const AReachOf: TRuleReachOf): TFindingsCacheHit; static;
    /// <summary>True, wenn die Regel mit der Reichweite AReach beim Treffer AHit neu rechnet.</summary>
    class function Rechecks(AHit: TFindingsCacheHit; AReach: TRuleReach): Boolean; static;
    /// <summary>Die Befunde aus AFindings, deren Regel bei AHit neu rechnet (ARechecked), bzw. die übrigen.</summary>
    class function PartOf(const AFindings: TArray<TRuleFinding>; AHit: TFindingsCacheHit; ARechecked: Boolean;
      const AReachOf: TRuleReachOf): TArray<TRuleFinding>; static;
    /// <summary>True, wenn bei UnitOnly und BodiesOnly die betroffenen Regeln allein neu rechnen dürfen: AText enthält
    /// keine Unterdrückung (lsp-ignore, /ignore), deren Wirkung von ihnen abhängen könnte (unused-suppression).
    /// </summary>
    class function RechecksAlone(const AText: string): Boolean; static;
    /// <summary>True, wenn AFresh (Befunde der bei AHit neu gerechneten Regeln) denen in ACached gleicht.</summary>
    class function SameRechecked(const ACached, AFresh: TArray<TRuleFinding>; AHit: TFindingsCacheHit;
      const AReachOf: TRuleReachOf): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Findings.Suppressions,
  Atlas.Common.Checks.FindingsJson;

const
  /// <summary>Schnellbefehl, der eine Regel in der nächsten Zeile unterdrückt (slash-command, #297).</summary>
  cSlashIgnore = '/ignore';
  /// <summary>Endung der Dateien, deren Rümpfe nicht im Stand der Deklarationen stehen.</summary>
  cUnitExtension = '.pas';

/// <summary>Reichweite der Regel ARuleId; ohne AReachOf die weiteste.</summary>
function ReachOf(const ARuleId: string; const AReachOf: TRuleReachOf): TRuleReach;
begin
  Result := TRuleReach.Bodies;
  if Assigned(AReachOf) then
  begin
    Result := AReachOf(ARuleId);
  end;
end;

/// <summary>True, wenn AFileName eine andere Unit als AOwnFile nennt; '' = die geprüfte Datei.</summary>
function IsOtherUnit(const AFileName, AOwnFile: string): Boolean;
begin
  Result := EndsText(cUnitExtension, AFileName) and not SameFileName(AFileName, AOwnFile);
end;

/// <summary>True, wenn AFix Edits in einer anderen Unit als AOwnFile hat.</summary>
function FixesOtherUnit(const AFix: TRuleFix; const AOwnFile: string): Boolean;
var
  mFile: TRuleFileEdits;
begin
  Result := IsOtherUnit(AFix.FileName, AOwnFile);
  for mFile in AFix.OtherFiles do
  begin
    Result := Result or IsOtherUnit(mFile.FileName, AOwnFile);
  end;
end;

/// <summary>True, wenn AFinding auf Stellen in anderen Units als AOwnFile zeigt.</summary>
function PointsToOtherUnit(const AFinding: TRuleFinding; const AOwnFile: string): Boolean;
var
  mRelated: TRuleRelated;
  mStep: TRuleStep;
  mFix: TRuleFix;
begin
  Result := False;
  for mRelated in AFinding.Related do
  begin
    Result := Result or IsOtherUnit(mRelated.FileName, AOwnFile);
  end;
  for mStep in AFinding.Path do
  begin
    Result := Result or IsOtherUnit(mStep.FileName, AOwnFile);
  end;
  for mFix in AFinding.Fixes do
  begin
    Result := Result or FixesOtherUnit(mFix, AOwnFile);
  end;
end;

{ TFindingsReuse }

class function TFindingsReuse.HitOf(const AFileName: string; const AEntry: TFindingsCacheEntry;
  const ANow: TFindingsCacheState; const AReachOf: TRuleReachOf): TFindingsCacheHit;
var
  mFinding: TRuleFinding;
begin
  if AEntry.State.Key <> ANow.Key then
  begin
    Exit(TFindingsCacheHit.None);
  end;
  if AEntry.State.Project = ANow.Project then
  begin
    Exit(TFindingsCacheHit.Complete);
  end;
  if AEntry.State.Declarations <> ANow.Declarations then
  begin
    Exit(TFindingsCacheHit.UnitOnly);
  end;
  Result := TFindingsCacheHit.BodiesOnly;
  for mFinding in AEntry.Findings do
  begin
    // Unit-lokale Regeln (Hull) zeigen in anderen Units nur auf Stellen vor den Rümpfen; die verschieben sich nicht.
    if (ReachOf(mFinding.RuleId, AReachOf) = TRuleReach.Declarations) and PointsToOtherUnit(mFinding,
      AFileName) then
    begin
      Exit(TFindingsCacheHit.UnitOnly);
    end;
  end;
end;

class function TFindingsReuse.Rechecks(AHit: TFindingsCacheHit; AReach: TRuleReach): Boolean;
begin
  case AHit of
    TFindingsCacheHit.Complete:
      Result := False;
    TFindingsCacheHit.BodiesOnly:
      Result := AReach = TRuleReach.Bodies;
    TFindingsCacheHit.UnitOnly:
      Result := AReach <> TRuleReach.Hull;
  else
    Result := True;
  end;
end;

class function TFindingsReuse.PartOf(const AFindings: TArray<TRuleFinding>; AHit: TFindingsCacheHit;
  ARechecked: Boolean; const AReachOf: TRuleReachOf): TArray<TRuleFinding>;
var
  mFinding: TRuleFinding;
begin
  Result := nil;
  for mFinding in AFindings do
  begin
    if Rechecks(AHit, ReachOf(mFinding.RuleId, AReachOf)) = ARechecked then
    begin
      Result := Result + [mFinding];
    end;
  end;
end;

class function TFindingsReuse.RechecksAlone(const AText: string): Boolean;
begin
  Result := not ContainsText(AText, TSuppressions.LineMarker) and not ContainsText(AText, TSuppressions.FileMarker) and
    not ContainsText(AText, cSlashIgnore);
end;

class function TFindingsReuse.SameRechecked(const ACached, AFresh: TArray<TRuleFinding>; AHit: TFindingsCacheHit;
  const AReachOf: TRuleReachOf): Boolean;
var
  mCached: TArray<TRuleFinding>;
begin
  mCached := PartOf(ACached, AHit, True, AReachOf);
  // Meist gleich und in derselben Reihenfolge: Feldvergleich statt JSON (Teil 3); sonst ohne Reihenfolge.
  Result := TFindingsJson.SameInOrder(mCached, AFresh) or (Length(TFindingsJson.Differences(mCached, AFresh)) = 0);
end;

end.
