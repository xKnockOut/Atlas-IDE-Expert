/// <summary>--rule-gaps: Compilermeldungen eines Baus, an deren Stelle keine Regel anschlägt.</summary>
/// <remarks>
/// Host-Rolle Core: --rule-gaps &lt;Compilerausgabe&gt; (#3933). Liest die Ausgabe eines Delphi-Baus (dcc oder
/// MSBuild),
/// prüft das Ziel aus --check mit allen Regeln (wie --check, ohne Ausgabe) und nennt die Compilermeldungen, zu denen
/// kein passender Atlas-Befund vorliegt (Regellücken, TRuleGaps.Compare). Die Abbildung Code → Regel ist die von
/// explain_compiler_message: Fallen, auch die des Projekts (compiler.trapCatalog), und "compilerCodes" des
/// Regelkatalogs. Relative Pfade der Meldungen gelten zum Ziel (Ordner) bzw. zu seinem Ordner; im Speicher stehen sie
/// voll, damit dieselbe Datei aus jedem Aufrufordner dieselbe ist. Ausgabe als Text (Standard), JSON (--format json, Format des Speichers) oder
/// Issue-Entwurf je Code (--format markdown) auf stdout bzw. in --output; --rule-gaps-store &lt;Datei&gt; führt die
/// Lücken
/// in den lokalen Speicher zusammen (90 Tage); einen unlesbaren oder fremden lässt es stehen (Exit-Code 3). Mit --fail-on-match Exit-Code 1, wenn es Lücken gibt. Nichts wird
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
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.OutputParser,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Compiler.RuleGapReport,
  Atlas.Common.Compiler.TrapCatalog,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Leaks.Contract,
  Atlas.Common.Localization.Texts,
  Core.Workspace.Listings,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Core.Linter.Check,
  Core.Linter.LeakGaps;

{$SCOPEDENUMS ON}

type
  TLinterRuleGapsText = (Formats, Unreadable, StoreUnusable);
  TRuleGapsFormat = (Text, Json, Markdown);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterRuleGapsText] of TAtlasText = (
    (De: '--rule-gaps gibt es mit --format text (Standard), json oder markdown';
    En: '--rule-gaps exists with --format text (default), json or markdown'),
    (De: 'Die Compilerausgabe %s lässt sich nicht lesen'; En: 'The compiler output %s cannot be read'),
    (De: 'Der Speicher der Regellücken %s lässt sich nicht lesen oder hat ein anderes Format; er bleibt unverändert';
    En: 'The store of the rule gaps %s cannot be read or has another format; it is left unchanged'));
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

/// <summary>Erklärung je Meldung der Compilerausgabe mit den Regeln aus Fallen und Regelkatalog.</summary>
function Explanations(const AOutputText: string; const AHost: TCoreLinterHost; const ATarget: TLinterTarget):
  TArray<TCompilerExplanation>;
var
  mRequest: TCompilerExplainRequest;
  mSettings: TServerSettings;
  mCodeRules: TDictionary<string, TArray<string>>;
begin
  mSettings := TLinterSettings.Load(ATarget.ConfigRoot);
  mRequest := TCompilerExplainRequest.Create(MessagesOf(AOutputText, ATarget.ConfigRoot), TAtlasLocale.Language);
  mRequest.WithoutFixes := True;
  mRequest.ReadText := TCoreFileAccess.ReadTextFunc();
  mRequest.ProjectTraps := TProjectTrapCatalogs.LoadSetting(mSettings.Compiler.TrapCatalog,
    TLinterSettings.ConfigFolderOf(ATarget.ConfigRoot), mRequest.ReadText).Traps;
  mCodeRules := CodeRulesOf(AHost.Rules.Infos(mSettings, False));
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

/// <summary>Lücken im Speicher aus --rule-gaps-store; leer ohne Angabe, ohne Datei und bei leerer Datei. False mit
/// Meldung, wenn die Datei sich nicht lesen lässt oder etwas anderes enthält: Wer sie überschriebe, verlöre die
/// gesammelten Lücken.</summary>
function ReadStore(const AOptions: TCommandLineOptions; out AStored: TArray<TRuleGap>): Boolean;
var
  mText: string;
begin
  AStored := nil;
  Result := True;
  if (AOptions.RuleGapsStore = '') or not FileExists(AOptions.RuleGapsStore) then
  begin
    Exit;
  end;
  Result := TLinterFiles.ReadText(AOptions.RuleGapsStore, mText) and ((Trim(mText) = '') or
    (TJsonRead.FormatOf(mText) = TRuleGapReport.cFormat));
  if Result then
  begin
    AStored := TRuleGapReport.Parse(mText);
  end
  else
  begin
    TLinterOutput.Error(cTexts[TLinterRuleGapsText.StoreUnusable].Fmt([AOptions.RuleGapsStore]));
  end;
end;

/// <summary>Compilerausgabe und Ziel; False mit Meldung, wenn eines davon oder der Speicher nicht geht (vor der
/// Prüfung, die dauern kann).</summary>
function ReadInputs(const AOptions: TCommandLineOptions; out AOutputText: string; out ATarget: TLinterTarget):
  Boolean;
var
  mStored: TArray<TRuleGap>;
begin
  Result := TLinterFiles.ReadText(AOptions.RuleGapsFile, AOutputText);
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterRuleGapsText.Unreadable].Fmt([AOptions.RuleGapsFile]));
    Exit;
  end;
  Result := TLinterSettings.Validate(AOptions) and TLinterTarget.ResolveCheck(AOptions, ATarget) and
    ReadStore(AOptions, mStored);
end;

/// <summary>Führt AGaps mit dem Speicher aus --rule-gaps-store zusammen; ACompared nimmt inzwischen gedeckte Lücken
/// mit. Ohne Angabe nichts. False mit Meldung, wenn der Speicher seit dem Start unbrauchbar wurde.</summary>
function UpdateStore(const AOptions: TCommandLineOptions; const AGaps: TArray<TRuleGap>;
  const ACompared: TArray<TRuleGapFileCode>): Boolean;
var
  mStored: TArray<TRuleGap>;
begin
  Result := ReadStore(AOptions, mStored);
  if Result and (AOptions.RuleGapsStore <> '') then
  begin
    TLinterOutput.SaveUtf8(AOptions.RuleGapsStore, TRuleGapReport.Json(TRuleGaps.Merge(mStored, AGaps, ACompared,
      TTimeZone.Local.ToUniversalTime(Now))));
  end;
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
    if not Analyze(AOptions, AHost, mTarget, mOutputText, mGaps, mCompared) or
      not UpdateStore(AOptions, mGaps, mCompared) then
    begin
      Exit(TFindingsOutput.cExitFailure);
    end;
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
