unit Atlas.Common.Pascal.ClassLayout;

// Gemeinsamer Baustein der Umbauten über mehrere Klassen (#664 Interface
// herauslösen, #713 Basisklasse herauslösen, #675 Mitglied verschieben, #717
// Zugriffsmethode durch Feld ersetzen, #716 Sicher löschen): liest eine
// Klassendeklaration samt Rümpfen der Unit und erzeugt die Änderungen, die
// alle diese Umbauten brauchen.
//
// Lesen (TClassLayout.Read):
//   - Kopf: Name, Typparameter, Vorfahrenliste mit Bereich, Zeilen (samt
//     Doku-Kommentar und Attributen darüber), Einrückung, Zeile des end.
//   - Mitglieder mit Art, Sichtbarkeit (strict eingeschlossen), Direktiven,
//     Typ, Parametern, read/write einer Property, Zeilen der Deklaration samt
//     Doku-Kommentar (///) und Attributen direkt darüber und dem Rumpf in der
//     implementation. Felder einer Gruppe („FA, FB: Integer“) sind je ein
//     Mitglied mit derselben Deklaration. Überladene Methoden finden ihren
//     Rumpf über die Parametertypen.
//   - Abschnitte (private … published) mit ihren Mitgliedern.
//   - Verwendung: welche Mitglieder ein Mitglied in Deklaration und Rumpf
//     benutzt (Bezeichner ohne Punkt davor oder mit Self.), und welche
//     Mitglieder es benutzen.
//
// Ändern (TClassEdits): Mitglied samt Rumpf löschen (eine Feldgruppe behält
// die übrigen Namen), Deklarationen in einen Abschnitt einfügen (Felder vor
// die Methoden des Abschnitts, sonst ans Ende; ohne passenden Abschnitt ein
// neuer vor end), Vorfahrenliste ersetzen, Rumpf mit anderem Klassennamen
// kopieren und Rümpfe hinter die letzte Methode einer Klasse setzen.
//
// Teile: Lesen in Atlas.Common.Pascal.ClassLayout.Reader, Ändern (TClassEdits) in
// Atlas.Common.Pascal.ClassLayout.Edits.

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  {$SCOPEDENUMS ON}
  /// <summary>Sichtbarkeit eines Klassenabschnitts, aufsteigend.</summary>
  TClassVisibility = (StrictPrivate, Private_, StrictProtected, Protected_, Public_, Published_);
  TClassMemberKind = (Field, ClassVar, Method, Constructor_, Destructor_, Property_, Other);
  {$SCOPEDENUMS OFF}

  TClassMember = record
    Kind: TClassMemberKind;
    Name: string;
    /// <summary>Alle Namen der Felddeklaration ("FA, FB: Integer" → FA, FB); sonst nur Name.</summary>
    GroupNames: TArray<string>;
    /// <summary>Field, VarDecl, RoutineHeader, PropertyDecl oder der Knoten eines anderen Mitglieds.</summary>
    Node: TSyntaxNode;
    Visibility: TClassVisibility;
    /// <summary>class procedure, class function, class var, class property, class constructor.</summary>
    IsClassMember: Boolean;
    /// <summary>Direktiven in Kleinschreibung (virtual, overload, …).</summary>
    Directives: TArray<string>;
    /// <summary>Methode mit eigenen Typparametern.</summary>
    IsGeneric: Boolean;
    /// <summary>Erste Zeile samt Doku-Kommentar und Attributen direkt darüber, letzte Zeile der Deklaration.
    /// </summary>
    FirstLine: Integer;
    LastLine: Integer;
    /// <summary>Erste Zeile des Doku-Kommentars (///) direkt über der Deklaration bzw. ihren Attributen; -1 ohne.
    /// </summary>
    DocLine: Integer;
    /// <summary>Typ des Felds bzw. der Property, Ergebnistyp einer Funktion; '' ohne.</summary>
    TypeName: string;
    /// <summary>Parameter ohne Klammern, Leerraum zusammengefasst; bei Properties die Indexparameter.</summary>
    Parameters: string;
    /// <summary>Typen der Parameter in Reihenfolge (je Name einer Gruppe einer).</summary>
    ParameterTypes: TArray<string>;
    /// <summary>Property: Namen hinter read, write, index und stored; '' ohne.</summary>
    ReadAccessor: string;
    WriteAccessor: string;
    IndexSpecifier: string;
    StoredSpecifier: string;
    /// <summary>Property mit "default;" hinter dem Semikolon (Standard-Array-Property).</summary>
    IsDefaultArray: Boolean;
    /// <summary>Property ohne Typ, die nur die Sichtbarkeit eines geerbten Mitglieds ändert.</summary>
    IsRedeclaration: Boolean;
    /// <summary>Implementierung in der Datei; nil ohne (abstrakt, extern, nicht gefunden).</summary>
    Body: TSyntaxNode;
    /// <summary>Zeilen des Rumpfs samt Doku-Kommentar darüber; -1 ohne Rumpf.</summary>
    BodyFirstLine: Integer;
    BodyLastLine: Integer;
    function IsMethod: Boolean;
    function IsFunction: Boolean;
    function HasDirective(const AName: string): Boolean;
    /// <summary>virtual, dynamic, override oder abstract.</summary>
    function IsVirtual: Boolean;
    function IsAbstract: Boolean;
    function IsFieldGroup: Boolean;
    /// <summary>begin … end des Rumpfs; nil ohne Rumpf oder ohne Block (asm).</summary>
    function BodyBlock: TSyntaxNode;
  end;

  /// <summary>Klasse auf der Kopfzeile Line einer Unit mit Text und Syntaxbaum.</summary>
  TClassSource = record
    Tree: TSyntaxTree;
    Text: string;
    Line: Integer;
    class function Create(ATree: TSyntaxTree; const AText: string; ALine: Integer): TClassSource; static;
  end;

  TClassSection = record
    Visibility: TClassVisibility;
    /// <summary>Zeile des Schlüsselworts; -1 beim ersten Abschnitt ohne Schlüsselwort.</summary>
    HeadLine: Integer;
    /// <summary>Indizes in TClassLayout.Members.</summary>
    Members: TArray<Integer>;
  end;

  TClassLayout = class
  private
    FText: string;
    FTree: TSyntaxTree;
    FLines: TArray<string>;
  public
    Decl: TSyntaxNode;
    ClassNode: TSyntaxNode;
    Name: string;
    /// <summary>Typparameter samt spitzen Klammern ("&lt;T&gt;"); '' ohne.</summary>
    GenericParams: string;
    /// <summary>Einträge der Vorfahrenliste in Reihenfolge (Text ohne Leerraum am Rand).</summary>
    Ancestors: TArray<string>;
    /// <summary>Offsets der Klammern der Vorfahrenliste; -1 ohne Liste.</summary>
    HeritageOpen: Integer;
    HeritageClose: Integer;
    /// <summary>Offset hinter "class" bzw. "class abstract"/"class sealed": dort beginnt eine neue Liste.</summary>
    HeritageInsert: Integer;
    /// <summary>Erste Zeile samt Doku-Kommentar und Attributen, Kopfzeile, Zeile des end.</summary>
    FirstLine: Integer;
    HeaderLine: Integer;
    EndLine: Integer;
    /// <summary>Einrückung der Kopfzeile und der Mitglieder.</summary>
    Indent: string;
    MemberIndent: string;
    LineBreak: string;
    /// <summary>Die Klasse steht im interface-Teil.</summary>
    InInterface: Boolean;
    Members: TArray<TClassMember>;
    Sections: TArray<TClassSection>;
    /// <summary>Liest ADecl (TypeDecl mit ClassType); der Aufrufer gibt das Objekt frei. ATree und AText müssen
    /// so lange leben wie das Objekt.</summary>
    class function Read(ATree: TSyntaxTree; const AText: string; ADecl: TSyntaxNode): TClassLayout; static;
    /// <summary>Klassendeklaration, deren Kopfzeile ALine ist; mit AInside auch jede Zeile bis zum end. nil ohne.
    /// </summary>
    class function DeclAt(ATree: TSyntaxTree; ALine: Integer; AInside: Boolean): TSyntaxNode; static;
    /// <summary>Klassendeklaration mit dem Namen AName (ohne Typparameter); nil ohne.</summary>
    class function DeclNamed(ATree: TSyntaxTree; const AName: string): TSyntaxNode; static;
    /// <summary>Alle Klassendeklarationen der Datei (ohne Vorwärtsdeklarationen und Kurzformen ohne Rumpf).
    /// </summary>
    class function AllDecls(ATree: TSyntaxTree): TArray<TSyntaxNode>; static;
    /// <summary>Indizes der Mitglieder mit dem Namen AName.</summary>
    function Find(const AName: string): TArray<Integer>;
    /// <summary>Mitglied, dessen Deklaration ALine enthält (Doku-Kommentar eingeschlossen); -1 ohne.</summary>
    function MemberAtLine(ALine: Integer): Integer;
    /// <summary>Kleinste Zeile eines Rumpfs der Klasse (samt Doku-Kommentar); -1 ohne Rümpfe.</summary>
    function FirstBodyLine: Integer;
    /// <summary>Mitglieder, die AIndex in Deklaration (Property-Zugriff) und Rumpf benutzt, ohne AIndex selbst.
    /// </summary>
    function UsedBy(AIndex: Integer): TArray<Integer>;
    /// <summary>Mitglieder, die AIndex in Deklaration oder Rumpf benutzen, ohne AIndex selbst.</summary>
    function UsersOf(AIndex: Integer): TArray<Integer>;
    /// <summary>Text eines Knotens.</summary>
    function TextOf(ANode: TSyntaxNode): string;
    /// <summary>Deklaration von AIndex als eine Zeile ohne Einrückung und ohne Doku ("function Foo: Integer;
    /// virtual;"); bei einer Feldgruppe nur der eine Name ("FA: Integer;").</summary>
    function Declaration(AIndex: Integer): string;
    /// <summary>Zeilen des Doku-Kommentars von AIndex ohne Einrückung; leer ohne.</summary>
    function DocLines(AIndex: Integer): TArray<string>;
    /// <summary>Kopf ohne Direktiven ("function Foo(const A: Integer): string;"), Leerraum zusammengefasst.
    /// </summary>
    function Head(AIndex: Integer): string;
    /// <summary>Text der Zeilen AFirst..ALast samt Umbrüchen.</summary>
    function LinesText(AFirst, ALast: Integer): string;
    property Text: string read FText;
    property Tree: TSyntaxTree read FTree;
    property Lines: TArray<string> read FLines;
  end;


