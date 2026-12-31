/// <summary>„Methode ohne Self umwandeln“ über das Protokoll: Code-Aktionen auf dem Kopf und der Befehl zum
/// Ausführen.</summary>
/// <remarks>
/// „Methode ohne Self umwandeln“ über das Protokoll (#686):
///   - Code-Aktionen auf dem Kopf einer Methode ohne Self, nur mit
///     refactoring.methodKind: „In class-Methode umwandeln“, „…, Aufrufe über
///     TKlasse“, „In freie Routine umwandeln“, „In Record-Helper für T
///     verschieben“. Jede trägt den Client-Befehl atlas.methodKind mit [uri,
///     position, Umwandlung]; das Plugin holt das Ergebnis und zeigt die
///     Vorschau.
///   - Befehl atlas.server.methodKind [uri, position, Umwandlung]:
///     {"edit": WorkspaceEdit über alle Dateien, "warnings": [...], "places": n,
///     "files": n, "calls": n, "preview": Text}; geht es nicht, ein Fehler mit
///     Grund. Die Verwendungen kommen aus der Referenzsuche im Projekt.
///   - Marken: Inlay-Hinweis „braucht kein Self“ am Ende des Kopfs (MarkerHints).
/// Namensauflösung: Mitglieder, Interfaces, sichtbare Helper über
/// TMethodLookup.FromResolver, die Formulardatei wie bei #668.</remarks>
unit Editing.Internals.MethodWithoutSelf.Protocol;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Editing.Internals.MethodWithoutSelf.Lookup,
  Atlas.Common.Semantics.References;

type
  TMethodKindContext = record
    Index: ISymbolIndex;
    /// <summary>Dateien des Projekts für die Referenzsuche.</summary>
    Files: TArray<string>;
    ReadText: TReferenceReadText;
    /// <summary>refactoring.methodKindStatic.</summary>
    WithStatic: Boolean;
    /// <summary>Umwandlung (TMethodWithoutSelf.ConversionName).</summary>
    Conversion: string;
    Style: TFormatStyle;
  end;

  TMethodWithoutSelfProtocol = class
  public const
    cClientCommand = 'atlas.methodKind';
    cApplyCommand = 'atlas.server.methodKind';
    cKind = 'refactor.rewrite';
    cAnnotationId = 'methodKind';
  public
    /// <summary>Mitglieder, Interfaces, Helper und Formular über AResolver für ATree der Datei AFileName.</summary>
    class function Lookup(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string;
      const AReadText: TReferenceReadText): TMethodLookup; static;
    /// <summary>Die Code-Aktionen an APosition. Der Aufrufer übernimmt die Objekte.</summary>
    class function Actions(ATree: TSyntaxTree; const AText, AUri: string; const APosition: TTextPosition;
      const ALookup: TMethodLookup): TArray<TJSONObject>; static;
    /// <summary>Antwort auf atlas.server.methodKind; EJsonRpcError mit dem Grund, wenn es nicht geht. Der Aufrufer
    /// übernimmt das Objekt.</summary>
    class function Execute(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
      const APosition: TTextPosition; const AContext: TMethodKindContext): TJSONObject; static;
    /// <summary>Stellen der Marken in ARange: Ende des Kopfs je Methode ohne Self.</summary>
    class function Markers(ATree: TSyntaxTree; const AText: string; const ARange: TTextRange;
      const ALookup: TMethodLookup): TArray<TTextPosition>; static;
    /// <summary>Wie Markers, Mitglieder, Interfaces und Formular über AResolver und AReadText; passt zu
    /// TInlayMethodMarkers der Inlay Hints (#686).</summary>
    class function MarkerPositions(AResolver: TNameResolver; ATree: TSyntaxTree; const ATreeText, AFileName: string;
      const ARange: TTextRange; const AReadText: TDocumentReadText): TArray<TTextPosition>; static;
  end;

implementation

uses
  Editing.Internals.MethodWithoutSelf,
  Editing.Internals.MethodWithoutSelf.Types,
  System.Generics.Collections,
  System.StrUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.JsonRpc.Positions,
  Editing.Internals.FormMentions,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TMethodWithoutSelfProtocolText = (ConversionNotPossible, ConversionNotPossibleIsIn, ConversionNotPossibleCannotBe,
    CallsInFiles, UnknownConversion);

