/// <summary>--rule-gaps: Compilermeldungen eines Baus, an deren Stelle keine Regel anschlägt.</summary>
/// <remarks>
/// Host-Rolle Core: --rule-gaps &lt;Compilerausgabe&gt; (#3933). Liest die Ausgabe eines Delphi-Baus (dcc oder
/// MSBuild), prüft das Ziel aus --check mit allen Regeln (wie --check, ohne Ausgabe) und nennt die
/// Compilermeldungen, zu denen kein passender Atlas-Befund vorliegt (Regellücken). Den Abgleich macht TRuleGapScan wie
/// in der IDE und in find_rule_gaps; anders als dort zählen Meldungen zu ausgeschalteten Regeln als Lücke
/// (OffRulesAreGaps). Die Abbildung Code → Regel ist die von explain_compiler_message: Fallen, auch die des Projekts
/// (compiler.trapCatalog), und "compilerCodes" des Regelkatalogs. Dateien, die der Lauf nicht geprüft hat (außerhalb
/// des Ziels, aus "exclude", nicht lesbar), sind keine Lücken; ihre Meldungen zählt ein Hinweis auf stderr.
/// Relative Pfade der Meldungen gelten zum Ziel (Ordner) bzw. zu seinem Ordner; im Speicher stehen sie voll, damit
/// dieselbe Datei aus jedem Aufrufordner dieselbe ist. Ausgabe als Text
/// (Standard), JSON (--format json, Format des Speichers) oder Issue-Entwurf je Code (--format markdown) auf stdout
/// bzw. in --output; --rule-gaps-store &lt;Datei&gt; führt die Lücken in den lokalen Speicher zusammen (90 Tage);
/// einen unlesbaren oder fremden lässt es stehen (Exit-Code 3). Mit --fail-on-match Exit-Code 1, wenn es Lücken
/// gibt. Nichts wird gesendet.</remarks>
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
    /// <summary>Hinweis für stderr: ASkipped von AMessages Meldungen sind nicht verglichen, weil der Lauf ihre Datei
    /// nicht geprüft hat; '' bei 0.</summary>
    class function SkippedNote(ASkipped, AMessages: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.DateUtils,
  System.Generics.Collections,
  Atlas.Common.Configuration.Exclusions,
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Text.Uris,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.OutputParser,
  Atlas.Common.Compiler.RuleGaps,
  Atlas.Common.Compiler.RuleGapScan,
  Atlas.Common.Compiler.RuleGapReport,
  Atlas.Common.Compiler.TrapCatalog,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Core.Workspace.Listings,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Core.Linter.Check,
  Atlas.Common.Compiler.Settings,
  Atlas.Common.Documents.Contract;

{$SCOPEDENUMS ON}

type
  TLinterRuleGapsText = (Formats, Unreadable, StoreUnusable, Skipped, NoMessages, NoGapsInChecked);
  TRuleGapsFormat = (Text, Json, Markdown);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterRuleGapsText] of TAtlasText = (
    (De: '--rule-gaps gibt es mit --format text (Standard), json oder markdown';
    En: '--rule-gaps exists with --format text (default), json or markdown'),
    (De: 'Die Compilerausgabe %s lässt sich nicht lesen'; En: 'The compiler output %s cannot be read'),
    (De: 'Der Speicher der Regellücken %s lässt sich nicht lesen oder hat ein anderes Format; er bleibt unverändert';
    En: 'The store of the rule gaps %s cannot be read or has another format; it is left unchanged'),
    (De: '%d von %d Compilermeldungen nicht verglichen: Ihre Dateien hat der Lauf nicht geprüft (außerhalb des ' +
      'Ziels, exclude, --units, --changed oder nicht lesbar)';
    En: '%d of %d compiler messages not compared: the run did not check their files (outside the target, exclude, ' +
      '--units, --changed or unreadable)'),
    (De: 'In %s keine Compilermeldung zu einer Datei erkannt, nichts verglichen.';
    En: 'No compiler message for a file recognized in %s, nothing compared.'),
    (De: 'Keine Regellücken unter den %d verglichenen Meldungen.';
    En: 'No rule gaps among the %d compared messages.'));
  cFormatNames: array[TRuleGapsFormat] of string = ('text', 'json', 'markdown');

