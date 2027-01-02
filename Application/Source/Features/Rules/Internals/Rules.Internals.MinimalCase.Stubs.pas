/// <summary>Ersetzt eingebundene Units des Projekts durch Stummel ihrer benutzten Deklarationen (#2604), damit der
/// Minimalfall eine Unit bleibt.</summary>
/// <remarks>
/// Stummel (#2604, Stufe Stubs): Der Minimalfall soll eine einzelne Unit sein. Bindet sie Units des Projekts ein,
/// kommen deren Deklarationen, die der Text benutzt, in den interface-Abschnitt (Typen, Konstanten, Variablen,
/// Köpfe freier Routinen), samt leeren Rümpfen für die Methoden der Klassen und Records und die Routinen im
/// implementation-Abschnitt; die uses-Einträge dieser Units entfallen. Was die Stummel selbst benutzen, kommt in
/// weiteren Runden dazu (bis cMaxRounds), die Bibliotheks-Units ihrer uses-Klauseln treten in das uses des Falls.
/// Gelesen wird über den Symbolindex des Arbeitsbereichs; das Verkleinern entfernt später, was nicht gebraucht
/// wird.</remarks>
unit Rules.Internals.MinimalCase.Stubs;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract;

type
  TMinimalCaseStubs = class
  public
    /// <summary>AText mit Stummeln für die Projekt-Units seiner uses-Klauseln; AText selbst, wenn es keine gibt
    /// oder sich nichts ersetzen lässt. AReadText liest den Text einer Datei.</summary>
    class function Substitute(const AText: string; const AIndex: ISymbolIndex;
      const AReadText: TDocumentReadText): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.InterfaceStubs,
  Atlas.Common.Documents.TextDocument,
  System.StrUtils;

const
  cMaxRounds = 4;
  cMaxStubs = 60;
  cLineBreak = #13#10;
  /// <summary>An derselben Stelle steht uses vor den Stummeln.</summary>
  cUsesOrder = 0;
  cStubOrder = 1;

type
  TStubEdit = record
    StartOffset: Integer;
    EndOffset: Integer;
    Text: string;
    /// <summary>Reihenfolge an derselben Stelle: kleinere zuerst.</summary>
    Order: Integer;
  end;

  /// <summary>Was eine Runde an Stummeln brachte.</summary>
  TStubRound = record
    Types: TArray<string>;
    Consts: TArray<string>;
    Vars: TArray<string>;
    Routines: TArray<string>;
    Bodies: TArray<string>;
  end;

  TStubBuilder = class
  private
    FText: string;
    FIndex: ISymbolIndex;
    FRead: TDocumentReadText;
    FTree: TSyntaxTree;
    /// <summary>Bezeichner im Fall und in den Stummeln (klein).</summary>
    FUsed: TDictionary<string, Boolean>;
    /// <summary>Namen, die der Fall oder ein Stummel schon deklariert (klein).</summary>
    FDeclared: TDictionary<string, Boolean>;
    FVisited: TDictionary<string, Boolean>;
    FProjectUnits: TList<string>;
    FLibraryUnits: TList<string>;
    FRounds: TList<TStubRound>;
    FCount: Integer;
    function IsProjectUnit(const AUnitName: string; out AUnit: TUnitIndex): Boolean;
    procedure UseWords(const AText: string);
    procedure DeclareFromTree;
    function Slice(const AUnitText: string; const ARange: TTextRange): string;
    function Wanted(const ASymbol: TIndexSymbol): Boolean;
    function WantedEnumOwner(const ASymbol: TIndexSymbol): string;
    function Declaration(const AUnitText: string; const ASymbol: TIndexSymbol): string;
    procedure Bodies(const AUnit: TUnitIndex; const AUnitText: string; const ASymbol: TIndexSymbol;
      var ARound: TStubRound);
    procedure Take(const AUnit: TUnitIndex; const AUnitText: string; const ASymbol: TIndexSymbol;
      var ARound: TStubRound);
    function Visit(const AUnitName: string; var ARound: TStubRound; ANext: TList<string>): Boolean;
    function RunRound(const AUnits: TArray<string>; out ANext: TArray<string>): Boolean;
    function Section(const AKeyword: string; const AParts: TArray<string>): string;
    function Interfaced: string;
    function Implemented: string;
    function KeptUnits(AUses: TSyntaxNode; AInterface: Boolean): TArray<string>;
    function UsesEdit(ANode, AUses: TSyntaxNode; const AKept: TArray<string>): TStubEdit;
    function UsesEdits(AEdits: TList<TStubEdit>): Boolean;
    function UsedUnits: TArray<string>;
    procedure RunRounds;
    function Rebuilt(AEdits: TList<TStubEdit>): string;
    procedure KeywordEdit(const AKeyword, AInsert: string; AEdits: TList<TStubEdit>);
  public
    constructor Create(const AText: string; const AIndex: ISymbolIndex; const AReadText: TDocumentReadText);
    destructor Destroy; override;
    function Run: string;
  end;

