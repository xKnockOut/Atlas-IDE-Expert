/// <summary>Doku-Modell des Projekts (#2429) aus dem Symbolindex als JSON für Serverbefehle und Doku-Browser: Baum,
/// Unit-Seiten, Symbolseiten.</summary>
/// <remarks>
/// Doku-Modell des Projekts (#2429) aus dem Symbolindex, als JSON für Serverbefehle und Doku-Browser:
/// - Tree: Units mit Doku-Abdeckung (Zählung wie --doc-coverage, #2428).
/// - UnitPage: Doku der Unit ("doc", aus dem ///-Block über unit, #4023), Typen und freie Routinen mit Kurzdoku.
/// - SymbolPage: Typ (Signatur, Doku, Vorfahren, Interfaces, Nachfahren, Mitglieder) oder Mitglied bzw. Routine
///   (Signatur, Doku mit aufgelöstem inheritdoc und Herkunft, Überladungen).
/// - Search: Namen und Kurzdoku.
/// Listen und Seiten nennen die Sichtbarkeit ("visibility"); private Mitglieder nur mit ShowPrivate. Seiten ohne
/// eigene Doku tragen das Gerüst nach "///" (#88) als "skeleton" {"line", "lines"} für „Doku anlegen“ (#2430).
/// Pfade der Symbole: "TTyp", "TTyp.Mitglied" oder "Routine"; Fundorte mit Datei relativ zu Root und Zeile ab
/// 1.</remarks>
unit Atlas.Common.DocBrowser.Model;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.DocLoader,
  Atlas.Common.Pascal.SourceFiles;