type
  /// <summary>Dateien, die der Prüflauf geprüft hat, ohne die aus "exclude"; gesucht über den Pfad einer
  /// Compilermeldung.</summary>
  /// <remarks>Gibt es den Pfad der Meldung auf diesem Rechner nicht (Bau auf einem anderen), zählt der Dateiname, wenn
  /// er unter den geprüften Dateien nur einmal vorkommt.</remarks>
  TCheckedTarget = class
  private const
    /// <summary>Kein Index: Den Dateinamen haben mehrere Dateien.</summary>
    cAmbiguous = -1;
  private
    /// <summary>Alle Dateien des Prüflaufs mit ihren Befunden.</summary>
    FFiles: TArray<TCheckedFile>;
    /// <summary>Vorgabe-Codepage je Ordner zum Lesen der Quelltexte.</summary>
    FEncodings: IFileEncodings;
    /// <summary>Voller Pfad (klein) → Index in FFiles.</summary>
    FByPath: TDictionary<string, Integer>;
    /// <summary>Dateiname (klein) → Index in FFiles oder cAmbiguous.</summary>
    FByName: TDictionary<string, Integer>;
    /// <summary>Macht FFiles[AIndex] über Pfad und Namen auffindbar.</summary>
    procedure Add(AIndex: Integer);
    /// <summary>Index in FFiles zum Pfad AFileName einer Meldung; False, wenn der Lauf die Datei nicht geprüft
    /// hat.</summary>
    function Find(const AFileName: string; out AIndex: Integer): Boolean;
  public
    /// <summary>Dateien aus AChecked (Ergebnis des Prüflaufs) ohne die unter "exclude" in ASettings; AConfigRoot ist
    /// der Ordner des Ziels.</summary>
    constructor Create(const AChecked: TArray<TCheckedFile>; const ASettings: TServerSettings;
      const AConfigRoot: string; const AEncodings: IFileEncodings);
    destructor Destroy; override;
    /// <summary>Quelltext der Datei zur Meldung AFileName; False, wenn sie nicht geprüft oder nicht lesbar ist.
    /// </summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Befunde der Datei zur Meldung AFileName, Zeile ab 1; False, wenn sie nicht geprüft ist.</summary>
    function Findings(const AFileName: string; out AFindings: TArray<TRuleGapFinding>): Boolean;
  end;

  /// <summary>Ergebnis des Abgleichs.</summary>
  TGapAnalysis = record
    /// <summary>Lücken, verglichene Codes und Zahl der nicht verglichenen Meldungen (Skipped).</summary>
    Scan: TRuleGapScanResult;
    /// <summary>Zahl der Meldungen mit Datei in der Compilerausgabe.</summary>
    Messages: Integer;
  end;

{ TCheckedTarget }

constructor TCheckedTarget.Create(const AChecked: TArray<TCheckedFile>; const ASettings: TServerSettings;
  const AConfigRoot: string; const AEncodings: IFileEncodings);
var
  mIndex: Integer;
  mRulesRoot: string;
begin
  inherited Create;
  FFiles := AChecked;
  FEncodings := AEncodings;
  FByPath := TDictionary<string, Integer>.Create;
  FByName := TDictionary<string, Integer>.Create;
  mRulesRoot := TLinterSettings.ConfigFolderOf(AConfigRoot);
  for mIndex := 0 to High(FFiles) do
  begin
    if (FFiles[mIndex].Error = '') and not TExclusions.Contains(ASettings.Exclude, TLinterFiles.RulePathOf(mRulesRoot,
      FFiles[mIndex].FullPath, FFiles[mIndex].Path)) then
    begin
      Add(mIndex);
    end;
  end;
end;

destructor TCheckedTarget.Destroy;
begin
  FByName.Free;
  FByPath.Free;
  inherited;
end;

procedure TCheckedTarget.Add(AIndex: Integer);
var
  mName: string;
begin
  FByPath.AddOrSetValue(TPathKeys.KeyOf(FFiles[AIndex].FullPath), AIndex);
  mName := LowerCase(TTextUris.FileNameOf(FFiles[AIndex].FullPath));
  if FByName.ContainsKey(mName) then
  begin
    FByName[mName] := cAmbiguous;
  end
  else
  begin
    FByName.Add(mName, AIndex);
  end;
end;

function TCheckedTarget.Find(const AFileName: string; out AIndex: Integer): Boolean;
begin
  Result := FByPath.TryGetValue(TPathKeys.KeyOf(ExpandFileName(AFileName)), AIndex);
  if not Result and not FileExists(AFileName) then
  begin
    Result := FByName.TryGetValue(LowerCase(TTextUris.FileNameOf(AFileName)), AIndex) and (AIndex <> cAmbiguous);
  end;
