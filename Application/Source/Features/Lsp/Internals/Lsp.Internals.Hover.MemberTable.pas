/// <summary>Mitglieder eines Records, einer Klasse oder eines Interfaces samt geerbter für den Hover (#3076).</summary>
/// <remarks>
/// Mitglieder eines Records, einer Klasse oder eines Interfaces für den Hover (#3076), neben den
/// published-Mitgliedern der Komponenten (TPublishedMembers):
///   - Felder (mit dem Zweig des varianten Teils), Properties mit Zugriff (read/write), Methoden samt Art
///     (class, virtual, override, abstract …), Konstruktoren, Destruktoren und class operator.
///   - Geerbte Mitglieder der Vorfahren (Klassen) bzw. Vorfahr-Interfaces, je mit deklarierendem Typ; ein in
///     der Ableitung neu deklarierter Name verdeckt den geerbten. Umgesetzte Interfaces einer Klasse.
///   - Sichtbarkeit nach Standort: private nur in der Unit des Typs, strict private nur im Typ selbst,
///     protected in der Unit oder in Nachfahren, strict protected nur im Typ und in Nachfahren.
/// Alles kommt aus dem Symbolindex (Sichtbarkeit, Signatur, Direktiven, Zweig, Kurzdoku); nichts wird geparst.
/// Anders als TTypeMembers (#854, Namen für debug-display-placeholder und die Vervollständigung: ein Eintrag je
/// Name, ohne Sichtbarkeit, mit TObject-Ersatz) zeigt die Tabelle jede Deklaration samt Überladungen, nur aus dem
/// Deklarationsteil und gefiltert nach der Sichtbarkeit an der Hover-Stelle.
/// Höchstens cMaxMembers Mitglieder, der Rest zählt in Omitted.</remarks>
unit Lsp.Internals.Hover.MemberTable;

interface

uses
  System.JSON,
  Atlas.Common.Index.Contract;

type
  {$SCOPEDENUMS ON}
  TMemberRowKind = (Field, Property_, Method, Constructor_, Destructor_, Operator);
  {$SCOPEDENUMS OFF}

  TMemberRow = record
    Name: string;
    Kind: TMemberRowKind;
    Visibility: TIndexVisibility;
    /// <summary>Kopf der Deklaration als eine Zeile aus dem Index.</summary>
    Signature: string;
    /// <summary>Typ des Felds bzw. der Property, Ergebnis einer Funktion; '' sonst.</summary>
    TypeName: string;
    Directives: TArray<string>;
    /// <summary>class var, class function, class property …</summary>
    IsClass: Boolean;
    /// <summary>Properties: read, write oder read/write; '' sonst.</summary>
    Access: string;
    /// <summary>Zweig des varianten Teils eines Records ("0", "mkA, mkB"); '' sonst.</summary>
    VariantBranch: string;
    DeclaringType: string;
    FileName: string;
    /// <summary>Zeile der Deklaration ab 0.</summary>
    Line: Integer;
    Summary: string;
  end;

  /// <summary>Hover-Stelle: Unit und Typ, in dessen Deklaration oder Methode sie steht ('' außerhalb).</summary>
  TMemberSite = record
    FileName: string;
    TypeName: string;
    /// <summary>Stelle in AFileName im Typ ATypeName ('' außerhalb eines Typs).</summary>
    class function Create(const AFileName, ATypeName: string): TMemberSite; static;
  end;

  TMemberTable = record
  public const
    cMaxMembers = 200;
    cMaxDepth = 32;
    /// <summary>Höchstzahl der Zeilen mit Feldern und Properties im Markdown.</summary>
    cMarkdownLines = 40;
  public
    TypeName: string;
    /// <summary>record, class, interface oder object; '' ohne Typ.</summary>
    TypeKind: string;
    /// <summary>Vorfahren, nächster zuerst.</summary>
    Ancestors: TArray<string>;
    /// <summary>Umgesetzte Interfaces einer Klasse.</summary>
    Interfaces: TArray<string>;
    Members: TArray<TMemberRow>;
    Omitted: Integer;
    /// <summary>Die Tabelle hat keine Mitglieder.</summary>
    function IsEmpty: Boolean;
    /// <summary>Abschnitt für den Hover: Felder und Properties je Zeile, Methoden zugeklappt in einer Zeile;
    /// '' ohne Mitglieder.</summary>
    function ToMarkdown: string;
    /// <summary>atlas.members für den Tooltip; nil bei IsEmpty. AView (published oder members) sagt dem Tooltip,
    /// welche Ansicht er zuerst zeigt. Der Aufrufer übernimmt das Objekt.</summary>
    function ToJson(const AView: string): TJSONObject;
    /// <summary>Von ASite aus sichtbare Mitglieder des Typs ASymbol aus AOwner samt geerbter.</summary>
    class function Collect(const AIndex: ISymbolIndex; const AOwner: TUnitIndex; const ASymbol: TIndexSymbol;
      const ASite: TMemberSite): TMemberTable; static;
    /// <summary>Ist AVisibility eines Mitglieds von ADeclaringType (in ADeclaringFile) an ASite sichtbar?
    /// ASiteChain: Typ an ASite und seine Vorfahren, dann die umgebenden Typen und deren Vorfahren.</summary>
    class function IsVisible(AVisibility: TIndexVisibility; const ADeclaringType, ADeclaringFile: string;
      const ASite: TMemberSite; const ASiteChain: TArray<string>): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.Text.Names,
  Atlas.Text.PathKeys;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TMemberTableText = (Members, Methods, More, From);