/// <summary>Bezeichner nach Delphi-Regeln (Buchstabe oder _, danach auch Ziffern, optional &amp; davor).
/// </summary>
function IsIdentifier(const AName: string): Boolean;
/// <summary>Index des ersten Tokens ab AOffset; Length(ATokens) dahinter.</summary>
function TokenIndexAt(const ATokens: TArray<TPascalToken>; AOffset: Integer): Integer;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.ClassLayout.Reader;

const
  cVirtualDirectives: array[0..3] of string = ('virtual', 'dynamic', 'override', 'abstract');

function IsIdentifier(const AName: string): Boolean;
var
  mName: string;
  mIndex: Integer;
begin
  mName := AName;
  if mName.StartsWith('&') then
  begin
    mName := mName.Substring(1);
  end;
  Result := (mName <> '') and (CharInSet(mName[1], ['A'..'Z', 'a'..'z', '_']) or (Ord(mName[1]) > 127) and
    mName[1].IsLetter);
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 2 to Length(mName) do
  begin
    if not (CharInSet(mName[mIndex], ['A'..'Z', 'a'..'z', '_', '0'..'9']) or (Ord(mName[mIndex]) > 127) and
      mName[mIndex].IsLetterOrDigit) then
    begin
      Exit(False);
    end;
  end;