end;

function TCheckedTarget.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mIndex: Integer;
begin
  AText := '';
  Result := Find(AFileName, mIndex) and TLinterFiles.ReadText(FFiles[mIndex].FullPath, FEncodings, AText);
end;

function TCheckedTarget.Findings(const AFileName: string; out AFindings: TArray<TRuleGapFinding>): Boolean;
var
  mIndex, mFinding: Integer;
begin
  AFindings := nil;
  Result := Find(AFileName, mIndex);
  if not Result then
  begin
    Exit;
  end;
  SetLength(AFindings, Length(FFiles[mIndex].Findings));
  for mFinding := 0 to High(AFindings) do
  begin
    AFindings[mFinding].FileName := AFileName;
    AFindings[mFinding].Line := FFiles[mIndex].Findings[mFinding].Range.StartPos.Line + 1;
    AFindings[mFinding].RuleId := FFiles[mIndex].Findings[mFinding].RuleId;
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

/// <summary>Zahl der AMessages mit Datei; nur sie lassen sich vergleichen.</summary>
function CountWithFile(const AMessages: TArray<TCompilerExplainMessage>): Integer;
var
  mMessage: TCompilerExplainMessage;
begin
  Result := 0;
  for mMessage in AMessages do
  begin
    if mMessage.FileName <> '' then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Abgleich der Meldungen AMessages mit den geprüften Dateien AFiles. Ausgeschaltete Regeln melden nichts,
/// ihre Meldungen sind hier Lücken.</summary>
function Compared(const AMessages: TArray<TCompilerExplainMessage>; const ATarget: TLinterTarget;
  const ASettings: TServerSettings; AFiles: TCheckedTarget; const AEncodings: IFileEncodings;
  ACodeRules: TDictionary<string, TArray<string>>):
  TRuleGapScanResult;
var
  mRequest: TRuleGapScanRequest;
begin
  mRequest := Default(TRuleGapScanRequest);
  mRequest.Messages := AMessages;
  mRequest.Date := TTimeZone.Local.ToUniversalTime(Now);
  mRequest.OffRulesAreGaps := True;
  mRequest.ProjectTraps := TProjectTrapCatalogs.LoadSetting(TCompilerSettings.From(ASettings).TrapCatalog,
    TLinterSettings.ConfigFolderOf(ATarget.ConfigRoot), TCoreFileAccess.ReadTextFunc(AEncodings)).Traps;
  mRequest.Rules :=
    function(const ACode: string): TArray<string>
    begin
      if not ACodeRules.TryGetValue(UpperCase(ACode), Result) then
      begin
        Result := nil;
      end;
    end;
  mRequest.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := AFiles.ReadText(AFileName, AText);
    end;
  mRequest.Findings :=
    function(const AFileName, AText: string; out ACheck: TRuleGapCheck): Boolean
    begin
      ACheck := Default(TRuleGapCheck);
      Result := AFiles.Findings(AFileName, ACheck.Findings);
    end;
  Result := TRuleGapScan.Run(mRequest);
end;

/// <summary>Prüft das Ziel und vergleicht die Compilerausgabe AOutputText damit; False, wenn die Prüfung nicht
/// startet.</summary>
function Analyze(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost; const ATarget: TLinterTarget;
  const AOutputText: string; out AAnalysis: TGapAnalysis): Boolean;
var
  mCheck: TLinterCheck;
  mChecked: TArray<TCheckedFile>;
  mFiles: TArray<string>;
  mSettings: TServerSettings;
  mTarget: TCheckedTarget;
  mCodeRules: TDictionary<string, TArray<string>>;
  mMessages: TArray<TCompilerExplainMessage>;
