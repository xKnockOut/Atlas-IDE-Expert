unit Atlas.Common.Pascal.EnumTables;

// Aufzählung mit Namenstabelle (#667):
//   - Target und CreateTable: auf einem Aufzählungstyp ohne feste Werte die
//     Konstante "CTypNames: array[TTyp] of string = ('New', 'Payment due')"
//     direkt hinter der Typdeklaration oder im implementation-Teil; die Texte
//     aus den Elementnamen (gemeinsames Kleinbuchstaben-Präfix weg,
//     CamelCase getrennt), wahlweise je Element ein resourcestring und eine
//     Tabelle mit @-Verweisen (PResStringRec, LoadResString).
//   - Tables und TableAt: typisierte Konstanten und initialisierte Variablen
//     "array[TTyp] of …" mit Klammerwert.
//   - Repair: bringt einen Klammerwert auf die Elemente des Typs. Welcher
//     Eintrag zu welchem Element gehört, verraten Texte (gleich dem
//     Elementnamen oder seinem Text), Bezeichner (@SOrderStatePaid) und
//     Kommentare mit dem Elementnamen ({osPaid}, // osPaid); dazwischen zählt
//     die Reihenfolge. Fehlende Einträge kommen an ihre Stelle, überzählige
//     fallen weg; reicht das nicht für eine sichere Stelle, ist das Ergebnis
//     als geschätzt markiert.
//   - Neue Einträge: bei Strings der Text aus dem Namen, bei resourcestring-
//     Tabellen ein neuer resourcestring, sonst der Standardwert des
//     Elementtyps bzw. eine Kopie des Nachbarn, jeweils mit {TODO Element}.
//
// Teile: Repair in Atlas.Common.Pascal.EnumTables.Repair, Gemeinsames in Atlas.Common.Pascal.EnumTables.Shared.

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
    class function Create(const AName: string; APlacement: TEnumTablePlacement;
      AResourceStrings: Boolean): TEnumTableRequest; static;
  end;

  /// <summary>Art des Elementtyps einer Tabelle, für den Wert neuer Einträge.</summary>
  TEnumTableElement = (Text, Number, Float, Boolean_, Char_, Pointer_, Enum, ResourceString_, Other);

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

  /// <summary>Wie neue Einträge aussehen.</summary>
  TEnumTableValues = record
    Element: TEnumTableElement;
    /// <summary>Elementtyp wie im Quelltext (für Low(TTyp)).</summary>
    ElementType: string;
    /// <summary>Indextyp, für die Namen neuer resourcestrings.</summary>
    IndexType: string;
    class function Create(AElement: TEnumTableElement; const AElementType, AIndexType: string): TEnumTableValues;
      static;
  end;

  TEnumTableRepair = record
    Edits: TArray<TTextEdit>;
    /// <summary>Ergänzte Elemente.</summary>
    Added: TArray<string>;
    /// <summary>Entfernte Einträge wie im Quelltext.</summary>
    Removed: TArray<string>;
    /// <summary>Die Stelle ist geschätzt: Einträge ohne Hinweis auf ihr Element.</summary>
    Uncertain: Boolean;
    /// <summary>Titel der Code-Aktion.</summary>
    function Title: string;
  end;

  TEnumTables = class
  public
    class function CreateTitle: string; static;
    class function CreateImplementationTitle: string; static;
    class function SyncTitle: string; static;
    class function AddTitle: string; static;
    class function AddManyTitle: string; static;
    class function RemoveTitle: string; static;
    class function RemoveManyTitle: string; static;
    class function AdjustTitle: string; static;
    class function UncertainSuffix: string; static;
    class function UncertainNote: string; static;
    /// <summary>Gemeinsames Präfix aus Kleinbuchstaben aller Namen (os bei osNew, osPaid); '' ohne.</summary>
    class function CommonPrefix(const ANames: TArray<string>): string; static;
    /// <summary>Text eines Elements: APrefix weg, CamelCase getrennt: osPaymentDue → Payment due.</summary>
    class function DisplayText(const AName, APrefix: string): string; static;
    /// <summary>Vorgeschlagener Name der Tabelle: C + Typname ohne T + Names.</summary>
    class function TableName(const ATypeName: string): string; static;
    /// <summary>Name des resourcestring je Element: S + Typname ohne T + Element ohne Präfix.</summary>
    class function ResourceName(const ATypeName, AName, APrefix: string): string; static;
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
    /// <summary>Art eines Elementtyps nach seinem Namen; Other, wenn der Name allein es nicht sagt.</summary>
    class function ElementOf(const ATypeName: string): TEnumTableElement; static;
    /// <summary>Bringt den Klammerwert AValue auf ANames; False, wenn nichts fehlt und nichts zu viel ist oder
    /// es nicht geht. ATree für resourcestring-Tabellen (neuer Eintrag im Abschnitt des Nachbarn).</summary>
    class function Repair(const AText: string; ATree: TSyntaxTree; AValue: TSyntaxNode; const ANames: TArray<string>;
      const AValues: TEnumTableValues; out ARepair: TEnumTableRepair): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.EnumTables.Shared,
  Atlas.Common.Pascal.EnumTables.Repair;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TEditingEnumTablesText = (NoEnumerationTypeAtThis, IsNotDirectlyInThe, HasElementsWithFixedValues, IsNotAValidName,
    TheNameIsAlreadyTaken, TheUnitHasNoImplementation, CreateNameTable, CreateNameTableInThe, UpdateTablesOf,
    AddMissingEntry, AddMissingEntries, RemoveSurplusEntry, RemoveSurplusEntries, AdjustTableTo, PositionEstimated,
    ThePositionIsEstimatedNot);

