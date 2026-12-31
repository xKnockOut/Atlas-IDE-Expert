/// <summary>Liest eine Klassendeklaration samt Mitgliedern, Abschnitten und Rümpfen in TClassLayoutData.</summary>
/// <remarks>
/// Klassendeklaration lesen, Teil von Atlas.Common.Pascal.ClassLayout (TClassLayout.Read): Kopf (Name,
/// Typparameter, Vorfahrenliste, Zeilen, Einrückung), Mitglieder mit Art, Sichtbarkeit, Direktiven, Typ,
/// Parametern und Zeilen samt Doku-Kommentar und Attributen, Abschnitte und die Rümpfe in der implementation.</remarks>
unit Atlas.Common.Pascal.ClassLayout.Reader;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ClassLayout.Shared;

type
  /// <summary>Liest Kopf, Mitglieder und Rümpfe einer Klassendeklaration in ein TClassLayoutData.</summary>
  TClassLayoutReader = record
  private
    FLayout: TClassLayoutData;
    FTokens: TArray<TPascalToken>;
    /// <summary>Sichtbarkeit und Abschnitt, in dem das nächste Mitglied steht.</summary>
    FVisibility: TClassVisibility;
    FSection: TClassSection;
    /// <summary>Zeile des ersten Attributs vor dem nächsten Mitglied; -1 ohne.</summary>
    FPending: Integer;
    /// <summary>Quelltext von ANode.</summary>
    function NodeText(ANode: TSyntaxNode): string;
    /// <summary>Quelltext von ANode, Leerraum zu je einem Leerzeichen zusammengefasst.</summary>
    function CollapsedText(ANode: TSyntaxNode): string;
    /// <summary>Text eines Knotens ohne das erste und letzte Zeichen (Klammern), Leerraum zusammengefasst.</summary>
    function InnerText(ANode: TSyntaxNode): string;
    /// <summary>Erste Zeile des ///-Blocks direkt über Zeile ALine; -1 ohne.</summary>
    function DocStart(ALine: Integer): Integer;
    /// <summary>Erstes und letztes Token von AFirstOffset bis vor ALastOffset; False ohne Token dazwischen.</summary>
    function TokenRange(AFirstOffset, ALastOffset: Integer; out AFirst, ALast: Integer): Boolean;
    /// <summary>Steht direkt vor AOffset (ohne Kommentare) das Schlüsselwort class?</summary>
    function AfterClass(AOffset: Integer): Boolean;
    /// <summary>Erstes der Attribute, die als Geschwister direkt vor der Deklaration stehen; nil ohne.</summary>
    function FirstAttribute: TSyntaxNode;
    /// <summary>Liegt die Klassendeklaration im interface-Teil?</summary>
    function IsInInterface: Boolean;
    /// <summary>Liest die Vorfahrenliste als Texte nach Ancestors.</summary>
    procedure ReadAncestors;
    /// <summary>Klammern der Vorfahrenliste und Stelle hinter class [abstract|sealed].</summary>
    procedure ReadHeritage;
    /// <summary>Liest Kopf- und Endzeile, erste Zeile samt Attributen und Doku, Einrückung, Lage, generische Parameter
    /// und Vorfahren.</summary>
    procedure ReadHeader;
    /// <summary>Mitglied der Art AKind zu ANode mit Namen AName in der aktuellen Sichtbarkeit; Zeilen samt Attributen
    /// und Doku darüber, noch ohne Rumpf.</summary>
    function NewMember(AKind: TClassMemberKind; ANode: TSyntaxNode; const AName: string): TClassMember;
    /// <summary>Hängt AMember an die Mitglieder und an den aktuellen Abschnitt.</summary>
    procedure Add(const AMember: TClassMember);
    /// <summary>Schließt den bisherigen Abschnitt ab (wenn er Kopf oder Mitglieder hat) und beginnt einen neuen mit der
    /// Sichtbarkeit von AChild.</summary>
    procedure StartSection(AChild: TSyntaxNode);
    /// <summary>Je Name des Felds AChild ein Mitglied mit Typ und Gruppe.</summary>
    procedure ReadField(AChild: TSyntaxNode);
    /// <summary>Je Name von AInner ein Feld bzw. bei AIsClass eine Klassenvariable, mit Typ und Gruppe.</summary>
    procedure ReadVarDecl(AInner: TSyntaxNode; AIsClass: Boolean);
    /// <summary>class var bzw. var-Abschnitt in der Klasse: je Name ein Mitglied.</summary>
    procedure ReadVarSection(AChild: TSyntaxNode);
    /// <summary>Typen der Parameter in Reihenfolge, je Name einer Gruppe einer, in Großschreibung; '' ohne Typ.
    /// </summary>
    function ParameterTypes(AParameters: TSyntaxNode): TArray<string>;
    /// <summary>Ergebnistyp und Direktiven einer Routine.</summary>
    procedure ReadRoutineParts(var AMember: TClassMember; AChild: TSyntaxNode);
    /// <summary>Methode, Konstruktor oder Destruktor aus dem Kopf AChild mit Parametern, Ergebnis und Direktiven;
    /// Methodenzuordnungen (= MyBar) bleiben weg.</summary>
    procedure ReadRoutine(AChild: TSyntaxNode);
    /// <summary>Liest read, write, index, stored und default der Property zwischen den Token AFirst und ALast in
    /// AMember.</summary>
    procedure ReadSpecifiers(var AMember: TClassMember; AFirst, ALast: Integer);
    /// <summary>Property mit Typ, Parametern und Spezifizierern; ohne Typ eine Neudeklaration.</summary>
    procedure ReadProperty(AChild: TSyntaxNode);
    /// <summary>Ordnet ein Kind der Klasse ein: Abschnitt, Attribut (für das nächste Mitglied), Feld, var-Abschnitt,
    /// Methode, Property oder sonstiges Mitglied.</summary>
    procedure ReadChild(AChild: TSyntaxNode);
    /// <summary>Liest alle Mitglieder und Abschnitte der Klasse; vor dem ersten Sichtbarkeitswort gilt
    /// public.</summary>
    procedure ReadMembers;
    /// <summary>Routinen der Datei, deren Name APrefix.Methode lautet.</summary>
    function Routines(const APrefix: string): TArray<TSyntaxNode>;
    /// <summary>Braucht das Mitglied AIndex einen Rumpf (Methode oder Routinenkopf)?</summary>
    function NeedsBody(AIndex: Integer): Boolean;
    /// <summary>Gibt es eine weitere Methode gleichen Namens?</summary>
    function IsOverloaded(AIndex: Integer): Boolean;
    /// <summary>Parametertypen im Kopf eines Rumpfs.</summary>
    function BodyTypes(ARoutine: TSyntaxNode): TArray<string>;
    /// <summary>Merkt ARoutine als Rumpf von AIndex mit Zeilen samt Doku darüber.</summary>
    procedure SetBody(AIndex: Integer; ARoutine: TSyntaxNode);
    /// <summary>Rumpf des Mitglieds AIndex unter ARoutines; überladene Methoden über die Parametertypen.</summary>
    procedure FindBody(AIndex: Integer; const APrefix: string; const ARoutines: TArray<TSyntaxNode>);
    /// <summary>Sucht die Rümpfe aller Methoden im implementation-Teil (Präfix mit umschließendem Typ bei
    /// verschachtelten Klassen).</summary>
    procedure FindBodies;
  public
    /// <summary>Füllt ALayout aus dessen Baum und Text: Kopf, Mitglieder, Abschnitte und Rümpfe.</summary>
    class procedure Run(ALayout: TClassLayoutData); static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  Atlas.Common.Pascal.RoutineSignatures,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.ClassLayout.Edits;