type
  TDocBrowserInput = record
    Index: ISymbolIndex;
    /// <summary>Dateien des Projekts; leer = alle Units des Index außer Bibliotheken.</summary>
    Files: TArray<string>;
    /// <summary>Ordner, zu dem Dateinamen relativ ausgegeben werden.</summary>
    Root: string;
    ReadText: TDocumentReadText;
    /// <summary>Doku über dem Methodenrumpf zählt mit (hints.xmlDocAtBody, #2426).</summary>
    BodyDocs: Boolean;
    /// <summary>Auch private Mitglieder in Seiten und Suche (Doku-Fenster, help.docBrowser.visibility = all).
    /// </summary>
    ShowPrivate: Boolean;
    /// <summary>Tree fragt vor jeder Unit; True bricht ab (Baum im Hintergrund, #2430). nil = nie.</summary>
    Cancelled: TFunc<Boolean>;
  end;

  TDocBrowser = class
  private
    FInput: TDocBrowserInput;
    FUnits: TArray<TUnitIndex>;
    FFiles: TSourceFileCache;
    FResolver: TNameResolver;
    FLoader: TDocLoader;
    /// <summary>True mit AUnit, wenn eine der gewählten Units AUnitName heißt (Groß-/Kleinschreibung egal).</summary>
    function FindUnit(const AUnitName: string; out AUnit: TUnitIndex): Boolean;
    /// <summary>True mit ASymbol, wenn AUnit ein gezeigtes Symbol AName im Container AContainer ('' = oberste Ebene)
    /// hat, Groß-/Kleinschreibung egal.</summary>
    function FindSymbol(const AUnit: TUnitIndex; const AContainer, AName: string; out ASymbol: TIndexSymbol): Boolean;
    /// <summary>{"name","unit","file","line"} für einen Verweis; file relativ zu Root und line ab 1, beide nur mit
    /// AFileName. Der Aufrufer gibt das Objekt frei bzw. hängt es an.</summary>
    function Location(const AName, AUnitName, AFileName: string; ALine: Integer): TJSONObject;
    /// <summary>Doku des Symbols als JSON samt aufgelösten Verweisen; bei &lt;inheritdoc/&gt; ohne cref nennt
    /// AInheritedFrom die Herkunft („Typ.Mitglied“), sonst ''. Der Aufrufer gibt das Objekt frei bzw. hängt es
    /// an.</summary>
    function DocJson(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol; out AInheritedFrom: string): TJSONObject;
    /// <summary>True, wenn das Symbol im interface-Teil steht und seine Sichtbarkeit gezeigt wird (private nur mit
    /// ShowPrivate).</summary>
    function Shown(const ASymbol: TIndexSymbol): Boolean;
    /// <summary>Listeneintrag {"name","kind","line", "signature"…} eines Mitglieds oder einer Routine; line ab 1. Der
    /// Aufrufer gibt das Objekt frei bzw. hängt es an.</summary>
    function ListItem(const ASymbol: TIndexSymbol): TJSONObject;
    /// <summary>Doku-Gerüst für ein undokumentiertes Symbol wie nach „///“ im Editor: {"line" (ab 1, über den
    /// Attributen), "lines"}; nil, wenn schon Doku darüber steht oder die Zeile fehlt.</summary>
    function Skeleton(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol): TJSONObject;
    /// <summary>Hängt an AResult Signatur, Sichtbarkeit, Doku, gegebenenfalls inheritedFrom und das Doku-Gerüst
    /// an.</summary>
    procedure AddPageHead(AResult: TJSONObject; const AUnit: TUnitIndex; const ASymbol: TIndexSymbol);
    /// <summary>Seite eines Typs: Art, Name, Unit, Datei, Zeile, Kopf (AddPageHead), Hierarchie und die gezeigten
    /// Mitglieder. Der Aufrufer gibt das Objekt frei.</summary>
    function TypePage(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol): TJSONObject;
    /// <summary>Seite eines Mitglieds: Art, Name, Container, Unit, Kopf und die Überladungen gleichen Namens. Der
    /// Aufrufer gibt das Objekt frei.</summary>
    function MemberPage(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol): TJSONObject;
    /// <summary>Hängt an AResult die Vorfahren (höchstens cMaxAncestors Stufen), die umgesetzten Interfaces und die
    /// Nachfahren aus dem Index als Verweise an.</summary>
    procedure AddHierarchy(AResult: TJSONObject; const AUnit: TUnitIndex; const ASymbol: TIndexSymbol);
  public
    /// <summary>Modell über die Units aus AInput (Files, sonst alle außer Bibliotheken), nach Name sortiert; Dateien
    /// werden erst bei Bedarf über ReadText gelesen.</summary>
    constructor Create(const AInput: TDocBrowserInput);
    destructor Destroy; override;
    /// <summary>{"total","documented","percent","units":[{"name","file","total","documented","percent"}]}.
    /// </summary>
    function Tree: TJSONObject;
    /// <summary>Anteil dokumentierter Deklarationen in Prozent mit einer Nachkommastelle, abgerundet: 100 erst,
    /// wenn nichts mehr fehlt; 100 ohne Deklaration.</summary>
    class function Percent(ADocumented, ATotal: Integer): TJSONNumber; static;
    /// <summary>Seite der Unit AUnitName (Groß-/Kleinschreibung egal); nil, wenn es sie nicht gibt.</summary>
    function UnitPage(const AUnitName: string): TJSONObject;
    /// <summary>Seite zu APath ("TTyp", "TTyp.Mitglied", "Routine") in AUnitName; nil ohne Treffer.</summary>
    function SymbolPage(const AUnitName, APath: string): TJSONObject;
    /// <summary>Höchstens ALimit Treffer zu AQuery, erst Namen, dann Kurzdoku: {"results":[…],"more":…}.</summary>
    function Search(const AQuery: string; ALimit: Integer): TJSONObject;
    /// <summary>Art für JSON: class, record, interface …, function, procedure, constructor, property …</summary>
    class function KindName(const ASymbol: TIndexSymbol): string; static;
    /// <summary>Sichtbarkeit für JSON: published, public, protected oder private (strict wie ohne).</summary>
    class function VisibilityName(AVisibility: TIndexVisibility): string; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Pascal.XmlDoc,
  Atlas.Common.Pascal.DocComments,
  Atlas.Common.Semantics.DocJson,
  Atlas.Common.DocCoverage.Analysis;

