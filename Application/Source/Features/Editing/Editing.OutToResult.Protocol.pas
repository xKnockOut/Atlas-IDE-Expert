/// <summary>„out-Parameter zum Rückgabewert machen“ und zurück über das Protokoll.</summary>
/// <remarks>
/// „out-Parameter zum Rückgabewert machen“ und zurück über das Protokoll (#2152):
///   - Code-Aktion am Kopf einer Routine, nur mit refactoring.outToResult: „out-Parameter X zum Rückgabewert
///     machen“ bzw. „Rückgabewert zum out-Parameter machen“; gesperrte Fälle mit Grund (disabled). Sie trägt den
///     Client-Befehl atlas.outToResult mit [uri, position]; das Plugin holt das Ergebnis und zeigt die Vorschau.
///   - Befehl atlas.server.outToResult [uri, position]: {"edit": WorkspaceEdit über alle Dateien mit
///     Änderungsanmerkung, "warnings": [...], "places": n, "files": n, "calls": n, "preview": Text}; geht es
///     nicht, ein Fehler mit Grund.
/// Köpfe, Überschreibungen, Interfaces und Aufrufe kommen aus TChangeSignatureProtocol.Family. Abbruch bei
/// gebundenen Ereignissen, Verwendung als Methodenzeiger oder Zugriffsmethode einer Property. Nach dem Umbau
/// werden Variablen, die nur für den Aufruf da waren (erste Verwendung ist das neue X := F(A)), nach
/// refactoring.inlineVar zu Inline-Variablen (TVarBlock.InlineAssignment).</remarks>
unit Editing.OutToResult.Protocol;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.References;

type
  TOutToResultContext = record
    Index: ISymbolIndex;
    /// <summary>Dateien des Projekts für die Referenzsuche.</summary>
    Files: TArray<string>;
    ReadText: TReferenceReadText;
    /// <summary>Inline-Variablen erlaubt (refactoring.inlineVar und Sprachversion).</summary>
    InlineVar: Boolean;
  end;

  TOutToResultProtocol = class
  public const
    cClientCommand = 'atlas.outToResult';
    cApplyCommand = 'atlas.server.outToResult';
    cKind = 'refactor.rewrite';
    cAnnotationId = 'outToResult';
  public
    /// <summary>Die Code-Aktion an APosition, auch gesperrt mit Grund; leer ohne passenden Kopf. Der Aufrufer
    /// übernimmt die Objekte.</summary>
    class function Actions(ATree: TSyntaxTree; const AText, AUri: string;
      const APosition: TTextPosition): TArray<TJSONObject>; static;
    /// <summary>Antwort auf atlas.server.outToResult; EJsonRpcError mit dem Grund, wenn es nicht geht. Der
    /// Aufrufer übernimmt das Objekt.</summary>
    class function Execute(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
      const APosition: TTextPosition; const AContext: TOutToResultContext): TJSONObject; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Pascal.TreeCache,
  Editing.ChangeSignature.Protocol,
  Editing.OutToResult,
  Editing.VarBlock,
  Editing.WorkspaceChanges,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TOutToResultProtocolText = (NotPossible, NoRoutine, BoundEvent, MethodPointer, Accessor, CannotRead,
    InForm, Summary, CallsInFiles);

const
  cTexts: array[TOutToResultProtocolText] of TAtlasText = (
    (De: 'Umbau geht nicht: %s'; En: 'Refactoring not possible: %s'),
    (De: 'An dieser Stelle steht kein passender Kopf einer Routine'; En: 'There is no suitable routine header here'),
    (De: '%s ist an das Ereignis %s gebunden'; En: '%s is bound to the event %s'),
    (De: '%s wird als Methodenzeiger verwendet: %s'; En: '%s is used as a method pointer: %s'),
    (De: '%s ist Zugriffsmethode einer Property: %s'; En: '%s is the accessor of a property: %s'),
    (De: '%s lässt sich nicht lesen'; En: '%s cannot be read'),
    (De: '%s steht in %s'; En: '%s is in %s'),
    (De: '%s: %s'; En: '%s: %s'),
    (De: '%s: %d Aufrufe in %d Dateien'; En: '%s: %d calls in %d files'));

