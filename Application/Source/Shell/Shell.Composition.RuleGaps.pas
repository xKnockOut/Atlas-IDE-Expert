/// <summary>Befehl atlas.server.ruleGaps der Komposition (#3933): Regellücken nach einem Delphi-Bau.</summary>
/// <remarks>
/// Befehl atlas.server.ruleGaps (#3933) der Komposition: gibt TLspRuleGaps Quelltexte, Befunde, Regeln, die Fallen des
/// Projekts und den Speicher. Die Befunde sind die der Editor-Prüfung am selben Text (Memo): Nach einem Bau liegen sie
/// für offene Dateien meist schon vor. Dazu kommen die Syntaxfehler des Parsers. Ist die Prüfung aus
/// (ruleChecks.enabled) oder laden Projekte oder Index noch, bleiben die Meldungen ungeprüft: Ohne Index schweigen die
/// Regeln über mehrere Units, und jede ihrer Meldungen sähe wie eine Lücke aus. Der Befehl läuft nebenläufig. Ins Log
/// gehen nur Zahlen.</remarks>
unit Shell.Composition.RuleGaps;

interface

uses
  System.JSON,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Compiler.RuleGapScan,
  Lsp.Adapters.Commands,
  Lsp.CompilerExplain,
  Shell.Composition.Baselines;

type
  /// <summary>Was der Befehl von der Komposition braucht.</summary>
  TShellRuleGapServices = record
    Logger: ILogger;
    /// <summary>Quelltext einer eigenen Datei; False für RTL und Bibliotheken.</summary>
    ReadText: TDocumentReadText;
    /// <summary>Umfeld der Editor-Prüfung; ohne Regeln, wenn sie aus ist.</summary>
    RuleContextFor: TShellRuleContextFunc;
    TrapsFor: TLspTrapCatalogFunc;
    /// <summary>Datei der gesammelten Lücken.</summary>
    StoreFile: string;
  end;

  TShellRuleGaps = class
  public
    /// <summary>Meldet den Befehl an.</summary>
    class procedure Attach(ACommands: TLspCommands; const AServices: TShellRuleGapServices); static;
    /// <summary>Führt den Befehl aus; der Aufrufer übernimmt das Ergebnis.</summary>
    class function Run(const AServices: TShellRuleGapServices; const AArguments: TJSONArray): TJSONValue; static;
    /// <summary>Befunde der Editor-Prüfung und Syntaxfehler in AText der Datei AFileName samt den Regeln, die für sie
    /// aus sind; False, wenn für sie keine Regeln laufen, Projekte oder Index noch laden oder sie keine Unit und kein
    /// Projekt ist.</summary>
    class function Findings(const AServices: TShellRuleGapServices; const AFileName, AText: string;
      out ACheck: TRuleGapCheck): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.DateUtils,
  System.Diagnostics,
  Atlas.Text.Json,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Rules.CheckContext,
  Rules.Checker,
  Rules.Contract,
  Rules.Engine,
  Mcp.CompilerMessageTools,
  Lsp.RuleGaps,
  Shell.Composition.Mcp;

{$SCOPEDENUMS ON}

type
  TRuleGapsHostText = (Collected);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TRuleGapsHostText] of TAtlasText = (
    (De: 'Regellücken: %d neu, %d gesamt, bis Datei %d von %d, %d ms';
    En: 'Rule gaps: %d new, %d in total, up to file %d of %d, %d ms'));

  /// <summary>Zeit eines Laufs von "collect" in ms: kurz genug, dass Vervollständigung und Hover dahinter nicht
  /// warten.</summary>
  cMaxMilliseconds = 400;

/// <summary>Findings als Methodenreferenz (eigene Routine: kein gemeinsamer Rahmen mit dem Aufrufer).</summary>
function FindingsOf(const AServices: TShellRuleGapServices): TRuleGapFindingsFunc;
begin
  Result :=
    function(const AFileName, AText: string; out ACheck: TRuleGapCheck): Boolean
    begin
      Result := TShellRuleGaps.Findings(AServices, AFileName, AText, ACheck);
    end;
end;

