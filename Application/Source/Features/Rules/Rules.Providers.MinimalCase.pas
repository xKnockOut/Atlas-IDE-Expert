/// <summary>Anbieter von IRuleMinimalCase: Minimalfall zu einem Befund mit der Prüfung, ob die Regel noch
/// anschlägt.</summary>
/// <remarks>
/// Anbieter von IRuleMinimalCase (Rules.Contract.Api, #2604): Minimalfall zu einem Befund. Die Logik des Verkleinerns
/// liegt in Atlas.Common.Findings.MinimalCase; hier kommt die Prüfung "schlägt die Regel noch an?" dazu:
///   - Nur die gemeldete Regel läuft, dazu die Regeln, die Compilerfehler vorwegnehmen (Katalog: Compilercodes und
///     Schweregrad Fehler); deren Zahl darf nicht wachsen, damit der Fall übersetzbar bleibt.
///   - Der Index der Prüfung ist ein eigener: die Bibliotheks-Units des Arbeitsbereichs und der Fall selbst, so
///     sehen Regeln mit Typauflösung die Stummel und nicht die Units des Projekts.
///   - Kommentar-Ausschlüsse, Baseline, Formulardatei und Nachbardateien der Unit gelten nicht; der Fall ist eine
///     eigene Datei.
/// Umfeld und Text der Datei kommen wie bei der Sammelkorrektur vom Host (TRuleContextProvider, Editor vor Platte).
/// </remarks>
unit Rules.Providers.MinimalCase;

interface

uses
  Atlas.Common.Documents.Contract,
  Rules.CheckContext,
  Rules.Contract.Api;

