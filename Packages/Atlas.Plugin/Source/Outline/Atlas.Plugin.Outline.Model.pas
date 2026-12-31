/// <summary>Gliederungsfenster ohne VCL und OTA: Knoten aus documentSymbol, Filter und Kategorien.</summary>
/// <remarks>
/// Gliederungsfenster (#537), Kern ohne VCL und OTA:
/// - FromJson liest die Antwort von textDocument/documentSymbol samt der
///   Atlas-Angaben ("atlas": Sichtbarkeit, Klassenmitglied, override, virtual,
///   abstract, nicht implementiert) in eine flache Liste mit Eltern und Tiefe.
///   Die Unit selbst entfällt, interface und implementation bleiben Abschnitte.
/// - Rümpfe von Methoden (TFoo.Bar) und Rümpfe von Routinen, die im interface
///   deklariert sind, sind verborgen: Sie gehören zu ihrer Deklaration (Body),
///   und der Cursor in ihnen hebt die Deklaration hervor (NodeAt). Lokale
///   Routinen stehen unter ihrer Methode bzw. Routine; Typen und übrige
///   Deklarationen in Rümpfen erscheinen nicht.
/// - Rows filtert unscharf nach Namen, nach Sichtbarkeit, nach Art und nach
///   einer Auswahl von Knoten (#2576) und sortiert in Quelltextreihenfolge oder
///   alphabetisch. Eltern von Treffern bleiben als Rahmen stehen. Die Ordnung
///   „Aufrufe“ (#2580) baut das Gliederungsfenster aus diesen Zeilen; hier gilt
///   sie wie Quelltext.
/// </remarks>
unit Atlas.Plugin.Outline.Model;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Outline.Contract;

