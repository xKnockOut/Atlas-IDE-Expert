/// <summary>--rule-gaps: Compilermeldungen eines Baus, an deren Stelle keine Regel anschlägt.</summary>
/// <remarks>
/// Host-Rolle Core: --rule-gaps &lt;Compilerausgabe&gt; (#3933). Liest die Ausgabe eines Delphi-Baus (dcc oder
/// MSBuild),
/// prüft das Ziel aus --check mit allen Regeln (wie --check, ohne Ausgabe) und nennt die Compilermeldungen, zu denen
/// kein passender Atlas-Befund vorliegt (Regellücken, TRuleGaps.Compare). Die Abbildung Code → Regel ist die von
/// explain_compiler_message: Fallen und "compilerCodes" des Regelkatalogs. Relative Pfade der Meldungen gelten zum
/// Ziel (Ordner) bzw. zu seinem Ordner. Ausgabe als Text (Standard), JSON (--format json, Format des Speichers) oder
/// Issue-Entwurf je Code (--format markdown) auf stdout bzw. in --output; --rule-gaps-store &lt;Datei&gt; führt die
/// Lücken
/// in den lokalen Speicher zusammen (90 Tage). Mit --fail-on-match Exit-Code 1, wenn es Lücken gibt. Nichts wird
/// gesendet.</remarks>
unit Core.Linter.RuleGaps;

interface

uses
  Core.CommandLine,
  Core.Linter.Host;

type
  TLinterRuleGaps = class
  public
    /// <summary>Exit-Code 0; 1 mit --fail-on-match und Lücken; 3 bei Aufruffehlern.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.DateUtils,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.OutputParser,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Compiler.RuleGapReport,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Leaks.Contract,
  Atlas.Common.Localization.Texts,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Core.Linter.Check,
  Core.Linter.LeakGaps;

{$SCOPEDENUMS ON}

type
  TLinterRuleGapsText = (Formats, Unreadable);
  TRuleGapsFormat = (Text, Json, Markdown);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterRuleGapsText] of TAtlasText = (
    (De: '--rule-gaps gibt es mit --format text (Standard), json oder markdown';
    En: '--rule-gaps exists with --format text (default), json or markdown'),
    (De: 'Die Compilerausgabe %s lässt sich nicht lesen'; En: 'The compiler output %s cannot be read'));
  cFormatNames: array[TRuleGapsFormat] of string = ('text', 'json', 'markdown');

/// <summary>Befunde der geprüften Dateien als Zeilenliste (Zeile ab 1), wie für das Leck-Rückspiel.</summary>
function FindingsOf(const AChecked: TArray<TCheckedFile>): TArray<TRuleGapFinding>;
var
  mFindings: TArray<TLeakGapFinding>;
  mIndex: Integer;
begin
  mFindings := TLinterLeakGaps.FindingsOf(AChecked);
  SetLength(Result, Length(mFindings));
  for mIndex := 0 to High(mFindings) do
  begin
    Result[mIndex].FileName := mFindings[mIndex].FileName;
    Result[mIndex].Line := mFindings[mIndex].Line;
    Result[mIndex].RuleId := mFindings[mIndex].RuleId;
  end;
end;

/// <summary>Meldungen der Compilerausgabe AText; Zeile und Spalte ab 1.</summary>
function MessagesOf(const AText, AWorkingDir: string): TArray<TCompilerExplainMessage>;
var
  mMessages: TArray<TCompilerMessage>;
  mIndex: Integer;
begin
  mMessages := TCompilerOutputParser.Parse(TTextLines.SplitLines(AText), AWorkingDir);
  SetLength(Result, Length(mMessages));
  for mIndex := 0 to High(mMessages) do
  begin
    Result[mIndex].Code := mMessages[mIndex].Code;
    Result[mIndex].Text := mMessages[mIndex].Text;
    Result[mIndex].FileName := mMessages[mIndex].FileName;
    Result[mIndex].Line := mMessages[mIndex].Line + 1;
    Result[mIndex].Column := mMessages[mIndex].Column + 1;
  end;
end;

/// <summary>Code (groß) → Regeln mit ihm in "compilerCodes" des Regelkatalogs.</summary>
function CodeRulesOf(const AInfos: TArray<TFindingRuleInfo>): TDictionary<string, TArray<string>>;
var
  mInfo: TFindingRuleInfo;
  mCode: string;
  mRules: TArray<string>;
begin
  Result := TDictionary<string, TArray<string>>.Create;
  for mInfo in AInfos do
  begin
    for mCode in mInfo.CompilerCodes do
    begin
      mRules := nil;
      Result.TryGetValue(UpperCase(mCode), mRules);
      Result.AddOrSetValue(UpperCase(mCode), mRules + [mInfo.Id]);
    end;
  end;
end;

function WorkingDirOf(const ATarget: TLinterTarget): string;
begin
  Result := ATarget.Target;
  if not ATarget.IsFolder then
  begin
    Result := ExtractFilePath(ATarget.Target);
  end;
end;

/// <summary>Erklärung je Meldung der Compilerausgabe mit den Regeln aus Fallen und Regelkatalog.</summary>
function Explanations(const AOutputText: string; const AHost: TCoreLinterHost; const ATarget: TLinterTarget):
  TArray<TCompilerExplanation>;
var
  mRequest: TCompilerExplainRequest;
  mCodeRules: TDictionary<string, TArray<string>>;