const
  cTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType, TIndexSymbolKind.EnumType,
    TIndexSymbolKind.TypeAlias];
  cMemberKinds = [TIndexSymbolKind.Field, TIndexSymbolKind.Property_, TIndexSymbolKind.Method,
    TIndexSymbolKind.Constructor_];
  cHiddenVisibilities = [TIndexVisibility.Private, TIndexVisibility.StrictPrivate];
  /// <summary>Höchstens so viele Vorfahren hintereinander (Schutz vor Kreisen).</summary>
  cMaxAncestors = 32;

class function TDocBrowser.Percent(ADocumented, ATotal: Integer): TJSONNumber;
begin
  if ATotal = 0 then
  begin
    Result := TJSONNumber.Create(100);
  end
  else
  begin
    Result := TJSONNumber.Create((Int64(ADocumented) * 1000 div ATotal) / 10);
  end;
end;


{ TDocBrowser }

constructor TDocBrowser.Create(const AInput: TDocBrowserInput);
var
  mUnits: TArray<TUnitIndex>;
  mUnit: TUnitIndex;
begin
  inherited Create;
  FInput := AInput;
  if Length(AInput.Files) > 0 then
  begin
    FUnits := TDocCoverage.Select(AInput.Index.Units, '', AInput.Files);
  end
  else
  begin
    FUnits := nil;
    mUnits := AInput.Index.Units;
    for mUnit in mUnits do
    begin
      if not mUnit.Library_ then
      begin
        FUnits := FUnits + [mUnit];
      end;
    end;
  end;
  TArray.Sort<TUnitIndex>(FUnits, TComparer<TUnitIndex>.Construct(
    function(const A, B: TUnitIndex): Integer
    begin
      Result := CompareText(A.UnitName, B.UnitName);
      if Result = 0 then
      begin
        Result := CompareStr(A.FileName, B.FileName);
      end;
    end));
  FFiles := TSourceFileCache.Create(AInput.ReadText);
  FResolver := TNameResolver.Create(AInput.Index);
  FLoader := TDocLoader.Create(FResolver, AInput.ReadText);
end;

destructor TDocBrowser.Destroy;
begin
  FLoader.Free;
  FResolver.Free;
  FFiles.Free;
  inherited;
end;

function TDocBrowser.Shown(const ASymbol: TIndexSymbol): Boolean;
begin
  Result := ASymbol.InInterface and (FInput.ShowPrivate or not (ASymbol.Visibility in cHiddenVisibilities));
end;

class function TDocBrowser.VisibilityName(AVisibility: TIndexVisibility): string;
const
  cNames: array[TIndexVisibility] of string = ('public', 'published', 'protected', 'protected', 'private',
    'private');
begin
  Result := cNames[AVisibility];
end;

class function TDocBrowser.KindName(const ASymbol: TIndexSymbol): string;
const
  cNames: array[TIndexSymbolKind] of string = ('class', 'object', 'record', 'interface', 'helper', 'enum', 'type',
    'enumValue', 'constant', 'variable', 'field', 'property', 'method', 'constructor', 'routine');
var
  mSignature: string;
begin
  Result := cNames[ASymbol.Kind];
  if not (ASymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Routine]) then
  begin
    Exit;
  end;
  mSignature := LowerCase(ASymbol.Signature);
  if StartsStr('class ', mSignature) then
  begin
    mSignature := Copy(mSignature, Length('class ') + 1, MaxInt);
  end;
  if StartsStr('function', mSignature) then
  begin
    Result := 'function';
  end
  else if StartsStr('procedure', mSignature) then
  begin
    Result := 'procedure';
  end
  else if StartsStr('destructor', mSignature) then
  begin
    Result := 'destructor';
  end;
end;

function TDocBrowser.FindUnit(const AUnitName: string; out AUnit: TUnitIndex): Boolean;
var
  mUnit: TUnitIndex;
begin
  for mUnit in FUnits do
  begin
    if SameText(mUnit.UnitName, AUnitName) then
    begin
      AUnit := mUnit;
      Exit(True);
    end;
  end;
  AUnit := Default(TUnitIndex);
  Result := False;
end;