type
{$SCOPEDENUMS ON}
  TAtlasOutlineSort = (Source, Alphabetical, Calls);
  /// <summary>Node: Eintrag des Knotens; Reference: Verweis auf einen Eintrag, der weiter oben steht (#2580);
  /// Data: Kopfzeile „Daten“ unter dem Typ Node (#2580); Extra: Zeile ohne eigenen Knoten unter dem Typ Node,
  /// beschrieben vom Eintrag Extra der Gliederung (geerbte Mitglieder, #2581).</summary>
  TAtlasOutlineRowKind = (Node, Reference, Data, Extra);
  /// <summary>Änderung eines Eintrags gegenüber der Vergleichsbasis (#2576): keine bzw. unbekannt, neu,
  /// geändert.</summary>
  TAtlasOutlineChange = (None, Added, Modified);
{$SCOPEDENUMS OFF}
  /// <summary>Sichtbarkeit, Kategorie und Knoten liegen in Atlas.Plugin.Outline.Contract.</summary>
  TAtlasOutlineVisibility = Atlas.Plugin.Outline.Contract.TAtlasOutlineVisibility;
  TAtlasOutlineCategory = Atlas.Plugin.Outline.Contract.TAtlasOutlineCategory;
  TAtlasOutlineVisibilities = Atlas.Plugin.Outline.Contract.TAtlasOutlineVisibilities;
  TAtlasOutlineCategories = Atlas.Plugin.Outline.Contract.TAtlasOutlineCategories;
  TAtlasOutlineNode = Atlas.Plugin.Outline.Contract.TAtlasOutlineNode;
  TAtlasOutlineNodes = Atlas.Plugin.Outline.Contract.TAtlasOutlineNodes;

  TAtlasOutlineRow = record
    Node: Integer;
    Depth: Integer;
    /// <summary>Erfüllt den Filter selbst; False bei Eltern, die nur als Rahmen stehen.</summary>
    Matched: Boolean;
    Kind: TAtlasOutlineRowKind;
    /// <summary>Bei Kind Extra: Index der beschreibenden Zeile; sonst -1 bzw. 0.</summary>
    Extra: Integer;
    /// <summary>Punkt vor dem Namen (#2576); None, solange niemand die Änderungen einträgt.</summary>
    Change: TAtlasOutlineChange;
  end;

  TAtlasOutlineFilter = record
    Text: string;
    Visibilities: TAtlasOutlineVisibilities;
    Categories: TAtlasOutlineCategories;
    /// <summary>Je Knoten: Darf er Treffer sein (#2576)? nil ohne diesen Filter; fehlende Knoten sind keine
    /// Treffer.</summary>
    Only: TArray<Boolean>;
    /// <summary>Kein Filter: alle Sichtbarkeiten und Arten, kein Text, alle Knoten.</summary>
    class function All: TAtlasOutlineFilter; static;
    /// <summary>Sind alle Sichtbarkeiten des Filters gewählt?</summary>
    function AllVisibilities: Boolean;
    /// <summary>Sind alle Arten gewählt?</summary>
    function AllCategories: Boolean;
    /// <summary>Sucht der Filter bestimmte Einträge (Suchtext, Auswahl von Knoten)? Dann ist die Gliederung ganz
    /// aufgeklappt und zeigt nur eigene Treffer.</summary>
    function Narrows: Boolean;
    /// <summary>Darf der Knoten AIndex nach Only Treffer sein?</summary>
    function Allows(AIndex: Integer): Boolean;
  end;

  TAtlasOutline = class
  public const
    /// <summary>Sichtbarkeiten, die der Filter anbietet (strict zählt zur einfachen).</summary>
    cFilterVisibilities: array[0..3] of TAtlasOutlineVisibility = (TAtlasOutlineVisibility.Private,
      TAtlasOutlineVisibility.Protected, TAtlasOutlineVisibility.Public, TAtlasOutlineVisibility.Published);
    /// <summary>Schlüsselwörter der Sichtbarkeiten, klein; leer bei None.</summary>
    cVisibilityNames: array[TAtlasOutlineVisibility] of string = ('', 'strict private', 'private',
      'strict protected', 'protected', 'public', 'published');
  public
    /// <summary>Sichtbarkeit zum Schlüsselwort AText (automated gilt wie public); None bei unbekanntem Text.</summary>
    class function VisibilityOf(const AText: string): TAtlasOutlineVisibility; static;
    /// <summary>Art des Knotens zur Symbolart AKind des LSP; Methoden in Typen (AInType) sind Method, sonst
    /// Routine.</summary>
    class function CategoryOf(AKind: Integer; AInType: Boolean): TAtlasOutlineCategory; static;
    /// <summary>Knoten aus der Antwort von documentSymbol; leer bei nil oder ohne Symbole.</summary>
    class function FromJson(const AResponse: TJSONValue): TAtlasOutlineNodes; static;
    /// <summary>Sichtbare Zeilen in Baumreihenfolge; lokale Routinen unter ihrer Methode bzw. Routine.</summary>
    class function Rows(const ANodes: TAtlasOutlineNodes; const AFilter: TAtlasOutlineFilter;
      ASort: TAtlasOutlineSort): TArray<TAtlasOutlineRow>; static;
    /// <summary>Innerster sichtbarer Knoten an der Stelle (0-basiert): lokale Routine, im Rumpf einer Methode
    /// deren Deklaration; -1 außerhalb.</summary>
    class function NodeAt(const ANodes: TAtlasOutlineNodes; ALine, ACharacter: Integer): Integer; static;
    /// <summary>Zeichen vor dem Namen für die Sichtbarkeit (−, #, +, ◆); leer ohne.</summary>
    class function VisibilityMark(AVisibility: TAtlasOutlineVisibility): string; static;
    /// <summary>Abschnitt der Unit (interface, implementation) statt eines Elements?</summary>
    class function IsSection(const ANode: TAtlasOutlineNode): Boolean; static;
    /// <summary>Lokale Routine: Routine im Rumpf einer Methode oder Routine (auch verschachtelt).</summary>
    class function IsLocalRoutine(const ANodes: TAtlasOutlineNodes; ANode: Integer): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Completion.Matching;

const
  cKindModule = 2;
  cKindNamespace = 3;
  cKindClass = 5;
  cKindMethod = 6;
  cKindProperty = 7;
  cKindField = 8;
  cKindConstructor = 9;
  cKindEnum = 10;
  cKindInterface = 11;
  cKindFunction = 12;
  cKindVariable = 13;
  cKindConstant = 14;
  cKindObject = 19;
  cKindEnumMember = 22;
  cKindStruct = 23;
  cKindTypeParameter = 26;