type
  TRuleMinimalCaseProvider = class(TInterfacedObject, IRuleMinimalCase)
  private
    FContexts: TRuleContextProvider;
    FRead: TDocumentReadText;
  public
    /// <summary>AContexts gibt das Umfeld je Datei (URI), ARead den Text (Editor vor Platte).</summary>
    constructor Create(const AContexts: TRuleContextProvider; const ARead: TDocumentReadText);
    /// <inheritdoc/>
    function Build(const ARequest: TRuleMinimalCaseRequest; out AAnswer: TRuleMinimalCaseAnswer;
      out AError: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Scopes,
  Atlas.Common.Findings.MinimalCase,
  Atlas.Common.Findings.MinimalCase.Contract,
  Atlas.Common.Findings.MinimalCase.Stubs,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Localization.Texts,
  Rules.Contract,
  Rules.Catalog,
  Rules.Engine;

{$SCOPEDENUMS ON}

type
  TMinimalCaseText = (NoRules, Unreadable, UnknownRule);

const
  cTexts: array[TMinimalCaseText] of TAtlasText = (
    (De: 'Für diese Datei laufen keine Prüfregeln'; En: 'No rules run for this file'),
    (De: 'Die Datei lässt sich nicht lesen'; En: 'The file cannot be read'),
    (De: 'Die Regel "%s" gibt es nicht oder sie ist für diese Datei aus'; En: 'The rule "%s" does not exist or ' +
    'is off for this file'));

  cStepNames: array[TMinimalCaseStep] of string = ('stubs', 'reduce', 'comments', 'strings', 'names');

{$SCOPEDENUMS OFF}

  /// <summary>Dateiname des Falls im eigenen Index.</summary>
  cCaseFile = '__atlas_minimal_case__.pas';

type
  /// <summary>Welche Namen gehören der RTL, VCL oder einer Bibliothek (nach dem Index des Arbeitsbereichs)?</summary>
  TLibraryNames = class
  private
    FIndex: ISymbolIndex;
    FAnswers: TDictionary<string, Boolean>;
    FLibraryUnits: TDictionary<string, Boolean>;
    FSegments: TDictionary<string, Boolean>;
    function IsLibraryUnit(const AUnitName: string): Boolean;
    function InSymbols(const AName: string): Boolean;
    function IsUnitSegment(const AName: string): Boolean;
    procedure LoadSegments;
  public
    constructor Create(const AIndex: ISymbolIndex);
    destructor Destroy; override;
    function Contains(const AName: string): Boolean;
    /// <summary>Die Frage als Methodenreferenz für TMinimalCase.</summary>
    function AsQuestion: TMinimalCaseIsLibraryName;
  end;

  /// <summary>Die Prüfung "schlägt die Regel im Text an, ohne dass Fehler dazukommen?".</summary>
  TCaseChecker = class
  private
    FContext: TRuleCheckContext;
    FRuleId: string;
    FErrorRules: TArray<string>;
    FPrivate: ISymbolIndex;
    FBaseErrors: Integer;
    function Findings(const AText: string): TArray<TRuleFinding>;
    function ErrorCount(const AFindings: TArray<TRuleFinding>): Integer;
  public
    constructor Create(const AContext: TRuleCheckContext; const ARules: TArray<IRule>; const ARuleId: string;
      const AErrorRules: TArray<string>);
    function Check(const AText: string): Boolean;
    function FirstFinding(const AText: string; out AFinding: TRuleFinding): Boolean;
    /// <summary>Die Prüfung als Methodenreferenz für TMinimalCase.</summary>
    function AsCheck: TMinimalCaseCheck;
  end;

{ TLibraryNames }

constructor TLibraryNames.Create(const AIndex: ISymbolIndex);
begin
  inherited Create;
  FIndex := AIndex;
  FAnswers := TDictionary<string, Boolean>.Create;
  FLibraryUnits := TDictionary<string, Boolean>.Create;
end;

destructor TLibraryNames.Destroy;
begin
  FSegments.Free;
  FLibraryUnits.Free;
  FAnswers.Free;
  inherited Destroy;
end;

function TLibraryNames.IsLibraryUnit(const AUnitName: string): Boolean;
var
  mUnit: TUnitIndex;
begin
  if not FLibraryUnits.TryGetValue(LowerCase(AUnitName), Result) then
  begin
    Result := FIndex.FindUnit(AUnitName, mUnit) and mUnit.Library_;
    FLibraryUnits.Add(LowerCase(AUnitName), Result);
  end;
end;

function TLibraryNames.InSymbols(const AName: string): Boolean;
var
  mLocation: TSymbolLocation;
begin
  Result := False;
  for mLocation in FIndex.FindSymbols(AName) do
  begin
    if IsLibraryUnit(mLocation.UnitName) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Einzelne Teile der Unit-Namen der Bibliothek (System, SysUtils): Ein Unit-Name steht im Quelltext in
/// Teilen, wenn er durch Punkte getrennt ist.</summary>
procedure TLibraryNames.LoadSegments;
var
  mUnit: TUnitIndex;
  mPart: string;
begin
  FSegments := TDictionary<string, Boolean>.Create;
  for mUnit in FIndex.Units do
  begin
    if mUnit.Library_ then
    begin
      for mPart in mUnit.UnitName.Split(['.']) do
      begin
        FSegments.AddOrSetValue(LowerCase(mPart), True);
      end;
    end;
  end;
end;

function TLibraryNames.IsUnitSegment(const AName: string): Boolean;
begin
  if FSegments = nil then
  begin
    LoadSegments;
  end;
  Result := FSegments.ContainsKey(LowerCase(AName));
end;

function TLibraryNames.Contains(const AName: string): Boolean;
begin
  if FIndex = nil then
  begin
    Exit(False);
  end;
  if not FAnswers.TryGetValue(LowerCase(AName), Result) then
  begin
    if Pos('.', AName) > 0 then
    begin
      Result := IsLibraryUnit(AName);
    end
    else
    begin
      // Attribute stehen ohne das Wort Attribute im Quelltext.
      Result := InSymbols(AName) or InSymbols(AName + 'Attribute') or IsUnitSegment(AName);
    end;
    FAnswers.Add(LowerCase(AName), Result);
  end;
end;

function TLibraryNames.AsQuestion: TMinimalCaseIsLibraryName;
begin
  Result :=
    function(const AName: string): Boolean
    begin
      Result := Contains(AName);
    end;
end;

{ TCaseChecker }

constructor TCaseChecker.Create(const AContext: TRuleCheckContext; const ARules: TArray<IRule>;
  const ARuleId: string; const AErrorRules: TArray<string>);
var
  mUnit: TUnitIndex;
begin
  inherited Create;
  FContext := AContext;
  FContext.Rules := ARules;
  FContext.Memo := nil;
  FContext.Baseline := nil;
  FContext.Interim := nil;
  FContext.Cancelled := nil;
  FContext.Live := False;
  FContext.FormText := '';
  FContext.FormFile := '';
  FContext.ReadFile := nil;
  FContext.FileExists := nil;
  FContext.FolderExists := nil;
  FContext.ListUnits := nil;
  FContext.FileName := cCaseFile;
  FRuleId := ARuleId;
  FErrorRules := AErrorRules;
  FBaseErrors := -1;
  if AContext.Services.Index <> nil then
  begin
    FPrivate := TSymbolIndex.Create;
    for mUnit in AContext.Services.Index.Units do
    begin
      if mUnit.Library_ then
      begin
        FPrivate.AddUnit(mUnit);
      end;
    end;
  end;
  FContext.Services.Index := FPrivate;
  FContext.Services.NameFacts := nil;
  FContext.Services.Memory := nil;
  FContext.Services.EnsureUnit := nil;
end;

/// <summary>Name der Unit aus dem Kopf "unit A.B;"; '' ohne.</summary>
function UnitNameOf(const AText: string): string;
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
begin
  Result := '';
  mTokens := TPascalLexer.Tokenize(AText);
  mIndex := 0;
  while (mIndex < Length(mTokens)) and not mTokens[mIndex].IsKeyword('unit') do
  begin
    Inc(mIndex);
  end;
  Inc(mIndex);
  while (mIndex < Length(mTokens)) and not mTokens[mIndex].IsSymbol(';') do
  begin
    Result := Result + mTokens[mIndex].Text;
    Inc(mIndex);
  end;
end;

function TCaseChecker.Findings(const AText: string): TArray<TRuleFinding>;
var
  mTree: TSyntaxTree;
  mContext: TRuleContext;
begin
  if FPrivate <> nil then
  begin
    FPrivate.AddUnit(TIndexExtractor.ExtractText(AText, cCaseFile, nil));
  end;
  mTree := TSyntaxTreeCache.ParseFile(FContext.FileName, AText);
  try
    mContext := FContext.RuleContext(AText, mTree);
    mContext.UnitName := UnitNameOf(AText);
    Result := TRuleEngine.Run(FContext.Rules, FContext.Settings, mContext);
  finally
    mTree.Free;
  end;
end;

function TCaseChecker.ErrorCount(const AFindings: TArray<TRuleFinding>): Integer;
var
  mFinding: TRuleFinding;
  mId: string;
begin
  Result := 0;
  for mFinding in AFindings do
  begin
    for mId in FErrorRules do
    begin
      if SameText(mFinding.RuleId, mId) then
      begin
        Inc(Result);
        Break;
      end;
    end;
  end;
end;

function TCaseChecker.Check(const AText: string): Boolean;
var
  mFindings: TArray<TRuleFinding>;
  mFinding: TRuleFinding;
  mErrors: Integer;
begin
  Result := False;
  mFindings := Findings(AText);
  for mFinding in mFindings do
  begin
    Result := Result or SameText(mFinding.RuleId, FRuleId);
  end;
  if not Result then
  begin
    Exit;
  end;
  mErrors := ErrorCount(mFindings);
  if FBaseErrors < 0 then
  begin
    FBaseErrors := mErrors;
  end;
  Result := mErrors <= FBaseErrors;
  if Result then
  begin
    FBaseErrors := mErrors;
  end;
end;

function TCaseChecker.AsCheck: TMinimalCaseCheck;
begin
  Result :=
    function(const AText: string): Boolean
    begin
      Result := Check(AText);
    end;
end;

function TCaseChecker.FirstFinding(const AText: string; out AFinding: TRuleFinding): Boolean;
var
  mFinding: TRuleFinding;
begin
  AFinding := Default(TRuleFinding);
  Result := False;
  for mFinding in Findings(AText) do
  begin
    if SameText(mFinding.RuleId, FRuleId) then
    begin
      AFinding := mFinding;
      Exit(True);
    end;
  end;
end;

{ TRuleMinimalCaseProvider }

constructor TRuleMinimalCaseProvider.Create(const AContexts: TRuleContextProvider; const ARead: TDocumentReadText);
begin
  inherited Create;
  FContexts := AContexts;
  FRead := ARead;
end;

/// <summary>Die Regel AId aus AContext.Rules; False ohne.</summary>
function RuleOf(const AContext: TRuleCheckContext; const AId: string; out ARule: IRule): Boolean;
var
  mRule: IRule;
begin
  for mRule in AContext.Rules do
  begin
    if SameText(mRule.Descriptor.Id, AId) then
    begin
      ARule := mRule;
      Exit(True);
    end;
  end;
  ARule := nil;
  Result := False;
end;

/// <summary>Regeln, die Compilerfehler vorwegnehmen: Katalog mit Compilercodes und Schweregrad Fehler.</summary>
function ErrorRulesOf(const AContext: TRuleCheckContext; const ARuleId: string; out ARules: TArray<IRule>;
  out AIds: TArray<string>): Boolean;
var
  mRule: IRule;
  mEntry: TRuleCatalogEntry;
begin
  ARules := nil;
  AIds := nil;
  for mRule in AContext.Rules do
  begin
    if TRuleCatalog.Shared.TryFind(mRule.Descriptor.Id, mEntry) and (Length(mEntry.CompilerCodes) > 0) and
      (mEntry.DefaultSeverity = TRuleSeverity.Error) and not SameText(mEntry.Id, ARuleId) then
    begin
      ARules := ARules + [mRule];
      AIds := AIds + [mEntry.Id];
    end;
  end;
  Result := True;
end;

/// <summary>Namen der Stufen in AStepsSet.</summary>
function NamesOf(ASteps: TMinimalCaseSteps): TArray<string>;
var
  mStep: TMinimalCaseStep;
begin
  Result := nil;
  for mStep := Low(TMinimalCaseStep) to High(TMinimalCaseStep) do
  begin
    if mStep in ASteps then
    begin
      Result := Result + [cStepNames[mStep]];
    end;
  end;
end;

/// <summary>Das Einsetzen der Stummel als Methodenreferenz (eigene Routine: kein gemeinsamer Rahmen mit dem Aufrufer).</summary>
function StubberOf(const AIndex: ISymbolIndex; const ARead: TDocumentReadText): TMinimalCaseStubber;
begin
  Result :=
    function(const AOriginal: string): string
    begin
      Result := TMinimalCaseStubs.Substitute(AOriginal, AIndex, ARead);
    end;
end;

/// <summary>Anfrage ARequest als Optionen des Verkleinerns; AAnswer.Routine ist die Routine des Befunds.</summary>
function OptionsOf(const ARequest: TRuleMinimalCaseRequest; const AText: string;
  var AAnswer: TRuleMinimalCaseAnswer): TMinimalCaseOptions;
var
  mScopes: TFindingScopes;
begin
  mScopes := TFindingScopes.FromText(AText);
  Result := TMinimalCaseOptions.Default;
  Result.Neutralize := ARequest.Neutralize;
  AAnswer.Routine := mScopes.At(ARequest.Line);
  if mScopes.HasRoutine(AAnswer.Routine) then
  begin
    Result.AnchorRoutine := AAnswer.Routine;
  end
  else
  begin
    AAnswer.Routine := '';
  end;
end;

/// <summary>Antwort aus dem Ergebnis; Zeile und Meldung des Befunds im Fall holt AChecker.</summary>
procedure FillAnswer(const AResult: TMinimalCaseResult; AChecker: TCaseChecker; var AAnswer: TRuleMinimalCaseAnswer);
var
  mFinding: TRuleFinding;
begin
  AAnswer.Text := AResult.Text;
  AAnswer.FiresStill := AResult.FiresStill;
  AAnswer.Reduced := AResult.Reduced;
  AAnswer.Applied := NamesOf(AResult.Applied);
  AAnswer.Kept := NamesOf(AResult.Kept);
  AAnswer.Checks := AResult.Checks;
  AAnswer.OriginalLines := AResult.OriginalLines;
  AAnswer.Lines := AResult.Lines;
  if AResult.FiresStill and AChecker.FirstFinding(AResult.Text, mFinding) then
  begin
    AAnswer.FindingLine := mFinding.Range.StartPos.Line;
    AAnswer.FindingMessage := mFinding.Message;
  end;
end;

/// <summary>Verkleinert AText mit der Prüfung AChecker; die Namen der Bibliothek fragt es über AContext.</summary>
function Reduce(const AText: string; const AContext: TRuleCheckContext; const ARead: TDocumentReadText;
  AChecker: TCaseChecker; const AOptions: TMinimalCaseOptions): TMinimalCaseResult;
var
  mNames: TLibraryNames;
begin
  mNames := TLibraryNames.Create(AContext.Services.Index);
  try
    Result := TMinimalCase.Build(AText, AChecker.AsCheck(), StubberOf(AContext.Services.Index, ARead),
      mNames.AsQuestion(), AOptions);
  finally
    mNames.Free;
  end;
end;

function TRuleMinimalCaseProvider.Build(const ARequest: TRuleMinimalCaseRequest;
  out AAnswer: TRuleMinimalCaseAnswer; out AError: string): Boolean;
var
  mContext: TRuleCheckContext;
  mRule: IRule;
  mText: string;
  mErrorRules: TArray<IRule>;
  mErrorIds: TArray<string>;
  mChecker: TCaseChecker;
begin
  AAnswer := Default(TRuleMinimalCaseAnswer);
  Result := False;
  if not TRuleContexts.Lookup(FContexts, TDocumentUris.FromPath(ARequest.FileName), mContext) then
  begin
    AError := cTexts[TMinimalCaseText.NoRules].Text;
    Exit;
  end;
  if not FRead(ARequest.FileName, mText) then
  begin
    AError := cTexts[TMinimalCaseText.Unreadable].Text;
    Exit;
  end;
  if not RuleOf(mContext, ARequest.RuleId, mRule) then
  begin
    AError := cTexts[TMinimalCaseText.UnknownRule].Fmt([ARequest.RuleId]);
    Exit;
  end;
  ErrorRulesOf(mContext, ARequest.RuleId, mErrorRules, mErrorIds);
  mChecker := TCaseChecker.Create(mContext, [mRule] + mErrorRules, mRule.Descriptor.Id, mErrorIds);
  try
    FillAnswer(Reduce(mText, mContext, FRead, mChecker, OptionsOf(ARequest, mText, AAnswer)), mChecker, AAnswer);
  finally
    mChecker.Free;
  end;
  Result := True;
end;

initialization
  TAtlasTextTables.Add('Rules.Providers.MinimalCase', cTexts);

end.