function TDocBrowser.FindSymbol(const AUnit: TUnitIndex; const AContainer, AName: string;
  out ASymbol: TIndexSymbol): Boolean;
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in AUnit.Symbols do
  begin
    if Shown(mSymbol) and SameText(mSymbol.Container, AContainer) and SameText(mSymbol.Name, AName) then
    begin
      ASymbol := mSymbol;
      Exit(True);
    end;
  end;
  ASymbol := Default(TIndexSymbol);
  Result := False;
end;

function TDocBrowser.Location(const AName, AUnitName, AFileName: string; ALine: Integer): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AName);
  Result.AddPair('unit', AUnitName);
  if AFileName <> '' then
  begin
    Result.AddPair('file', TDocCoverage.RelativePath(AFileName, FInput.Root));
    Result.AddPair('line', TJSONNumber.Create(ALine + 1));
  end;
end;

function TDocBrowser.DocJson(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol;
  out AInheritedFrom: string): TJSONObject;
var
  mResolved, mOwner, mSource: TResolvedSymbol;
  mLines: TArray<string>;
  mLine: Integer;
  mOwn, mDoc: TXmlDoc;
  mOwnerName: string;
begin
  AInheritedFrom := '';
  mResolved := TResolvedSymbol.FromIndex(AUnit, ASymbol);
  mLines := FFiles.Lines(AUnit.SymbolFile(ASymbol));
  mLine := ASymbol.Range.StartPos.Line;
  mDoc := FLoader.Load(mResolved, mLines, mLine, FInput.BodyDocs);
  mOwn := TXmlDoc.Parse(TXmlDoc.CommentAbove(mLines, mLine));
  if mOwn.InheritDoc and (mOwn.InheritCref = '') then
  begin
    // Herkunft wie <inheritdoc/> im Hover: Typ selbst bzw. Typ des Mitglieds.
    mOwnerName := ASymbol.Container;
    if ASymbol.Kind in cTypeKinds then
    begin
      mOwnerName := ASymbol.Name;
    end;
    if (mOwnerName <> '') and FResolver.ResolveTypeFrom(AUnit, mOwnerName, mOwner) then
    begin
      if ASymbol.Kind in cTypeKinds then
      begin
        FLoader.InheritedDoc(mOwner, '', True, mSource);
      end
      else
      begin
        FLoader.InheritedDoc(mOwner, ASymbol.Name, True, mSource);
      end;
      if mSource.Container <> '' then
      begin
        AInheritedFrom := mSource.Container + '.' + mSource.Name;
      end
      else
      begin
        AInheritedFrom := mSource.Name;
      end;
    end;
  end;
  Result := TDocJson.ToJson(mDoc, TDocJson.Targets(FResolver, AUnit, ASymbol.Container, mDoc));
end;

function TDocBrowser.ListItem(const ASymbol: TIndexSymbol): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', ASymbol.Name);
  Result.AddPair('kind', KindName(ASymbol));
  Result.AddPair('line', TJSONNumber.Create(ASymbol.SelectionRange.StartPos.Line + 1));
  if ASymbol.Signature <> '' then
  begin
    Result.AddPair('signature', ASymbol.Signature);
  end;
  if ASymbol.Summary <> '' then
  begin
    Result.AddPair('summary', ASymbol.Summary);
  end;
  Result.AddPair('visibility', VisibilityName(ASymbol.Visibility));
end;

function IsAttributeLine(const ALine: string): Boolean;
var
  mText: string;
begin
  mText := Trim(ALine);
  Result := (mText <> '') and (mText[1] = '[') and (mText[Length(mText)] = ']');
end;

function TDocBrowser.Skeleton(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol): TJSONObject;
var
  mLines: TArray<string>;
  mLine, mTop: Integer;
  mIndent, mText: string;
  mArray: TJSONArray;