function IsRoutineKind(AKind: Integer): Boolean;
begin
  Result := (AKind = cKindMethod) or (AKind = cKindConstructor) or (AKind = cKindFunction);
end;

function IsTypeKind(AKind: Integer): Boolean;
begin
  Result := (AKind = cKindClass) or (AKind = cKindEnum) or (AKind = cKindInterface) or (AKind = cKindObject) or
    (AKind = cKindStruct) or (AKind = cKindTypeParameter);
end;

{ TAtlasOutlineFilter }

class function TAtlasOutlineFilter.All: TAtlasOutlineFilter;
begin
  Result.Text := '';
  Result.Visibilities := [Low(TAtlasOutlineVisibility)..High(TAtlasOutlineVisibility)];
  Result.Categories := [Low(TAtlasOutlineCategory)..High(TAtlasOutlineCategory)];
  Result.Only := nil;
end;

function TAtlasOutlineFilter.AllVisibilities: Boolean;
var
  mVisibility: TAtlasOutlineVisibility;
begin
  for mVisibility in TAtlasOutline.cFilterVisibilities do
  begin
    if not (mVisibility in Visibilities) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

function TAtlasOutlineFilter.AllCategories: Boolean;
begin
  Result := Categories = [Low(TAtlasOutlineCategory)..High(TAtlasOutlineCategory)];
end;

function TAtlasOutlineFilter.Narrows: Boolean;
begin
  Result := (Text <> '') or (Only <> nil);
end;

function TAtlasOutlineFilter.Allows(AIndex: Integer): Boolean;
begin
  Result := (Only = nil) or ((AIndex <= High(Only)) and Only[AIndex]);
end;

{ TAtlasOutline }

class function TAtlasOutline.VisibilityOf(const AText: string): TAtlasOutlineVisibility;
var
  mText: string;
  mVisibility: TAtlasOutlineVisibility;
begin
  mText := LowerCase(Trim(AText));
  // automated gilt wie public.
  if mText = 'automated' then
  begin
    Exit(TAtlasOutlineVisibility.Public);
  end;
  for mVisibility := Low(TAtlasOutlineVisibility) to High(TAtlasOutlineVisibility) do
  begin
    if cVisibilityNames[mVisibility] = mText then
    begin
      Exit(mVisibility);
    end;
  end;
  Result := TAtlasOutlineVisibility.None;
end;

class function TAtlasOutline.CategoryOf(AKind: Integer; AInType: Boolean): TAtlasOutlineCategory;
begin
  case AKind of
    cKindModule, cKindNamespace:
      Result := TAtlasOutlineCategory.Section;
    cKindField:
      Result := TAtlasOutlineCategory.Field;
    cKindProperty:
      Result := TAtlasOutlineCategory.PropertyDecl;
    cKindConstant:
      Result := TAtlasOutlineCategory.Constant;
    cKindVariable:
      Result := TAtlasOutlineCategory.Variable;
    cKindEnumMember:
      Result := TAtlasOutlineCategory.EnumMember;
    cKindMethod, cKindConstructor, cKindFunction:
      if AInType then
      begin
        Result := TAtlasOutlineCategory.Method;
      end
      else
      begin
        Result := TAtlasOutlineCategory.Routine;
      end;
  else
    if IsTypeKind(AKind) then
    begin
      Result := TAtlasOutlineCategory.TypeDecl;
    end
    else
    begin
      Result := TAtlasOutlineCategory.Variable;
    end;
  end;
end;

class function TAtlasOutline.VisibilityMark(AVisibility: TAtlasOutlineVisibility): string;
begin
  case AVisibility of
    TAtlasOutlineVisibility.StrictPrivate, TAtlasOutlineVisibility.Private:
      Result := '−';
    TAtlasOutlineVisibility.StrictProtected, TAtlasOutlineVisibility.Protected:
      Result := '#';
    TAtlasOutlineVisibility.Public:
      Result := '+';
    TAtlasOutlineVisibility.Published:
      Result := '◆';
  else
    Result := '';
  end;
end;

class function TAtlasOutline.IsSection(const ANode: TAtlasOutlineNode): Boolean;
begin
  Result := (ANode.Kind = cKindNamespace) or (ANode.Category = TAtlasOutlineCategory.Section);