const
  cTexts: array[TEditingEnumTablesText] of TAtlasText = (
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
    (De: 'Fehlenden Eintrag ergänzen (%s)'; En: 'Add missing entry (%s)'),
    (De: 'Fehlende Einträge ergänzen (%s)'; En: 'Add missing entries (%s)'),
    (De: 'Überzähligen Eintrag entfernen (%s)'; En: 'Remove surplus entry (%s)'),
    (De: 'Überzählige Einträge entfernen (%d)'; En: 'Remove surplus entries (%d)'),
    (De: 'Tabelle an %s anpassen'; En: 'Adjust table to %s'),
    (De: ', Stelle geschätzt'; En: ', position estimated'),
    (De: 'Die Stelle ist geschätzt: Nicht jeder Eintrag lässt sich einem Element zuordnen; Kommentare wie {osPaid} ' +
      'machen sie sicher.';
     En: 'The position is estimated: not every entry can be assigned to an element; comments like {osPaid} make it ' +
      'certain.'));

{$SCOPEDENUMS OFF}

{ TEnumTables }

class function TEnumTables.CreateTitle: string;
begin
  Result := cTexts[TEditingEnumTablesText.CreateNameTable].Text;
end;

class function TEnumTables.CreateImplementationTitle: string;
begin
  Result := cTexts[TEditingEnumTablesText.CreateNameTableInThe].Text;
end;

class function TEnumTables.SyncTitle: string;
begin
  Result := cTexts[TEditingEnumTablesText.UpdateTablesOf].Text;
end;

class function TEnumTables.AddTitle: string;
begin
  Result := cTexts[TEditingEnumTablesText.AddMissingEntry].Text;
end;

class function TEnumTables.AddManyTitle: string;
begin
  Result := cTexts[TEditingEnumTablesText.AddMissingEntries].Text;
end;

class function TEnumTables.RemoveTitle: string;
begin
  Result := cTexts[TEditingEnumTablesText.RemoveSurplusEntry].Text;
end;

class function TEnumTables.RemoveManyTitle: string;
begin
  Result := cTexts[TEditingEnumTablesText.RemoveSurplusEntries].Text;
end;

class function TEnumTables.AdjustTitle: string;
begin
  Result := cTexts[TEditingEnumTablesText.AdjustTableTo].Text;
end;

class function TEnumTables.UncertainSuffix: string;
begin
  Result := cTexts[TEditingEnumTablesText.PositionEstimated].Text;
