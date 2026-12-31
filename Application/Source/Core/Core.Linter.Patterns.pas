/// <summary>--suppression-patterns: die Muster in Unterdrückungen und Baseline statt der Treffer.</summary>
/// <remarks>
/// Host-Rolle Core: --suppression-patterns (#2614), die Muster in Unterdrückungen und Baseline statt der Treffer.
/// Je Datei zählt der Lauf die Unterdrückungskommentare und, mit Baseline, die Treffer, die sie verbirgt; der Bericht
/// gruppiert sie je Regel (SuppressionPatterns). Ob eine Regel eine Einstellung hat, die der Vorschlag nutzen
/// könnte, sagt der Regelkatalog des Laufs. Mit --min-pattern-size N erscheinen nur Gruppen ab N Fällen (Vorgabe 10).
/// </remarks>
unit Core.Linter.Patterns;

interface

uses
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Findings.SuppressionPatterns,
  Core.CommandLine;

type
  TLinterPatterns = class
  private
    FPatterns: TSuppressionPatterns;
    FRules: TArray<TFindingRuleInfo>;
    /// <summary>Angaben zur Option AOption der Regel ARule aus dem Regelkatalog; „exclude“ gilt für jede
    /// Regel.</summary>
    function Lookup(const ARule, AOption: string): TPatternOption;
  public
    /// <summary>Sammler mit der Mindestgröße aus AOptions; ARules ist der Regelkatalog des Laufs.</summary>
    constructor Create(const AOptions: TCommandLineOptions; const ARules: TArray<TFindingRuleInfo>);
    destructor Destroy; override;
    /// <summary>Zählt die Unterdrückungen in AText und die Treffer der Baseline (AMarks; nil ohne Baseline).
    /// </summary>
    procedure Add(const APath, AText: string; const AMarks: TArray<TBaselineMark>);
    /// <summary>Bericht als Text oder JSON.</summary>
    function Render(AFormat: TFindingsFormat): string;
    /// <summary>Fehler der Optionen von --suppression-patterns; '' ohne Fehler.</summary>
    class function OptionError(const AOptions: TCommandLineOptions): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TLinterPatternsText = (Exclusive, MinSize);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterPatternsText] of TAtlasText = (
    (De: '--suppression-patterns schließt sich mit --suppression-stats, --metrics und --todos aus';
     En: '--suppression-patterns excludes --suppression-stats, --metrics and --todos'),
    (De: '--min-pattern-size braucht eine ganze Zahl ab 1; "%s" ist keine';
     En: '--min-pattern-size needs a whole number from 1; "%s" is not one'));

function MinSizeOf(const AOptions: TCommandLineOptions; out ASize: Integer): Boolean;
begin
  ASize := cDefaultMinPatternSize;
  Result := (AOptions.MinPatternSizeText = '') or
    (TryStrToInt(AOptions.MinPatternSizeText, ASize) and (ASize >= 1));
end;

{ TLinterPatterns }

constructor TLinterPatterns.Create(const AOptions: TCommandLineOptions; const ARules: TArray<TFindingRuleInfo>);
var
  mSize: Integer;
begin
  inherited Create;
  MinSizeOf(AOptions, mSize);
  FPatterns := TSuppressionPatterns.Create(mSize);
  FRules := ARules;
end;

destructor TLinterPatterns.Destroy;
begin
  FPatterns.Free;
  inherited Destroy;
end;

function TLinterPatterns.Lookup(const ARule, AOption: string): TPatternOption;
var
  mRule: TFindingRuleInfo;
  mOption: TFindingRuleOption;
begin
  // "exclude" gilt für jede Regel (Pfadausnahme), alles andere steht im Regelkatalog.
  Result := Default(TPatternOption);
  Result.Exists := AOption = 'exclude';
  for mRule in FRules do
  begin
    if not SameText(mRule.Id, ARule) then
    begin
      Continue;
    end;
    for mOption in mRule.Options do
    begin
      if SameText(mOption.Name, AOption) then
      begin
        Result.Exists := True;
        Result.DefaultJson := mOption.DefaultJson;
        Exit;
      end;
    end;
  end;
end;

procedure TLinterPatterns.Add(const APath, AText: string; const AMarks: TArray<TBaselineMark>);
begin
  FPatterns.AddSuppressions(APath, AText);
  FPatterns.AddBaselined(APath, AText, AMarks);
end;

function TLinterPatterns.Render(AFormat: TFindingsFormat): string;
begin
  Result := FPatterns.Render(AFormat, Lookup);
end;

class function TLinterPatterns.OptionError(const AOptions: TCommandLineOptions): string;
var
  mSize: Integer;
begin
  Result := '';
  if not (AOptions.SuppressionPatterns or (AOptions.MinPatternSizeText <> '')) then
  begin
    Exit;
  end;
  if AOptions.SuppressionPatterns and (AOptions.SuppressionStats or AOptions.Metrics or AOptions.Todos) then
  begin
    Result := cTexts[TLinterPatternsText.Exclusive].Text;
  end
  else if not MinSizeOf(AOptions, mSize) then
  begin
    Result := cTexts[TLinterPatternsText.MinSize].Fmt([AOptions.MinPatternSizeText]);
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Patterns', cTexts);

end.