end;

/// <summary>Methode oder Routine?</summary>
function IsRoutineNode(const ANode: TAtlasOutlineNode): Boolean;
begin
  Result := ANode.Category in [TAtlasOutlineCategory.Method, TAtlasOutlineCategory.Routine];
end;

class function TAtlasOutline.IsLocalRoutine(const ANodes: TAtlasOutlineNodes; ANode: Integer): Boolean;
var
  mParent: Integer;
begin
  Result := False;
  if (ANode < 0) or (ANode > High(ANodes)) or not ANodes[ANode].InBody or not IsRoutineNode(ANodes[ANode]) then
  begin
    Exit;
  end;
  mParent := ANodes[ANode].Parent;
  Result := (mParent >= 0) and IsRoutineNode(ANodes[mParent]);
end;

type
  TOutlineReader = class
  private
    FNodes: TList<TAtlasOutlineNode>;
    procedure Add(const AItems: TJSONValue; AParent, ADepth: Integer; AInType: Boolean);
    function OwnerName(ANode: Integer): string;
    function IsInterfaceRoutine(ANode: Integer): Boolean;
    function IsBody(ANode: Integer): Boolean;
    function Declares(AOther, AIndex: Integer; const AShort, AOwner: string): Boolean;
    procedure Connect(AIndex, AOther: Integer);
    procedure LinkBody(AIndex, AWanted: Integer; ACandidates: TList<Integer>);
    function RoutineDeclarations: TObjectDictionary<string, TList<Integer>>;
    procedure Link;
  public
    constructor Create;
    destructor Destroy; override;
    function Read(const AResponse: TJSONValue): TAtlasOutlineNodes;
  end;

{ TOutlineReader }

constructor TOutlineReader.Create;
begin
  inherited Create;
  FNodes := TList<TAtlasOutlineNode>.Create;
end;

destructor TOutlineReader.Destroy;
begin
  FNodes.Free;
  inherited Destroy;
end;

/// <summary>Zusätze von Atlas (Sichtbarkeit, Klassenmitglied, Direktiven, Bedingung) aus AEntry.atlas.</summary>
procedure ReadExtras(const AEntry: TJSONObject; var ANode: TAtlasOutlineNode);
var
  mExtras: TJSONObject;
begin
  if not (AEntry.GetValue('atlas') is TJSONObject) then
  begin
    Exit;
  end;
  mExtras := TJSONObject(AEntry.GetValue('atlas'));
  ANode.Visibility := TAtlasOutline.VisibilityOf(mExtras.GetValue<string>('visibility', ''));
  ANode.ClassMember := mExtras.GetValue<Boolean>('classMember', False);
  ANode.IsOverride := mExtras.GetValue<Boolean>('override', False);
  ANode.IsVirtual := mExtras.GetValue<Boolean>('virtual', False);
  ANode.IsAbstract := mExtras.GetValue<Boolean>('abstract', False);
  ANode.Unimplemented := mExtras.GetValue<Boolean>('unimplemented', False);
  ANode.Condition := mExtras.GetValue<string>('condition', '');
end;

/// <summary>Eintrag AEntry als Knoten unter AParent in Tiefe ADepth (ohne InBody und Hidden).</summary>
function NodeOf(const AEntry: TJSONObject; AParent, ADepth: Integer; AInType: Boolean): TAtlasOutlineNode;
begin
  Result := Default(TAtlasOutlineNode);
  Result.Name := AEntry.GetValue<string>('name', '');
  Result.Detail := AEntry.GetValue<string>('detail', '');
  Result.Kind := AEntry.GetValue<Integer>('kind', 0);
  Result.Category := TAtlasOutline.CategoryOf(Result.Kind, AInType);
  Result.StartLine := AEntry.GetValue<Integer>('range.start.line', 0);
  Result.StartCharacter := AEntry.GetValue<Integer>('range.start.character', 0);
  Result.EndLine := AEntry.GetValue<Integer>('range.end.line', Result.StartLine);
  Result.EndCharacter := AEntry.GetValue<Integer>('range.end.character', Result.StartCharacter);
  Result.NameLine := AEntry.GetValue<Integer>('selectionRange.start.line', Result.StartLine);
  Result.NameCharacter := AEntry.GetValue<Integer>('selectionRange.start.character', Result.StartCharacter);
  Result.Parent := AParent;
  Result.Depth := ADepth;
  Result.Declaration := -1;
  Result.Body := -1;
  ReadExtras(AEntry, Result);