begin
  Result := nil;
  mLines := FFiles.Lines(AUnit.SymbolFile(ASymbol));
  mLine := ASymbol.Range.StartPos.Line;
  if (mLine < 0) or (mLine > High(mLines)) or (TXmlDoc.CommentAbove(mLines, mLine) <> '') then
  begin
    Exit;
  end;
  // Das Gerüst kommt über die Attribute der Deklaration, wie nach "///" im Editor.
  mTop := mLine;
  while (mTop > 0) and IsAttributeLine(mLines[mTop - 1]) do
  begin
    Dec(mTop);
  end;
  mIndent := Copy(mLines[mLine], 1, Length(mLines[mLine]) - Length(TrimLeft(mLines[mLine])));
  mArray := TJSONArray.Create;
  for mText in TDocComments.Skeleton(TDocComments.Signature(mLines, mLine), mIndent) do
  begin
    mArray.Add(mText);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('line', TJSONNumber.Create(mTop + 1));
  Result.AddPair('lines', mArray);
end;

procedure TDocBrowser.AddPageHead(AResult: TJSONObject; const AUnit: TUnitIndex; const ASymbol: TIndexSymbol);
var
  mInheritedFrom: string;
  mSkeleton: TJSONObject;
begin
  if ASymbol.Signature <> '' then
  begin
    AResult.AddPair('signature', ASymbol.Signature);
  end;
  AResult.AddPair('visibility', VisibilityName(ASymbol.Visibility));
  AResult.AddPair('doc', DocJson(AUnit, ASymbol, mInheritedFrom));
  if mInheritedFrom <> '' then
  begin
    AResult.AddPair('inheritedFrom', mInheritedFrom);
  end;
  mSkeleton := Skeleton(AUnit, ASymbol);
  if mSkeleton <> nil then
  begin
    AResult.AddPair('skeleton', mSkeleton);
  end;
end;

function TDocBrowser.Tree: TJSONObject;
var
  mOptions: TDocCoverageOptions;
  mInput: TDocCoverageInput;
  mResult: TDocCoverageResult;
  mCounts: TDictionary<string, TDocCoverageCount>;
  mCount: TDocCoverageCount;
  mUnit: TUnitIndex;
  mUnits: TJSONArray;
  mItem: TJSONObject;
begin
  mOptions := TDocCoverageOptions.Default;
  mOptions.BodyDocs := FInput.BodyDocs;
  mOptions.Limit := 0;
  mInput := Default(TDocCoverageInput);
  mInput.Units := FUnits;
  mInput.Root := FInput.Root;
  mInput.ReadText := FInput.ReadText;
  mInput.Cancelled := FInput.Cancelled;
  mResult := TDocCoverage.Analyze(mInput, mOptions);
  Result := TJSONObject.Create;
  Result.AddPair('total', TJSONNumber.Create(mResult.Total));
  Result.AddPair('documented', TJSONNumber.Create(mResult.Documented));
  Result.AddPair('percent', Percent(mResult.Documented, mResult.Total));
  mUnits := TJSONArray.Create;
  Result.AddPair('units', mUnits);
  mCounts := TDictionary<string, TDocCoverageCount>.Create;
  try
    for mCount in mResult.Units do
    begin
      mCounts.AddOrSetValue(UpperCase(mCount.Name), mCount);
    end;
    for mUnit in FUnits do
    begin
      if not mCounts.TryGetValue(UpperCase(mUnit.UnitName), mCount) then
      begin
        mCount := Default(TDocCoverageCount);
      end;
      mItem := TJSONObject.Create;
      mItem.AddPair('name', mUnit.UnitName);
      mItem.AddPair('file', TDocCoverage.RelativePath(mUnit.FileName, FInput.Root));
      mItem.AddPair('total', TJSONNumber.Create(mCount.Total));
      mItem.AddPair('documented', TJSONNumber.Create(mCount.Documented));
      mItem.AddPair('percent', Percent(mCount.Documented, mCount.Total));
      mUnits.AddElement(mItem);
    end;
  finally
    mCounts.Free;
  end;
end;

function TDocBrowser.UnitPage(const AUnitName: string): TJSONObject;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
  mTypes, mRoutines: TJSONArray;
  mDoc: TXmlDoc;
