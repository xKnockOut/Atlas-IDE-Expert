/// <summary>Legt zu einem Aufzählungstyp eine Namenstabelle an und findet vorhandene Tabellen.</summary>
/// <remarks>
/// Aufzählung mit Namenstabelle (#667), ohne Protokollbezug:
///   - Target und CreateTable: auf einem Aufzählungstyp ohne feste Werte die
///     Konstante "CTypNames: array[TTyp] of string = ('New', 'Payment due')"
///     direkt hinter der Typdeklaration oder im implementation-Teil; die Texte
///     aus den Elementnamen (gemeinsames Kleinbuchstaben-Präfix weg,
///     CamelCase getrennt), wahlweise je Element ein resourcestring und eine
///     Tabelle mit @-Verweisen (PResStringRec, LoadResString).
///   - Tables und TableAt: typisierte Konstanten und initialisierte Variablen
///     "array[TTyp] of …" mit Klammerwert.
/// Einen Klammerwert auf die Elemente des Typs bringt Atlas.Common.Pascal.EnumTables.</remarks>
unit Lsp.Internals.EnumTables.Creation;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Wo die neue Tabelle steht.</summary>
  TEnumTablePlacement = (AfterType, InImplementation);

  /// <summary>Name, Ort und Art der neuen Tabelle.</summary>
  TEnumTableRequest = record
    Name: string;
    Placement: TEnumTablePlacement;
    /// <summary>Texte als resourcestrings, die Tabelle als array of PResStringRec.</summary>
    ResourceStrings: Boolean;
    /// <summary>Neue Tabelle AName an der Stelle APlacement; AResourceStrings: Texte als resourcestrings.</summary>
    class function Create(const AName: string; APlacement: TEnumTablePlacement;
      AResourceStrings: Boolean): TEnumTableRequest; static;
  end;

  /// <summary>Ein Aufzählungstyp, für den eine Namenstabelle angelegt werden kann.</summary>
  TEnumTarget = record
    TypeName: string;
    Names: TArray<string>;
    NamePosition: TTextPosition;
    InInterface: Boolean;
  end;

  /// <summary>Eine Tabelle array[TTyp] of … = (…).</summary>
  TEnumTable = record
    /// <summary>ConstDecl bzw. VarDecl.</summary>
    Decl: TSyntaxNode;
    /// <summary>TypeReference des Index.</summary>
    IndexType: TSyntaxNode;
    /// <summary>Typ der Elemente.</summary>
    ElementType: TSyntaxNode;
    /// <summary>ParenExpr mit den Einträgen.</summary>
    Value: TSyntaxNode;
  end;

  /// <summary>Anlegen und Finden von Namenstabellen.</summary>
  TEnumTableCreation = class
  public
    /// <summary>Titel "Namenstabelle anlegen (%s)" in der Sprache der Oberfläche.</summary>
    class function CreateTitle: string; static;
    /// <summary>Titel "Namenstabelle anlegen, im implementation-Teil (%s)" in der Sprache der Oberfläche.</summary>
    class function CreateImplementationTitle: string; static;
    /// <summary>Titel "Tabellen von %s nachziehen" in der Sprache der Oberfläche.</summary>
    class function SyncTitle: string; static;
    /// <summary>Hinweis, warum die Stelle geschätzt ist und wie Kommentare wie {osPaid} sie sicher machen; in der
    /// Sprache der Oberfläche.</summary>
    class function UncertainNote: string; static;
    /// <summary>Aufzählungstyp, in dessen Deklaration APosition liegt.</summary>
    class function Target(ATree: TSyntaxTree; const APosition: TTextPosition; out ATarget: TEnumTarget;
      out AReason: string): Boolean; static;
    /// <summary>Änderungen für die Tabelle nach ARequest; False mit Grund.</summary>
    class function CreateTable(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
      const ARequest: TEnumTableRequest; out AEdits: TArray<TTextEdit>; out AReason: string): Boolean; static;
    /// <summary>Alle Tabellen der Datei.</summary>
    class function Tables(ATree: TSyntaxTree): TArray<TEnumTable>; static;
    /// <summary>Tabelle, in deren Deklaration APosition liegt.</summary>
    class function TableAt(ATree: TSyntaxTree; const APosition: TTextPosition; out ATable: TEnumTable): Boolean;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.StatementText,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.EnumTables.Shared;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TEnumTableCreationText = (NoEnumerationTypeAtThis, IsNotDirectlyInThe, HasElementsWithFixedValues, IsNotAValidName,
    TheNameIsAlreadyTaken, TheUnitHasNoImplementation, CreateNameTable, CreateNameTableInThe, UpdateTablesOf,
    ThePositionIsEstimatedNot);