end;

procedure TOutlineReader.Add(const AItems: TJSONValue; AParent, ADepth: Integer; AInType: Boolean);
var
  mItem: TJSONValue;
  mEntry: TJSONObject;
  mNode: TAtlasOutlineNode;
  mIndex: Integer;
begin
  if not (AItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AItems) do
  begin
    if not (mItem is TJSONObject) then
    begin
      Continue;
    end;
    mEntry := TJSONObject(mItem);
    // Die Unit selbst ist kein Eintrag; ihre Kinder stehen oben.
    if (mEntry.GetValue<Integer>('kind', 0) = cKindModule) and (AParent < 0) then
    begin
      Add(mEntry.GetValue('children'), -1, 0, False);
      Continue;
    end;
    mNode := NodeOf(mEntry, AParent, ADepth, AInType);
    // Rümpfe mit Deklaration verbirgt Link; was in Rümpfen steht, ist immer verborgen.
    mNode.InBody := (AParent >= 0) and (FNodes[AParent].InBody or (IsRoutineKind(FNodes[AParent].Kind) and
      not AInType));
    mNode.Hidden := mNode.InBody;
    mIndex := FNodes.Add(mNode);
    // Inhalt von Rümpfen: verborgen; lokale Routinen zeigt Rows unter ihrer Routine.
    Add(mEntry.GetValue('children'), mIndex, ADepth + 1, IsTypeKind(mNode.Kind) and (mNode.Kind <> cKindEnum));
  end;
end;

/// <summary>Name ohne Besitzer und Besitzer: "TFoo.Bar" → Bar, TFoo; nur der letzte Teil des Besitzers zählt.</summary>
procedure SplitName(const AName: string; out AShort, AOwner: string);
var
  mDot: Integer;
begin
  mDot := LastDelimiter('.', AName);
  AShort := Copy(AName, mDot + 1, MaxInt);
  AOwner := '';
  if mDot > 0 then
  begin
    AOwner := Copy(AName, 1, mDot - 1);
    mDot := LastDelimiter('.', AOwner);
    AOwner := Copy(AOwner, mDot + 1, MaxInt);
  end;
end;

function TOutlineReader.OwnerName(ANode: Integer): string;
begin
  Result := '';
  if (ANode >= 0) and (FNodes[ANode].Parent >= 0) and (FNodes[FNodes[ANode].Parent].Category =
    TAtlasOutlineCategory.TypeDecl) then
  begin
    Result := FNodes[FNodes[ANode].Parent].Name;
  end;
end;

function TOutlineReader.IsInterfaceRoutine(ANode: Integer): Boolean;
begin
  Result := (FNodes[ANode].Category = TAtlasOutlineCategory.Routine) and (FNodes[ANode].Parent >= 0) and
    (FNodes[FNodes[ANode].Parent].Kind = cKindNamespace) and SameText(FNodes[FNodes[ANode].Parent].Name, 'interface');
end;

/// <summary>Rumpf: Routine außerhalb von Typen und Rümpfen, die nicht im interface deklariert ist
/// (implementation-Abschnitt oder program).</summary>
function TOutlineReader.IsBody(ANode: Integer): Boolean;
begin
  Result := not FNodes[ANode].InBody and (FNodes[ANode].Category = TAtlasOutlineCategory.Routine) and
    not IsInterfaceRoutine(ANode);
end;

/// <summary>Ob AOther eine Deklaration ist, zu der der Rumpf AIndex (Name AShort, Besitzer AOwner) passen kann.
/// </summary>
function TOutlineReader.Declares(AOther, AIndex: Integer; const AShort, AOwner: string): Boolean;
begin
  Result := False;
  if (AOther = AIndex) or FNodes[AOther].Hidden or IsBody(AOther) or not IsRoutineKind(FNodes[AOther].Kind) or
    not SameText(FNodes[AOther].Name, AShort) then
  begin
    Exit;
  end;
  if AOwner <> '' then
  begin
    Result := SameText(OwnerName(AOther), AOwner);
  end
  else
  begin
    Result := IsInterfaceRoutine(AOther);
  end;