{ TStubBuilder }

constructor TStubBuilder.Create(const AText: string; const AIndex: ISymbolIndex;
  const AReadText: TDocumentReadText);
begin
  inherited Create;
  FText := AText;
  FIndex := AIndex;
  FRead := AReadText;
  FUsed := TDictionary<string, Boolean>.Create;
  FDeclared := TDictionary<string, Boolean>.Create;
  FVisited := TDictionary<string, Boolean>.Create;
  FProjectUnits := TList<string>.Create;
  FLibraryUnits := TList<string>.Create;
  FRounds := TList<TStubRound>.Create;
end;

destructor TStubBuilder.Destroy;
begin
  FRounds.Free;
  FLibraryUnits.Free;
  FProjectUnits.Free;
  FVisited.Free;
  FDeclared.Free;
  FUsed.Free;
  FTree.Free;
  inherited Destroy;
end;

function TStubBuilder.IsProjectUnit(const AUnitName: string; out AUnit: TUnitIndex): Boolean;
begin
  Result := FIndex.FindUnit(AUnitName, AUnit) and not AUnit.Library_ and (AUnit.FileName <> '');
end;

procedure TStubBuilder.UseWords(const AText: string);
var
  mToken: TPascalToken;
begin
  for mToken in TPascalLexer.Tokenize(AText) do
  begin
    if mToken.Kind = TPascalTokenKind.Identifier then
    begin
      FUsed.AddOrSetValue(LowerCase(mToken.Text), True);
    end;
  end;
end;

/// <summary>Namen, die der Fall selbst deklariert (oberste Ebene): Stummel dafür entfallen.</summary>
procedure TStubBuilder.DeclareFromTree;
var
  mNode: TSyntaxNode;
begin
  FTree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if ANode.Kind in [TSyntaxKind.TypeDecl, TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl, TSyntaxKind.RoutineDecl] then
      begin
        FDeclared.AddOrSetValue(LowerCase(ANode.Name), True);
      end;
      Result := True;
    end);
  mNode := FTree.Root;
  if mNode <> nil then
  begin
    FDeclared.AddOrSetValue(LowerCase(mNode.Name), True);
  end;
end;

/// <summary>Text von ARange in AUnitText ohne abschließendes Semikolon und Leerraum.</summary>
function TStubBuilder.Slice(const AUnitText: string; const ARange: TTextRange): string;
var
  mDocument: ITextDocument;
  mStart, mEnd: Integer;
begin
  mDocument := TTextDocument.Create('', 'pascal', 0, AUnitText);
  mStart := mDocument.OffsetAt(ARange.StartPos);
  mEnd := mDocument.OffsetAt(ARange.EndPos);
  Result := Trim(Copy(AUnitText, mStart + 1, mEnd - mStart));
  while (Result <> '') and (Result[Length(Result)] = ';') do
  begin
    Result := Trim(Copy(Result, 1, Length(Result) - 1));
  end;
end;