{ TClassLayoutReader }

function TClassLayoutReader.NodeText(ANode: TSyntaxNode): string;
begin
  Result := FLayout.TextOf(ANode);
end;

function TClassLayoutReader.CollapsedText(ANode: TSyntaxNode): string;
begin
  Result := TTextLines.CollapseSpace(NodeText(ANode));
end;

function TClassLayoutReader.InnerText(ANode: TSyntaxNode): string;
var
  mText: string;
begin
  mText := NodeText(ANode);
  Result := TTextLines.CollapseSpace(Copy(mText, 2, Length(mText) - 2));
end;

function TClassLayoutReader.DocStart(ALine: Integer): Integer;
begin
  Result := -1;
  while (ALine > 0) and StartsText('///', Trim(FLayout.Lines[ALine - 1])) do
  begin
    Dec(ALine);
    Result := ALine;
  end;
end;

function TClassLayoutReader.TokenRange(AFirstOffset, ALastOffset: Integer; out AFirst, ALast: Integer): Boolean;
var
  mIndex: Integer;
begin
  AFirst := -1;
  ALast := -1;
  mIndex := TokenIndexAt(FTokens, AFirstOffset);
  while (mIndex <= High(FTokens)) and (FTokens[mIndex].Offset < ALastOffset) do
  begin
    if AFirst < 0 then
    begin
      AFirst := mIndex;
    end;
    ALast := mIndex;
    Inc(mIndex);
  end;
  Result := AFirst >= 0;