end;

class function TEnumTables.UncertainNote: string;
begin
  Result := cTexts[TEditingEnumTablesText.ThePositionIsEstimatedNot].Text;
end;

const
  /// <summary>Ab dieser Länge steht die neue Tabelle je Eintrag auf einer Zeile.</summary>
  cLineLimit = 110;

function Fail(const AMessage: string; out AReason: string): Boolean;
begin
  AReason := AMessage;
  Result := False;
end;

function Bare(const ATypeName: string): string;
begin
  Result := ATypeName;
  if (Length(Result) > 1) and (Result[1] = 'T') and Result[2].IsUpper then
  begin
    Delete(Result, 1, 1);
  end;
end;

{ TEnumTableRequest }

class function TEnumTableRequest.Create(const AName: string; APlacement: TEnumTablePlacement;
  AResourceStrings: Boolean): TEnumTableRequest;
begin
  Result.Name := AName;
  Result.Placement := APlacement;
  Result.ResourceStrings := AResourceStrings;
end;

{ TEnumTableValues }

class function TEnumTableValues.Create(AElement: TEnumTableElement; const AElementType,
  AIndexType: string): TEnumTableValues;
begin
  Result.Element := AElement;
  Result.ElementType := AElementType;
  Result.IndexType := AIndexType;
end;

{ TEnumTableRepair }

function TEnumTableRepair.Title: string;
begin
  if (Added <> nil) and (Removed <> nil) then
  begin
    Result := Format(TEnumTables.AdjustTitle, [string.Join(', ', Added)]);
  end
  else if Length(Added) = 1 then
  begin
    Result := Format(TEnumTables.AddTitle, [Added[0]]);
  end
  else if Added <> nil then
  begin
    Result := Format(TEnumTables.AddManyTitle, [string.Join(', ', Added)]);
  end
  else if Length(Removed) = 1 then
  begin
    Result := Format(TEnumTables.RemoveTitle, [Removed[0]]);
  end
  else
  begin
    Result := Format(TEnumTables.RemoveManyTitle, [Length(Removed)]);
  end;
  if Uncertain then
  begin
    Result := Result + TEnumTables.UncertainSuffix;
  end;
end;

{ TEnumTables }

class function TEnumTables.CommonPrefix(const ANames: TArray<string>): string;
var
  mName: string;
  mLength_, mIndex: Integer;
begin
  Result := '';
  if ANames = nil then
  begin
    Exit;
  end;
  // Kleinbuchstaben am Anfang des ersten Namens, dann kürzen, bis alle passen.
  mLength_ := 0;
  while (mLength_ < Length(ANames[0])) and ANames[0][mLength_ + 1].IsLower do
  begin
    Inc(mLength_);
  end;
  for mName in ANames do
  begin
    mIndex := 0;
    while (mIndex < mLength_) and (mIndex < Length(mName)) and (mName[mIndex + 1] = ANames[0][mIndex + 1]) do
    begin
      Inc(mIndex);
    end;
    mLength_ := mIndex;
  end;
  // Nach dem Präfix muss in jedem Namen noch etwas Großes folgen (osNew, nicht open/other).
  for mName in ANames do
  begin
    if (Length(mName) <= mLength_) or not (mName[mLength_ + 1].IsUpper or mName[mLength_ + 1].IsDigit) then
    begin
      Exit;
    end;
  end;
  Result := Copy(ANames[0], 1, mLength_);
end;

/// <summary>Großbuchstabe an AAt nach Großbuchstaben, vor einem Kleinbuchstaben (HTTPError: E).</summary>
function IsAcronymEnd(const AText: string; AAt: Integer): Boolean;
begin
  Result := AText[AAt - 1].IsUpper and (AAt < Length(AText)) and AText[AAt + 1].IsLower;
end;

/// <summary>Wortgrenze vor AAt: klein → groß, oder groß → groß+klein (HTTPError → HTTP Error).</summary>
function IsWordBreak(const AText: string; AAt: Integer): Boolean;
begin
  Result := AText[AAt].IsUpper and (AText[AAt - 1].IsLower or AText[AAt - 1].IsDigit or IsAcronymEnd(AText, AAt));