function TStubBuilder.Wanted(const ASymbol: TIndexSymbol): Boolean;
begin
  Result := ASymbol.InInterface and (ASymbol.Container = '') and not ASymbol.Unavailable and
    (ASymbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType, TIndexSymbolKind.EnumType,
    TIndexSymbolKind.TypeAlias, TIndexSymbolKind.Constant, TIndexSymbolKind.Variable, TIndexSymbolKind.Routine]) and
    FUsed.ContainsKey(LowerCase(ASymbol.Name)) and not FDeclared.ContainsKey(LowerCase(ASymbol.Name));
end;

/// <summary>Name der Aufzählung, wenn ASymbol ein benutzter Wert von ihr ist und sie noch fehlt; sonst ''.</summary>
function TStubBuilder.WantedEnumOwner(const ASymbol: TIndexSymbol): string;
begin
  Result := '';
  if (ASymbol.Kind = TIndexSymbolKind.EnumMember) and ASymbol.InInterface and
    FUsed.ContainsKey(LowerCase(ASymbol.Name)) and (ASymbol.Container <> '') and
    not FDeclared.ContainsKey(LowerCase(ASymbol.Container)) then
  begin
    Result := ASymbol.Container;
  end;
end;

function TStubBuilder.Declaration(const AUnitText: string; const ASymbol: TIndexSymbol): string;
begin
  Result := Slice(AUnitText, ASymbol.Range);
end;

/// <summary>Leere Rümpfe der Methoden eines Typs und einer freien Routine.</summary>
procedure TStubBuilder.Bodies(const AUnit: TUnitIndex; const AUnitText: string; const ASymbol: TIndexSymbol;
  var ARound: TStubRound);
var
  mMember: TIndexSymbol;
  mStub: TInterfaceStub;
  mDeclaration: string;
begin
  if ASymbol.Kind = TIndexSymbolKind.Routine then
  begin
    mDeclaration := Declaration(AUnitText, ASymbol);
    if TInterfaceStubs.Make('', '', mDeclaration + ';', cLineBreak, mStub) then
    begin
      ARound.Bodies := ARound.Bodies + [StringReplace(mStub.Body, ' .', ' ', [])];
    end;
    Exit;
  end;
  if not (ASymbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.RecordType, TIndexSymbolKind.ObjectType]) then
  begin
    Exit;
  end;
  for mMember in AUnit.Symbols do
  begin
    if SameText(mMember.Container, ASymbol.Name) and mMember.InInterface and (mMember.Kind in
      [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_]) then
    begin
      mDeclaration := Declaration(AUnitText, mMember);
      if (Pos('abstract', LowerCase(mDeclaration)) = 0) and (Pos('external', LowerCase(mDeclaration)) = 0) and
        TInterfaceStubs.Make('', ASymbol.Name, mDeclaration + ';', cLineBreak, mStub) then
      begin
        ARound.Bodies := ARound.Bodies + [mStub.Body];
      end;
    end;
  end;
end;

procedure TStubBuilder.Take(const AUnit: TUnitIndex; const AUnitText: string; const ASymbol: TIndexSymbol;
  var ARound: TStubRound);
var
  mText: string;
begin
  mText := Declaration(AUnitText, ASymbol);
  if mText = '' then
  begin
    Exit;
  end;
  FDeclared.AddOrSetValue(LowerCase(ASymbol.Name), True);
  UseWords(mText);
  Inc(FCount);
  case ASymbol.Kind of
    TIndexSymbolKind.Constant:
      ARound.Consts := ARound.Consts + [mText];
    TIndexSymbolKind.Variable:
      ARound.Vars := ARound.Vars + [mText];
    TIndexSymbolKind.Routine:
      ARound.Routines := ARound.Routines + [mText];
  else
    ARound.Types := ARound.Types + [mText];
  end;
  Bodies(AUnit, AUnitText, ASymbol, ARound);
end;

/// <summary>Stummel aus der Unit AUnitName; ANext erhält ihre uses-Einträge für die nächste Runde. False, wenn
/// nichts zu holen war.</summary>
function TStubBuilder.Visit(const AUnitName: string; var ARound: TStubRound; ANext: TList<string>): Boolean;
var
  mUnit: TUnitIndex;
  mUnitText, mOwner, mName: string;
  mSymbol, mOwnerSymbol: TIndexSymbol;