const
  cTexts: array[TEnumTableCreationText] of TAtlasText = (
    (De: 'Kein Aufzählungstyp an dieser Stelle'; En: 'No enumeration type at this position'),
    (De: '%s steht nicht direkt im interface- oder implementation-Teil';
     En: '%s is not directly in the interface or implementation part'),
    (De: '%s hat Elemente mit festen Werten; eine Tabelle darüber hätte Lücken';
     En: '%s has elements with fixed values; a table over it would have gaps'),
    (De: '%s ist kein gültiger Name'; En: '%s is not a valid name'),
    (De: 'Der Name %s ist schon vergeben'; En: 'The name %s is already taken'),
    (De: 'Die Unit hat keinen implementation-Teil'; En: 'The unit has no implementation part'),
    (De: 'Namenstabelle anlegen (%s)'; En: 'Create name table (%s)'),
    (De: 'Namenstabelle anlegen, im implementation-Teil (%s)';
     En: 'Create name table, in the implementation part (%s)'),
    (De: 'Tabellen von %s nachziehen'; En: 'Update tables of %s'),
    (De: 'Die Stelle ist geschätzt: Nicht jeder Eintrag lässt sich einem Element zuordnen; Kommentare wie {osPaid} ' +
      'machen sie sicher.';
     En: 'The position is estimated: not every entry can be assigned to an element; comments like {osPaid} make it ' +
      'certain.'));

{$SCOPEDENUMS OFF}

{ TEnumTableCreation }

class function TEnumTableCreation.CreateTitle: string;
begin
  Result := cTexts[TEnumTableCreationText.CreateNameTable].Text;
end;

class function TEnumTableCreation.CreateImplementationTitle: string;
begin
  Result := cTexts[TEnumTableCreationText.CreateNameTableInThe].Text;
end;

class function TEnumTableCreation.SyncTitle: string;
begin
  Result := cTexts[TEnumTableCreationText.UpdateTablesOf].Text;
end;

class function TEnumTableCreation.UncertainNote: string;
begin
  Result := cTexts[TEnumTableCreationText.ThePositionIsEstimatedNot].Text;
end;

const
  /// <summary>Ab dieser Länge steht die neue Tabelle je Eintrag auf einer Zeile.</summary>
  cLineLimit = 110;

function Fail(const AMessage: string; out AReason: string): Boolean;
begin
  AReason := AMessage;
  Result := False;
end;

{ TEnumTableRequest }

class function TEnumTableRequest.Create(const AName: string; APlacement: TEnumTablePlacement;
  AResourceStrings: Boolean): TEnumTableRequest;
begin
  Result.Name := AName;
  Result.Placement := APlacement;
  Result.ResourceStrings := AResourceStrings;
end;

{ TEnumTableCreation }