const
  cTexts: array[TMethodWithoutSelfProtocolText] of TAtlasText = (
    (De: 'Umwandeln geht nicht: '; En: 'Conversion not possible: '),
    (De: 'Umwandeln geht nicht: %s steht in %s'; En: 'Conversion not possible: %s is in %s'),
    (De: 'Umwandeln geht nicht: %s lässt sich nicht lesen'; En: 'Conversion not possible: %s cannot be read'),
    (De: '%s: %d Aufrufe in %d Dateien'; En: '%s: %d calls in %d files'),
    (De: 'Unbekannte Umwandlung "%s"'; En: 'Unknown conversion "%s"'));

{$SCOPEDENUMS OFF}

{ TMethodWithoutSelfProtocol }

class function TMethodWithoutSelfProtocol.Lookup(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string;
  const AReadText: TReferenceReadText): TMethodLookup;
begin
  Result := TMethodLookup.FromResolver(AResolver, ATree, AFileName);
  Result.InForm := TFormMentions.Lookup(AFileName, AReadText);
end;

class function TMethodWithoutSelfProtocol.Actions(ATree: TSyntaxTree; const AText, AUri: string;
  const APosition: TTextPosition; const ALookup: TMethodLookup): TArray<TJSONObject>;
var
  mTarget: TMethodTarget;
  mReason, mTitle: string;
  mConversion: TMethodConversion;
  mArguments: TJSONArray;
  mCommand, mAction: TJSONObject;
begin
  Result := nil;
  if not TMethodWithoutSelf.Target(AText, ATree, APosition, ALookup, mTarget, mReason) then
  begin
    Exit;
  end;
  for mConversion in mTarget.Conversions do
  begin
    mTitle := mTarget.Title(mConversion);
    mArguments := TJSONArray.Create;
    mArguments.Add(AUri);
    mArguments.AddElement(TLspPositions.PositionToJson(APosition));
    mArguments.Add(TMethodWithoutSelf.ConversionName(mConversion));
    mCommand := TJSONObject.Create;
    mCommand.AddPair('title', mTitle);
    mCommand.AddPair('command', cClientCommand);
    mCommand.AddPair('arguments', mArguments);
    mAction := TJSONObject.Create;
    mAction.AddPair('title', mTitle);
    mAction.AddPair('kind', cKind);
    mAction.AddPair('command', mCommand);
    Result := Result + [mAction];
  end;
end;

function Fail(const AMessage: string): EJsonRpcError;
begin
  Result := EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, AMessage);
end;

function EditsJson(const AUri: string; const AEdits: TArray<TTextEdit>): TJSONObject;
var
  mDocument, mItem: TJSONObject;
  mItems: TJSONArray;
  mEdit: TTextEdit;
begin
  mDocument := TJSONObject.Create;
  mDocument.AddPair('uri', AUri);
  mDocument.AddPair('version', TJSONNull.Create);
  mItems := TJSONArray.Create;
  for mEdit in AEdits do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('range', TLspPositions.RangeToJson(mEdit.Range));
    mItem.AddPair('newText', mEdit.NewText);
    mItem.AddPair('annotationId', TMethodWithoutSelfProtocol.cAnnotationId);
    mItems.AddElement(mItem);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('textDocument', mDocument);
  Result.AddPair('edits', mItems);
end;

type
  /// <summary>Gelesene Datei mit Verwendungen; gibt den Baum frei.</summary>
  TUseFile = class
  public
    Source: TMethodSource;
    Lines: TLineTable;
    OwnsTree: Boolean;
    destructor Destroy; override;
  end;

  /// <summary>Eine Umwandlung: Ziel, Verwendungen in allen Dateien und Ergebnis.</summary>
  TMethodKindRun = class
  private
    FResolver: TNameResolver;
    FTree: TSyntaxTree;
    FFileName: string;
    FText: string;
    FContext: TMethodKindContext;
    FLookup: TMethodLookup;
    FTarget: TMethodTarget;
    FDeclaring: TMethodSource;
    FLines: TLineTable;
    FFiles: TObjectList<TUseFile>;
    function UseFileOf(const AFileName: string; out AUseFile: TUseFile): Boolean;
    procedure AddUse(const ALocation: TReferenceLocation);
  public
    constructor Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
      const AContext: TMethodKindContext);
    destructor Destroy; override;
    /// <summary>Methode an APosition; EJsonRpcError, wenn sie sich nicht umwandeln lässt.</summary>
    procedure FindTarget(const APosition: TTextPosition);
    /// <summary>Verwendungen aus der Referenzsuche, nach Dateien.</summary>
    procedure CollectUses;
    function Convert(const APosition: TTextPosition; AConversion: TMethodConversion): TMethodResult;
    property Target: TMethodTarget read FTarget;
  end;