end;

/// <summary>Rumpf AIndex an Deklaration AOther binden.</summary>
procedure TOutlineReader.Connect(AIndex, AOther: Integer);
var
  mNode: TAtlasOutlineNode;
begin
  mNode := FNodes[AIndex];
  mNode.Hidden := True;
  mNode.Declaration := AOther;
  FNodes[AIndex] := mNode;
  mNode := FNodes[AOther];
  mNode.Body := AIndex;
  // Steht nur der Rumpf in einem Zweig (#845), zeigt die Deklaration dessen Bedingung.
  if mNode.Condition = '' then
  begin
    mNode.Condition := FNodes[AIndex].Condition;
  end;
  FNodes[AOther] := mNode;
end;

/// <summary>Rumpf AIndex der AWanted-ten (ab 0) Deklaration gleichen Namens aus ACandidates zuordnen (Überladungen
/// in Reihenfolge); ACandidates: Routinen außerhalb von Rümpfen mit dem kurzen Namen, aufsteigend, nil ohne.
/// </summary>
procedure TOutlineReader.LinkBody(AIndex, AWanted: Integer; ACandidates: TList<Integer>);
var
  mOther, mCount: Integer;
  mShort, mOwner: string;
begin
  if ACandidates = nil then
  begin
    Exit;
  end;
  SplitName(FNodes[AIndex].Name, mShort, mOwner);
  mCount := 0;
  for mOther in ACandidates do
  begin
    if not Declares(mOther, AIndex, mShort, mOwner) then
    begin
      Continue;
    end;
    if mCount = AWanted then
    begin
      Connect(AIndex, mOther);
      Exit;
    end;
    Inc(mCount);
  end;
end;

/// <summary>Routinen außerhalb von Rümpfen je Name (groß), aufsteigend; der Aufrufer gibt die Tabelle frei.
/// </summary>
function TOutlineReader.RoutineDeclarations: TObjectDictionary<string, TList<Integer>>;
var
  mIndex: Integer;
  mCandidates: TList<Integer>;
begin
  Result := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  for mIndex := 0 to FNodes.Count - 1 do
  begin
    if not IsBody(mIndex) and IsRoutineKind(FNodes[mIndex].Kind) then
    begin
      if not Result.TryGetValue(UpperCase(FNodes[mIndex].Name), mCandidates) then
      begin
        mCandidates := TList<Integer>.Create;
        Result.Add(UpperCase(FNodes[mIndex].Name), mCandidates);
      end;
      mCandidates.Add(mIndex);
    end;
  end;
end;

procedure TOutlineReader.Link;
var
  mIndex, mOrdinal: Integer;
  mShort, mOwner: string;
  // Rümpfe je Name bisher (für die Stelle unter gleichnamigen) und mögliche Deklarationen je kurzem Namen: Je
  // Rumpf über alle Knoten zu laufen wuchs quadratisch mit der Unit.
  mBodies: TDictionary<string, Integer>;
  mDeclarations: TObjectDictionary<string, TList<Integer>>;
  mCandidates: TList<Integer>;
begin
  mBodies := TDictionary<string, Integer>.Create;
  mDeclarations := RoutineDeclarations;
  try
    for mIndex := 0 to FNodes.Count - 1 do
    begin
      if IsBody(mIndex) then
      begin
        if not mBodies.TryGetValue(UpperCase(FNodes[mIndex].Name), mOrdinal) then
        begin
          mOrdinal := 0;
        end;
        mBodies.AddOrSetValue(UpperCase(FNodes[mIndex].Name), mOrdinal + 1);
        SplitName(FNodes[mIndex].Name, mShort, mOwner);
        if not mDeclarations.TryGetValue(UpperCase(mShort), mCandidates) then
        begin
          mCandidates := nil;
        end;
        LinkBody(mIndex, mOrdinal, mCandidates);
      end;
    end;
  finally
    mDeclarations.Free;
    mBodies.Free;
  end;