/// <summary>Namen der Elemente; False bei festen Werten (a = 1) oder ohne Elemente.</summary>
function PlainNames(AEnum: TSyntaxNode; out ANames: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  ANames := nil;
  for mIndex := 0 to AEnum.ChildCount - 1 do
  begin
    if (AEnum[mIndex].Kind <> TSyntaxKind.Identifier) or (AEnum[mIndex].ChildCount > 0) then
    begin
      Exit(False);
    end;
    ANames := ANames + [AEnum[mIndex].Name];
  end;
  Result := ANames <> nil;
end;

class function TEnumTableCreation.Target(ATree: TSyntaxTree; const APosition: TTextPosition; out ATarget: TEnumTarget;
  out AReason: string): Boolean;
var
  mDecl, mEnum: TSyntaxNode;
begin
  ATarget := Default(TEnumTarget);
  AReason := '';
  mDecl := ATree.Root.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      if not TStatementText.Encloses(ANode, APosition) then
      begin
        Exit(TSyntaxSearchStep.Skip);
      end;
      if (ANode.Kind = TSyntaxKind.TypeDecl) and (ANode.FindChild(TSyntaxKind.EnumType) <> nil) then
      begin
        Exit(TSyntaxSearchStep.Found);
      end;
      Result := TSyntaxSearchStep.Descend;
    end);
  if mDecl = nil then
  begin
    Exit(Fail(cTexts[TEnumTableCreationText.NoEnumerationTypeAtThis].Text, AReason));
  end;
  mEnum := mDecl.FindChild(TSyntaxKind.EnumType);
  // Nur Typen der Unit: In Klassen und Routinen fehlt der Platz für eine Konstante dahinter.
  if (mDecl.Parent = nil) or (mDecl.Parent.Kind <> TSyntaxKind.TypeSection) or (mDecl.Parent.Parent = nil) or
    not (mDecl.Parent.Parent.Kind in [TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection,
    TSyntaxKind.ProgramFile, TSyntaxKind.LibraryFile]) then
  begin
    Exit(Fail(cTexts[TEnumTableCreationText.IsNotDirectlyInThe].Fmt([mDecl.Name]), AReason));
  end;
  if not PlainNames(mEnum, ATarget.Names) then
  begin
    Exit(Fail(cTexts[TEnumTableCreationText.HasElementsWithFixedValues].Fmt([mDecl.Name]),
      AReason));
  end;
  ATarget.TypeName := mDecl.Name;
  ATarget.NamePosition := mDecl.StartPos;
  ATarget.InInterface := mDecl.Parent.Parent.Kind = TSyntaxKind.InterfaceSection;
  Result := True;
end;

function IsIdentifier(const AName: string): Boolean;
var
  mIndex: Integer;
begin
  Result := (AName <> '') and (AName[1].IsLetter or (AName[1] = '_')) and not TPascalLexer.IsReservedWord(AName);
  for mIndex := 2 to Length(AName) do
  begin
    if not (AName[mIndex].IsLetterOrDigit or (AName[mIndex] = '_')) then
    begin
      Exit(False);
    end;
  end;
end;

function Joined(const AHead: string; const AItems: TArray<string>; const AIndent, ALineBreak: string): string;
var
  mLine: string;
  mIndex: Integer;
begin
  mLine := AHead + '(' + string.Join(', ', AItems) + ');';
  if Length(AIndent + mLine) <= cLineLimit then
  begin
    Exit(AIndent + mLine);
  end;
  Result := AIndent + AHead + '(';
  for mIndex := 0 to High(AItems) do
  begin
    Result := Result + ALineBreak + AIndent + '  ' + AItems[mIndex];
    if mIndex < High(AItems) then
    begin
      Result := Result + ',';
    end;
  end;
  Result := Result + ');';
end;

/// <summary>Deklaration des Aufzählungstyps, in der APosition liegt; nil ohne.</summary>
function EnumDeclAt(ATree: TSyntaxTree; const APosition: TTextPosition): TSyntaxNode;
var
  mPosition: TTextPosition;
begin
  mPosition := APosition;
  Result := ATree.Root.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      if not TStatementText.Encloses(ANode, mPosition) then
      begin
        Exit(TSyntaxSearchStep.Skip);
      end;
      if (ANode.Kind = TSyntaxKind.TypeDecl) and (ANode.FindChild(TSyntaxKind.EnumType) <> nil) then
      begin
        Exit(TSyntaxSearchStep.Found);
      end;
      Result := TSyntaxSearchStep.Descend;
    end);
end;

/// <summary>Grund, warum AName nicht als Name der Tabelle taugt; '' wenn er passt.</summary>
function NameError(const AName: string; const ATaken: TArray<string>): string;
begin
  Result := '';
  if not IsIdentifier(AName) then
  begin
    Result := cTexts[TEnumTableCreationText.IsNotAValidName].Fmt([AName]);
  end
  else if IndexText(AName, ATaken) >= 0 then
  begin
    Result := cTexts[TEnumTableCreationText.TheNameIsAlreadyTaken].Fmt([AName]);
  end;