{$SCOPEDENUMS OFF}

function Fail(const AMessage: string): EJsonRpcError;
begin
  Result := EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed,
    cTexts[TOutToResultProtocolText.NotPossible].Fmt([AMessage]));
end;

{ TOutToResultProtocol }

class function TOutToResultProtocol.Actions(ATree: TSyntaxTree; const AText, AUri: string;
  const APosition: TTextPosition): TArray<TJSONObject>;
var
  mOffer: TOutToResultOffer;
  mArguments: TJSONArray;
  mCommand, mAction: TJSONObject;
begin
  Result := nil;
  if not TOutToResult.Offer(AText, ATree, APosition, mOffer) then
  begin
    Exit;
  end;
  mAction := TJSONObject.Create;
  mAction.AddPair('title', mOffer.Title);
  mAction.AddPair('kind', cKind);
  if mOffer.Disabled <> '' then
  begin
    mAction.AddPair('disabled', TJSONObject.Create(TJSONPair.Create('reason', mOffer.Disabled)));
  end
  else
  begin
    mArguments := TJSONArray.Create;
    mArguments.Add(AUri);
    mArguments.AddElement(TLspPositions.PositionToJson(APosition));
    mCommand := TJSONObject.Create;
    mCommand.AddPair('title', mOffer.Title);
    mCommand.AddPair('command', cClientCommand);
    mCommand.AddPair('arguments', mArguments);
    mAction.AddPair('command', mCommand);
  end;
  Result := [mAction];
end;

type
  /// <summary>Gelesene Datei mit ihrem Baum und ihren Änderungen.</summary>
  TOutFile = class
  public
    Text: string;
    Tree: TSyntaxTree;
    OwnsTree: Boolean;
    Changes: TOutToResultFile;
    destructor Destroy; override;
  end;

  /// <summary>Ein Umbau: Angebot, Familie und die betroffenen Dateien.</summary>
  TOutToResultRun = class
  private
    FResolver: TNameResolver;
    FTree: TSyntaxTree;
    FFileName: string;
    FText: string;
    FContext: TOutToResultContext;
    FOffer: TOutToResultOffer;
    FFamily: TRoutineFamily;
    FFiles: TObjectDictionary<string, TOutFile>;
    FOrder: TList<string>;
    function FileOf(const AFileName: string): TOutFile;
    function Options(AFile: TOutFile): TOutToResultOptions;
    function TargetKind(AFile: TOutFile; AOffset: Integer): TOutToResultTargetKind;
    procedure CheckFamily;
    function FinalText(AFile: TOutFile): string;
  public
    constructor Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
      const AContext: TOutToResultContext);
    destructor Destroy; override;
    procedure FindTarget(const APosition: TTextPosition);
    procedure Collect;
    function Answer: TJSONObject;
  end;

{ TOutFile }

destructor TOutFile.Destroy;
begin
  Changes.Free;
  if OwnsTree then
  begin
    Tree.Free;
  end;
  inherited;
end;

{ TOutToResultRun }

constructor TOutToResultRun.Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
  const AContext: TOutToResultContext);
begin
  inherited Create;
  FResolver := AResolver;
  FTree := ATree;
  FFileName := AFileName;
  FText := AText;
  FContext := AContext;
  FFiles := TObjectDictionary<string, TOutFile>.Create([doOwnsValues]);
  FOrder := TList<string>.Create;
end;

destructor TOutToResultRun.Destroy;
begin
  FOrder.Free;
  FFiles.Free;
  inherited;
end;

procedure TOutToResultRun.FindTarget(const APosition: TTextPosition);
var
  mSource: TChangeSignatureSource;
