/// <summary>MCP-Werkzeug find_rule_gaps: Compilermeldungen eines Delphi-Baus ohne passenden Atlas-Befund.</summary>
/// <remarks>
/// MCP-Werkzeug find_rule_gaps (#3933): vergleicht die Meldungen eines Delphi-Baus (messages, z. B. aus
/// build_project oder get_last_build) mit den Befunden der Prüfregeln an derselben Stelle und nennt die Meldungen
/// ohne passenden Befund (Regellücken, TRuleGaps.Compare). Geprüft werden die Dateien der Meldungen mit dem heutigen
/// Stand über Scope.Checks, wie bei get_diagnostics; die Abbildung Code → Regel ist die von explain_compiler_message
/// (Fallen, auch die des Projekts, und "compilerCodes" des Regelkatalogs). Meldungen zu Dateien, die ReadText nicht
/// liefert (außerhalb des Arbeitsordners, z. B. RTL), werden nicht verglichen, sondern nur gezählt: Ohne Prüfung wäre
/// jede eine Lücke.
/// Mit StoreText (Inhalt des Speichers aus --rule-gaps-store) kommen die gesammelten Lücken dazu, wie beim
/// Zusammenführen (90 Tage, dieselbe Stelle ersetzt); geschrieben wird nichts. Ausgabe als Text je Code, als JSON im
/// Format des Speichers oder als Issue-Entwurf je Code (Markdown), mit TRuleGapReport.</remarks>
unit Mcp.RuleGapTools;

interface

uses
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.TrapCatalog,
  Mcp.Contract,
  Mcp.IndexTools;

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
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Compiler.RuleGapReport,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Names,
  Mcp.Server;

{$SCOPEDENUMS ON}

type
  TRuleGapToolsText = (NoInput, Formats, Outside);
  TRuleGapFormat = (Text, Json, Markdown);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TRuleGapToolsText] of TAtlasText = (
    (De: 'Keine Eingabe: messages (Meldungen des Baus) oder store (Speicher der Regellücken) angeben.';
    En: 'No input: give messages (messages of the build) or store (store of the rule gaps).'),
    (De: '"format" ist text, json oder markdown'; En: '"format" is text, json or markdown'),
    (De: '%d Meldungen außerhalb des Arbeitsordners (z. B. RTL) nicht verglichen.';
    En: '%d messages outside the working folder (e.g. RTL) not compared.'));
  cFormatNames: array[TRuleGapFormat] of string = ('text', 'json', 'markdown');

type
  /// <summary>Quelltexte der Dateien der Meldungen, Schlüssel ist der volle Pfad.</summary>
  TSourceTexts = TDictionary<string, string>;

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

/// <summary>Meldungen mit vollem Pfad, deren Datei sich lesen lässt (Text in ATexts), und die ohne Datei; die übrigen
/// zählt ASkipped.</summary>
function ReadableMessages(const ARequest: TMcpRuleGapRequest; ATexts: TSourceTexts; out ASkipped: Integer):
  TArray<TCompilerExplainMessage>;
var
  mMessage: TCompilerExplainMessage;
  mItem: TCompilerExplainMessage;
  mText: string;
begin
  Result := nil;
  ASkipped := 0;
  for mItem in ARequest.Messages do
  begin
    mMessage := mItem;
    mMessage.FileName := FullNameOf(ARequest.Scope.Root, mMessage.FileName);
    if (mMessage.FileName <> '') and not ATexts.ContainsKey(mMessage.FileName) then
    begin
      if not Assigned(ARequest.ReadText) or not ARequest.ReadText(mMessage.FileName, mText) then
      begin
        Inc(ASkipped);
        Continue;
      end;
      ATexts.Add(mMessage.FileName, mText);
    end;
    Result := Result + [mMessage];
  end;
end;

/// <summary>Befunde der Prüfregeln in den Dateien aus ATexts; Zeile ab 1.</summary>
function FindingsOf(const AScope: TMcpRuleScope; ATexts: TSourceTexts): TArray<TRuleGapFinding>;
var
  mPair: TPair<string, string>;
  mFinding: TRuleFinding;
  mGapFinding: TRuleGapFinding;
begin
  Result := nil;
  for mPair in ATexts do
  begin
    for mFinding in AScope.Checks.Check(mPair.Key, TTextNames.RelativeTo(AScope.Root, mPair.Key), mPair.Value,
      AScope.Settings) do
    begin
      mGapFinding.FileName := mPair.Key;
      mGapFinding.Line := mFinding.Range.StartPos.Line + 1;
      mGapFinding.RuleId := mFinding.RuleId;
      Result := Result + [mGapFinding];
    end;
  end;
end;

/// <summary>Lücken der Meldungen aus ARequest gegen die Befunde ihrer Dateien.</summary>
function NewGaps(const ARequest: TMcpRuleGapRequest; out ASkipped: Integer): TArray<TRuleGap>;
var
  mTexts: TSourceTexts;
  mExplain: TCompilerExplainRequest;
begin
  mTexts := TSourceTexts.Create;
  try
    mExplain := TCompilerExplainRequest.Create(ReadableMessages(ARequest, mTexts, ASkipped), TAtlasLocale.Language);
    mExplain.Rules := ARequest.Rules;
    mExplain.ProjectTraps := ARequest.ProjectTraps;
    mExplain.ReadText :=
      function(const AFileName: string; out AText: string): Boolean
      begin
        Result := mTexts.TryGetValue(AFileName, AText);
      end;
    Result := TRuleGaps.Compare(TCompilerExplainer.Explain(mExplain), FindingsOf(ARequest.Scope, mTexts),
      ARequest.DelphiVersion, ARequest.Now);
  finally
    mTexts.Free;
  end;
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

{ TMcpRuleGapTools }

class function TMcpRuleGapTools.Answer(const ARequest: TMcpRuleGapRequest): string;
var
  mFormat: TRuleGapFormat;
  mGaps: TArray<TRuleGap>;
  mSkipped: Integer;
begin
  mFormat := FormatOf(ARequest.Format);
  if (ARequest.Messages = nil) and (ARequest.StoreText = '') then
  begin
    raise EMcpToolError.Create(cTexts[TRuleGapToolsText.NoInput].Text);
  end;
  mGaps := NewGaps(ARequest, mSkipped);
  if ARequest.StoreText <> '' then
  begin
    mGaps := TRuleGaps.Merge(TRuleGapReport.Parse(ARequest.StoreText), mGaps, ARequest.Now);
  end;
  Result := Rendered(mFormat, mGaps);
  if (mFormat <> TRuleGapFormat.Json) and (mSkipped > 0) then
  begin
    Result := TrimRight(Result) + sLineBreak + sLineBreak + cTexts[TRuleGapToolsText.Outside].Fmt([mSkipped]);
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.RuleGapTools', cTexts);

end.