end;

type
  /// <summary>Text der neuen Tabelle samt resourcestrings.</summary>
  TTableDraft = record
    Info: TEnumTarget;
    Request: TEnumTableRequest;
    Prefix: string;
    Indent: string;
    LineBreak: string;
    Items: TArray<string>;
    Resources: TArray<string>;
    /// <summary>Einträge und resourcestring-Namen; False mit Grund, wenn ein Name schon vergeben ist.</summary>
    function CollectItems(const ATaken: TArray<string>; out AReason: string): Boolean;
    /// <summary>resourcestring-Abschnitt (falls gewünscht) und const-Abschnitt mit der Tabelle.</summary>
    function Declaration: string;
  end;

{ TTableDraft }

function TTableDraft.CollectItems(const ATaken: TArray<string>; out AReason: string): Boolean;
var
  mName, mResource: string;
begin
  AReason := '';
  Items := nil;
  Resources := nil;
  for mName in Info.Names do
  begin
    if not Request.ResourceStrings then
    begin
      Items := Items + [QuotedStr(TEnumTableNames.DisplayText(mName, Prefix))];
      Continue;
    end;
    mResource := TEnumTableNames.ResourceName(Info.TypeName, mName, Prefix);
    if IndexText(mResource, ATaken + Resources) >= 0 then
    begin
      Exit(Fail(cTexts[TEnumTableCreationText.TheNameIsAlreadyTaken].Fmt([mResource]), AReason));
    end;
    Resources := Resources + [mResource];
    Items := Items + ['@' + mResource];
  end;
  Result := True;
end;

function TTableDraft.Declaration: string;
var
  mIndex: Integer;
begin
  if not Request.ResourceStrings then
  begin
    Exit(Indent + 'const' + LineBreak + Joined(Request.Name + ': array[' + Info.TypeName + '] of string = ', Items,
      Indent + '  ', LineBreak));
  end;
  Result := Indent + 'resourcestring';
  for mIndex := 0 to High(Resources) do
  begin
    Result := Result + LineBreak + Indent + '  ' + Resources[mIndex] + ' = ' +
      QuotedStr(TEnumTableNames.DisplayText(Info.Names[mIndex], Prefix)) + ';';
  end;
  Result := Result + LineBreak + LineBreak + Indent + 'const' + LineBreak +
    Joined(Request.Name + ': array[' + Info.TypeName + '] of PResStringRec = ', Items, Indent + '  ', LineBreak);
end;

/// <summary>Einfügen direkt hinter der Deklaration ADecl; folgen im Abschnitt weitere Typen, beginnt für sie ein
/// neuer Typabschnitt.</summary>
function AfterTypeEdit(const ALines: TLineTable; ADecl: TSyntaxNode; const ADraft: TTableDraft): TTextEdit;
var
  mPosition: TTextPosition;
  mText: string;
begin
  mPosition := ALines.PositionAt(ALines.LineContentEnd(ALines.PositionAt(ADecl.EndOffset).Line));
  mText := ADraft.LineBreak + ADraft.LineBreak + ADraft.Declaration;
  if ADecl.Parent[ADecl.Parent.ChildCount - 1] <> ADecl then
  begin
    mText := mText + ADraft.LineBreak + ADraft.LineBreak + ADraft.Indent + 'type';
  end;
  Result := TTextEdit.Create(TTextRange.Create(mPosition, mPosition), mText);
end;

/// <summary>Stelle im implementation-Teil hinter dessen uses bzw. hinter "implementation"; False ohne
/// implementation-Teil.</summary>
function ImplementationOffset(ATree: TSyntaxTree; const ALines: TLineTable; out AOffset: Integer): Boolean;
var
  mSection, mUses: TSyntaxNode;
begin
  AOffset := 0;
  mSection := ATree.Root.FindChild(TSyntaxKind.ImplementationSection);
  Result := mSection <> nil;
  if not Result then
  begin
    Exit;
  end;
  mUses := mSection.FindChild(TSyntaxKind.UsesClause);
  if mUses <> nil then
  begin
    AOffset := ALines.LineContentEnd(ALines.PositionAt(mUses.EndOffset).Line);
  end
  else
  begin
    AOffset := ALines.LineContentEnd(ALines.PositionAt(mSection.StartOffset).Line);
  end;