end;

function TokenIndexAt(const ATokens: TArray<TPascalToken>; AOffset: Integer): Integer;
var
  mLow_, mHigh_, mMiddle: Integer;
begin
  mLow_ := 0;
  mHigh_ := Length(ATokens);
  while mLow_ < mHigh_ do
  begin
    mMiddle := (mLow_ + mHigh_) div 2;
    if ATokens[mMiddle].Offset < AOffset then
    begin
      mLow_ := mMiddle + 1;
    end
    else
    begin
      mHigh_ := mMiddle;
    end;
  end;
  Result := mLow_;
end;

{ TClassSource }

class function TClassSource.Create(ATree: TSyntaxTree; const AText: string; ALine: Integer): TClassSource;
begin
  Result.Tree := ATree;
  Result.Text := AText;
  Result.Line := ALine;
end;

{ TClassMember }

function TClassMember.IsMethod: Boolean;
begin
  Result := Kind in [TClassMemberKind.Method, TClassMemberKind.Constructor_, TClassMemberKind.Destructor_];
end;

function TClassMember.IsFunction: Boolean;
begin
  Result := (Kind = TClassMemberKind.Method) and (TypeName <> '');
end;

function TClassMember.HasDirective(const AName: string): Boolean;
begin
  Result := IndexText(AName, Directives) >= 0;
