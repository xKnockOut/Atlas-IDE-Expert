/// <summary>MCP-Werkzeug find_rule_gaps: Compilermeldungen eines Delphi-Baus ohne passenden Atlas-Befund.</summary>
/// <remarks>
/// MCP-Werkzeug find_rule_gaps (#3933): vergleicht die Meldungen eines Delphi-Baus (messages, z. B. aus
/// build_project oder get_last_build) mit den Befunden der Prüfregeln an derselben Stelle und nennt die Meldungen
/// ohne passenden Befund (Regellücken, TRuleGapScan). Geprüft werden die Dateien der Meldungen mit dem heutigen
/// Stand über Scope.Checks, wie bei get_diagnostics; die Abbildung Code → Regel ist die von explain_compiler_message
/// (Fallen, auch die des Projekts, und "compilerCodes" des Regelkatalogs). Meldungen zu Dateien, die ReadText nicht
/// liefert (außerhalb des Arbeitsordners, z. B. RTL), werden nicht verglichen, sondern nur gezählt: Ohne Prüfung wäre
/// jede eine Lücke.
/// Mit StoreText (Inhalt des Speichers aus --rule-gaps-store) kommen die gesammelten Lücken dazu, wie beim
/// Zusammenführen (90 Tage, je Datei ersetzt); geschrieben wird nichts. Ausgabe als Text je Code, als JSON im
/// Format des Speichers oder als Issue-Entwurf je Code (Markdown), mit TRuleGapReport.</remarks>
unit Mcp.Internals.RuleGapTools;

interface

uses
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.TrapCatalog,
  Atlas.Common.Configuration.Contract,
  Mcp.Internals.RuleScope,
  Mcp.Contract.RuleDocs,
  Mcp.Internals.IndexTools;

type
  TMcpRuleGapRequest = record
    /// <summary>Meldungen des Baus; Line ab 1, relative Dateinamen gelten zu Scope.Root.</summary>
    Messages: TArray<TCompilerExplainMessage>;
    /// <summary>Inhalt des Speichers (TRuleGapReport.Json); '' = ohne Speicher.</summary>
    StoreText: string;
    /// <summary>Prüfung der Dateien der Meldungen.</summary>
    Scope: TMcpRuleScope;
    /// <summary>Liest eine Datei der Meldungen; False = außerhalb des Arbeitsordners oder unlesbar.</summary>
    ReadText: TMcpReadText;
    /// <summary>Regeln mit dem Code in "compilerCodes"; nil = nur die Regeln der Fallen.</summary>
    Rules: TCompilerExplainRules;
    /// <summary>Fallen des Projekts (compiler.trapCatalog); ihre Regeln decken Meldungen wie die der eingebauten.
    /// </summary>
    ProjectTraps: TArray<TProjectTrap>;
    /// <summary>Sagt je Datei, welche Regeln dort aus sind (TMcpRuleGapTools.OffRules): Was nur sie melden, ist keine
    /// Lücke. nil = alle an.</summary>
    RuleDocs: IMcpRuleDocs;
    /// <summary>Delphi-Version des Baus für die neuen Lücken; '' = unbekannt.</summary>
    DelphiVersion: string;
    /// <summary>text (Vorgabe bei ''), json oder markdown.</summary>
    Format: string;
    /// <summary>Zeitpunkt (UTC) für die neuen Lücken und die Frist des Speichers.</summary>
    Now: TDateTime;
  end;

  TMcpRuleGapTools = class
  public
    /// <summary>Antwort des Werkzeugs im Format ARequest.Format; EMcpToolError ohne Meldungen und Speicher oder bei
    /// unbekanntem Format.</summary>
    class function Answer(const ARequest: TMcpRuleGapRequest): string; static;
    /// <summary>Regeln aus ARuleDocs, die unter ASettings für die Datei ARelativePath nicht laufen, auch wegen
    /// "overrides"; nil ohne ARuleDocs.</summary>
    class function OffRules(const ARuleDocs: IMcpRuleDocs; const ASettings: TServerSettings;
      const ARelativePath: string): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Exclusions,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Compiler.RuleGapScan,
  Atlas.Common.Compiler.RuleGapReport,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Names,
  Mcp.Contract.Errors;