end;

class function TEnumTableCreation.CreateTable(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  const ARequest: TEnumTableRequest; out AEdits: TArray<TTextEdit>; out AReason: string): Boolean;
var
  mDraft: TTableDraft;
  mTaken: TArray<string>;
  mLines: TLineTable;
  mDecl: TSyntaxNode;
  mOffset: Integer;
  mPosition: TTextPosition;
begin
  AEdits := nil;
  mDraft := Default(TTableDraft);
  mDraft.Request := ARequest;
  Result := Target(ATree, APosition, mDraft.Info, AReason);
  if Result then
  begin
    mTaken := DeclaredNames(ATree);
    AReason := NameError(ARequest.Name, mTaken);
    Result := AReason = '';
  end;
  if not Result then
  begin
    Exit;
  end;
  mLines := TLineTable.Build(AText);
  mDecl := EnumDeclAt(ATree, APosition);
  mDraft.LineBreak := TTextLines.LineBreakOf(AText);
  mDraft.Indent := TTextLines.IndentOf(AText, mLines.PositionAt(mDecl.Parent.StartOffset).Line);
  mDraft.Prefix := TEnumTableNames.CommonPrefix(mDraft.Info.Names);
  if not mDraft.CollectItems(mTaken, AReason) then
  begin
    Exit(False);
  end;
  if (ARequest.Placement = TEnumTablePlacement.AfterType) or not mDraft.Info.InInterface then
  begin
    AEdits := [AfterTypeEdit(mLines, mDecl, mDraft)];
  end
  else if ImplementationOffset(ATree, mLines, mOffset) then
  begin
    mPosition := mLines.PositionAt(mOffset);
    AEdits := [TTextEdit.Create(TTextRange.Create(mPosition, mPosition),
      mDraft.LineBreak + mDraft.LineBreak + mDraft.Declaration)];
  end
  else
  begin
    Exit(Fail(cTexts[TEnumTableCreationText.TheUnitHasNoImplementation].Text, AReason));
  end;
end;

function TableOf(ANode: TSyntaxNode; out ATable: TEnumTable): Boolean;
var
  mArrayNode, mValue: TSyntaxNode;
begin
  Result := False;
  ATable := Default(TEnumTable);
  if not (ANode.Kind in [TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl]) then
  begin
    Exit;
  end;
  mArrayNode := ANode.FindChild(TSyntaxKind.ArrayType);
  mValue := ANode.FindChild(TSyntaxKind.ParenExpr);
  // Eine Dimension über einen benannten Typ: array[TTyp] of X.
  if (mArrayNode = nil) or (mValue = nil) or (mArrayNode.ChildCount <> 2) or
    (mArrayNode[0].Kind <> TSyntaxKind.TypeReference) or (mArrayNode[0].ChildCount > 0) then
  begin
    Exit;
  end;
  ATable.Decl := ANode;
  ATable.IndexType := mArrayNode[0];
  ATable.ElementType := mArrayNode[1];
  ATable.Value := mValue;
  Result := True;
end;

class function TEnumTableCreation.Tables(ATree: TSyntaxTree): TArray<TEnumTable>;
var
  mFound: TArray<TEnumTable>;
begin
  mFound := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      Table: TEnumTable;
    begin
      if TableOf(ANode, Table) then
      begin
        mFound := mFound + [Table];
      end;
      Result := not (ANode.Kind in [TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl]);
    end);
  Result := mFound;
end;

class function TEnumTableCreation.TableAt(ATree: TSyntaxTree; const APosition: TTextPosition;
  out ATable: TEnumTable): Boolean;
var
  mTable: TEnumTable;
begin
  ATable := Default(TEnumTable);
  for mTable in Tables(ATree) do
  begin
    if TStatementText.Encloses(mTable.Decl, APosition) then
    begin
      ATable := mTable;
      Exit(True);
    end;
  end;
  Result := False;
end;

initialization
  TAtlasTextTables.Add('Lsp.Internals.EnumTables.Creation', cTexts);

end.