end;

function TClassMember.IsVirtual: Boolean;
var
  mName: string;
begin
  for mName in cVirtualDirectives do
  begin
    if HasDirective(mName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassMember.IsAbstract: Boolean;
begin
  Result := HasDirective('abstract');
end;

function TClassMember.IsFieldGroup: Boolean;
begin
  Result := Length(GroupNames) > 1;
end;

function TClassMember.BodyBlock: TSyntaxNode;
begin
  Result := nil;
  if Body <> nil then
  begin
    Result := Body.FindChild(TSyntaxKind.Block);
  end;
end;

{ TClassLayout }

class function TClassLayout.Read(ATree: TSyntaxTree; const AText: string; ADecl: TSyntaxNode): TClassLayout;
begin
  Result := TClassLayout.Create;
  try
    Result.FTree := ATree;
    Result.FText := AText;
    Result.FLines := TTextLines.SplitLines(AText, Result.LineBreak);
    Result.Decl := ADecl;
    Result.ClassNode := ADecl.FindChild(TSyntaxKind.ClassType);
    Result.Name := ADecl.Name;
    TClassLayoutReader.Run(Result);
  except
    Result.Free;
    raise;
  end;
end;

function IsClassDecl(ANode: TSyntaxNode): Boolean;
var
  mBody: TSyntaxNode;
begin
  Result := False;
  if ANode.Kind <> TSyntaxKind.TypeDecl then
  begin
    Exit;
  end;
  mBody := ANode.FindChild(TSyntaxKind.ClassType);
  Result := mBody <> nil;
end;

class function TClassLayout.DeclAt(ATree: TSyntaxTree; ALine: Integer; AInside: Boolean): TSyntaxNode;
var
  mDecl: TSyntaxNode;
begin
  // Die innerste Klasse gewinnt (verschachtelte Typen stehen hinter ihrer äußeren in AllDecls).
  Result := nil;
  for mDecl in AllDecls(ATree) do
  begin
    if (mDecl.StartPos.Line = ALine) or AInside and (ALine >= mDecl.StartPos.Line) and (ALine <= mDecl.EndPos.Line) then
    begin
      Result := mDecl;
    end;
  end;
end;

class function TClassLayout.DeclNamed(ATree: TSyntaxTree; const AName: string): TSyntaxNode;
var
  mDecl: TSyntaxNode;
begin
  for mDecl in AllDecls(ATree) do
  begin
    if SameText(mDecl.Name, AName) then
    begin
      Exit(mDecl);
    end;
  end;
  Result := nil;
end;

class function TClassLayout.AllDecls(ATree: TSyntaxTree): TArray<TSyntaxNode>;
var
  mFound: TArray<TSyntaxNode>;
begin
  mFound := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      // Rümpfe von Routinen enthalten keine Klassen, die ein Umbau anfasst.
      Result := ANode.Kind <> TSyntaxKind.RoutineDecl;
      if Result and IsClassDecl(ANode) then
      begin
        mFound := mFound + [ANode];
      end;
    end);
  Result := mFound;