begin
  Result := False;
  if not IsProjectUnit(AUnitName, mUnit) or not FRead(mUnit.FileName, mUnitText) then
  begin
    Exit;
  end;
  for mSymbol in mUnit.Symbols do
  begin
    mOwner := WantedEnumOwner(mSymbol);
    if mOwner <> '' then
    begin
      for mOwnerSymbol in mUnit.Symbols do
      begin
        if SameText(mOwnerSymbol.Name, mOwner) and (mOwnerSymbol.Container = '') then
        begin
          Take(mUnit, mUnitText, mOwnerSymbol, ARound);
          Result := True;
          Break;
        end;
      end;
    end
    else if (FCount < cMaxStubs) and Wanted(mSymbol) then
    begin
      Take(mUnit, mUnitText, mSymbol, ARound);
      Result := True;
    end;
  end;
  for mName in mUnit.InterfaceUses do
  begin
    ANext.Add(mName);
  end;
end;

function TStubBuilder.RunRound(const AUnits: TArray<string>; out ANext: TArray<string>): Boolean;
var
  mRound: TStubRound;
  mNext: TList<string>;
  mName: string;
  mUnit: TUnitIndex;
begin
  mRound := Default(TStubRound);
  mNext := TList<string>.Create;
  try
    for mName in AUnits do
    begin
      if not IsProjectUnit(mName, mUnit) then
      begin
        // Auch eine Unit, die der Fall selbst nennt: Steht sie im uses der implementation, fehlt sie den Stummeln.
        if (FRounds.Count > 0) and not MatchText(mName, FLibraryUnits.ToArray) then
        begin
          FLibraryUnits.Add(mName);
        end;
      end
      else if not FVisited.ContainsKey(LowerCase(mName)) then
      begin
        FVisited.Add(LowerCase(mName), True);
        FProjectUnits.Add(mName);
        Visit(mName, mRound, mNext);
      end;
    end;
    ANext := mNext.ToArray;
  finally
    mNext.Free;
  end;
  Result := (Length(mRound.Types) + Length(mRound.Consts) + Length(mRound.Vars) + Length(mRound.Routines)) > 0;
  if Result then
  begin
    FRounds.Add(mRound);
  end;
end;

/// <summary>Abschnitt "type", "const" oder "var" mit den Teilen; '' ohne Teile.</summary>
function TStubBuilder.Section(const AKeyword: string; const AParts: TArray<string>): string;
var
  mPart: string;
begin
  Result := '';
  if Length(AParts) = 0 then
  begin
    Exit;
  end;
  Result := AKeyword + cLineBreak;
  for mPart in AParts do
  begin
    Result := Result + '  ' + mPart + ';' + cLineBreak;
  end;
end;

/// <summary>Deklarationen für den interface-Abschnitt; die der späteren Runden (Voraussetzungen) zuerst.</summary>
function TStubBuilder.Interfaced: string;
var
  mIndex: Integer;
  mTypes, mConsts, mVars, mRoutines: TArray<string>;
begin
  for mIndex := FRounds.Count - 1 downto 0 do
  begin
    mTypes := mTypes + FRounds[mIndex].Types;
    mConsts := mConsts + FRounds[mIndex].Consts;
    mVars := mVars + FRounds[mIndex].Vars;
    mRoutines := mRoutines + FRounds[mIndex].Routines;
  end;
  Result := Section('const', mConsts) + Section('type', mTypes) + Section('var', mVars);
  for mIndex := 0 to High(mRoutines) do
  begin
    Result := Result + mRoutines[mIndex] + ';' + cLineBreak;
  end;
end;

function TStubBuilder.Implemented: string;
var
  mIndex: Integer;
  mBody: string;
begin
  Result := '';
  for mIndex := FRounds.Count - 1 downto 0 do
  begin
    for mBody in FRounds[mIndex].Bodies do
    begin
      Result := Result + mBody + cLineBreak;
    end;
  end;