{$SCOPEDENUMS ON}

type
  TRuleGapToolsText = (NoInput, Formats, Outside, Unchecked);
  TRuleGapFormat = (Text, Json, Markdown);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TRuleGapToolsText] of TAtlasText = (
    (De: 'Keine Eingabe: messages (Meldungen des Baus) oder store (Speicher der Regellücken) angeben.';
    En: 'No input: give messages (messages of the build) or store (store of the rule gaps).'),
    (De: '"format" ist text, json oder markdown'; En: '"format" is text, json or markdown'),
    (De: '%d Meldungen außerhalb des Arbeitsordners (z. B. RTL) nicht verglichen.';
    En: '%d messages outside the working folder (e.g. RTL) not compared.'),
    (De: '%d Meldungen nicht verglichen: Ihre Regeln sind im Projekt aus, oder die Datei ist ausgeschlossen (exclude).';
    En: '%d messages not compared: their rules are off in the project, or the file is excluded (exclude).'));
  cFormatNames: array[TRuleGapFormat] of string = ('text', 'json', 'markdown');

function FormatOf(const AText: string): TRuleGapFormat;
var
  mIndex: Integer;
begin
  Result := TRuleGapFormat.Text;
  if AText = '' then
  begin
    Exit;
  end;
  mIndex := IndexText(AText, cFormatNames);
  if mIndex < 0 then
  begin
    raise EMcpToolError.Create(cTexts[TRuleGapToolsText.Formats].Text);
  end;
  Result := TRuleGapFormat(mIndex);
end;

function FullNameOf(const ARoot, AFileName: string): string;
begin
  Result := AFileName;
  if (Result <> '') and not TPath.IsPathRooted(Result) then
  begin
    Result := TPath.Combine(ARoot, Result);
  end;
end;

/// <summary>Meldungen aus ARequest mit vollem Pfad.</summary>
function RootedMessages(const ARequest: TMcpRuleGapRequest): TArray<TCompilerExplainMessage>;
var
  mIndex: Integer;
begin
  Result := Copy(ARequest.Messages);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].FileName := FullNameOf(ARequest.Scope.Root, Result[mIndex].FileName);
  end;
end;

/// <summary>Befunde der Prüfregeln aus AScope in AText der Datei AFileName; Zeile ab 1.</summary>
function FindingsOf(const AScope: TMcpRuleScope; const AFileName, AText: string): TArray<TRuleGapFinding>;
var
  mFinding: TRuleFinding;
  mGapFinding: TRuleGapFinding;
begin
  Result := nil;
  for mFinding in AScope.Checks.Check(AFileName, TTextNames.RelativeTo(AScope.Root, AFileName), AText,
    AScope.Settings) do
  begin
    mGapFinding.FileName := AFileName;
    mGapFinding.Line := mFinding.Range.StartPos.Line + 1;
    mGapFinding.RuleId := mFinding.RuleId;
    Result := Result + [mGapFinding];
  end;
end;

/// <summary>Lücken der Meldungen aus ARequest gegen die Befunde ihrer Dateien.</summary>
function Scanned(const ARequest: TMcpRuleGapRequest): TRuleGapScanResult;
var
  mScan: TRuleGapScanRequest;
  mScope: TMcpRuleScope;
  mReadText: TMcpReadText;
  mRuleDocs: IMcpRuleDocs;