const
  cTexts: array[TMemberTableText] of TAtlasText = (
    (De: 'Mitglieder'; En: 'Members'),
    (De: 'Methoden (%d)'; En: 'Methods (%d)'),
    (De: '+ %d weitere'; En: '+ %d more'),
    (De: 'aus %s'; En: 'from %s'));

{$SCOPEDENUMS OFF}

const
  cKindNames: array[TMemberRowKind] of string = ('field', 'property', 'method', 'constructor', 'destructor',
    'operator');
  cVisibilityNames: array[TIndexVisibility] of string = ('public', 'published', 'protected', 'strict protected',
    'private', 'strict private');
  cTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType];

function TypeKindName(AKind: TIndexSymbolKind): string;
begin
  case AKind of
    TIndexSymbolKind.ClassType:
      Result := 'class';
    TIndexSymbolKind.ObjectType:
      Result := 'object';
    TIndexSymbolKind.RecordType:
      Result := 'record';
    TIndexSymbolKind.InterfaceType:
      Result := 'interface';
  else
    Result := '';
  end;
end;

/// <summary>Liegt ASymbol in der Deklaration von AType (nicht in einer Methodenimplementierung)?</summary>
function InsideDeclaration(const ASymbol, AType: TIndexSymbol): Boolean;
begin
  Result := (TTextPosition.Compare(ASymbol.Range.StartPos, AType.Range.StartPos) >= 0) and
    (TTextPosition.Compare(ASymbol.Range.EndPos, AType.Range.EndPos) <= 0);
end;

function IsWordIn(const AText, AWord: string): Boolean;
begin
  Result := ContainsText(' ' + StringReplace(AText, ';', ' ', [rfReplaceAll]) + ' ', ' ' + AWord + ' ');
end;

/// <summary>Art des Mitglieds; der Index führt Destruktoren wie Konstruktoren, die Signatur unterscheidet sie.
/// </summary>
function KindOf(AKind: TIndexSymbolKind; const AHead: string): TMemberRowKind;
begin
  if StartsText('destructor ', AHead) then
  begin
    Exit(TMemberRowKind.Destructor_);
  end;
  if StartsText('operator ', AHead) then
  begin
    Exit(TMemberRowKind.Operator);
  end;
  case AKind of
    TIndexSymbolKind.Field:
      Result := TMemberRowKind.Field;
    TIndexSymbolKind.Property_:
      Result := TMemberRowKind.Property_;
    TIndexSymbolKind.Constructor_:
      Result := TMemberRowKind.Constructor_;
  else
    Result := TMemberRowKind.Method;
  end;
end;

/// <summary>read, write oder read/write aus der Signatur einer Property; '' ohne Angabe.</summary>
function AccessOf(const ASignature: string): string;
var
  mRead, mWrite: Boolean;
begin
  mRead := IsWordIn(ASignature, 'read');
  mWrite := IsWordIn(ASignature, 'write');
  Result := '';
  if mRead and mWrite then
  begin
    Result := 'read/write';
  end
  else if mWrite then
  begin
    Result := 'write';
  end
  else if mRead then
  begin
    Result := 'read';
  end;
end;

function MemberOf(const AOwner: TUnitIndex; const ASymbol, AType: TIndexSymbol; out AMember: TMemberRow): Boolean;
var
  mHead: string;