{ TUseFile }

destructor TUseFile.Destroy;
begin
  if OwnsTree then
  begin
    Source.Tree.Free;
  end;
  inherited;
end;

{ TMethodKindRun }

constructor TMethodKindRun.Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName, AText: string;
  const AContext: TMethodKindContext);
begin
  inherited Create;
  FResolver := AResolver;
  FTree := ATree;
  FFileName := AFileName;
  FText := AText;
  FContext := AContext;
  FFiles := TObjectList<TUseFile>.Create(True);
end;

destructor TMethodKindRun.Destroy;
begin
  FFiles.Free;
  inherited;
end;

function TMethodKindRun.UseFileOf(const AFileName: string; out AUseFile: TUseFile): Boolean;
var
  mUseFile: TUseFile;
begin
  for mUseFile in FFiles do
  begin
    if TPathKeys.Same(mUseFile.Source.FileName, AFileName) then
    begin
      AUseFile := mUseFile;
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TMethodKindRun.AddUse(const ALocation: TReferenceLocation);
var
  mUseFile: TUseFile;
  mText: string;
begin
  if MatchText(ExtractFileExt(ALocation.FileName), ['.dfm', '.fmx']) then
  begin
    raise Fail(cTexts[TMethodWithoutSelfProtocolText.ConversionNotPossibleIsIn].Fmt([FTarget.Name,
      ExtractFileName(ALocation.FileName)]));
  end;
  if TPathKeys.Same(ALocation.FileName, FFileName) then
  begin
    FDeclaring.Offsets := FDeclaring.Offsets + [FLines.OffsetAt(ALocation.Range.StartPos)];
  end
  else if UseFileOf(ALocation.FileName, mUseFile) then
  begin
    mUseFile.Source.Offsets := mUseFile.Source.Offsets + [mUseFile.Lines.OffsetAt(ALocation.Range.StartPos)];
  end
  else if Assigned(FContext.ReadText) and FContext.ReadText(ALocation.FileName, mText) then
  begin
    mUseFile := TUseFile.Create;
    FFiles.Add(mUseFile);
    mUseFile.OwnsTree := True;
    mUseFile.Lines := TLineTable.Build(mText);
    mUseFile.Source := TMethodSource.Create(ALocation.FileName, mText, TSyntaxTreeCache.Parse(mText),
      [mUseFile.Lines.OffsetAt(ALocation.Range.StartPos)]);
  end
  else
  begin
    raise Fail(cTexts[TMethodWithoutSelfProtocolText.ConversionNotPossibleCannotBe].Fmt([
      ExtractFileName(ALocation.FileName)]));
  end;
end;

procedure TMethodKindRun.FindTarget(const APosition: TTextPosition);
var
  mReason: string;
  mFound: Boolean;
begin
  FResolver.PinTree(FTree, FFileName);
  try
    FLookup := TMethodWithoutSelfProtocol.Lookup(FResolver, FTree, FFileName, FContext.ReadText);
    mFound := TMethodWithoutSelf.Target(FText, FTree, APosition, FLookup, FTarget, mReason);
  finally
    FResolver.UnpinTree;
  end;
  if not mFound then
  begin
    raise Fail(cTexts[TMethodWithoutSelfProtocolText.ConversionNotPossible].Text + mReason);
  end;
end;

procedure TMethodKindRun.CollectUses;
var
  mLocation: TReferenceLocation;
begin
  FDeclaring := TMethodSource.Create(FFileName, FText, FTree, nil);
  FLines := TLineTable.Build(FText);
  for mLocation in TReferences.Find(FResolver, FContext.Index, FTree, TReferenceSearch.Create(FFileName,
    FTarget.NamePosition, False, FContext.Files, FContext.ReadText)) do
  begin
    AddUse(mLocation);
  end;
end;

function TMethodKindRun.Convert(const APosition: TTextPosition; AConversion: TMethodConversion): TMethodResult;
var
  mOthers: TArray<TMethodSource>;
  mUseFile: TUseFile;
  mReason: string;
  mDone: Boolean;