end;

/// <summary>AText an Leerzeichen und CamelCase-Grenzen getrennt (Teile können Leerzeichen enthalten).</summary>
function CamelWords(const AText: string): TArray<string>;
var
  mIndex, mStart: Integer;
begin
  Result := nil;
  mStart := 1;
  for mIndex := 2 to Length(AText) do
  begin
    if (AText[mIndex] <> ' ') and (AText[mIndex - 1] <> ' ') and IsWordBreak(AText, mIndex) then
    begin
      Result := Result + [Copy(AText, mStart, mIndex - mStart)];
      mStart := mIndex;
    end;
  end;
  Result := Result + [Copy(AText, mStart, MaxInt)];
end;

/// <summary>Abkürzungen (HTTP) bleiben groß, sonst nur das erste Wort mit großem Anfang.</summary>
function WordCase(const AWord: string; AFirst: Boolean): string;
begin
  Result := AWord;
  if (Length(AWord) > 1) and (UpperCase(AWord) = AWord) then
  begin
    Exit;
  end;
  if AFirst then
  begin
    Result := UpperCase(Copy(AWord, 1, 1)) + LowerCase(Copy(AWord, 2, MaxInt));
  end
  else
  begin
    Result := LowerCase(AWord);
  end;
end;

class function TEnumTables.DisplayText(const AName, APrefix: string): string;
var
  mRest, mWord, mText: string;
begin
  mRest := AName;
  if (APrefix <> '') and StartsStr(APrefix, mRest) then
  begin
    Delete(mRest, 1, Length(APrefix));
  end;
  Result := '';
  for mWord in CamelWords(StringReplace(mRest, '_', ' ', [rfReplaceAll])) do
  begin
    mText := Trim(mWord);
    if mText = '' then
    begin
      Continue;
    end;
    if Result <> '' then
    begin
      Result := Result + ' ';
    end;
    Result := Result + WordCase(mText, Result = '');
  end;
end;

class function TEnumTables.TableName(const ATypeName: string): string;
begin
  Result := 'C' + Bare(ATypeName) + 'Names';
end;

class function TEnumTables.ResourceName(const ATypeName, AName, APrefix: string): string;
var
  mRest: string;
begin
  mRest := AName;
  if (APrefix <> '') and StartsStr(APrefix, mRest) then
  begin
    Delete(mRest, 1, Length(APrefix));
  end;
  Result := 'S' + Bare(ATypeName) + UpperCase(Copy(mRest, 1, 1)) + Copy(mRest, 2, MaxInt);
end;

function Contains(ANode: TSyntaxNode; const APosition: TTextPosition): Boolean;
begin
  Result := ((APosition.Line > ANode.StartPos.Line) or ((APosition.Line = ANode.StartPos.Line) and
    (APosition.Character >= ANode.StartPos.Character))) and ((APosition.Line < ANode.EndPos.Line) or
    ((APosition.Line = ANode.EndPos.Line) and (APosition.Character <= ANode.EndPos.Character)));
end;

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

class function TEnumTables.Target(ATree: TSyntaxTree; const APosition: TTextPosition; out ATarget: TEnumTarget;
  out AReason: string): Boolean;
var
  mDecl, mEnum: TSyntaxNode;