begin
  AMember := Default(TMemberRow);
  Result := (ASymbol.Kind in [TIndexSymbolKind.Field, TIndexSymbolKind.Property_, TIndexSymbolKind.Method,
    TIndexSymbolKind.Constructor_]) and SameText(ASymbol.Container, AType.Name) and InsideDeclaration(ASymbol, AType);
  if not Result then
  begin
    Exit;
  end;
  mHead := LowerCase(TrimLeft(ASymbol.Signature));
  AMember.IsClass := StartsText('class ', mHead);
  if AMember.IsClass then
  begin
    mHead := TrimLeft(Copy(mHead, 7, MaxInt));
  end;
  AMember.Kind := KindOf(ASymbol.Kind, mHead);
  if AMember.Kind = TMemberRowKind.Property_ then
  begin
    AMember.Access := AccessOf(ASymbol.Signature);
  end;
  AMember.Name := ASymbol.Name;
  AMember.Visibility := ASymbol.Visibility;
  AMember.Signature := ASymbol.Signature;
  AMember.TypeName := ASymbol.TypeName;
  AMember.Directives := ASymbol.Directives;
  AMember.VariantBranch := ASymbol.VariantBranch;
  AMember.DeclaringType := AType.Name;
  AMember.FileName := AOwner.SymbolFile(ASymbol);
  AMember.Line := ASymbol.Range.StartPos.Line;
  AMember.Summary := ASymbol.Summary;
end;

/// <summary>Typ AName (Klasse, Record, Interface, Objekt auf Unit-Ebene) samt Unit; False ohne.</summary>
function FindType(const AIndex: ISymbolIndex; const AName: string; out AOwner: TUnitIndex;
  out ASymbol: TIndexSymbol): Boolean;
var
  mLocation: TSymbolLocation;
begin
  if AIndex <> nil then
  begin
    for mLocation in AIndex.FindSymbols(TTextNames.LastPart(AName)) do
    begin
      if (mLocation.Symbol.Kind in cTypeKinds) and (mLocation.Symbol.Container = '') and
        AIndex.FindFile(mLocation.FileName, AOwner) then
      begin
        ASymbol := mLocation.Symbol;
        Exit(True);
      end;
    end;
  end;
  ASymbol := Default(TIndexSymbol);
  AOwner := Default(TUnitIndex);
  Result := False;
end;

/// <summary>ATypeName und seine Vorfahren über den Index, nächster zuerst.</summary>
function Chain(const AIndex: ISymbolIndex; const ATypeName: string): TArray<string>;
var
  mOwner: TUnitIndex;
  mSymbol: TIndexSymbol;
  mName: string;
begin
  Result := nil;
  mName := ATypeName;
  while (mName <> '') and (Length(Result) < TMemberTable.cMaxDepth) do
  begin
    Result := Result + [TTextNames.LastPart(mName)];
    if not FindType(AIndex, mName, mOwner, mSymbol) or (Length(mSymbol.Ancestors) = 0) then
    begin
      Break;
    end;
    mName := mSymbol.Ancestors[0];
  end;
end;

/// <summary>Chain für ATypeName und jeden ihn umgebenden Typ (TAussen.TInnen, dann TAussen): Verschachtelte Typen
/// gehören zum Bereich der umgebenden Typen.</summary>
function NestedSiteChain(const AIndex: ISymbolIndex; const ATypeName: string): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  mName := ATypeName;
  while mName <> '' do
  begin
    Result := Result + Chain(AIndex, mName);
    mName := Copy(mName, 1, LastDelimiter('.', mName) - 1);
  end;
end;

/// <summary>Steht die Stelle im Typ ADeclaringType oder in einem darin verschachtelten Typ (Pfad ASiteType)?
/// </summary>
function InsideType(const ASiteType, ADeclaringType: string): Boolean;
var
  mPart: string;
begin
  for mPart in ASiteType.Split(['.']) do
  begin
    if SameText(mPart, ADeclaringType) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function InChain(const AChain: TArray<string>; const AName: string): Boolean;
var
  mName: string;
begin
  for mName in AChain do
  begin
    if SameText(mName, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TMemberSite }

class function TMemberSite.Create(const AFileName, ATypeName: string): TMemberSite;
begin
  Result.FileName := AFileName;
  Result.TypeName := ATypeName;
end;

{ TMemberTable }

class function TMemberTable.IsVisible(AVisibility: TIndexVisibility; const ADeclaringType, ADeclaringFile: string;
  const ASite: TMemberSite; const ASiteChain: TArray<string>): Boolean;