end;

function TOutlineReader.Read(const AResponse: TJSONValue): TAtlasOutlineNodes;
begin
  FNodes.Clear;
  Add(AResponse, -1, 0, False);
  Link;
  Result := FNodes.ToArray;
end;

class function TAtlasOutline.FromJson(const AResponse: TJSONValue): TAtlasOutlineNodes;
var
  mReader: TOutlineReader;
begin
  mReader := TOutlineReader.Create;
  try
    Result := mReader.Read(AResponse);
  finally
    mReader.Free;
  end;
end;

function SimpleVisibility(AVisibility: TAtlasOutlineVisibility): TAtlasOutlineVisibility;
begin
  case AVisibility of
    TAtlasOutlineVisibility.StrictPrivate:
      Result := TAtlasOutlineVisibility.Private;
    TAtlasOutlineVisibility.StrictProtected:
      Result := TAtlasOutlineVisibility.Protected;
  else
    Result := AVisibility;
  end;
end;

/// <summary>Eltern in der Liste: lokale Routinen eines verborgenen Rumpfs stehen unter dessen Deklaration.
/// </summary>
function ListParent(const ANodes: TAtlasOutlineNodes; ANode: Integer): Integer;
begin
  Result := ANodes[ANode].Parent;
  if TAtlasOutline.IsLocalRoutine(ANodes, ANode) and ANodes[Result].Hidden and
    (ANodes[Result].Declaration >= 0) then
  begin
    Result := ANodes[Result].Declaration;
  end;
end;

function Matches(const ANodes: TAtlasOutlineNodes; AIndex: Integer; const AFilter: TAtlasOutlineFilter): Boolean;
var
  mNode: TAtlasOutlineNode;
begin
  Result := False;
  mNode := ANodes[AIndex];
  // Verborgen bleiben Rümpfe und der übrige Inhalt von Rümpfen, nicht die lokalen Routinen.
  if (mNode.Hidden and not TAtlasOutline.IsLocalRoutine(ANodes, AIndex)) or
    (mNode.Category = TAtlasOutlineCategory.Section) then
  begin
    Exit;
  end;
  if not (mNode.Category in AFilter.Categories) or not AFilter.Allows(AIndex) then
  begin
    Exit;
  end;
  // Mit Sichtbarkeitsfilter zählen nur Mitglieder von Typen.
  if not AFilter.AllVisibilities and not (SimpleVisibility(mNode.Visibility) in AFilter.Visibilities) then
  begin
    Exit;
  end;
  Result := (AFilter.Text = '') or (TAtlasCompletionMatcher.Score(AFilter.Text, mNode.Name) <>
    TAtlasCompletionMatcher.cNoMatch);
end;

/// <summary>Kinder jedes Knotens in AChildren, Knoten ohne Eltern in ARoots.</summary>
procedure LinkChildren(const ANodes: TAtlasOutlineNodes; const AChildren: TArray<TList<Integer>>;
  ARoots: TList<Integer>);
var
  mIndex, mParent: Integer;
begin
  for mIndex := 0 to High(ANodes) do
  begin
    mParent := ListParent(ANodes, mIndex);
    if mParent < 0 then
    begin
      ARoots.Add(mIndex);
    end
    else
    begin
      AChildren[mParent].Add(mIndex);
    end;
  end;
end;

/// <summary>Treffer in AHit, Treffer und ihre Eltern in AKeep; Abschnitte so nur mit Inhalt.</summary>
procedure MarkHits(const ANodes: TAtlasOutlineNodes; const AFilter: TAtlasOutlineFilter;
  const AKeep, AHit: TArray<Boolean>);
var
  mIndex, mParent: Integer;
begin
  for mIndex := 0 to High(ANodes) do
  begin
    if not Matches(ANodes, mIndex, AFilter) then
    begin
      Continue;
    end;
    AHit[mIndex] := True;
    mParent := mIndex;
    while (mParent >= 0) and not AKeep[mParent] do
    begin
      AKeep[mParent] := True;
      mParent := ListParent(ANodes, mParent);
    end;
  end;
end;

