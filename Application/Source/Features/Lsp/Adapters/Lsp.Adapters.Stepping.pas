/// <summary>Befehle für den Debugger des Plugins: Hineinspringen, Schrittfilter, Bedingungen, Variablen und
/// Haltepunkte.</summary>
/// <remarks>
/// Befehle für den Debugger des Plugins: gezielt hineinspringen (#836), Schrittfilter (#850),
/// „Warum bin ich hier?“ (#1878), Variablen beim Halt samt Klasse und Unit (#853, #2550), kommende Bedingungen
/// (#2169), Bedingung am Halt zerlegen (#3927), Haltepunkte, die nicht greifen werden (#577), und die Parameter
/// einer Routine für das Fenster „Aufrufstapel“ (#843). Sie lesen nur; Code-Aktionen gibt es hier keine.</remarks>
unit Lsp.Adapters.Stepping;

interface

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Pascal.CompilerSwitches,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.DocumentCommands,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Internals.EnclosingConditions;

type
  /// <summary>Baut die Antwort eines Bedingungsbefehls aus Baum, Text, Aufrufstellen, Zeile und drittem Argument.
  /// </summary>
  TLspConditionBuild = reference to function(ATree: TSyntaxTree; const AText: string;
    const ACallsAt: TLspCallsAt; ALine, AExtra: Integer): TJSONObject;

  TLspStepping = class(TDocumentCommands, IServerCommandFeature)
  private
    /// <summary>Liest den Text von AFileName.</summary>
    function ReadFile(const AFileName: string; out AText: string): Boolean;
    /// <summary>Befehl Ziele zum gezielten Hineinspringen in einer Zeile.</summary>
    function StepTargets(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Schrittfilter am Halt.</summary>
    function StepFilter(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Schrittfilter für Zeile ALine der Datei AUri, auch wenn der Editor sie noch nicht geöffnet
    /// hat.</summary>
    function StepFilterOfFile(const AUri: string; ALine: Integer): TJSONObject;
    /// <summary>Befehl Zahl der Treffer je Muster des Schrittfilters.</summary>
    function StepFilterCounts(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Antwort mit den Bedingungen aus ABuild zu URI und Zeile aus AArguments.</summary>
    function ConditionAnswer(const AArguments: TJSONArray; const ABuild: TLspConditionBuild): TJSONObject;
    /// <summary>Befehl „Warum bin ich hier?“: umschließende Bedingungen.</summary>
    function EnclosingConditions(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Variablen beim Halt.</summary>
    function DebugVariables(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Parameter der Routine am Halt.</summary>
    function RoutineParameters(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Bedingungen der nächsten Zeilen.</summary>
    function UpcomingConditions(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Bedingung am Halt zerlegen.</summary>
    function ConditionBreakdown(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Symbole und Eigenschaften des Projekts der Datei APath; ohne Projekt leer (Vorgaben des
    /// Compilers).</summary>
    function SwitchInput(const APath: string): TCompilerSwitchInput;
    /// <summary>Befehl Haltepunkte prüfen.</summary>
    function BreakpointCheck(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Prüfung der Haltepunkte in den Zeilen ALines der Datei AUri.</summary>
    function BreakpointCheckFile(const AUri: string; const ALines: TArray<Integer>): TJSONObject;
  public
    /// <summary>Meldet die Befehle an; sie laufen in der Reihenfolge der Nachrichten.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
  end;

implementation

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Internals.StepTargets,
  Lsp.Internals.StepFilter,
  Lsp.Internals.DebugVariables,
  Lsp.Internals.DebugScope,
  Lsp.Internals.RoutineParameters,
  Lsp.Internals.UpcomingConditions,
  Lsp.Internals.BreakpointCheck,
  Lsp.Internals.ConditionBreakdown,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  TSteppingText = (Unreadable);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TSteppingText] of TAtlasText = (
    (De: 'Die Datei ist nicht lesbar.'; En: 'The file is not readable.'));

/// <summary>Argumente URI und Zeile (ab 0); sonst EJsonRpcError.</summary>
function LineOf(const AArguments: TJSONArray): Integer;
begin
  if (AArguments = nil) or (AArguments.Count < 2) or not (AArguments.Items[1] is TJSONNumber) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, TRequestTexts.Missing(['uri', 'line']));
  end;
  Result := TJSONNumber(AArguments.Items[1]).AsInt;
end;

{ TLspStepping }

procedure TLspStepping.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.Register(TLspStepTargets.cCommand, StepTargets);
  ARegistrar.Register(TLspStepFilter.cCommand, StepFilter);
  ARegistrar.Register(TLspStepFilter.cCountsCommand, StepFilterCounts);
  ARegistrar.Register(TLspEnclosingConditions.cCommand, EnclosingConditions);
  ARegistrar.Register(TLspDebugVariables.cCommand, DebugVariables);
  ARegistrar.Register(TLspRoutineParameters.cCommand, RoutineParameters);
  ARegistrar.Register(TLspUpcomingConditions.cCommand, UpcomingConditions);
  ARegistrar.Register(TLspConditionBreakdown.cCommand, ConditionBreakdown);
  ARegistrar.Register(TLspBreakpointCheck.cCommand, BreakpointCheck);
end;

function TLspStepping.ReadFile(const AFileName: string; out AText: string): Boolean;
begin
  Result := ReadText(AFileName, AText);
end;

function TLspStepping.StepTargets(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mLine: Integer;
  mDocument: ITextDocument;
  mResolver: TNameResolver;
  mTargets: TLspStepTargets;
  mAnswer: TJSONObject;
begin
  // Argumente: URI und Zeile (ab 0) des Ausführungspunkts (#836).
  mLine := LineOf(AArguments);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri);
  mResolver := NewResolver;
  try
    mTargets := TLspStepTargets.Create(mResolver, Index, TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree,
      mDocument.Text,
      TDocumentUris.ToPath(mUri), ReadFile, SourceOf);
    try
      mAnswer := mTargets.Execute(mLine);
    finally
      mTargets.Free;
    end;
  finally
    mResolver.Free;
  end;
  Log(Format('Gezielt hineinspringen: %d Aufrufe', [Count(mAnswer, 'calls')]));
  Result := mAnswer;
end;

function TLspStepping.StepFilter(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mLine: Integer;
  mDocument: ITextDocument;
  mAnswer: TJSONObject;
begin
  // Argumente: URI und Zeile (ab 0) des Halts nach F7 bzw. des Methodenkopfs im Kontextmenü (#850).
  mLine := LineOf(AArguments);
  mUri := AArguments.Items[0].Value;
  if Documents.TryGet(mUri, mDocument) then
  begin
    mAnswer := TLspStepFilter.Execute(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mDocument.Text, mLine);
  end
  else
  begin
    mAnswer := StepFilterOfFile(mUri, mLine);
  end;
  Log(Format('Schrittfilter: Routine %s', [BoolToStr(mAnswer.GetValue<Boolean>('found', False), True)]));
  Result := mAnswer;
end;

function TLspStepping.StepFilterOfFile(const AUri: string; ALine: Integer): TJSONObject;
var
  mText: string;
  mTree: TSyntaxTree;
begin
  // Nach F7 steht der Halt oft in einer Datei, die der Editor erst jetzt öffnet: selbst lesen.
  if not ReadText(TDocumentUris.ToPath(AUri), mText) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, cTexts[TSteppingText.Unreadable].Text);
  end;
  mTree := TSyntaxTreeCache.ParseFile(TDocumentUris.ToPath(AUri), mText, SourceOf);
  try
    Result := TLspStepFilter.Execute(mTree, mText, ALine);
  finally
    mTree.Free;
  end;
end;

function TLspStepping.StepFilterCounts(const AArguments: TJSONArray): TJSONValue;
var
  mPatterns: TArray<string>;
  mCounts: TLspStepFilterCounts;
  mUnit: TUnitIndex;
  mText: string;
  mTree: TSyntaxTree;
begin
  // Argument: Liste der Muster (#850). Gezählt werden die Projekt-Units, Bibliotheken nicht.
  mPatterns := TLspStepFilter.ReadPatterns(AArguments);
  mCounts := TLspStepFilter.NewCounts(mPatterns);
  for mUnit in Index.Units do
  begin
    if mUnit.Library_ or (mUnit.FileName = '') then
    begin
      Continue;
    end;
    if mCounts.Files >= TLspStepFilter.cMaxFiles then
    begin
      mCounts.Truncated := True;
      Break;
    end;
    if not ReadText(mUnit.FileName, mText) then
    begin
      Continue;
    end;
    mTree := TSyntaxTreeCache.ParseFile(mUnit.FileName, mText, SourceOf);
    try
      TLspStepFilter.AddCounts(mTree, mText, mPatterns, mCounts);
    finally
      mTree.Free;
    end;
  end;
  Log(Format('Schrittfilter: %d Dateien, %d Routinen', [mCounts.Files, mCounts.Routines]));
  Result := TLspStepFilter.CountsToJson(mCounts);
end;

function TLspStepping.ConditionAnswer(const AArguments: TJSONArray;
  const ABuild: TLspConditionBuild): TJSONObject;
var
  mUri: string;
  mLine, mExtra: Integer;
  mDocument: ITextDocument;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mTargets: TLspStepTargets;
begin
  // Argumente: URI, Zeile (ab 0) des Halts und eine Zahl (Tiefe bzw. Zeilen voraus).
  mLine := LineOf(AArguments);
  mUri := AArguments.Items[0].Value;
  mExtra := 0;
  if (AArguments.Count > 2) and (AArguments.Items[2] is TJSONNumber) then
  begin
    mExtra := TJSONNumber(AArguments.Items[2]).AsInt;
  end;
  mDocument := Open(mUri);
  mTree := TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree;
  mResolver := NewResolver;
  try
    // Getter und Aufrufe ohne Klammern erkennt die Namensauflösung von „Gezielt hineinspringen“.
    mTargets := TLspStepTargets.Create(mResolver, Index, mTree, mDocument.Text, TDocumentUris.ToPath(mUri), ReadFile,
      SourceOf);
    try
      Result := ABuild(mTree, mDocument.Text,
        function(ALine: Integer): TArray<TTextPosition>
        begin
          Result := mTargets.CallPositions(ALine);
        end, mLine, mExtra);
    finally
      mTargets.Free;
    end;
  finally
    mResolver.Free;
  end;
end;

function BuildEnclosing(ATree: TSyntaxTree; const AText: string; const ACallsAt: TLspCallsAt;
  ALine, AExtra: Integer): TJSONObject;
var
  mConditions: TLspEnclosingConditions;
begin
  mConditions := TLspEnclosingConditions.Create(ATree, AText, ACallsAt);
  try
    Result := mConditions.Execute(ALine, AExtra);
  finally
    mConditions.Free;
  end;
end;

function BuildUpcoming(ATree: TSyntaxTree; const AText: string; const ACallsAt: TLspCallsAt;
  ALine, AExtra: Integer): TJSONObject;
var
  mConditions: TLspUpcomingConditions;
begin
  mConditions := TLspUpcomingConditions.Create(ATree, AText, ACallsAt);
  try
    Result := mConditions.Execute(ALine, AExtra);
  finally
    mConditions.Free;
  end;
end;

function TLspStepping.EnclosingConditions(const AArguments: TJSONArray): TJSONValue;
var
  mAnswer: TJSONObject;
begin
  // „Warum bin ich hier?“ (#1878): drittes Argument ist die Tiefe.
  mAnswer := ConditionAnswer(AArguments, BuildEnclosing);
  Log(Format(TLspEnclosingConditions.cCommand + ': %d', [Count(mAnswer, 'blocks')]));
  Result := mAnswer;
end;

function IsValueSymbol(const ASymbol: TResolvedSymbol): Boolean;
begin
  // Unbekannt (Unit nicht im Index): lieber auswerten; der Debugger meldet dann selbst.
  case ASymbol.Kind of
    TResolvedKind.None:
      Result := True;
    TResolvedKind.Local, TResolvedKind.Symbol:
      Result := ASymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field,
        TIndexSymbolKind.Property_];
  else
    Result := False;
  end;
end;

function TLspStepping.DebugVariables(const AArguments: TJSONArray): TJSONValue;
var
  mUri, mPath: string;
  mLine, mPrevious: Integer;
  mDocument: ITextDocument;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mTargets: TLspStepTargets;
  mVariables: TLspDebugVariables;
  mAnswer: TJSONObject;
begin
  // Argumente: URI, Zeile (ab 0) des Halts und Zeile des vorigen Halts (-1 ohne) (#853).
  mLine := LineOf(AArguments);
  mUri := AArguments.Items[0].Value;
  mPrevious := -1;
  if (AArguments.Count > 2) and (AArguments.Items[2] is TJSONNumber) then
  begin
    mPrevious := TJSONNumber(AArguments.Items[2]).AsInt;
  end;
  mDocument := Open(mUri);
  mTree := TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree;
  mPath := TDocumentUris.ToPath(mUri);
  mResolver := NewResolver;
  try
    // Getter und Aufrufe ohne Klammern erkennt die Namensauflösung von „Gezielt hineinspringen“.
    mTargets := TLspStepTargets.Create(mResolver, Index, mTree, mDocument.Text, mPath, ReadFile, SourceOf);
    try
      mVariables := TLspDebugVariables.Create(mTree, mDocument.Text,
        function(ALine: Integer): TArray<TTextPosition>
        begin
          Result := mTargets.CallPositions(ALine);
        end,
        function(const APosition: TTextPosition): Boolean
        begin
          Result := IsValueSymbol(mResolver.Resolve(mTree, mPath, APosition));
        end);
      try
        mAnswer := mVariables.Execute(mLine, mPrevious);
        // Ort für überwachte Ausdrücke je Klasse oder Unit (#2550).
        TLspDebugScope.At(mTree, mLine, Index).AddTo(mAnswer);
      finally
        mVariables.Free;
      end;
    finally
      mTargets.Free;
    end;
  finally
    mResolver.Free;
  end;
  Log(Format(TLspDebugVariables.cCommand + ': %d autos, %d locals', [Count(mAnswer, 'autos'),
    Count(mAnswer, 'locals')]));
  Result := mAnswer;
end;

function TLspStepping.RoutineParameters(const AArguments: TJSONArray): TJSONValue;
var
  mLine: Integer;
  mDocument: ITextDocument;
  mParameters: TLspRoutineParameters;
  mAnswer: TJSONObject;
begin
  // Argumente: URI und Zeile (ab 0) eines Rahmens im Aufrufstapel (#843).
  mLine := LineOf(AArguments);
  mDocument := Open(AArguments.Items[0].Value);
  mParameters := TLspRoutineParameters.Create(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mDocument.Text);
  try
    mAnswer := mParameters.Execute(mLine);
  finally
    mParameters.Free;
  end;
  Log(Format(TLspRoutineParameters.cCommand + ': %d', [Count(mAnswer, 'parameters')]));
  Result := mAnswer;
end;

function TLspStepping.UpcomingConditions(const AArguments: TJSONArray): TJSONValue;
var
  mAnswer: TJSONObject;
begin
  // Bedingungen vorausschauen (#2169): drittes Argument ist die Zahl der Zeilen voraus.
  mAnswer := ConditionAnswer(AArguments, BuildUpcoming);
  Log(Format(TLspUpcomingConditions.cCommand + ': %d', [Count(mAnswer, 'blocks')]));
  Result := mAnswer;
end;

function TLspStepping.ConditionBreakdown(const AArguments: TJSONArray): TJSONValue;
var
  mUri, mPath: string;
  mLine: Integer;
  mDocument: ITextDocument;
  mShared: ISharedSyntaxTree;
  mInput: TCompilerSwitchInput;
  mSource: TPascalSource;
  mOptions: TPreprocessorOptions;
  mResolver: TNameResolver;
  mBreakdown: TLspConditionBreakdown;
  mAnswer: TJSONObject;
begin
  // Argumente: URI und Zeile (ab 0) des Halts (#3927).
  mLine := LineOf(AArguments);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri);
  mPath := TDocumentUris.ToPath(mUri);
  mShared := TSyntaxTreeCache.Get(mDocument, SourceOf, nil);
  mInput := SwitchInput(mPath);
  // Symbole aus den Schaltern des Projekts, $I-Dateien und Declared wie im Baum.
  mSource := TPascalPreprocessor.SourceFor(SourceOf, mPath);
  mSource.Defines := mInput.Defines;
  mOptions := TPascalPreprocessor.SourceOptions(mSource);
  mResolver := NewResolver;
  try
    mBreakdown := TLspConditionBreakdown.Create(mResolver, mShared, mDocument.Text, mPath,
      TLspConditionBreakdown.SwitchStates(mShared, mOptions, mInput));
    try
      mAnswer := mBreakdown.Execute(mLine);
    finally
      mBreakdown.Free;
    end;
  finally
    mResolver.Free;
  end;
  Log(Format(TLspConditionBreakdown.cCommand + ': %s', [BoolToStr(mAnswer.FindValue('condition') <> nil, True)]));
  Result := mAnswer;
end;

function TLspStepping.SwitchInput(const APath: string): TCompilerSwitchInput;
var
  mProject: TProjectInfo;
begin
  Result := Default(TCompilerSwitchInput);
  if Project(APath, mProject) then
  begin
    Result.Defines := mProject.Defines;
    Result.Properties := mProject.Properties;
  end;
end;

function TLspStepping.BreakpointCheck(const AArguments: TJSONArray): TJSONValue;
var
  mFiles: TArray<TLspBreakpointFile>;
  mFile: TLspBreakpointFile;
  mEntries: TArray<TJSONObject>;
  mEntry: TJSONObject;
begin
  // Argument: Dateien mit den Zeilen ihrer aktiven Haltepunkte (#577), vor dem Start einer Debug-Sitzung.
  mFiles := TLspBreakpointCheck.ReadFiles(AArguments);
  mEntries := nil;
  try
    for mFile in mFiles do
    begin
      mEntries := mEntries + [BreakpointCheckFile(mFile.Uri, mFile.Lines)];
    end;
  except
    // Schon gebaute Einträge gehören noch niemandem.
    for mEntry in mEntries do
    begin
      mEntry.Free;
    end;
    raise;
  end;
  Log(Format('Breakpoint check: %d files', [Length(mFiles)]));
  Result := TLspBreakpointCheck.AnswerToJson(mEntries);
end;

function TLspStepping.BreakpointCheckFile(const AUri: string; const ALines: TArray<Integer>): TJSONObject;
var
  mPath, mText: string;
  mDocument: ITextDocument;
  mInput: TCompilerSwitchInput;
  mOptions: TPreprocessorOptions;
  mTreeRun, mProcessed: TPreprocessorResult;
  mTree: TSyntaxTree;
begin
  mPath := TDocumentUris.ToPath(AUri);
  if Documents.TryGet(AUri, mDocument) then
  begin
    mText := mDocument.Text;
  end
  else if not ReadText(mPath, mText) then
  begin
    Exit(TLspBreakpointCheck.UnreadableToJson(AUri));
  end;
  // Symbole und Schalter des Projekts der Datei; ohne Projekt die Vorgaben des Compilers.
  mInput := SwitchInput(mPath);
  mOptions := TPascalPreprocessor.EditorOptions(mInput.Defines,
    TPascalPreprocessor.SourceFor(SourceOf, mPath).Declared);
  mOptions.FileName := mPath;
  mTree := TSyntaxTreeCache.ParseActive(mText, mOptions, nil, mTreeRun);
  try
    // Voller Lauf auch ohne Bedingungen: daraus kommen die lokalen Schalter ($D-).
    mProcessed := TPascalPreprocessor.Process(mText, mOptions);
    Result := TLspBreakpointCheck.FileToJson(AUri, TLspBreakpointCheck.Check(mTree, mProcessed, mInput, ALines));
  finally
    mTree.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.Stepping', cTexts);

end.