begin
  if not TOutToResult.Offer(FText, FTree, APosition, FOffer) then
  begin
    raise Fail(cTexts[TOutToResultProtocolText.NoRoutine].Text);
  end;
  if FOffer.Disabled <> '' then
  begin
    raise Fail(FOffer.Disabled);
  end;
  mSource := Default(TChangeSignatureSource);
  mSource.Resolver := FResolver;
  mSource.Index := FContext.Index;
  mSource.Tree := FTree;
  mSource.FileName := FFileName;
  mSource.Position := FOffer.NamePosition;
  mSource.Files := FContext.Files;
  mSource.ReadText := FContext.ReadText;
  FFamily := TChangeSignatureProtocol.Family(mSource);
  CheckFamily;
end;

procedure TOutToResultRun.CheckFamily;
begin
  if FFamily.BoundEvent <> '' then
  begin
    raise Fail(cTexts[TOutToResultProtocolText.BoundEvent].Fmt([FOffer.RoutineName, FFamily.BoundEvent]));
  end;
  if FFamily.Accessors <> nil then
  begin
    raise Fail(cTexts[TOutToResultProtocolText.Accessor].Fmt([FOffer.RoutineName, FFamily.Accessors[0]]));
  end;
  // Ein Methodenzeiger passt nach dem Umbau nicht mehr zur Signatur.
  if FFamily.Warnings <> nil then
  begin
    raise Fail(cTexts[TOutToResultProtocolText.MethodPointer].Fmt([FOffer.RoutineName, FFamily.Warnings[0]]));
  end;
end;

function TOutToResultRun.TargetKind(AFile: TOutFile; AOffset: Integer): TOutToResultTargetKind;
var
  mSymbol: TResolvedSymbol;
begin
  Result := TOutToResultTargetKind.Other;
  FResolver.PinTree(AFile.Tree, AFile.Changes.FileName);
  try
    mSymbol := FResolver.Resolve(AFile.Tree, AFile.Changes.FileName,
      TLineTable.Build(AFile.Text).PositionAt(AOffset));
  finally
    FResolver.UnpinTree;
  end;
  // Lokale Namen sind Variablen oder Parameter; einem const-Parameter ließe sich ohnehin nichts zuweisen.
  if ((mSymbol.Kind = TResolvedKind.Local) or ((mSymbol.Kind = TResolvedKind.Symbol) and
    (mSymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field]))) and
    SameText(Trim(mSymbol.TypeName), Trim(FOffer.TypeName)) then
  begin
    Result := TOutToResultTargetKind.SameTypeVariable;
  end;
end;

function TOutToResultRun.Options(AFile: TOutFile): TOutToResultOptions;
var
  mRun: TOutToResultRun;
  mFile: TOutFile;
begin
  mRun := Self;
  mFile := AFile;
  Result.InlineVar := FContext.InlineVar;
  Result.Targets :=
    function(AOffset: Integer): TOutToResultTargetKind
    begin
      Result := mRun.TargetKind(mFile, AOffset);
    end;
end;

function TOutToResultRun.FileOf(const AFileName: string): TOutFile;
var
  mText: string;
begin
  if FFiles.TryGetValue(TPathKeys.KeyOf(AFileName), Result) then
  begin
    Exit;
  end;
  Result := TOutFile.Create;
  FFiles.Add(TPathKeys.KeyOf(AFileName), Result);
  FOrder.Add(TPathKeys.KeyOf(AFileName));
  if TPathKeys.Same(AFileName, FFileName) then
  begin
    Result.Text := FText;
    Result.Tree := FTree;
  end
  else
  begin
    if MatchText(ExtractFileExt(AFileName), ['.dfm', '.fmx']) then
    begin
      raise Fail(cTexts[TOutToResultProtocolText.InForm].Fmt([FOffer.RoutineName, ExtractFileName(AFileName)]));
    end;
    if not Assigned(FContext.ReadText) or not FContext.ReadText(AFileName, mText) then
    begin
      raise Fail(cTexts[TOutToResultProtocolText.CannotRead].Fmt([ExtractFileName(AFileName)]));
    end;
    Result.Text := mText;
    Result.Tree := TSyntaxTreeCache.Parse(mText);
    Result.OwnsTree := True;
  end;
  Result.Changes := TOutToResultFile.Create(AFileName, Result.Text, Result.Tree, FOffer, Options(Result));
