unit Atlas.Common.Semantics.RenameDocs;

// Namen in ///-Blöcken beim Umbenennen (#2424). Sichere Stellen sind nur
// Attributwerte, nie freier Text:
// - Parameter: <param name> und <paramref name> im Block über jedem Kopf, in
//   dem das Umbenennen den Parameter ändert (Deklaration und Rumpf, #2425);
//   gleichnamige Parameter anderer Routinen und Überladungen bleiben.
// - Symbole: cref in allen Dateien des Projekts, deren Ziel sich wie im Hover
//   (TNameResolver.LocateCref) auf das umbenannte Symbol auflöst; qualifizierte
//   Ziele (TKundenQuelle.Lade, T:-Präfix) ändern nur den betroffenen Teil. cref
//   mit dem alten Namen, die sich nicht auflösen lassen, kommen als nicht
//   geänderte Stellen zurück (atlasUnchanged), damit der Editor sie zeigt.

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.ReferenceConfidence,
  Atlas.Common.Semantics.References;

type
  /// <summary>Ersetzung eines Namens in einem ///-Block.</summary>
  TRenameDocEdit = record
    FileName: string;
    Range: TTextRange;
    NewText: string;
  end;

  TRenameDocs = class
  public
    /// <summary>Meinen A und B dasselbe Symbol? Routinen gelten über Deklaration und Rumpf als gleich, sonst
    /// entscheidet die Stelle.</summary>
    class function SameSymbol(const A, B: TResolvedSymbol): Boolean; static;
    /// <summary>Ersetzungen in ///-Blöcken für das Umbenennen von ARenamed (alter Name AOldName) nach ANewName.
    /// ALocations sind die geänderten Stellen im Code, AFiles die Dateien des Projekts, AReadText liest sie.
    /// AUnchanged erhält cref mit dem alten Namen, deren Ziel sich nicht auflösen lässt.</summary>
    class function Edits(AResolver: TNameResolver; const ARenamed: TResolvedSymbol; const AOldName, ANewName: string;
      const ALocations: TArray<TReferenceLocation>; const AFiles: TArray<string>; const AReadText: TDocumentReadText;
      out AUnchanged: TArray<TReferenceLocation>): TArray<TRenameDocEdit>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Text.Lines;

type
  /// <summary>Attribut eines Tags in einer ///-Zeile; ValueStart ist die Spalte (0-basiert) des Werts.</summary>
  TDocLineAttribute = record
    Tag: string;
    Name: string;
    Value: string;
    ValueStart: Integer;
  end;

  /// <summary>Gelesene Dateien eines Umbenennens; Bäume nur bei Bedarf.</summary>
  TRenameDocFiles = class
  private
    FReadText: TDocumentReadText;
    FLines: TDictionary<string, TArray<string>>;
    FTexts: TDictionary<string, string>;
    FTrees: TObjectDictionary<string, TSyntaxTree>;
  public
    constructor Create(const AReadText: TDocumentReadText);
    destructor Destroy; override;
    function Text(const AFileName: string; out AText: string): Boolean;
    function Lines(const AFileName: string): TArray<string>;
    function Tree(const AFileName: string): TSyntaxTree;
  end;

  /// <summary>Ein Umbenennen: Auflösung, Dateien, Ergebnis.</summary>
  TRenameDocRun = class
  private
    FResolver: TNameResolver;
    FRenamed: TResolvedSymbol;
    FOldName: string;
    FNewName: string;
    FFiles: TRenameDocFiles;
    FEdits: TList<TRenameDocEdit>;
    FUnchanged: TList<TReferenceLocation>;
    FSeen: TDictionary<string, Boolean>;
    procedure AddEdit(const AFileName: string; ALine, ACharacter: Integer);
    procedure ParamBlock(const AFileName: string; AHeader: TSyntaxNode);
    procedure ParamEdits(const ALocations: TArray<TReferenceLocation>);
    procedure CrefLine(const AFileName: string; ALine: Integer; const AAttribute: TDocLineAttribute);
    procedure CrefEdits(const AFiles: TArray<string>);
  public
    constructor Create(AResolver: TNameResolver; const ARenamed: TResolvedSymbol; const AOldName, ANewName: string;
      const AReadText: TDocumentReadText);
    destructor Destroy; override;
    procedure Run(const ALocations: TArray<TReferenceLocation>; const AFiles: TArray<string>);
  end;

function IsNameChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_', '-', ':']);
end;

/// <summary>Attribute der Tags in einer ///-Zeile (Tags über Zeilengrenzen zählen nicht); leer bei anderen
/// Zeilen.</summary>
function LineAttributes(const ALine: string): TArray<TDocLineAttribute>;
var
  mIndex, mStart: Integer;
  mTag: string;
  mAttribute: TDocLineAttribute;
  mQuote: Char;
begin
  Result := nil;
  mIndex := Pos('///', ALine);
  if (mIndex = 0) or (Trim(Copy(ALine, 1, mIndex - 1)) <> '') then
  begin
    Exit;
  end;
  Inc(mIndex, 3);
  while mIndex <= Length(ALine) do
  begin
    if (ALine[mIndex] <> '<') or (mIndex = Length(ALine)) or not CharInSet(ALine[mIndex + 1], ['A'..'Z', 'a'..'z'])
      then
    begin
      Inc(mIndex);
      Continue;
    end;
    Inc(mIndex);
    mStart := mIndex;
    while (mIndex <= Length(ALine)) and IsNameChar(ALine[mIndex]) do
    begin
      Inc(mIndex);
    end;
    mTag := LowerCase(Copy(ALine, mStart, mIndex - mStart));
    // Attribute bis zum Ende des Tags.
    while mIndex <= Length(ALine) do
    begin
      while (mIndex <= Length(ALine)) and CharInSet(ALine[mIndex], [' ', #9]) do
      begin
        Inc(mIndex);
      end;
      if (mIndex > Length(ALine)) or not IsNameChar(ALine[mIndex]) then
      begin
        Break;
      end;
      mStart := mIndex;
      while (mIndex <= Length(ALine)) and IsNameChar(ALine[mIndex]) do
      begin
        Inc(mIndex);
      end;
      mAttribute := Default(TDocLineAttribute);
      mAttribute.Tag := mTag;
      mAttribute.Name := LowerCase(Copy(ALine, mStart, mIndex - mStart));
      while (mIndex <= Length(ALine)) and CharInSet(ALine[mIndex], [' ', #9, '=']) do
      begin
        Inc(mIndex);
      end;
      if (mIndex > Length(ALine)) or not CharInSet(ALine[mIndex], ['"', '''']) then
      begin
        Break;
      end;
      mQuote := ALine[mIndex];
      Inc(mIndex);
      mStart := mIndex;
      while (mIndex <= Length(ALine)) and (ALine[mIndex] <> mQuote) do
      begin
        Inc(mIndex);
      end;
      mAttribute.Value := Copy(ALine, mStart, mIndex - mStart);
      mAttribute.ValueStart := mStart - 1;
      Result := Result + [mAttribute];
      Inc(mIndex);
    end;
  end;
end;

/// <summary>Liegt APosition in [AStart, AStop]?</summary>
function Within(const APosition, AStart, AStop: TTextPosition): Boolean;
begin
  Result := ((APosition.Line > AStart.Line) or ((APosition.Line = AStart.Line) and
    (APosition.Character >= AStart.Character))) and ((APosition.Line < AStop.Line) or
    ((APosition.Line = AStop.Line) and (APosition.Character <= AStop.Character)));
end;

/// <summary>Routinenkopf in ATree, der APosition enthält; nil ohne. Iterativ, Rümpfe übersprungen.</summary>
function HeaderAt(ATree: TSyntaxTree; const APosition: TTextPosition): TSyntaxNode;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ATree.Root);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.RoutineHeader) and Within(APosition, mNode.StartPos, mNode.EndPos) then
      begin
        Exit(mNode);
      end;
      if mNode.Kind = TSyntaxKind.Block then
      begin
        Continue;
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Typ, in dem die Deklaration ab AOffset steht, wie xmldoc-mismatch (ContainerOf): bei TFoo.Bar im
/// implementation-Teil "TFoo", bei einem Typ der Typ selbst; '' auf Unit-Ebene.</summary>
function ContainerAt(ATree: TSyntaxTree; AOffset: Integer): string;
var
  mPending: TStack<TSyntaxNode>;
  mNode, mType: TSyntaxNode;
  mIndex: Integer;
begin
  Result := '';
  mType := nil;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ATree.Root);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.RoutineHeader) and (mNode.StartOffset = AOffset) and
        (LastDelimiter('.', mNode.Name) > 0) then
      begin
        Exit(Copy(mNode.Name, 1, LastDelimiter('.', mNode.Name) - 1));
      end;
      if (mNode.Kind = TSyntaxKind.TypeDecl) and (mNode.StartOffset <= AOffset) and (AOffset < mNode.EndOffset) and
        ((mType = nil) or (mNode.StartOffset >= mType.StartOffset)) then
      begin
        mType := mNode;
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
  while mType <> nil do
  begin
    if mType.Kind = TSyntaxKind.TypeDecl then
    begin
      Result := IfThen(Result = '', mType.Name, mType.Name + '.' + Result);
    end;
    mType := mType.Parent;
  end;
end;

/// <summary>Offset des ersten Tokens hinter Zeile ALine, das kein Kommentar ist; -1 ohne.</summary>
function DeclarationOffsetAfter(ATree: TSyntaxTree; ALine: Integer): Integer;
var
  mToken: TPascalToken;
begin
  for mToken in ATree.Tokens do
  begin
    if (mToken.StartPos.Line > ALine) and (mToken.Kind <> TPascalTokenKind.Comment) then
    begin
      Exit(mToken.Offset);
    end;
  end;
  Result := -1;
end;

{ TRenameDocFiles }

constructor TRenameDocFiles.Create(const AReadText: TDocumentReadText);
begin
  inherited Create;
  FReadText := AReadText;
  FLines := TDictionary<string, TArray<string>>.Create;
  FTexts := TDictionary<string, string>.Create;
  FTrees := TObjectDictionary<string, TSyntaxTree>.Create([doOwnsValues]);
end;

destructor TRenameDocFiles.Destroy;
begin
  FTrees.Free;
  FTexts.Free;
  FLines.Free;
  inherited;
end;

function TRenameDocFiles.Text(const AFileName: string; out AText: string): Boolean;
begin
  if FTexts.TryGetValue(UpperCase(AFileName), AText) then
  begin
    Exit(True);
  end;
  Result := Assigned(FReadText) and FReadText(AFileName, AText);
  if Result then
  begin
    FTexts.Add(UpperCase(AFileName), AText);
  end;
end;

function TRenameDocFiles.Lines(const AFileName: string): TArray<string>;
var
  mText: string;
begin
  if FLines.TryGetValue(UpperCase(AFileName), Result) then
  begin
    Exit;
  end;
  Result := nil;
  if Text(AFileName, mText) then
  begin
    Result := TTextLines.SplitLines(mText);
  end;
  FLines.Add(UpperCase(AFileName), Result);
end;

function TRenameDocFiles.Tree(const AFileName: string): TSyntaxTree;
var
  mText: string;
begin
  if FTrees.TryGetValue(UpperCase(AFileName), Result) then
  begin
    Exit;
  end;
  Result := nil;
  if Text(AFileName, mText) then
  begin
    Result := TSyntaxTreeCache.Parse(mText);
    FTrees.Add(UpperCase(AFileName), Result);
  end;
end;

{ TRenameDocRun }

constructor TRenameDocRun.Create(AResolver: TNameResolver; const ARenamed: TResolvedSymbol;
  const AOldName, ANewName: string; const AReadText: TDocumentReadText);
begin
  inherited Create;
  FResolver := AResolver;
  FRenamed := ARenamed;
  FOldName := AOldName;
  FNewName := ANewName;
  FFiles := TRenameDocFiles.Create(AReadText);
  FEdits := TList<TRenameDocEdit>.Create;
  FUnchanged := TList<TReferenceLocation>.Create;
  FSeen := TDictionary<string, Boolean>.Create;
end;

destructor TRenameDocRun.Destroy;
begin
  FSeen.Free;
  FUnchanged.Free;
  FEdits.Free;
  FFiles.Free;
  inherited;
end;

procedure TRenameDocRun.AddEdit(const AFileName: string; ALine, ACharacter: Integer);
var
  mEdit: TRenameDocEdit;
begin
  mEdit.FileName := AFileName;
  mEdit.Range := TTextRange.Create(ALine, ACharacter, ALine, ACharacter + Length(FOldName));
  mEdit.NewText := FNewName;
  FEdits.Add(mEdit);
end;

procedure TRenameDocRun.ParamBlock(const AFileName: string; AHeader: TSyntaxNode);
var
  mLines: TArray<string>;
  mLine: Integer;
  mText: string;
  mAttribute: TDocLineAttribute;
begin
  mLines := FFiles.Lines(AFileName);
  // Wie TXmlDoc.CommentAbove: ///-Zeilen direkt über dem Kopf, Attribute ([...]) dazwischen übersprungen.
  mLine := AHeader.StartPos.Line - 1;
  while (mLine >= 0) and (mLine <= High(mLines)) do
  begin
    mText := Trim(mLines[mLine]);
    if StartsStr('///', mText) then
    begin
      for mAttribute in LineAttributes(mLines[mLine]) do
      begin
        if ((mAttribute.Tag = 'param') or (mAttribute.Tag = 'paramref')) and (mAttribute.Name = 'name') and
          SameText(Trim(mAttribute.Value), FOldName) then
        begin
          AddEdit(AFileName, mLine, mAttribute.ValueStart + Pos(Trim(mAttribute.Value), mAttribute.Value) - 1);
        end;
      end;
    end
    else if not StartsStr('[', mText) then
    begin
      Break;
    end;
    Dec(mLine);
  end;
end;

procedure TRenameDocRun.ParamEdits(const ALocations: TArray<TReferenceLocation>);
var
  mLocation: TReferenceLocation;
  mTree: TSyntaxTree;
  mHeader: TSyntaxNode;
  mKey: string;
begin
  for mLocation in ALocations do
  begin
    mTree := FFiles.Tree(mLocation.FileName);
    if mTree = nil then
    begin
      Continue;
    end;
    mHeader := HeaderAt(mTree, mLocation.Range.StartPos);
    if mHeader = nil then
    begin
      Continue;
    end;
    // Jeder Kopf nur einmal.
    mKey := UpperCase(mLocation.FileName) + '|' + IntToStr(mHeader.StartOffset);
    if FSeen.ContainsKey(mKey) then
    begin
      Continue;
    end;
    FSeen.Add(mKey, True);
    ParamBlock(mLocation.FileName, mHeader);
  end;
end;

procedure TRenameDocRun.CrefLine(const AFileName: string; ALine: Integer; const AAttribute: TDocLineAttribute);
var
  mValue, mPrefix: string;
  mStart, mStop, mPart: Integer;
  mParts: TArray<string>;
  mTree: TSyntaxTree;
  mFound: TResolvedSymbol;
  mUnchanged: TReferenceLocation;
begin
  mValue := AAttribute.Value;
  // Leerraum und Präfix (T:, M: …) vor dem Ziel, Parameterliste und Typargumente dahinter zählen nicht.
  mStart := 1;
  while (mStart <= Length(mValue)) and CharInSet(mValue[mStart], [' ', #9]) do
  begin
    Inc(mStart);
  end;
  if (mStart + 1 <= Length(mValue)) and (mValue[mStart + 1] = ':') then
  begin
    Inc(mStart, 2);
  end;
  mStop := mStart;
  while (mStop <= Length(mValue)) and not CharInSet(mValue[mStop], ['(', '{', '<', ' ', #9]) do
  begin
    Inc(mStop);
  end;
  mParts := Copy(mValue, mStart, mStop - mStart).Split(['.']);
  mTree := FFiles.Tree(AFileName);
  if mTree = nil then
  begin
    Exit;
  end;
  mPrefix := '';
  for mPart := 0 to High(mParts) do
  begin
    if mPrefix <> '' then
    begin
      mPrefix := mPrefix + '.';
    end;
    mPrefix := mPrefix + mParts[mPart];
    if SameText(mParts[mPart], FOldName) then
    begin
      // Spalte des Teils: Wert ab ValueStart, davor Präfix und die vorigen Teile samt Punkt.
      if FResolver.LocateCref(FResolver.ExtractedUnit(mTree, AFileName), ContainerAt(mTree,
        DeclarationOffsetAfter(mTree, ALine)), mPrefix, mFound) then
      begin
        if TRenameDocs.SameSymbol(mFound, FRenamed) then
        begin
          AddEdit(AFileName, ALine, AAttribute.ValueStart + mStart - 1 + Length(mPrefix) - Length(mParts[mPart]));
        end;
      end
      else
      begin
        mUnchanged.FileName := AFileName;
        mUnchanged.Range := TTextRange.Create(ALine, AAttribute.ValueStart + mStart - 1 + Length(mPrefix) -
          Length(mParts[mPart]), ALine, AAttribute.ValueStart + mStart - 1 + Length(mPrefix));
        mUnchanged.Confidence := TReferenceConfidence.Inferred(TReferenceReason.Unresolved, 'cref', False);
        FUnchanged.Add(mUnchanged);
      end;
    end;
  end;
end;

procedure TRenameDocRun.CrefEdits(const AFiles: TArray<string>);
var
  mFile, mText: string;
  mLines: TArray<string>;
  mLine: Integer;
  mAttribute: TDocLineAttribute;
begin
  for mFile in AFiles do
  begin
    // Ohne cref oder alten Namen nichts lesen und nichts parsen.
    if not FFiles.Text(mFile, mText) or (Pos('cref', mText) = 0) or not ContainsText(mText, FOldName) then
    begin
      Continue;
    end;
    mLines := FFiles.Lines(mFile);
    for mLine := 0 to High(mLines) do
    begin
      if not ContainsText(mLines[mLine], FOldName) then
      begin
        Continue;
      end;
      for mAttribute in LineAttributes(mLines[mLine]) do
      begin
        if mAttribute.Name = 'cref' then
        begin
          CrefLine(mFile, mLine, mAttribute);
        end;
      end;
    end;
  end;
end;

procedure TRenameDocRun.Run(const ALocations: TArray<TReferenceLocation>; const AFiles: TArray<string>);
var
  mFiles: TArray<string>;
  mFile: string;
  mLocation: TReferenceLocation;
begin
  if FRenamed.IsParameter then
  begin
    ParamEdits(ALocations);
    Exit;
  end;
  if FRenamed.Kind <> TResolvedKind.Symbol then
  begin
    Exit;
  end;
  // Dateien des Projekts und die der Stellen, jede einmal.
  mFiles := nil;
  for mLocation in ALocations do
  begin
    if (IndexText(mLocation.FileName, mFiles) < 0) and SameText(ExtractFileExt(mLocation.FileName), '.pas') then
    begin
      mFiles := mFiles + [mLocation.FileName];
    end;
  end;
  for mFile in AFiles do
  begin
    if IndexText(mFile, mFiles) < 0 then
    begin
      mFiles := mFiles + [mFile];
    end;
  end;
  CrefEdits(mFiles);
end;

{ TRenameDocs }

class function TRenameDocs.SameSymbol(const A, B: TResolvedSymbol): Boolean;
begin
  Result := (A.Kind = B.Kind) and (A.Kind <> TResolvedKind.None) and SameText(A.Name, B.Name) and
    SameText(A.Container, B.Container) and SameText(A.FileName, B.FileName) and (A.SymbolKind = B.SymbolKind);
  // Routinen haben Deklaration und Rumpf; sonst entscheidet die Stelle.
  if Result and not (A.SymbolKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_,
    TIndexSymbolKind.Routine]) then
  begin
    Result := A.SelectionRange.StartPos = B.SelectionRange.StartPos;
  end;
end;

class function TRenameDocs.Edits(AResolver: TNameResolver; const ARenamed: TResolvedSymbol;
  const AOldName, ANewName: string; const ALocations: TArray<TReferenceLocation>; const AFiles: TArray<string>;
  const AReadText: TDocumentReadText; out AUnchanged: TArray<TReferenceLocation>): TArray<TRenameDocEdit>;
var
  mRun: TRenameDocRun;
begin
  mRun := TRenameDocRun.Create(AResolver, ARenamed, AOldName, ANewName, AReadText);
  try
    mRun.Run(ALocations, AFiles);
    Result := mRun.FEdits.ToArray;
    AUnchanged := mRun.FUnchanged.ToArray;
  finally
    mRun.Free;
  end;
end;

end.
