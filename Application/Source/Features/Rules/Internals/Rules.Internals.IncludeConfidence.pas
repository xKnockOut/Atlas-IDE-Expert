/// <summary>Konfidenz von Befunden, solange Include-Dateien im Spiel sind.</summary>
/// <remarks>
/// Für die Regeln, die fehlende Namen melden (unresolved-type, unresolved-attribute, xmldoc): Ein Name kann aus der
/// Include-Datei stammen, die der Baum der Datei nicht zeigt.
/// </remarks>
unit Rules.Internals.IncludeConfidence;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Severity.Contract;

/// <summary>Sicherheit für Regeln, die eingebundene Dateien nicht sehen: Medium, wenn die Unit {$I …} bzw.
/// {$INCLUDE …} enthält, sonst High.</summary>
function IncludeConfidence(const ATokens: TArray<TPascalToken>): TRuleConfidence;

implementation

uses
  System.StrUtils;

function IncludeConfidence(const ATokens: TArray<TPascalToken>): TRuleConfidence;
var
  mToken: TPascalToken;
begin
  Result := TRuleConfidence.High;
  for mToken in ATokens do
  begin
    if (mToken.Kind = TPascalTokenKind.Directive) and (StartsText('{$I ', mToken.Text) or
      StartsText('{$INCLUDE ', mToken.Text)) then
    begin
      Exit(TRuleConfidence.Medium);
    end;
  end;
end;

end.