/// <summary>Dienste des Befehls aus denen der Komposition.</summary>
function CommandServices(const AServices: TShellRuleGapServices): TLspRuleGapServices;
begin
  Result := Default(TLspRuleGapServices);
  Result.ReadText := AServices.ReadText;
  Result.Findings := FindingsOf(AServices);
  Result.Rules := TMcpCompilerMessageTools.RulesPort(TMcpComposition.RuleDocs);
  Result.TrapsFor := AServices.TrapsFor;
  Result.Files := BaselineFiles;
  Result.StoreFile := AServices.StoreFile;
  Result.Now :=
    function: TDateTime
    begin
      Result := TTimeZone.Local.ToUniversalTime(System.SysUtils.Now);
    end;
  Result.MaxMilliseconds := cMaxMilliseconds;
end;

/// <summary>Kennungen der Regeln aus AContext und der Syntaxprüfung, die für seine Datei nicht laufen.</summary>
function OffRulesOf(const AContext: TRuleCheckContext): TArray<string>;
var
  mIds: TArray<string>;
  mRule: IRule;
  mId, mUnitName: string;
begin
  mIds := TArray<string>.Create(cSyntaxRuleId);
  for mRule in AContext.Rules do
  begin
    mIds := mIds + [mRule.Descriptor.Id];
  end;
  Result := nil;
  mUnitName := ChangeFileExt(ExtractFileName(AContext.FileName), '');
  for mId in mIds do
  begin
    if not TRuleEngine.RuleOn(mId, AContext.Settings, AContext.RelativePath, mUnitName) then
    begin
      Result := Result + [mId];
    end;
  end;
end;

/// <summary>AFindings der Datei AFileName für den Abgleich, Zeile ab 1.</summary>
function GapFindings(const AFileName: string; const AFindings: TArray<TRuleFinding>): TArray<TRuleGapFinding>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AFindings));
  for mIndex := 0 to High(AFindings) do
  begin
    Result[mIndex].FileName := AFileName;
    Result[mIndex].Line := AFindings[mIndex].Range.StartPos.Line + 1;
    Result[mIndex].RuleId := AFindings[mIndex].RuleId;
  end;
end;

{ TShellRuleGaps }

class procedure TShellRuleGaps.Attach(ACommands: TLspCommands; const AServices: TShellRuleGapServices);
var
  mServices: TShellRuleGapServices;
begin
  mServices := AServices;
  ACommands.RegisterConcurrent(TLspRuleGaps.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := Run(mServices, AArguments);
    end);
end;

class function TShellRuleGaps.Run(const AServices: TShellRuleGapServices; const AArguments: TJSONArray): TJSONValue;
var
  mGaps: TLspRuleGaps;
  mAnswer: TJSONObject;
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  mGaps := TLspRuleGaps.Create(CommandServices(AServices));
  try
    Result := mGaps.Execute(AArguments);
  finally
    mGaps.Free;
  end;
  mAnswer := Result as TJSONObject;
  // Nur der Abgleich nennt Dateien; die übrigen Aktionen sind Klicks im Dialog.
  if TJsonRead.Int(mAnswer, 'files') > 0 then
  begin
    AServices.Logger.Info(cTexts[TRuleGapsHostText.Collected].Fmt([TJsonRead.Int(mAnswer, 'new'),
      TJsonRead.Int(mAnswer, 'count'), TJsonRead.Int(mAnswer, 'next'), TJsonRead.Int(mAnswer, 'files'),
      Integer(mWatch.ElapsedMilliseconds)]));
  end;
end;

class function TShellRuleGaps.Findings(const AServices: TShellRuleGapServices; const AFileName, AText: string;
  out ACheck: TRuleGapCheck): Boolean;
var
  mContext: TRuleCheckContext;
  mTree: TSyntaxTree;
begin
  ACheck := Default(TRuleGapCheck);
  Result := MatchText(ExtractFileExt(AFileName), ['.pas', '.dpr', '.dpk']) and
    AServices.RuleContextFor(TDocumentUris.FromPath(AFileName), mContext) and (mContext.Rules <> nil) and
    (mContext.Services.Index <> nil);
  if not Result then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.ParseFile(AFileName, AText);
  try
    ACheck.Findings := GapFindings(AFileName, TFileChecker.SyntaxFindings(mTree.Diagnostics, mContext.Settings) +
      mContext.SharedFindings(AText, mTree, nil));
  finally
    mTree.Free;
  end;
  ACheck.OffRules := OffRulesOf(mContext);
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.RuleGaps', cTexts);

end.
