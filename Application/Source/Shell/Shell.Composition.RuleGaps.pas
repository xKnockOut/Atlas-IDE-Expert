/// <summary>Befehl atlas.server.ruleGaps der Komposition (#3933): Regellücken nach einem Delphi-Bau.</summary>
/// <remarks>
/// Befehl atlas.server.ruleGaps (#3933) der Komposition: gibt TLspRuleGaps Quelltexte, Befunde, Regeln, die Fallen des
/// Projekts und den Speicher. Die Befunde sind die der Editor-Prüfung am selben Text (Memo): Nach einem Bau liegen sie
/// für offene Dateien meist schon vor. Ist die Prüfung aus (ruleChecks.enabled), gibt es keine Befunde, und die
/// Meldungen bleiben ungeprüft. Ins Log gehen nur Zahlen.</remarks>
unit Shell.Composition.RuleGaps;

interface

uses
  System.JSON,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Compiler.RuleGaps,
  Lsp.Commands,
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
    /// <summary>Befunde der Editor-Prüfung in AText der Datei AFileName, Zeile ab 1; False, wenn für sie keine Regeln
    /// laufen oder sie keine Unit und kein Projekt ist.</summary>
    class function Findings(const AServices: TShellRuleGapServices; const AFileName, AText: string;
      out AFindings: TArray<TRuleGapFinding>): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.DateUtils,
  System.Diagnostics,
  Atlas.Text.Json,
  Atlas.Common.Compiler.RuleGapScan,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Rules.CheckContext,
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
    function(const AFileName, AText: string; out AFindings: TArray<TRuleGapFinding>): Boolean
    begin
      Result := TShellRuleGaps.Findings(AServices, AFileName, AText, AFindings);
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

{ TShellRuleGaps }

class procedure TShellRuleGaps.Attach(ACommands: TLspCommands; const AServices: TShellRuleGapServices);
var
  mServices: TShellRuleGapServices;
begin
  mServices := AServices;
  ACommands.Register(TLspRuleGaps.cCommand,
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
  out AFindings: TArray<TRuleGapFinding>): Boolean;
var
  mContext: TRuleCheckContext;
  mTree: TSyntaxTree;
  mFinding: TRuleFinding;
  mGapFinding: TRuleGapFinding;
begin
  AFindings := nil;
  Result := MatchText(ExtractFileExt(AFileName), ['.pas', '.dpr', '.dpk']) and
    AServices.RuleContextFor(TDocumentUris.FromPath(AFileName), mContext) and (mContext.Rules <> nil);
  if not Result then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.ParseFile(AFileName, AText);
  try
    for mFinding in mContext.SharedFindings(AText, mTree, nil) do
    begin
      mGapFinding.FileName := AFileName;
      mGapFinding.Line := mFinding.Range.StartPos.Line + 1;
      mGapFinding.RuleId := mFinding.RuleId;
      AFindings := AFindings + [mGapFinding];
    end;
  finally
    mTree.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.RuleGaps', cTexts);

end.