end;

/// <summary>Fügt hinter dem Schlüsselwort (interface oder implementation) und einer folgenden uses-Klausel AInsert
/// ein.</summary>
procedure TStubBuilder.KeywordEdit(const AKeyword, AInsert: string; AEdits: TList<TStubEdit>);
var
  mEdit: TStubEdit;
  mNode, mUses: TSyntaxNode;
  mOffset: Integer;
begin
  if AInsert = '' then
  begin
    Exit;
  end;
  mNode := FTree.Root.FindChild(TSyntaxKind.InterfaceSection);
  if AKeyword = 'implementation' then
  begin
    mNode := FTree.Root.FindChild(TSyntaxKind.ImplementationSection);
  end;
  if mNode = nil then
  begin
    Exit;
  end;
  mOffset := mNode.StartOffset + Length(AKeyword);
  mUses := mNode.FindChild(TSyntaxKind.UsesClause);
  if mUses <> nil then
  begin
    mOffset := mUses.EndOffset;
    if Copy(FText, mOffset + 1, 1) = ';' then
    begin
      Inc(mOffset);
    end;
  end;
  mEdit.StartOffset := mOffset;
  mEdit.EndOffset := mOffset;
  mEdit.Text := cLineBreak + AInsert;
  mEdit.Order := cStubOrder;
  AEdits.Add(mEdit);
end;

/// <summary>Einträge der uses-Klausel AUses ohne Projekt-Units; im interface kommen die Bibliotheks-Units der
/// Stummel dazu (ohne Doppelte), in der implementation fallen sie weg (sonst E2004).</summary>
function TStubBuilder.KeptUnits(AUses: TSyntaxNode; AInterface: Boolean): TArray<string>;
var
  mSeen: TDictionary<string, Boolean>;
  mText: string;
  mIndex: Integer;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    if AUses <> nil then
    begin
      for mIndex := 0 to AUses.ChildCount - 1 do
      begin
        if not FProjectUnits.Contains(AUses[mIndex].Name) and
          (AInterface or not MatchText(AUses[mIndex].Name, FLibraryUnits.ToArray)) then
        begin
          mText := Copy(FText, AUses[mIndex].StartOffset + 1, AUses[mIndex].EndOffset - AUses[mIndex].StartOffset);
          mSeen.AddOrSetValue(LowerCase(mText), True);
          Result := Result + [mText];
        end;
      end;
    end;
    for mText in FLibraryUnits do
    begin
      if AInterface and not mSeen.ContainsKey(LowerCase(mText)) then
      begin
        mSeen.Add(LowerCase(mText), True);
        Result := Result + [mText];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

/// <summary>Änderung, die die uses-Klausel AUses des Abschnitts ANode durch AKept ersetzt (ohne Klausel: neu
/// hinter dem Schlüsselwort interface).</summary>
function TStubBuilder.UsesEdit(ANode, AUses: TSyntaxNode; const AKept: TArray<string>): TStubEdit;
begin
  Result := Default(TStubEdit);
  Result.Order := cUsesOrder;
  if AUses <> nil then
  begin
    Result.StartOffset := AUses.StartOffset;
    Result.EndOffset := AUses.EndOffset;
    if Copy(FText, Result.EndOffset + 1, 1) = ';' then
    begin
      Inc(Result.EndOffset);
    end;
  end
  else
  begin
    Result.StartOffset := ANode.StartOffset + Length('interface');
    Result.EndOffset := Result.StartOffset;
  end;
  if Length(AKept) > 0 then
  begin
    Result.Text := 'uses ' + string.Join(', ', AKept) + ';';
    if AUses = nil then
    begin
      Result.Text := cLineBreak + Result.Text;
    end;
  end;
end;

/// <summary>Ersetzt die uses-Klauseln: ohne Projekt-Units, im interface mit den Bibliotheks-Units der Stummel.
/// False, wenn der Baum nicht passt.</summary>
function TStubBuilder.UsesEdits(AEdits: TList<TStubEdit>): Boolean;
var
  mSection: TSyntaxKind;
  mNode, mUses: TSyntaxNode;
  mKept: TArray<string>;