end;

function TClassLayout.Find(const AName: string): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(Members) do
  begin
    if SameText(Members[mIndex].Name, AName) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

{ TClassLayout }

function TClassLayout.FirstBodyLine: Integer;
var
  mMember: TClassMember;
begin
  Result := -1;
  for mMember in Members do
  begin
    if (mMember.Body <> nil) and ((Result < 0) or (mMember.BodyFirstLine < Result)) then
    begin
      Result := mMember.BodyFirstLine;
    end;
  end;
end;

function TClassLayout.MemberAtLine(ALine: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Members) do
  begin
    if (ALine >= Members[mIndex].FirstLine) and (ALine <= Members[mIndex].LastLine) and
      (Members[mIndex].Kind <> TClassMemberKind.Other) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TClassLayout.UsersOf(AIndex: Integer): TArray<Integer>;
var
  mIndex, mUsed: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(Members) do
  begin
    if (mIndex = AIndex) or (Members[mIndex].Kind = TClassMemberKind.Other) then
    begin
      Continue;
    end;
    for mUsed in UsedBy(mIndex) do
    begin
      if SameText(Members[mUsed].Name, Members[AIndex].Name) then
      begin
        Result := Result + [mIndex];
        Break;
      end;
    end;
  end;
end;

/// <summary>Der Bezeichner AIndex kann ein Mitglied der eigenen Klasse meinen: ohne Punkt davor oder hinter
/// Self.</summary>
function IsOwnMemberRef(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mPrevious, mBefore: Integer;
begin
  mPrevious := PreviousCode(ATokens, AIndex);
  Result := (mPrevious < 0) or not ATokens[mPrevious].IsSymbol('.');
  if not Result then
  begin
    mBefore := PreviousCode(ATokens, mPrevious);
    Result := (mBefore >= 0) and SameText(ATokens[mBefore].Text, 'Self');
  end;
end;

/// <summary>Bezeichner im Offsetbereich, die als Mitglied der eigenen Klasse gemeint sein können: ohne Punkt
/// davor oder hinter Self.</summary>
function MemberNames(const ATokens: TArray<TPascalToken>; AFirst, ALast: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := TSyntaxTree.FirstTokenOf(ATokens, AFirst);
  while (mIndex <= High(ATokens)) and (ATokens[mIndex].Offset < ALast) do
  begin
    if (ATokens[mIndex].Offset >= AFirst) and (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and
      IsOwnMemberRef(ATokens, mIndex) then
    begin
      Result := Result + [ATokens[mIndex].Text];
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Namen, die AMember in Deklaration (nur Property-Zugriff) und Rumpf (ohne Kopf) benutzt.</summary>
function NamesUsedBy(const ATokens: TArray<TPascalToken>; const AMember: TClassMember): TArray<string>;
var
  mStart: Integer;
  mHeader: TSyntaxNode;
begin
  Result := nil;
  if AMember.Kind = TClassMemberKind.Property_ then
  begin
    Result := MemberNames(ATokens, AMember.Node.StartOffset, AMember.Node.EndOffset);
  end;
  if AMember.Body = nil then
  begin
    Exit;
  end;
  // Ohne den Kopf: dessen Name ist kein Aufruf.
  mStart := AMember.Body.StartOffset;
  mHeader := AMember.Body.FindChild(TSyntaxKind.RoutineHeader);
  if mHeader <> nil then
  begin
    mStart := mHeader.EndOffset;
  end;
  Result := Result + MemberNames(ATokens, mStart, AMember.Body.EndOffset);
end;

function TClassLayout.UsedBy(AIndex: Integer): TArray<Integer>;
var
  mNames: TArray<string>;
  mMember: TClassMember;
  mIndex: Integer;
begin
  mMember := Members[AIndex];
  mNames := NamesUsedBy(FTree.Tokens, mMember);
  Result := nil;
  for mIndex := 0 to High(Members) do
  begin
    // Der Name der Property selbst ist keine Verwendung.
    if (mIndex <> AIndex) and (Members[mIndex].Kind <> TClassMemberKind.Other) and
      (IndexText(Members[mIndex].Name, mNames) >= 0) and
      not ((mMember.Kind = TClassMemberKind.Property_) and SameText(Members[mIndex].Name, mMember.Name)) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

function TClassLayout.TextOf(ANode: TSyntaxNode): string;
begin
  Result := Copy(FText, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

function TClassLayout.Declaration(AIndex: Integer): string;
var
  mMember: TClassMember;
begin
  mMember := Members[AIndex];
  if mMember.IsFieldGroup or (mMember.Kind = TClassMemberKind.ClassVar) or (mMember.Node.Kind = TSyntaxKind.VarDecl)
  then
  begin
    Result := mMember.Name + ': ' + mMember.TypeName + ';';
    if mMember.Kind = TClassMemberKind.ClassVar then
    begin
      Result := 'class var ' + Result;
    end;
    Exit;
  end;
  Result := TTextLines.CollapseSpace(TextOf(mMember.Node));
  if mMember.IsClassMember and (mMember.Kind = TClassMemberKind.Property_) then
  begin
    Result := 'class ' + Result;
  end;
  if not Result.EndsWith(';') then
  begin
    Result := Result + ';';
  end;
end;

function TClassLayout.DocLines(AIndex: Integer): TArray<string>;
var
  mLine, mStop: Integer;
begin
  Result := nil;
  if Members[AIndex].DocLine < 0 then
  begin
    Exit;
  end;
  mStop := Members[AIndex].Node.StartPos.Line - 1;
  for mLine := Members[AIndex].DocLine to mStop do
  begin
    if StartsText('///', Trim(FLines[mLine])) then
    begin
      Result := Result + [Trim(FLines[mLine])];
    end;
  end;
end;

function TClassLayout.Head(AIndex: Integer): string;
var
  mMember: TClassMember;
  mNode, mChild: TSyntaxNode;
  mStop, mIndex: Integer;
begin
  mMember := Members[AIndex];
  mNode := mMember.Node;
  if mNode.Kind <> TSyntaxKind.RoutineHeader then
  begin
    Exit(Declaration(AIndex));
  end;
  mStop := mNode.EndOffset;
  for mIndex := 0 to mNode.ChildCount - 1 do
  begin
    mChild := mNode[mIndex];
    if mChild.Kind = TSyntaxKind.Directive then
    begin
      mStop := mChild.StartOffset;
      Break;
    end;
  end;
  Result := TTextLines.CollapseSpace(Copy(FText, mNode.StartOffset + 1, mStop - mNode.StartOffset));
  if not Result.EndsWith(';') then
  begin
    Result := Result + ';';
  end;
end;

function TClassLayout.LinesText(AFirst, ALast: Integer): string;
var
  mLine: Integer;
begin
  Result := '';
  for mLine := AFirst to ALast do
  begin
    Result := Result + FLines[mLine] + LineBreak;
  end;
end;

end.