end;

function TClassLayoutReader.AfterClass(AOffset: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := TokenIndexAt(FTokens, AOffset) - 1;
  while (mIndex >= 0) and IsTrivia(FTokens[mIndex]) do
  begin
    Dec(mIndex);
  end;
  Result := (mIndex >= 0) and FTokens[mIndex].IsKeyword('class');
end;

function TClassLayoutReader.FirstAttribute: TSyntaxNode;
var
  mParent: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  mParent := FLayout.Decl.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  mIndex := 0;
  while (mIndex < mParent.ChildCount) and (mParent[mIndex] <> FLayout.Decl) do
  begin
    Inc(mIndex);
  end;
  if mIndex >= mParent.ChildCount then
  begin
    Exit;
  end;
  Dec(mIndex);
  while (mIndex >= 0) and (mParent[mIndex].Kind = TSyntaxKind.Attribute) do
  begin
    Result := mParent[mIndex];
    Dec(mIndex);
  end;
end;

function TClassLayoutReader.IsInInterface: Boolean;
var
  mNode: TSyntaxNode;
begin
  Result := False;
  mNode := FLayout.Decl.Parent;
  while (mNode <> nil) and not Result do
  begin
    Result := mNode.Kind = TSyntaxKind.InterfaceSection;
    mNode := mNode.Parent;
  end;
end;

procedure TClassLayoutReader.ReadAncestors;
var
  mIndex: Integer;
  mClass: TSyntaxNode;
begin
  mClass := FLayout.ClassNode;
  FLayout.Ancestors := nil;
  mIndex := 0;
  while (mIndex < mClass.ChildCount) and (mClass[mIndex].Kind = TSyntaxKind.TypeReference) do
  begin
    FLayout.Ancestors := FLayout.Ancestors + [CollapsedText(mClass[mIndex])];
    Inc(mIndex);
  end;
end;

procedure TClassLayoutReader.ReadHeritage;
var
  mFirst, mLast, mIndex, mClose: Integer;
  mClass: TSyntaxNode;
begin
  mClass := FLayout.ClassNode;
  FLayout.HeritageOpen := -1;
  FLayout.HeritageClose := -1;
  FLayout.HeritageInsert := mClass.StartOffset + Length('class');
  if not TokenRange(mClass.StartOffset, mClass.EndOffset, mFirst, mLast) then
  begin
    Exit;
  end;
  mIndex := NextCode(FTokens, mFirst + 1, mLast + 1);
  if (mIndex <= mLast) and (FTokens[mIndex].Kind = TPascalTokenKind.Identifier) and
    MatchText(FTokens[mIndex].Text, ['abstract', 'sealed']) then
  begin
    FLayout.HeritageInsert := FTokens[mIndex].Offset + Length(FTokens[mIndex].Text);
    mIndex := NextCode(FTokens, mIndex + 1, mLast + 1);
  end;
  if (mIndex <= mLast) and FTokens[mIndex].IsSymbol('(') then
  begin
    FLayout.HeritageOpen := FTokens[mIndex].Offset;
    mClose := MatchingParen(FTokens, mIndex, mLast + 1);
    if mClose >= 0 then
    begin
      FLayout.HeritageClose := FTokens[mClose].Offset;
    end;
  end;
end;

procedure TClassLayoutReader.ReadHeader;
var
  mAttribute, mParams: TSyntaxNode;
  mDoc: Integer;
begin
  FLayout.HeaderLine := FLayout.Decl.StartPos.Line;
  FLayout.FirstLine := FLayout.HeaderLine;
  mAttribute := FirstAttribute;
  if mAttribute <> nil then
  begin
    FLayout.FirstLine := mAttribute.StartPos.Line;
  end;
  mDoc := DocStart(FLayout.FirstLine);
  if mDoc >= 0 then
  begin
    FLayout.FirstLine := mDoc;
  end;
  FLayout.Indent := TTextLines.IndentOf(FLayout.Lines[FLayout.HeaderLine]);
  FLayout.MemberIndent := FLayout.Indent + '  ';
  FLayout.EndLine := FLayout.ClassNode.EndPos.Line;
  FLayout.InInterface := IsInInterface;
  mParams := FLayout.Decl.FindChild(TSyntaxKind.GenericParams);
  if mParams <> nil then
  begin
    FLayout.GenericParams := CollapsedText(mParams);
  end;
  ReadAncestors;
  ReadHeritage;
end;

function TClassLayoutReader.NewMember(AKind: TClassMemberKind; ANode: TSyntaxNode; const AName: string): TClassMember;
begin
  Result := Default(TClassMember);
  Result.Kind := AKind;
  Result.Node := ANode;
  Result.Name := AName;
  Result.GroupNames := [AName];
  Result.Visibility := FVisibility;
  Result.FirstLine := ANode.StartPos.Line;
  if FPending >= 0 then
  begin
    Result.FirstLine := FPending;
  end;
  Result.DocLine := DocStart(Result.FirstLine);
  if Result.DocLine >= 0 then
  begin
    Result.FirstLine := Result.DocLine;
  end;
  Result.LastLine := ANode.EndPos.Line;
  Result.BodyFirstLine := -1;
  Result.BodyLastLine := -1;
end;

const
  cPropertySpecifiers: array[0..7] of string = ('read', 'write', 'index', 'stored', 'default', 'nodefault',
    'implements', 'dispid');

/// <summary>AToken ist ein Spezifizierer einer Property (read, write, …).</summary>
function IsSpecifier(const AToken: TPascalToken): Boolean;
begin
  Result := (AToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and
    MatchText(AToken.Text, cPropertySpecifiers);
end;

/// <summary>Text der Token ab AIndex bis vor den nächsten Spezifizierer bzw. das Semikolon, ohne Kommentare.
/// </summary>
function SpecifierValue(const ATokens: TArray<TPascalToken>; AIndex, ALast: Integer): string;
begin
  Result := '';
  while (AIndex <= ALast) and not ATokens[AIndex].IsSymbol(';') and not IsSpecifier(ATokens[AIndex]) do
  begin
    if not IsTrivia(ATokens[AIndex]) then
    begin
      Result := Result + ATokens[AIndex].Text;
    end;
    Inc(AIndex);
  end;
end;

/// <summary>Wert hinter dem Spezifizierer AKeyword einer Property zwischen den Token AFirst und ALast (bis zum
/// nächsten Spezifizierer bzw. Semikolon); '' ohne.</summary>
function SpecifierAfter(const ATokens: TArray<TPascalToken>; AFirst, ALast: Integer; const AKeyword: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := AFirst;
  while (mIndex <= ALast) and not ATokens[mIndex].IsSymbol(';') do
  begin
    if not IsTrivia(ATokens[mIndex]) and (ATokens[mIndex].Kind in [TPascalTokenKind.Identifier,
      TPascalTokenKind.Keyword]) and SameText(ATokens[mIndex].Text, AKeyword) then
    begin
      Exit(SpecifierValue(ATokens, mIndex + 1, ALast));
    end;
    Inc(mIndex);
  end;
end;

/// <summary>"; default;" hinter dem Semikolon der Deklaration zwischen den Token AFirst und ALast.</summary>
function IsDefaultArray(const ATokens: TArray<TPascalToken>; AFirst, ALast: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  mIndex := AFirst;
  while (mIndex < ALast) and not ATokens[mIndex].IsSymbol(';') do
  begin
    Inc(mIndex);
  end;
  if mIndex < ALast then
  begin
    Inc(mIndex);
    while (mIndex <= ALast) and IsTrivia(ATokens[mIndex]) do
    begin
      Inc(mIndex);
    end;
    Result := (mIndex <= ALast) and SameText(ATokens[mIndex].Text, 'default');
  end;
end;

/// <summary>Namen einer Gruppe ("FA, FB") einzeln, ohne Leerraum am Rand.</summary>
function SplitNames(const AText: string): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in AText.Split([',']) do
  begin
    Result := Result + [Trim(mName)];
  end;
end;

/// <summary>Art einer Routine nach ihrem Schlüsselwort (ohne "class" davor).</summary>
function RoutineKind(const AHead: string): TClassMemberKind;
begin
  Result := TClassMemberKind.Method;
  if StartsText('constructor', AHead) then
  begin
    Result := TClassMemberKind.Constructor_;
  end
  else if StartsText('destructor', AHead) then
  begin
    Result := TClassMemberKind.Destructor_;
  end
  else if StartsText('operator', AHead) then
  begin
    Result := TClassMemberKind.Other;
  end;
end;

function SameTypes(const A, B: TArray<string>): Boolean;
var
  mPosition: Integer;
begin
  Result := Length(A) = Length(B);
  mPosition := 0;
  while Result and (mPosition <= High(A)) do
  begin
    Result := SameText(A[mPosition], B[mPosition]);
    Inc(mPosition);
  end;
end;

procedure TClassLayoutReader.Add(const AMember: TClassMember);
begin
  FLayout.Members := FLayout.Members + [AMember];
  FSection.Members := FSection.Members + [High(FLayout.Members)];
end;

procedure TClassLayoutReader.StartSection(AChild: TSyntaxNode);
begin
  if (FSection.HeadLine >= 0) or (FSection.Members <> nil) then
  begin
    FLayout.Sections := FLayout.Sections + [FSection];
  end;
  FVisibility := TClassEdits.VisibilityOf(AChild.Name);
  FSection := Default(TClassSection);
  FSection.Visibility := FVisibility;
  FSection.HeadLine := AChild.StartPos.Line;
end;

procedure TClassLayoutReader.ReadField(AChild: TSyntaxNode);
var
  mNames: TArray<string>;
  mName, mTypeText: string;
  mTypeRef: TSyntaxNode;
  mMember: TClassMember;
begin
  mNames := SplitNames(AChild.Name);
  mTypeText := '';
  mTypeRef := AChild.FindChild(TSyntaxKind.TypeReference);
  if mTypeRef <> nil then
  begin
    mTypeText := CollapsedText(mTypeRef);
  end
  else if AChild.ChildCount > 0 then
  begin
    mTypeText := CollapsedText(AChild[0]);
  end;
  for mName in mNames do
  begin
    mMember := NewMember(TClassMemberKind.Field, AChild, mName);
    mMember.GroupNames := mNames;
    mMember.TypeName := mTypeText;
    Add(mMember);
  end;
end;

procedure TClassLayoutReader.ReadVarDecl(AInner: TSyntaxNode; AIsClass: Boolean);
var
  mNames: TArray<string>;
  mName: string;
  mTypeRef: TSyntaxNode;
  mKind: TClassMemberKind;
  mMember: TClassMember;
begin
  mNames := SplitNames(AInner.Name);
  mTypeRef := AInner.FindChild(TSyntaxKind.TypeReference);
  mKind := TClassMemberKind.Field;
  if AIsClass then
  begin
    mKind := TClassMemberKind.ClassVar;
  end;
  for mName in mNames do
  begin
    mMember := NewMember(mKind, AInner, mName);
    mMember.GroupNames := mNames;
    mMember.IsClassMember := AIsClass;
    if mTypeRef <> nil then
    begin
      mMember.TypeName := CollapsedText(mTypeRef);
    end;
    Add(mMember);
  end;
end;

procedure TClassLayoutReader.ReadVarSection(AChild: TSyntaxNode);
var
  mIndex: Integer;
  mIsClass: Boolean;
begin
  mIsClass := AfterClass(AChild.StartOffset);
  for mIndex := 0 to AChild.ChildCount - 1 do
  begin
    if AChild[mIndex].Kind = TSyntaxKind.VarDecl then
    begin
      ReadVarDecl(AChild[mIndex], mIsClass);
    end;
  end;
end;

function TClassLayoutReader.ParameterTypes(AParameters: TSyntaxNode): TArray<string>;
var
  mIndex, mCount: Integer;
  mParameter, mTypeRef: TSyntaxNode;
  mTypeText: string;
begin
  Result := nil;
  for mIndex := 0 to AParameters.ChildCount - 1 do
  begin
    mParameter := AParameters[mIndex];
    mTypeRef := mParameter.FindChild(TSyntaxKind.TypeReference);
    if mTypeRef = nil then
    begin
      mTypeRef := mParameter.FindChild(TSyntaxKind.ArrayType);
    end;
    mTypeText := '';
    if mTypeRef <> nil then
    begin
      // Ohne Leerraum: „<string,Integer>“ und „<string, Integer>“ sind derselbe Typ.
      mTypeText := UpperCase(TRoutineSignatures.TypeKey(NodeText(mTypeRef)));
    end;
    for mCount := 1 to Length(mParameter.Name.Split([','])) do
    begin
      Result := Result + [mTypeText];
    end;
  end;
end;

procedure TClassLayoutReader.ReadRoutineParts(var AMember: TClassMember; AChild: TSyntaxNode);
var
  mIndex: Integer;
  mInner: TSyntaxNode;
begin
  for mIndex := 0 to AChild.ChildCount - 1 do
  begin
    mInner := AChild[mIndex];
    if mInner.Kind = TSyntaxKind.TypeReference then
    begin
      AMember.TypeName := CollapsedText(mInner);
    end
    else if mInner.Kind = TSyntaxKind.Directive then
    begin
      AMember.Directives := AMember.Directives + [mInner.Name];
    end;
  end;
end;

procedure TClassLayoutReader.ReadRoutine(AChild: TSyntaxNode);
var
  mHead: string;
  mMember: TClassMember;
  mParameters: TSyntaxNode;
begin
  if AChild.IsMethodResolution then
  begin
    Exit;
  end;
  mHead := TrimLeft(Copy(FLayout.Text, AChild.StartOffset + 1, 40));
  mMember := NewMember(TClassMemberKind.Method, AChild, AChild.Name);
  mMember.IsClassMember := StartsText('class', mHead) and (Length(mHead) > 5) and not mHead[6].IsLetterOrDigit;
  if mMember.IsClassMember then
  begin
    mHead := TrimLeft(Copy(mHead, 6, MaxInt));
  end;
  mMember.Kind := RoutineKind(mHead);
  mMember.IsGeneric := AChild.FindChild(TSyntaxKind.GenericParams) <> nil;
  ReadRoutineParts(mMember, AChild);
  mParameters := AChild.FindChild(TSyntaxKind.Parameters);
  if mParameters <> nil then
  begin
    mMember.Parameters := InnerText(mParameters);
    mMember.ParameterTypes := ParameterTypes(mParameters);
  end;
  Add(mMember);
end;

procedure TClassLayoutReader.ReadSpecifiers(var AMember: TClassMember; AFirst, ALast: Integer);
begin
  AMember.ReadAccessor := SpecifierAfter(FTokens, AFirst, ALast, 'read');
  AMember.WriteAccessor := SpecifierAfter(FTokens, AFirst, ALast, 'write');
  AMember.IndexSpecifier := SpecifierAfter(FTokens, AFirst, ALast, 'index');
  AMember.StoredSpecifier := SpecifierAfter(FTokens, AFirst, ALast, 'stored');
  AMember.IsDefaultArray := IsDefaultArray(FTokens, AFirst, ALast);
end;

procedure TClassLayoutReader.ReadProperty(AChild: TSyntaxNode);
var
  mMember: TClassMember;
  mTypeRef, mParameters: TSyntaxNode;
  mStart, mFirst, mLast: Integer;
begin
  mMember := NewMember(TClassMemberKind.Property_, AChild, AChild.Name);
  mMember.IsClassMember := AfterClass(AChild.StartOffset);
  mTypeRef := AChild.FindChild(TSyntaxKind.TypeReference);
  mMember.IsRedeclaration := mTypeRef = nil;
  mStart := AChild.StartOffset;
  if mTypeRef <> nil then
  begin
    mMember.TypeName := CollapsedText(mTypeRef);
    // Spezifizierer erst hinter dem Typ suchen, damit Parameternamen wie "Index" nicht stören.
    mStart := mTypeRef.EndOffset;
  end;
  mParameters := AChild.FindChild(TSyntaxKind.Parameters);
  if mParameters <> nil then
  begin
    mMember.Parameters := InnerText(mParameters);
  end;
  if TokenRange(mStart, AChild.EndOffset, mFirst, mLast) then
  begin
    ReadSpecifiers(mMember, mFirst, mLast);
  end;
  Add(mMember);
end;

procedure TClassLayoutReader.ReadChild(AChild: TSyntaxNode);
begin
  if AChild.Kind = TSyntaxKind.TypeReference then
  begin
    Exit;
  end;
  case AChild.Kind of
    TSyntaxKind.Visibility:
      StartSection(AChild);
    TSyntaxKind.Attribute:
      if FPending < 0 then
      begin
        FPending := AChild.StartPos.Line;
      end;
    TSyntaxKind.Field:
      ReadField(AChild);
    TSyntaxKind.VarSection:
      ReadVarSection(AChild);
    TSyntaxKind.RoutineHeader:
      ReadRoutine(AChild);
    TSyntaxKind.PropertyDecl:
      ReadProperty(AChild);
  else
    // Konstanten, verschachtelte Typen, variante Teile: zählen als Zeilen, sind aber keine Umbauziele.
    Add(NewMember(TClassMemberKind.Other, AChild, AChild.Name));
  end;
  if AChild.Kind <> TSyntaxKind.Attribute then
  begin
    FPending := -1;
  end;
end;

procedure TClassLayoutReader.ReadMembers;
var
  mIndex: Integer;
begin
  FLayout.Members := nil;
  FLayout.Sections := nil;
  FVisibility := TClassVisibility.Public_;
  FSection := Default(TClassSection);
  FSection.Visibility := FVisibility;
  FSection.HeadLine := -1;
  FPending := -1;
  for mIndex := 0 to FLayout.ClassNode.ChildCount - 1 do
  begin
    ReadChild(FLayout.ClassNode[mIndex]);
  end;
  FLayout.Sections := FLayout.Sections + [FSection];
end;

function TClassLayoutReader.Routines(const APrefix: string): TArray<TSyntaxNode>;
var
  mFound: TArray<TSyntaxNode>;
begin
  mFound := nil;
  FLayout.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := ANode.Kind <> TSyntaxKind.RoutineDecl;
      if not Result and StartsText(APrefix + '.', ANode.Name) and
        (Pos('.', Copy(ANode.Name, Length(APrefix) + 2, MaxInt)) = 0) then
      begin
        mFound := mFound + [ANode];
      end;
    end);
  Result := mFound;
end;

function TClassLayoutReader.NeedsBody(AIndex: Integer): Boolean;
var
  mMember: TClassMember;
begin
  mMember := FLayout.Members[AIndex];
  Result := mMember.IsMethod or (mMember.Kind = TClassMemberKind.Other) and
    (mMember.Node.Kind = TSyntaxKind.RoutineHeader);
end;

function TClassLayoutReader.IsOverloaded(AIndex: Integer): Boolean;
var
  mOther: Integer;
begin
  Result := False;
  mOther := 0;
  while not Result and (mOther <= High(FLayout.Members)) do
  begin
    Result := (mOther <> AIndex) and FLayout.Members[mOther].IsMethod and
      SameText(FLayout.Members[mOther].Name, FLayout.Members[AIndex].Name);
    Inc(mOther);
  end;
end;

function TClassLayoutReader.BodyTypes(ARoutine: TSyntaxNode): TArray<string>;
var
  mHeader, mParameters: TSyntaxNode;
begin
  Result := nil;
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  if mHeader = nil then
  begin
    Exit;
  end;
  mParameters := mHeader.FindChild(TSyntaxKind.Parameters);
  if mParameters <> nil then
  begin
    Result := ParameterTypes(mParameters);
  end;
end;

procedure TClassLayoutReader.SetBody(AIndex: Integer; ARoutine: TSyntaxNode);
var
  mDoc: Integer;
begin
  FLayout.Members[AIndex].Body := ARoutine;
  FLayout.Members[AIndex].BodyFirstLine := ARoutine.StartPos.Line;
  mDoc := DocStart(ARoutine.StartPos.Line);
  if mDoc >= 0 then
  begin
    FLayout.Members[AIndex].BodyFirstLine := mDoc;
  end;
  FLayout.Members[AIndex].BodyLastLine := ARoutine.EndPos.Line;
end;

procedure TClassLayoutReader.FindBody(AIndex: Integer; const APrefix: string; const ARoutines: TArray<TSyntaxNode>);
var
  mOverloaded: Boolean;
  mRoutine: TSyntaxNode;
begin
  mOverloaded := IsOverloaded(AIndex);
  for mRoutine in ARoutines do
  begin
    if SameText(mRoutine.Name, APrefix + '.' + FLayout.Members[AIndex].Name) and
      (not mOverloaded or SameTypes(BodyTypes(mRoutine), FLayout.Members[AIndex].ParameterTypes)) then
    begin
      SetBody(AIndex, mRoutine);
      Exit;
    end;
  end;
end;

procedure TClassLayoutReader.FindBodies;
var
  mPrefix: string;
  mRoutines: TArray<TSyntaxNode>;
  mIndex: Integer;
begin
  mPrefix := FLayout.Decl.EnclosingTypeName;
  if mPrefix = '' then
  begin
    mPrefix := FLayout.Name;
  end;
  mRoutines := Routines(mPrefix);
  for mIndex := 0 to High(FLayout.Members) do
  begin
    if NeedsBody(mIndex) then
    begin
      FindBody(mIndex, mPrefix, mRoutines);
    end;
  end;
end;

class procedure TClassLayoutReader.Run(ALayout: TClassLayoutData);
var
  mReader: TClassLayoutReader;
begin
  mReader := Default(TClassLayoutReader);
  mReader.FLayout := ALayout;
  mReader.FTokens := ALayout.Tree.Tokens;
  mReader.ReadHeader;
  mReader.ReadMembers;
  mReader.FindBodies;
end;

end.