begin
  if not FindUnit(AUnitName, mUnit) then
  begin
    Exit(nil);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('kind', 'unit');
  Result.AddPair('name', mUnit.UnitName);
  Result.AddPair('file', TDocCoverage.RelativePath(mUnit.FileName, FInput.Root));
  mDoc := TXmlDoc.Parse(TXmlDoc.UnitDoc(FFiles.Lines(mUnit.FileName)));
  if not mDoc.IsEmpty then
  begin
    Result.AddPair('doc', TDocJson.ToJson(mDoc, TDocJson.Targets(FResolver, mUnit, '', mDoc)));
  end;
  mTypes := TJSONArray.Create;
  mRoutines := TJSONArray.Create;
  Result.AddPair('types', mTypes);
  Result.AddPair('routines', mRoutines);
  for mSymbol in mUnit.Symbols do
  begin
    if not Shown(mSymbol) or (mSymbol.Container <> '') then
    begin
      Continue;
    end;
    if mSymbol.Kind in cTypeKinds then
    begin
      mTypes.AddElement(ListItem(mSymbol));
    end
    else if mSymbol.Kind = TIndexSymbolKind.Routine then
    begin
      mRoutines.AddElement(ListItem(mSymbol));
    end;
  end;
end;

procedure TDocBrowser.AddHierarchy(AResult: TJSONObject; const AUnit: TUnitIndex; const ASymbol: TIndexSymbol);
var
  mCurrent, mAncestor, mInterface: TResolvedSymbol;
  mAncestors, mInterfaces, mDescendants: TJSONArray;
  mName: string;
  mStep: Integer;
  mLocation: TSymbolLocation;
begin
  mAncestors := TJSONArray.Create;
  AResult.AddPair('ancestors', mAncestors);
  mCurrent := TResolvedSymbol.FromIndex(AUnit, ASymbol);
  mStep := 0;
  while (mStep < cMaxAncestors) and FResolver.AncestorOf(mCurrent, mAncestor) do
  begin
    mAncestors.AddElement(Location(mAncestor.Name, mAncestor.UnitName, mAncestor.FileName,
      mAncestor.SelectionRange.StartPos.Line));
    mCurrent := mAncestor;
    Inc(mStep);
  end;
  mInterfaces := TJSONArray.Create;
  AResult.AddPair('interfaces', mInterfaces);
  for mName in ASymbol.Ancestors do
  begin
    if FResolver.ResolveTypeFrom(AUnit, mName, mInterface) and
      (mInterface.SymbolKind = TIndexSymbolKind.InterfaceType) and (ASymbol.Kind <> TIndexSymbolKind.InterfaceType) then
    begin
      mInterfaces.AddElement(Location(mInterface.Name, mInterface.UnitName, mInterface.FileName,
        mInterface.SelectionRange.StartPos.Line));
    end;
  end;
  mDescendants := TJSONArray.Create;
  AResult.AddPair('descendants', mDescendants);
  for mLocation in FInput.Index.Descendants(ASymbol.Name) do
  begin
    mDescendants.AddElement(Location(mLocation.Symbol.Name, mLocation.UnitName, mLocation.FileName,
      mLocation.Symbol.SelectionRange.StartPos.Line));
  end;
end;

function TDocBrowser.TypePage(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol): TJSONObject;
var
  mSymbol: TIndexSymbol;
  mMembers: TJSONArray;
  mItem: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', KindName(ASymbol));
  Result.AddPair('name', ASymbol.Name);
  Result.AddPair('unit', AUnit.UnitName);
  Result.AddPair('file', TDocCoverage.RelativePath(AUnit.SymbolFile(ASymbol), FInput.Root));
  Result.AddPair('line', TJSONNumber.Create(ASymbol.SelectionRange.StartPos.Line + 1));
  AddPageHead(Result, AUnit, ASymbol);
  AddHierarchy(Result, AUnit, ASymbol);
  mMembers := TJSONArray.Create;
  Result.AddPair('members', mMembers);
  for mSymbol in AUnit.Symbols do
  begin
    if Shown(mSymbol) and (mSymbol.Kind in cMemberKinds) and SameText(mSymbol.Container, ASymbol.Name) then
    begin
      mItem := ListItem(mSymbol);
      mMembers.AddElement(mItem);
    end;
  end;
end;