var
  mSameUnit, mInside, mDescendant: Boolean;
begin
  mSameUnit := TPathKeys.Same(ASite.FileName, ADeclaringFile);
  mInside := InsideType(ASite.TypeName, ADeclaringType);
  mDescendant := InChain(ASiteChain, ADeclaringType);
  case AVisibility of
    TIndexVisibility.Private:
      Result := mSameUnit;
    TIndexVisibility.StrictPrivate:
      Result := mInside and mSameUnit;
    TIndexVisibility.Protected:
      Result := mSameUnit or mDescendant;
    TIndexVisibility.StrictProtected:
      Result := mDescendant;
  else
    Result := True;
  end;
end;

type
  /// <summary>Lauf von TMemberTable.Collect: Stelle, Vorfahren der Stelle und schon gesehene Namen.</summary>
  TMemberCollectRun = record
    Site: TMemberSite;
    SiteChain: TArray<string>;
    /// <summary>Namen näherer Stufen; sie verdecken gleichnamige Mitglieder der Vorfahren.</summary>
    Hidden: TDictionary<string, Boolean>;
    procedure AddLevel(const AOwner: TUnitIndex; const AType: TIndexSymbol; var ATable: TMemberTable);
  end;

procedure TMemberCollectRun.AddLevel(const AOwner: TUnitIndex; const AType: TIndexSymbol; var ATable: TMemberTable);
var
  mLevel: TArray<string>;
  mSymbol: TIndexSymbol;
  mMember: TMemberRow;
  mKey: string;
begin
  mLevel := nil;
  for mSymbol in AOwner.Symbols do
  begin
    if not MemberOf(AOwner, mSymbol, AType, mMember) or
      not TMemberTable.IsVisible(mMember.Visibility, mMember.DeclaringType, mMember.FileName, Site, SiteChain) then
    begin
      Continue;
    end;
    // Überladungen derselben Stufe bleiben, ein näher deklarierter Name verdeckt den geerbten.
    mKey := LowerCase(mMember.Name);
    if Hidden.ContainsKey(mKey) then
    begin
      Continue;
    end;
    mLevel := mLevel + [mKey];
    if Length(ATable.Members) < TMemberTable.cMaxMembers then
    begin
      ATable.Members := ATable.Members + [mMember];
    end
    else
    begin
      Inc(ATable.Omitted);
    end;
  end;
  for mKey in mLevel do
  begin
    Hidden.AddOrSetValue(mKey, True);
  end;
end;

class function TMemberTable.Collect(const AIndex: ISymbolIndex; const AOwner: TUnitIndex;
  const ASymbol: TIndexSymbol; const ASite: TMemberSite): TMemberTable;
var
  mRun: TMemberCollectRun;
  mOwner: TUnitIndex;
  mType: TIndexSymbol;
  mAncestor: string;
  mIndex: Integer;
begin
  Result := Default(TMemberTable);
  Result.TypeName := ASymbol.Name;
  Result.TypeKind := TypeKindName(ASymbol.Kind);
  if Result.TypeKind = '' then
  begin
    Exit;
  end;
  if ASymbol.Kind = TIndexSymbolKind.ClassType then
  begin
    for mIndex := 1 to High(ASymbol.Ancestors) do
    begin
      Result.Interfaces := Result.Interfaces + [ASymbol.Ancestors[mIndex]];
    end;
  end;
  mRun.Site := ASite;
  mRun.SiteChain := nil;
  if ASite.TypeName <> '' then
  begin
    mRun.SiteChain := NestedSiteChain(AIndex, ASite.TypeName);
  end;
  mRun.Hidden := TDictionary<string, Boolean>.Create;
  try
    mOwner := AOwner;
    mType := ASymbol;
    mRun.AddLevel(mOwner, mType, Result);
    // Vorfahren der Klassen und Interfaces; Records haben keine.
    while (Length(mType.Ancestors) > 0) and (mType.Kind <> TIndexSymbolKind.RecordType) and
      (Length(Result.Ancestors) < cMaxDepth) do
    begin
      // Eigene Kopie: FindType überschreibt mType (out), dessen Vorfahr sonst der Name wäre.
      mAncestor := mType.Ancestors[0];
      if not FindType(AIndex, mAncestor, mOwner, mType) then
      begin
        Break;
      end;
      Result.Ancestors := Result.Ancestors + [mType.Name];
      mRun.AddLevel(mOwner, mType, Result);
    end;
  finally
    mRun.Hidden.Free;
  end;
end;