begin
  mScan := Default(TRuleGapScanRequest);
  mScan.Messages := RootedMessages(ARequest);
  // Zwei gleich aufgebaute Methodenreferenztypen sind in Delphi 12 verschieden: umwickeln.
  mReadText := ARequest.ReadText;
  mScan.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := Assigned(mReadText) and mReadText(AFileName, AText);
    end;
  mScan.Rules := ARequest.Rules;
  mScan.ProjectTraps := ARequest.ProjectTraps;
  mScan.DelphiVersion := ARequest.DelphiVersion;
  mScan.Date := ARequest.Now;
  mScope := ARequest.Scope;
  mRuleDocs := ARequest.RuleDocs;
  mScan.Findings :=
    function(const AFileName, AText: string; out ACheck: TRuleGapCheck): Boolean
    var
      mRelativePath: string;
    begin
      ACheck := Default(TRuleGapCheck);
      mRelativePath := TTextNames.RelativeTo(mScope.Root, AFileName);
      Result := not TExclusions.Contains(mScope.Settings.Exclude, mRelativePath);
      if Result then
      begin
        ACheck.OffRules := TMcpRuleGapTools.OffRules(mRuleDocs, mScope.Settings, mRelativePath);
        ACheck.Findings := FindingsOf(mScope, AFileName, AText);
      end;
    end;
  Result := TRuleGapScan.Run(mScan);
end;

function Rendered(AFormat: TRuleGapFormat; const AGaps: TArray<TRuleGap>): string;
var
  mGroup: TRuleGapGroup;
begin
  if AFormat = TRuleGapFormat.Json then
  begin
    Exit(TRuleGapReport.Json(AGaps));
  end;
  if (AFormat = TRuleGapFormat.Text) or (AGaps = nil) then
  begin
    Exit(TRuleGapReport.Text(TRuleGaps.Groups(AGaps)));
  end;
  Result := '';
  for mGroup in TRuleGaps.Groups(AGaps) do
  begin
    Result := Result + TRuleGapReport.IssueDraft(mGroup) + sLineBreak;
  end;
end;

/// <summary>Absatz mit der Zahl nicht verglichener Meldungen; '' bei 0.</summary>
function Note(AText: TRuleGapToolsText; ACount: Integer): string;
begin
  Result := '';
  if ACount > 0 then
  begin
    Result := sLineBreak + cTexts[AText].Fmt([ACount]) + sLineBreak;
  end;
end;

{ TMcpRuleGapTools }

class function TMcpRuleGapTools.Answer(const ARequest: TMcpRuleGapRequest): string;
var
  mFormat: TRuleGapFormat;
  mGaps: TArray<TRuleGap>;
  mScan: TRuleGapScanResult;
begin
  mFormat := FormatOf(ARequest.Format);
  if (ARequest.Messages = nil) and (ARequest.StoreText = '') then
  begin
    raise EMcpToolError.Create(cTexts[TRuleGapToolsText.NoInput].Text);
  end;
  mScan := Scanned(ARequest);
  mGaps := mScan.Gaps;
  if ARequest.StoreText <> '' then
  begin
    mGaps := TRuleGaps.Merge(TRuleGapReport.Parse(ARequest.StoreText), mGaps, mScan.Compared, ARequest.Now);
  end;
  Result := Rendered(mFormat, mGaps);
  if mFormat <> TRuleGapFormat.Json then
  begin
    Result := Result + Note(TRuleGapToolsText.Outside, mScan.Skipped) +
      Note(TRuleGapToolsText.Unchecked, mScan.Unchecked);
  end;
end;

class function TMcpRuleGapTools.OffRules(const ARuleDocs: IMcpRuleDocs; const ASettings: TServerSettings;
  const ARelativePath: string): TArray<string>;
var
  mRule: TFindingRuleInfo;
begin
  Result := nil;
  if ARuleDocs = nil then
  begin
    Exit;
  end;
  for mRule in ARuleDocs.Rules(TAtlasLocale.Code(TTextLanguage.English)) do
  begin
    if not ARuleDocs.RuleOn(mRule.Id, ASettings, ARelativePath) then
    begin
      Result := Result + [mRule.Id];
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.RuleGapTools', cTexts);

end.