begin
  mRequest := TCompilerExplainRequest.Create(MessagesOf(AOutputText, WorkingDirOf(ATarget)), TAtlasLocale.Language);
  mRequest.WithoutFixes := True;
  mRequest.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TLinterFiles.ReadText(AFileName, AText);
    end;
  mCodeRules := CodeRulesOf(AHost.Rules.Infos(TLinterSettings.Load(ATarget.ConfigRoot), False));
  try
    mRequest.Rules :=
      function(const ACode: string): TArray<string>
      begin
        if not mCodeRules.TryGetValue(UpperCase(ACode), Result) then
        begin
          Result := nil;
        end;
      end;
    Result := TCompilerExplainer.Explain(mRequest);
  finally
    mCodeRules.Free;
  end;
end;

/// <summary>Lücken der Compilerausgabe gegen die Befunde des Ziels und was dafür verglichen ist; False, wenn die
/// Prüfung nicht startet.</summary>
function Analyze(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost; const ATarget: TLinterTarget;
  const AOutputText: string; out AGaps: TArray<TRuleGap>; out ACompared: TArray<TRuleGapFileCode>): Boolean;
var
  mExplanations: TArray<TCompilerExplanation>;
  mCheck: TLinterCheck;
  mChecked: TArray<TCheckedFile>;
  mFiles: TArray<string>;
begin
  AGaps := nil;
  ACompared := nil;
  mCheck := TLinterCheck.Create(AOptions, ATarget.ConfigRoot, AHost);
  try
    Result := mCheck.Collect(mChecked, mFiles);
  finally
    mCheck.Free;
  end;
  if Result then
  begin
    mExplanations := Explanations(AOutputText, AHost, ATarget);
    ACompared := TRuleGaps.Compared(mExplanations);
    AGaps := TRuleGaps.Compare(mExplanations, FindingsOf(mChecked), '', TTimeZone.Local.ToUniversalTime(Now));
  end;
end;

/// <summary>Ausgabeformat aus --format; False mit Meldung bei anderem Wert.</summary>
function ReadFormat(const AOptions: TCommandLineOptions; out AFormat: TRuleGapsFormat): Boolean;
var
  mIndex: Integer;
begin
  AFormat := TRuleGapsFormat.Text;
  mIndex := IndexText(AOptions.FormatText, cFormatNames);
  Result := (AOptions.FormatText = '') or (mIndex >= 0);
  if mIndex >= 0 then
  begin
    AFormat := TRuleGapsFormat(mIndex);
  end;
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterRuleGapsText.Formats].Text);
  end;
end;

/// <summary>Compilerausgabe und Ziel; False mit Meldung, wenn eines davon nicht geht.</summary>
function ReadInputs(const AOptions: TCommandLineOptions; out AOutputText: string; out ATarget: TLinterTarget):
  Boolean;
begin
  Result := TLinterFiles.ReadText(AOptions.RuleGapsFile, AOutputText);
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterRuleGapsText.Unreadable].Fmt([AOptions.RuleGapsFile]));
    Exit;
  end;
  Result := TLinterSettings.Validate(AOptions) and TLinterTarget.ResolveCheck(AOptions, ATarget);
end;

/// <summary>Führt AGaps mit dem Speicher aus --rule-gaps-store zusammen; ACompared nimmt inzwischen gedeckte Lücken
/// mit. Ohne Angabe nichts.</summary>
procedure UpdateStore(const AOptions: TCommandLineOptions; const AGaps: TArray<TRuleGap>;
  const ACompared: TArray<TRuleGapFileCode>);
var
  mStored: string;
begin
  if AOptions.RuleGapsStore = '' then
  begin
    Exit;
  end;
  if not TLinterFiles.ReadText(AOptions.RuleGapsStore, mStored) then
  begin
    mStored := '';
  end;
  TLinterOutput.SaveUtf8(AOptions.RuleGapsStore, TRuleGapReport.Json(TRuleGaps.Merge(TRuleGapReport.Parse(mStored),
    AGaps, ACompared, TTimeZone.Local.ToUniversalTime(Now))));
end;

function OutputOf(AFormat: TRuleGapsFormat; const AGaps: TArray<TRuleGap>): string;
var
  mGroup: TRuleGapGroup;
begin
  Result := '';
  case AFormat of
    TRuleGapsFormat.Text:
      Result := TRuleGapReport.Text(TRuleGaps.Groups(AGaps));
    TRuleGapsFormat.Json:
      Result := TRuleGapReport.Json(AGaps);
    TRuleGapsFormat.Markdown:
      begin
        for mGroup in TRuleGaps.Groups(AGaps) do
        begin
          Result := Result + TRuleGapReport.IssueDraft(mGroup) + sLineBreak;
        end;
      end;
  end;
end;

class function TLinterRuleGaps.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer;
var
  mFormat: TRuleGapsFormat;
  mTarget: TLinterTarget;
  mOutputText: string;
  mGaps: TArray<TRuleGap>;
  mCompared: TArray<TRuleGapFileCode>;
begin
  TLinterOutput.Warnings(AOptions);
  if not ReadFormat(AOptions, mFormat) or not ReadInputs(AOptions, mOutputText, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    if not Analyze(AOptions, AHost, mTarget, mOutputText, mGaps, mCompared) then
    begin
      Exit(TFindingsOutput.cExitFailure);
    end;
    UpdateStore(AOptions, mGaps, mCompared);
    TLinterOutput.Write(AOptions, OutputOf(mFormat, mGaps));
    Result := TFindingsOutput.cExitClean;
    if AOptions.FailOnMatch and (mGaps <> nil) then
    begin
      Result := TFindingsOutput.cExitFindings;
    end;
  except
    on E: Exception do
    begin
      TLinterOutput.Error(Format('%s: %s', [E.ClassName, E.Message]));
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.RuleGaps', cTexts);

end.