function TMemberTable.IsEmpty: Boolean;
begin
  Result := Length(Members) = 0;
end;

/// <summary>"Name: Typ" bzw. die Signatur, dazu Zugriff, Zweig und Herkunft.</summary>
function MemberLine(const AMember: TMemberRow; const AOwnType: string): string;
begin
  Result := AMember.Name;
  if AMember.TypeName <> '' then
  begin
    Result := Result + ': ' + AMember.TypeName;
  end;
  Result := '`' + Result + '`';
  if AMember.Access <> '' then
  begin
    Result := Result + ' ' + AMember.Access;
  end;
  if AMember.VariantBranch <> '' then
  begin
    Result := Result + ' · case ' + AMember.VariantBranch;
  end;
  if not SameText(AMember.DeclaringType, AOwnType) then
  begin
    Result := Result + ' · ' + cTexts[TMemberTableText.From].Fmt([AMember.DeclaringType]);
  end;
end;

function TMemberTable.ToMarkdown: string;
var
  mMember: TMemberRow;
  mLines, mMethods: Integer;
  mMore: Integer;
  mNames: TList<string>;
begin
  Result := '';
  if IsEmpty then
  begin
    Exit;
  end;
  Result := '**' + cTexts[TMemberTableText.Members].Text + '**';
  mLines := 0;
  mMore := Omitted;
  mMethods := 0;
  mNames := TList<string>.Create;
  try
    for mMember in Members do
    begin
      if mMember.Kind in [TMemberRowKind.Field, TMemberRowKind.Property_] then
      begin
        if mLines < cMarkdownLines then
        begin
          Result := Result + #10 + '- ' + MemberLine(mMember, TypeName);
          Inc(mLines);
        end
        else
        begin
          Inc(mMore);
        end;
      end
      else
      begin
        Inc(mMethods);
        if not mNames.Contains(mMember.Name) then
        begin
          mNames.Add(mMember.Name);
        end;
      end;
    end;
    // Methoden zugeklappt: nur die Namen.
    if mMethods > 0 then
    begin
      Result := Result + #10 + '- ' + cTexts[TMemberTableText.Methods].Fmt([mMethods]) + ': ' +
        string.Join(', ', mNames.ToArray);
    end;
  finally
    mNames.Free;
  end;
  if mMore > 0 then
  begin
    Result := Result + #10 + '- ' + cTexts[TMemberTableText.More].Fmt([mMore]);
  end;
end;

function MemberJson(const AMember: TMemberRow): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AMember.Name);
  Result.AddPair('kind', cKindNames[AMember.Kind]);
  Result.AddPair('visibility', cVisibilityNames[AMember.Visibility]);
  TJsonBuild.AddText(Result, 'signature', AMember.Signature);
  TJsonBuild.AddText(Result, 'type', AMember.TypeName);
  if Length(AMember.Directives) > 0 then
  begin
    Result.AddPair('directives', TJsonBuild.Strings(AMember.Directives));
  end;
  TJsonBuild.AddFlag(Result, 'class', AMember.IsClass);
  TJsonBuild.AddText(Result, 'access', AMember.Access);
  TJsonBuild.AddText(Result, 'variant', AMember.VariantBranch);
  Result.AddPair('declaringType', AMember.DeclaringType);
  Result.AddPair('file', AMember.FileName);
  Result.AddPair('line', TJSONNumber.Create(AMember.Line));
  TJsonBuild.AddText(Result, 'summary', AMember.Summary);
end;

function TMemberTable.ToJson(const AView: string): TJSONObject;
var
  mItems: TJSONArray;
  mMember: TMemberRow;
begin
  Result := nil;
  if IsEmpty then
  begin
    Exit;
  end;
  Result := TJSONObject.Create;
  Result.AddPair('type', TypeName);
  Result.AddPair('kind', TypeKind);
  Result.AddPair('view', AView);
  if Length(Ancestors) > 0 then
  begin
    Result.AddPair('ancestors', TJsonBuild.Strings(Ancestors));
  end;
  if Length(Interfaces) > 0 then
  begin
    Result.AddPair('interfaces', TJsonBuild.Strings(Interfaces));
  end;
  mItems := TJSONArray.Create;
  for mMember in Members do
  begin
    mItems.AddElement(MemberJson(mMember));
  end;
  Result.AddPair('members', mItems);
  if Omitted > 0 then
  begin
    Result.AddPair('omitted', TJSONNumber.Create(Omitted));
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Internals.Hover.MemberTable', cTexts);

end.