class function TAtlasOutline.Rows(const ANodes: TAtlasOutlineNodes; const AFilter: TAtlasOutlineFilter;
  ASort: TAtlasOutlineSort): TArray<TAtlasOutlineRow>;
var
  mChildren: TArray<TList<Integer>>;
  mRoots: TList<Integer>;
  mKeep: TArray<Boolean>;
  mHit: TArray<Boolean>;
  mIndex: Integer;
  mOutput: TList<TAtlasOutlineRow>;
  mComparer: IComparer<Integer>;
  mNodes: TAtlasOutlineNodes;

  procedure Emit(AList: TList<Integer>; ADepth: Integer);
  var
    mOrdered: TArray<Integer>;
    mItem: Integer;
    mRow: TAtlasOutlineRow;
  begin
    mOrdered := AList.ToArray;
    // Abschnitte (interface, implementation) bleiben in ihrer Reihenfolge.
    if (ASort = TAtlasOutlineSort.Alphabetical) and (Length(mOrdered) > 1) and
      (ANodes[mOrdered[0]].Category <> TAtlasOutlineCategory.Section) then
    begin
      TArray.Sort<Integer>(mOrdered, mComparer);
    end;
    for mItem in mOrdered do
    begin
      if not mKeep[mItem] then
      begin
        Continue;
      end;
      mRow := Default(TAtlasOutlineRow);
      mRow.Node := mItem;
      mRow.Depth := ADepth;
      mRow.Matched := mHit[mItem];
      mOutput.Add(mRow);
      Emit(mChildren[mItem], ADepth + 1);
    end;
  end;

var
  mChild: TList<Integer>;
begin
  Result := nil;
  mNodes := ANodes;
  SetLength(mChildren, Length(ANodes));
  SetLength(mKeep, Length(ANodes));
  SetLength(mHit, Length(ANodes));
  mRoots := TList<Integer>.Create;
  mOutput := TList<TAtlasOutlineRow>.Create;
  try
    for mIndex := 0 to High(ANodes) do
    begin
      mChildren[mIndex] := TList<Integer>.Create;
    end;
    LinkChildren(ANodes, mChildren, mRoots);
    MarkHits(ANodes, AFilter, mKeep, mHit);
    mComparer := TComparer<Integer>.Construct(
      function(const A, B: Integer): Integer
      begin
        Result := CompareText(mNodes[A].Name, mNodes[B].Name);
        if Result = 0 then
        begin
          Result := A - B;
        end;
      end);
    Emit(mRoots, 0);
    Result := mOutput.ToArray;
  finally
    for mChild in mChildren do
    begin
      mChild.Free;
    end;
    mRoots.Free;
    mOutput.Free;
  end;
end;

function Contains(const ANode: TAtlasOutlineNode; ALine, ACharacter: Integer): Boolean;
begin
  Result := ((ALine > ANode.StartLine) or ((ALine = ANode.StartLine) and (ACharacter >= ANode.StartCharacter))) and
    ((ALine < ANode.EndLine) or ((ALine = ANode.EndLine) and (ACharacter <= ANode.EndCharacter)));
end;

class function TAtlasOutline.NodeAt(const ANodes: TAtlasOutlineNodes; ALine, ACharacter: Integer): Integer;
var
  mIndex, mBest: Integer;
begin
  // Innerster Knoten: der späteste, der die Stelle enthält (Kinder stehen hinter ihren Eltern).
  mBest := -1;
  for mIndex := 0 to High(ANodes) do
  begin
    if (ANodes[mIndex].Category <> TAtlasOutlineCategory.Section) and Contains(ANodes[mIndex], ALine, ACharacter) then
    begin
      mBest := mIndex;
    end;
  end;
  // Inhalt eines Rumpfs: zur innersten lokalen Routine bzw. zum äußersten Rumpf, von dort zur Deklaration.
  while (mBest >= 0) and ANodes[mBest].InBody and not IsLocalRoutine(ANodes, mBest) do
  begin
    mBest := ANodes[mBest].Parent;
  end;
  if (mBest >= 0) and ANodes[mBest].Hidden and not IsLocalRoutine(ANodes, mBest) then
  begin
    mBest := ANodes[mBest].Declaration;
  end;
  Result := mBest;
end;

end.