begin
  mOthers := nil;
  for mUseFile in FFiles do
  begin
    mOthers := mOthers + [mUseFile.Source];
  end;
  FResolver.PinTree(FTree, FFileName);
  try
    mDone := TMethodWithoutSelf.Execute(FDeclaring, mOthers, TMethodRequest.Create(APosition, AConversion,
      FContext.WithStatic, FLookup, FContext.Style), Result, mReason);
  finally
    FResolver.UnpinTree;
  end;
  if not mDone then
  begin
    raise Fail(cTexts[TMethodWithoutSelfProtocolText.ConversionNotPossible].Text + mReason);
  end;
end;

/// <summary>Antwort auf atlas.server.methodKind aus dem Ergebnis AConverted.</summary>
function Answer(const ATitle, AName: string; const AConverted: TMethodResult): TJSONObject;
var
  mItem: TMethodFileEdits;
  mChanges, mWarnings: TJSONArray;
  mEdit, mAnnotation, mAnnotations: TJSONObject;
  mPlaces: Integer;
  mWarning: string;
begin
  mPlaces := 0;
  mChanges := TJSONArray.Create;
  for mItem in AConverted.Files do
  begin
    mChanges.AddElement(EditsJson(TDocumentUris.FromPath(mItem.FileName), mItem.Edits));
    Inc(mPlaces, Length(mItem.Edits));
  end;
  mAnnotation := TJSONObject.Create;
  mAnnotation.AddPair('label', ATitle);
  mAnnotation.AddPair('needsConfirmation', TJSONBool.Create(True));
  mAnnotation.AddPair('description', cTexts[TMethodWithoutSelfProtocolText.CallsInFiles].Fmt([AName, AConverted.Calls,
    Length(AConverted.Files)]));
  mAnnotations := TJSONObject.Create;
  mAnnotations.AddPair(TMethodWithoutSelfProtocol.cAnnotationId, mAnnotation);
  mEdit := TJSONObject.Create;
  mEdit.AddPair('documentChanges', mChanges);
  mEdit.AddPair('changeAnnotations', mAnnotations);
  mWarnings := TJSONArray.Create;
  for mWarning in AConverted.Warnings do
  begin
    mWarnings.Add(mWarning);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('edit', mEdit);
  Result.AddPair('warnings', mWarnings);
  Result.AddPair('places', TJSONNumber.Create(mPlaces));
  Result.AddPair('files', TJSONNumber.Create(Length(AConverted.Files)));
  Result.AddPair('calls', TJSONNumber.Create(AConverted.Calls));
  Result.AddPair('preview', AConverted.Preview);
end;

class function TMethodWithoutSelfProtocol.Execute(AResolver: TNameResolver; ATree: TSyntaxTree;
  const AFileName, AText: string; const APosition: TTextPosition; const AContext: TMethodKindContext): TJSONObject;
var
  mConversion: TMethodConversion;
  mRun: TMethodKindRun;
  mConverted: TMethodResult;
begin
  if not TMethodWithoutSelf.ConversionOf(AContext.Conversion, mConversion) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TMethodWithoutSelfProtocolText.UnknownConversion].Fmt([AContext.Conversion]));
  end;
  mRun := TMethodKindRun.Create(AResolver, ATree, AFileName, AText, AContext);
  try
    mRun.FindTarget(APosition);
    mRun.CollectUses;
    mConverted := mRun.Convert(APosition, mConversion);
    Result := Answer(mRun.Target.Title(mConversion), mRun.Target.Name, mConverted);
  finally
    mRun.Free;
  end;
end;

class function TMethodWithoutSelfProtocol.Markers(ATree: TSyntaxTree; const AText: string; const ARange: TTextRange;
  const ALookup: TMethodLookup): TArray<TTextPosition>;
var
  mTarget: TMethodTarget;
begin
  Result := nil;
  for mTarget in TMethodWithoutSelf.Candidates(AText, ATree, ALookup, ARange.StartPos.Line, ARange.EndPos.Line) do
  begin
    Result := Result + [mTarget.HeaderEnd];
  end;
end;

class function TMethodWithoutSelfProtocol.MarkerPositions(AResolver: TNameResolver; ATree: TSyntaxTree;
  const ATreeText, AFileName: string; const ARange: TTextRange; const AReadText: TDocumentReadText): TArray<TTextPosition>;
begin
  AResolver.PinTree(ATree, AFileName);
  try
    Result := Markers(ATree, ATreeText, ARange, Lookup(AResolver, ATree, AFileName, AReadText));
  finally
    AResolver.UnpinTree;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.MethodWithoutSelf.Protocol', cTexts);

end.
