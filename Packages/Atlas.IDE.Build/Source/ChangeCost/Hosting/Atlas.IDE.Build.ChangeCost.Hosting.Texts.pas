/// <summary>Oberflächentexte der Kosten einer Änderung auf Deutsch und Englisch: Feld in der Statusleiste und
/// Tooltip.</summary>
/// <remarks>
/// Oberflächentexte der Kosten einer Änderung (#2636) auf Deutsch und Englisch: Feld in der Statusleiste und
/// sein Tooltip. Compose setzt aus dem Hinweis des Verfolgers beide Texte zusammen. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.ChangeCost.Hosting.Texts;

interface

uses
  Atlas.IDE.Build.ChangeCost.Contract;

{$SCOPEDENUMS ON}

type
  TAtlasChangeCostTextId = (
    Status, StatusWithSeconds, StatusWithLevel, StatusPending, Tooltip, TooltipPending, EstimateSeconds,
    EstimateLevel, EstimateNone, BasisUnits, BasisLines, More, LevelLow, LevelMedium, LevelHigh);

  TAtlasChangeCostStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasChangeCostTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasChangeCostTextId; const AArgs: array of const): string; static;
    /// <summary>Text des Feldes und Tooltip zu AHint; beide '' ohne Hinweis.</summary>
    class procedure Compose(const AHint: TAtlasChangeHint; out AText, ATooltip: string); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasChangeCostTextId] of string = (
    ('Neu übersetzen: %d Units',
     'Neu übersetzen: %d Units (~%d s)',
     'Neu übersetzen: %d Units (%s)',
     'Neu übersetzen: wird berechnet …',
     'Änderung im interface von %s: %d Units werden neu übersetzt (%s). %s',
     'Änderung im interface von %s: Atlas baut noch den Uses-Graphen auf, die Kosten folgen gleich.',
     'Geschätzt %d s, aus %d gemessenen Builds (%s).',
     'Aufwand: %s (die Messwerte streuen zu stark für eine Zeitangabe, %d Builds, %s).',
     'Noch keine Zeitschätzung: sie erscheint nach dem nächsten gemessenen Build.',
     'je Unit',
     'je Zeile',
     'und %d weitere',
     'niedrig',
     'mittel',
     'hoch'),
    ('Recompile: %d units',
     'Recompile: %d units (~%d s)',
     'Recompile: %d units (%s)',
     'Recompile: calculating …',
     'Change in the interface of %s: %d units are recompiled (%s). %s',
     'Change in the interface of %s: Atlas is still building the uses graph, the cost follows shortly.',
     'Estimated %d s, from %d measured builds (%s).',
     'Effort: %s (the measurements vary too much for a time, %d builds, %s).',
     'No time estimate yet: it appears after the next measured build.',
     'per unit',
     'per line',
     'and %d more',
     'low',
     'medium',
     'high'));

{ TAtlasChangeCostStrings }

class function TAtlasChangeCostStrings.Text(AId: TAtlasChangeCostTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasChangeCostStrings.Fmt(AId: TAtlasChangeCostTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

/// <summary>Stufe low/medium/high als Wort.</summary>
function LevelWord(const ALevel: string): string;
begin
  Result := TAtlasChangeCostStrings.Text(TAtlasChangeCostTextId.LevelHigh);
  if ALevel = 'low' then
  begin
    Result := TAtlasChangeCostStrings.Text(TAtlasChangeCostTextId.LevelLow);
  end
  else if ALevel = 'medium' then
  begin
    Result := TAtlasChangeCostStrings.Text(TAtlasChangeCostTextId.LevelMedium);
  end;
end;

function BasisWord(const ABasis: string): string;
begin
  Result := TAtlasChangeCostStrings.Text(TAtlasChangeCostTextId.BasisUnits);
  if ABasis = 'lines' then
  begin
    Result := TAtlasChangeCostStrings.Text(TAtlasChangeCostTextId.BasisLines);
  end;
end;

/// <summary>Die ersten Namen mit "und n weitere".</summary>
function NameList(const AHint: TAtlasChangeHint): string;
var
  mMore: Integer;
begin
  Result := string.Join(', ', AHint.Names);
  mMore := AHint.Units - Length(AHint.Names);
  if mMore > 0 then
  begin
    Result := Result + ' ' + TAtlasChangeCostStrings.Fmt(TAtlasChangeCostTextId.More, [mMore]);
  end;
end;

/// <summary>Satz zur Zeit: Schätzung, Stufe oder Hinweis, dass noch keine vorliegt.</summary>
function EstimateSentence(const AHint: TAtlasChangeHint): string;
begin
  if not AHint.EstimateKnown then
  begin
    Result := TAtlasChangeCostStrings.Text(TAtlasChangeCostTextId.EstimateNone);
  end
  else if AHint.EstimateReliable then
  begin
    Result := TAtlasChangeCostStrings.Fmt(TAtlasChangeCostTextId.EstimateSeconds,
      [AHint.Seconds, AHint.Samples, BasisWord(AHint.Basis)]);
  end
  else
  begin
    Result := TAtlasChangeCostStrings.Fmt(TAtlasChangeCostTextId.EstimateLevel, [LevelWord(AHint.Level),
      AHint.Samples, BasisWord(AHint.Basis)]);
  end;
end;

class procedure TAtlasChangeCostStrings.Compose(const AHint: TAtlasChangeHint; out AText, ATooltip: string);
begin
  AText := '';
  ATooltip := '';
  if not AHint.Visible then
  begin
    Exit;
  end;
  if AHint.Pending then
  begin
    AText := Text(TAtlasChangeCostTextId.StatusPending);
    ATooltip := Fmt(TAtlasChangeCostTextId.TooltipPending, [AHint.FirstUnit]);
    Exit;
  end;
  if AHint.EstimateKnown and AHint.EstimateReliable then
  begin
    AText := Fmt(TAtlasChangeCostTextId.StatusWithSeconds, [AHint.Units, AHint.Seconds]);
  end
  else if AHint.EstimateKnown then
  begin
    AText := Fmt(TAtlasChangeCostTextId.StatusWithLevel, [AHint.Units, LevelWord(AHint.Level)]);
  end
  else
  begin
    AText := Fmt(TAtlasChangeCostTextId.Status, [AHint.Units]);
  end;
  ATooltip := Fmt(TAtlasChangeCostTextId.Tooltip, [AHint.FirstUnit, AHint.Units, NameList(AHint),
    EstimateSentence(AHint)]);
end;

end.