end;

procedure TOutToResultRun.Collect;
var
  mHeader: TRoutineFamilyHeader;
  mCall: TRoutineFamilyCall;
begin
  try
    // Erst alle Köpfe: Aufrufe in Rümpfen der Familie (inherited F(…)) brauchen deren Umbenennungen.
    for mHeader in FFamily.Headers do
    begin
      FileOf(mHeader.FileName).Changes.AddHeader(mHeader.NamePos, mHeader.IsBody);
    end;
    for mCall in FFamily.Calls do
    begin
      FileOf(mCall.FileName).Changes.AddCall(mCall.NamePos);
    end;
  except
    on E: EOutToResult do
    begin
      raise Fail(E.Message);
    end;
  end;
end;

function TOutToResultRun.FinalText(AFile: TOutFile): string;
var
  mLocal: TOutToResultLocal;
  mTree: TSyntaxTree;
  mEdits: TArray<TTextEdit>;
begin
  Result := AFile.Changes.NewText;
  if not FContext.InlineVar then
  begin
    Exit;
  end;
  // Variablen, deren erste Verwendung jetzt X := F(A) ist, werden zu var X := F(A).
  for mLocal in AFile.Changes.Locals do
  begin
    mTree := TSyntaxTreeCache.Parse(Result);
    try
      if TVarBlock.InlineAssignment(Result, mTree, mLocal.Routine, mLocal.Name, mEdits) then
      begin
        Result := TTextChanges.Apply(Result, mEdits);
      end;
    finally
      mTree.Free;
    end;
  end;
end;

function TOutToResultRun.Answer: TJSONObject;
var
  mChanges: TWorkspaceChanges;
  mKey, mWarning: string;
  mFile: TOutFile;
  mCalls: Integer;
begin
  mChanges := TWorkspaceChanges.Create;
  try
    mCalls := 0;
    for mKey in FOrder do
    begin
      mFile := FFiles[mKey];
      mChanges.Add(mFile.Changes.FileName, TTextChanges.Diff(mFile.Text, FinalText(mFile)));
      for mWarning in mFile.Changes.Warnings do
      begin
        mChanges.Warn(mWarning);
      end;
      Inc(mCalls, mFile.Changes.Calls);
    end;
    Result := TJSONObject.Create;
    Result.AddPair('edit', mChanges.ToJson(TOutToResultProtocol.cAnnotationId, FOffer.Title,
      cTexts[TOutToResultProtocolText.CallsInFiles].Fmt([FOffer.RoutineName, mCalls, mChanges.FileCount])));
    Result.AddPair('warnings', mChanges.WarningsJson);
    Result.AddPair('places', TJSONNumber.Create(mChanges.EditCount));
    Result.AddPair('files', TJSONNumber.Create(mChanges.FileCount));
    Result.AddPair('calls', TJSONNumber.Create(mCalls));
    Result.AddPair('preview', cTexts[TOutToResultProtocolText.Summary].Fmt([FOffer.Title,
      cTexts[TOutToResultProtocolText.CallsInFiles].Fmt([FOffer.RoutineName, mCalls, mChanges.FileCount])]));
  finally
    mChanges.Free;
  end;
end;

class function TOutToResultProtocol.Execute(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName,
  AText: string; const APosition: TTextPosition; const AContext: TOutToResultContext): TJSONObject;
var
  mRun: TOutToResultRun;
begin
  mRun := TOutToResultRun.Create(AResolver, ATree, AFileName, AText, AContext);
  try
    mRun.FindTarget(APosition);
    mRun.Collect;
    Result := mRun.Answer;
  finally
    mRun.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.OutToResult.Protocol', cTexts);

end.