begin
  AAnalysis := Default(TGapAnalysis);
  mCheck := TLinterCheck.Create(AOptions, ATarget.ConfigRoot, AHost);
  try
    Result := mCheck.Collect(mChecked, mFiles);
  finally
    mCheck.Free;
  end;
  if not Result then
  begin
    Exit;
  end;
  mSettings := TLinterSettings.Load(ATarget.ConfigRoot);
  mMessages := MessagesOf(AOutputText, ATarget.ConfigRoot);
  AAnalysis.Messages := CountWithFile(mMessages);
  mCodeRules := nil;
  mTarget := TCheckedTarget.Create(mChecked, mSettings, ATarget.ConfigRoot, AHost.Encodings);
  try
    mCodeRules := CodeRulesOf(AHost.Rules.Infos(mSettings, False));
    AAnalysis.Scan := Compared(mMessages, ATarget, mSettings, mTarget, AHost.Encodings, mCodeRules);
  finally
    mCodeRules.Free;
    mTarget.Free;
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
  Result := TLinterFiles.ReadText(AOptions.RuleGapsStore, nil, mText) and ((Trim(mText) = '') or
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
  Result := TLinterFiles.ReadText(AOptions.RuleGapsFile, nil, AOutputText);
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

/// <summary>Textausgabe; ohne Lücken nur dann die Entwarnung, wenn alle Meldungen verglichen sind.</summary>
function TextOf(const AOptions: TCommandLineOptions; const AAnalysis: TGapAnalysis): string;
begin
  if AAnalysis.Messages = 0 then
  begin
    Result := cTexts[TLinterRuleGapsText.NoMessages].Fmt([AOptions.RuleGapsFile]) + sLineBreak;
  end
  else if (AAnalysis.Scan.Gaps = nil) and (AAnalysis.Scan.Skipped > 0) then
  begin
    Result := cTexts[TLinterRuleGapsText.NoGapsInChecked].Fmt([AAnalysis.Messages - AAnalysis.Scan.Skipped]) +
      sLineBreak;
  end
  else
  begin
    Result := TRuleGapReport.Text(TRuleGaps.Groups(AAnalysis.Scan.Gaps));
  end;
end;

function OutputOf(const AOptions: TCommandLineOptions; AFormat: TRuleGapsFormat; const AAnalysis: TGapAnalysis):
  string;
var
  mGroup: TRuleGapGroup;
begin
  Result := '';
  case AFormat of
    TRuleGapsFormat.Text:
      Result := TextOf(AOptions, AAnalysis);
    TRuleGapsFormat.Json:
      Result := TRuleGapReport.Json(AAnalysis.Scan.Gaps);
    TRuleGapsFormat.Markdown:
      begin
        for mGroup in TRuleGaps.Groups(AAnalysis.Scan.Gaps) do
        begin
          Result := Result + TRuleGapReport.IssueDraft(mGroup) + sLineBreak;
        end;
      end;
  end;
end;

/// <summary>Hinweise auf stderr: nicht verglichene Meldungen und, wenn die Ausgabe es nicht selbst sagt, dass keine
/// Meldung erkannt ist.</summary>
procedure WriteNotes(const AOptions: TCommandLineOptions; AFormat: TRuleGapsFormat; const AAnalysis: TGapAnalysis);
var
  mNote: string;
begin
  mNote := TLinterRuleGaps.SkippedNote(AAnalysis.Scan.Skipped, AAnalysis.Messages);
  if (AAnalysis.Messages = 0) and (AFormat <> TRuleGapsFormat.Text) then
  begin
    mNote := cTexts[TLinterRuleGapsText.NoMessages].Fmt([AOptions.RuleGapsFile]);
  end;
  if mNote <> '' then
  begin
    TLinterOutput.Error(mNote);
  end;
end;

{ TLinterRuleGaps }

class function TLinterRuleGaps.SkippedNote(ASkipped, AMessages: Integer): string;
begin
  Result := '';
  if ASkipped > 0 then
  begin
    Result := cTexts[TLinterRuleGapsText.Skipped].Fmt([ASkipped, AMessages]);
  end;
end;

class function TLinterRuleGaps.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer;
var
  mFormat: TRuleGapsFormat;
  mTarget: TLinterTarget;
  mOutputText: string;
  mAnalysis: TGapAnalysis;
begin
  TLinterOutput.Warnings(AOptions);
  if not ReadFormat(AOptions, mFormat) or not ReadInputs(AOptions, mOutputText, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    if not Analyze(AOptions, AHost, mTarget, mOutputText, mAnalysis) or
      not UpdateStore(AOptions, mAnalysis.Scan.Gaps, mAnalysis.Scan.Compared) then
    begin
      Exit(TFindingsOutput.cExitFailure);
    end;
    TLinterOutput.Write(AOptions, OutputOf(AOptions, mFormat, mAnalysis));
    WriteNotes(AOptions, mFormat, mAnalysis);
    Result := TFindingsOutput.cExitClean;
    if AOptions.FailOnMatch and (mAnalysis.Scan.Gaps <> nil) then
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