function TDocBrowser.MemberPage(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol): TJSONObject;
var
  mSymbol: TIndexSymbol;
  mOverloads: TJSONArray;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', KindName(ASymbol));
  Result.AddPair('name', ASymbol.Name);
  Result.AddPair('container', ASymbol.Container);
  Result.AddPair('unit', AUnit.UnitName);
  Result.AddPair('file', TDocCoverage.RelativePath(AUnit.SymbolFile(ASymbol), FInput.Root));
  Result.AddPair('line', TJSONNumber.Create(ASymbol.SelectionRange.StartPos.Line + 1));
  AddPageHead(Result, AUnit, ASymbol);
  mOverloads := TJSONArray.Create;
  Result.AddPair('overloads', mOverloads);
  for mSymbol in AUnit.Symbols do
  begin
    if Shown(mSymbol) and SameText(mSymbol.Container, ASymbol.Container) and SameText(mSymbol.Name, ASymbol.Name) and
      (mSymbol.SelectionRange.StartPos.Line <> ASymbol.SelectionRange.StartPos.Line) then
    begin
      mOverloads.AddElement(ListItem(mSymbol));
    end;
  end;
end;

function TDocBrowser.SymbolPage(const AUnitName, APath: string): TJSONObject;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
  mDot: Integer;
begin
  Result := nil;
  if not FindUnit(AUnitName, mUnit) then
  begin
    Exit;
  end;
  mDot := LastDelimiter('.', APath);
  if not FindSymbol(mUnit, Copy(APath, 1, mDot - 1), Copy(APath, mDot + 1, MaxInt), mSymbol) then
  begin
    Exit;
  end;
  if mSymbol.Kind in cTypeKinds then
  begin
    Result := TypePage(mUnit, mSymbol);
  end
  else
  begin
    Result := MemberPage(mUnit, mSymbol);
  end;
end;

function SearchItem(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol; const AMatch: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', ASymbol.Name);
  Result.AddPair('container', ASymbol.Container);
  Result.AddPair('unit', AUnit.UnitName);
  Result.AddPair('kind', TDocBrowser.KindName(ASymbol));
  Result.AddPair('match', AMatch);
  Result.AddPair('line', TJSONNumber.Create(ASymbol.SelectionRange.StartPos.Line + 1));
  if ASymbol.Summary <> '' then
  begin
    Result.AddPair('summary', ASymbol.Summary);
  end;
end;

function TDocBrowser.Search(const AQuery: string; ALimit: Integer): TJSONObject;
var
  mQuery: string;
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
  mNames, mDocs: TList<TJSONObject>;
  mResults: TJSONArray;
  mItem: TJSONObject;
  mCount: Integer;
begin
  Result := TJSONObject.Create;
  mResults := TJSONArray.Create;
  Result.AddPair('results', mResults);
  mQuery := Trim(AQuery);
  mCount := 0;
  mNames := TList<TJSONObject>.Create;
  mDocs := TList<TJSONObject>.Create;
  try
    if mQuery <> '' then
    begin
      for mUnit in FUnits do
      begin
        for mSymbol in mUnit.Symbols do
        begin
          if not Shown(mSymbol) or not (mSymbol.Kind in cTypeKinds + cMemberKinds + [TIndexSymbolKind.Routine]) then
          begin
            Continue;
          end;
          if ContainsText(mSymbol.Name, mQuery) then
          begin
            mNames.Add(SearchItem(mUnit, mSymbol, 'name'));
          end
          else if ContainsText(mSymbol.Summary, mQuery) then
          begin
            mDocs.Add(SearchItem(mUnit, mSymbol, 'doc'));
          end;
        end;
      end;
    end;
    mNames.AddRange(mDocs);
    mDocs.Clear;
    for mItem in mNames do
    begin
      if mCount < ALimit then
      begin
        mResults.AddElement(mItem);
      end
      else
      begin
        mItem.Free;
      end;
      Inc(mCount);
    end;
  finally
    mDocs.Free;
    mNames.Free;
  end;
  Result.AddPair('more', TJSONBool.Create(mCount > ALimit));
end;

end.