begin
  ATarget := Default(TEnumTarget);
  AReason := '';
  mDecl := ATree.Root.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      if not Contains(ANode, APosition) then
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
    Exit(Fail(cTexts[TEditingEnumTablesText.NoEnumerationTypeAtThis].Text, AReason));
  end;
  mEnum := mDecl.FindChild(TSyntaxKind.EnumType);
  // Nur Typen der Unit: In Klassen und Routinen fehlt der Platz für eine Konstante dahinter.
  if (mDecl.Parent = nil) or (mDecl.Parent.Kind <> TSyntaxKind.TypeSection) or (mDecl.Parent.Parent = nil) or
    not (mDecl.Parent.Parent.Kind in [TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection,
    TSyntaxKind.ProgramFile, TSyntaxKind.LibraryFile]) then
  begin
    Exit(Fail(cTexts[TEditingEnumTablesText.IsNotDirectlyInThe].Fmt([mDecl.Name]), AReason));
  end;
  if not PlainNames(mEnum, ATarget.Names) then
  begin
    Exit(Fail(cTexts[TEditingEnumTablesText.HasElementsWithFixedValues].Fmt([mDecl.Name]),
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
      if not Contains(ANode, mPosition) then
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
    Result := cTexts[TEditingEnumTablesText.IsNotAValidName].Fmt([AName]);
  end
  else if IndexText(AName, ATaken) >= 0 then
  begin
    Result := cTexts[TEditingEnumTablesText.TheNameIsAlreadyTaken].Fmt([AName]);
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
      Items := Items + [QuotedStr(TEnumTables.DisplayText(mName, Prefix))];
      Continue;
    end;
    mResource := TEnumTables.ResourceName(Info.TypeName, mName, Prefix);
    if IndexText(mResource, ATaken + Resources) >= 0 then
    begin
      Exit(Fail(cTexts[TEditingEnumTablesText.TheNameIsAlreadyTaken].Fmt([mResource]), AReason));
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
      QuotedStr(TEnumTables.DisplayText(Info.Names[mIndex], Prefix)) + ';';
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

class function TEnumTables.CreateTable(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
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
  mDraft.Prefix := CommonPrefix(mDraft.Info.Names);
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
    Exit(Fail(cTexts[TEditingEnumTablesText.TheUnitHasNoImplementation].Text, AReason));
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

class function TEnumTables.Tables(ATree: TSyntaxTree): TArray<TEnumTable>;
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

class function TEnumTables.TableAt(ATree: TSyntaxTree; const APosition: TTextPosition;
  out ATable: TEnumTable): Boolean;
var
  mTable: TEnumTable;
begin
  ATable := Default(TEnumTable);
  for mTable in Tables(ATree) do
  begin
    if Contains(mTable.Decl, APosition) then
    begin
      ATable := mTable;
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TEnumTables.ElementOf(const ATypeName: string): TEnumTableElement;
var
  mName: string;
begin
  mName := LowerCase(ATypeName);
  if MatchText(mName, ['string', 'unicodestring', 'ansistring', 'widestring', 'shortstring', 'rawbytestring',
    'utf8string']) then
  begin
    Result := TEnumTableElement.Text;
  end
  else if MatchText(mName, ['integer', 'cardinal', 'int64', 'uint64', 'byte', 'word', 'longint', 'longword',
    'shortint', 'smallint', 'nativeint', 'nativeuint', 'int8', 'int16', 'int32', 'uint8', 'uint16', 'uint32']) then
  begin
    Result := TEnumTableElement.Number;
  end
  else if MatchText(mName, ['double', 'single', 'extended', 'real', 'currency']) then
  begin
    Result := TEnumTableElement.Float;
  end
  else if MatchText(mName, ['boolean', 'bytebool', 'wordbool', 'longbool']) then
  begin
    Result := TEnumTableElement.Boolean_;
  end
  else if MatchText(mName, ['char', 'widechar', 'ansichar']) then
  begin
    Result := TEnumTableElement.Char_;
  end
  else if MatchText(mName, ['pointer', 'tclass', 'pchar', 'pansichar', 'pwidechar']) then
  begin
    Result := TEnumTableElement.Pointer_;
  end
  else if SameText(mName, 'presstringrec') then
  begin
    Result := TEnumTableElement.ResourceString_;
  end
  else
  begin
    Result := TEnumTableElement.Other;
  end;
end;

class function TEnumTables.Repair(const AText: string; ATree: TSyntaxTree; AValue: TSyntaxNode;
  const ANames: TArray<string>; const AValues: TEnumTableValues; out ARepair: TEnumTableRepair): Boolean;
begin
  Result := RepairEnumTable(AText, ATree, AValue, ANames, AValues, ARepair);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Pascal.EnumTables', cTexts);

end.