begin
  Result := True;
  for mSection in [TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection] do
  begin
    mNode := FTree.Root.FindChild(mSection);
    if mNode = nil then
    begin
      Exit(False);
    end;
    mUses := mNode.FindChild(TSyntaxKind.UsesClause);
    mKept := KeptUnits(mUses, mSection = TSyntaxKind.InterfaceSection);
    if (mUses <> nil) or (Length(mKept) > 0) then
    begin
      AEdits.Add(UsesEdit(mNode, mUses, mKept));
    end;
  end;
end;

/// <summary>Namen aller uses-Einträge des Falls.</summary>
function TStubBuilder.UsedUnits: TArray<string>;
var
  mUnits: TArray<string>;
begin
  mUnits := nil;
  FTree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if ANode.Kind = TSyntaxKind.UsedUnit then
      begin
        mUnits := mUnits + [ANode.Name];
      end;
      Result := True;
    end);
  Result := mUnits;
end;

/// <summary>Holt die Stummel in Runden: je Runde die Units der uses-Klauseln, die die vorige brachte.</summary>
procedure TStubBuilder.RunRounds;
var
  mUnits, mNext: TArray<string>;
  mIndex: Integer;
begin
  mUnits := UsedUnits;
  for mIndex := 1 to cMaxRounds do
  begin
    if (Length(mUnits) = 0) or not RunRound(mUnits, mNext) then
    begin
      Break;
    end;
    mUnits := mNext;
  end;
end;

/// <summary>FText mit den Änderungen AEdits (nach Anfang sortiert, ohne Überlappung).</summary>
function TStubBuilder.Rebuilt(AEdits: TList<TStubEdit>): string;
var
  mBuilder: TStringBuilder;
  mEdit: TStubEdit;
  mPosition: Integer;
begin
  AEdits.Sort(TComparer<TStubEdit>.Construct(
    function(const ALeft, ARight: TStubEdit): Integer
    begin
      Result := ALeft.StartOffset - ARight.StartOffset;
      if Result = 0 then
      begin
        Result := ALeft.Order - ARight.Order;
      end;
    end));
  mBuilder := TStringBuilder.Create;
  try
    mPosition := 0;
    for mEdit in AEdits do
    begin
      mBuilder.Append(Copy(FText, mPosition + 1, mEdit.StartOffset - mPosition));
      mBuilder.Append(mEdit.Text);
      mPosition := mEdit.EndOffset;
    end;
    mBuilder.Append(Copy(FText, mPosition + 1, MaxInt));
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

function TStubBuilder.Run: string;
var
  mEdits: TList<TStubEdit>;
begin
  Result := FText;
  FTree := TSyntaxTreeCache.Parse(FText);
  if (FTree.Root = nil) or (FTree.Root.Kind <> TSyntaxKind.UnitFile) then
  begin
    Exit;
  end;
  UseWords(FText);
  DeclareFromTree;
  RunRounds;
  if FRounds.Count = 0 then
  begin
    Exit;
  end;
  mEdits := TList<TStubEdit>.Create;
  try
    if UsesEdits(mEdits) then
    begin
      KeywordEdit('interface', Interfaced, mEdits);
      KeywordEdit('implementation', Implemented, mEdits);
      Result := Rebuilt(mEdits);
    end;
  finally
    mEdits.Free;
  end;
end;

{ TMinimalCaseStubs }

class function TMinimalCaseStubs.Substitute(const AText: string; const AIndex: ISymbolIndex;
  const AReadText: TDocumentReadText): string;
var
  mBuilder: TStubBuilder;
begin
  Result := AText;
  if (AIndex = nil) or not Assigned(AReadText) then
  begin
    Exit;
  end;
  mBuilder := TStubBuilder.Create(AText, AIndex, AReadText);
  try
    Result := mBuilder.Run;
  finally
    mBuilder.Free;
  end;
end;

end.
