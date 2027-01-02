/// <summary>Methodenaufrufe, die einen Record anlegen, für die Regeln zum Datenfluss.</summary>
/// <remarks>
/// Eine Methode bekommt einen Record oder old-style object als var-Self und kann ihn anlegen (Scanner.Init(…)); der
/// Kontrollflussgraph sieht das nicht. possibly-uninitialized und out-param-read schweigen deshalb für eine Variable,
/// auf der die Routine eine solche Methode aufruft: eine eigene, beim object auch eine geerbte aus derselben Unit, oder
/// die Methode eines Felds (Container.Bag.AddObject). Typen anderer Units kommen aus dem Index.
/// </remarks>
unit Rules.Internals.Builtin.Flow.RecordMethods;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Contract;

type
  /// <summary>Methoden der Record- und object-Typen, die eine Unit benutzt; je Prüfung der Unit ein Objekt.</summary>
  TFlowRecordMethods = class
  strict private
    FContext: TRuleContext;
    /// <summary>Methoden je Typname (Großbuchstaben): RecordMethods durchsucht die Typdeklarationen der Unit;
    /// je Variable gerufen wuchs das mit großen Klassen quadratisch.</summary>
    FMethods: TDictionary<string, TArray<string>>;
    /// <summary>Eigene, geerbte und Feldmethoden („Feld.Methode“) von ATypeName; nil, wenn es kein Record ist.
    /// </summary>
    function MethodsOf(const ATypeName: string): TArray<string>;
    /// <summary>Eigene und geerbte Methoden von ATypeName aus der Unit, sonst aus dem Index.</summary>
    function DirectMethodsOf(const ATypeName: string): TArray<string>;
    /// <summary>Methoden der Record-Felder von ATypeName als „Feld.Methode“.</summary>
    function FieldMethodsOf(const ATypeName: string): TArray<string>;
  public
    /// <summary>Für die Unit in AContext (mit Syntaxbaum).</summary>
    constructor Create(const AContext: TRuleContext);
    destructor Destroy; override;
    /// <summary>Ruft ABlock eine Methode des Record- oder object-Typs ATypeName auf der Variablen AName oder einem
    /// ihrer Record-Felder auf? Dann ist sie danach belegt. False für andere Typen.</summary>
    function Calls(ABlock: TSyntaxNode; const AName, ATypeName: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Index.Contract,
  Rules.Internals.Builtin.Flow.Shared,
  Rules.Internals.Trees;

/// <summary>Typname ohne Unit (Basis.TDok → TDok).</summary>
function ShortTypeName(const ATypeName: string): string;
begin
  Result := Copy(ATypeName, LastDelimiter('.', ATypeName) + 1, MaxInt);
end;

/// <summary>Namen der Methoden im Record-Rumpf ABody.</summary>
function RecordHeaderNames(ABody: TSyntaxNode): TArray<string>;
var
  mChild: Integer;
begin
  Result := nil;
  for mChild := 0 to ABody.ChildCount - 1 do
  begin
    if (ABody[mChild].Kind = TSyntaxKind.RoutineHeader) and (ABody[mChild].Name <> '') then
    begin
      Result := Result + [ABody[mChild].Name];
    end;
  end;
end;

/// <summary>Rumpf (RecordType bzw. ObjectType) des Record- oder object-Typs ATypeName aus dieser Unit; nil für
/// andere Typen. Ein old-style object bekommt Self wie ein Record als var-Parameter (E.Init legt E an).</summary>
function RecordBody(ARoot: TSyntaxNode; const ATypeName: string): TSyntaxNode;
var
  mTypeName: string;
  mDecl: TSyntaxNode;
begin
  Result := nil;
  mTypeName := ShortTypeName(ATypeName);
  mDecl := ARoot.Search(
    function(AVisited: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if AVisited.Kind = TSyntaxKind.RoutineDecl then
      begin
        Result := TSyntaxSearchStep.Skip;
      end
      else if (AVisited.Kind = TSyntaxKind.TypeDecl) and SameText(AVisited.Name, mTypeName) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end);
  if mDecl <> nil then
  begin
    Result := mDecl.FindChild(TSyntaxKind.RecordType);
    if Result = nil then
    begin
      Result := mDecl.FindChild(TSyntaxKind.ObjectType);
    end;
  end;
end;

/// <summary>Vorfahr des object-Rumpfs ABody (TKind = object(TBasis)); leer ohne Vorfahr und bei Records.
/// </summary>
function ObjectAncestor(ABody: TSyntaxNode): string;
var
  mAncestor: TSyntaxNode;
begin
  Result := '';
  mAncestor := ABody.FindChild(TSyntaxKind.TypeReference);
  if (ABody.Kind = TSyntaxKind.ObjectType) and (mAncestor <> nil) then
  begin
    Result := mAncestor.Name;
  end;
end;

/// <summary>Methoden eines Record- oder object-Typs ATypeName aus dieser Unit, beim object auch die geerbten
/// der Vorfahren dieser Unit; nil für andere Typen.</summary>
function RecordMethods(ARoot: TSyntaxNode; const ATypeName: string): TArray<string>;
const
  // Schutz gegen Zyklen in fehlerhaftem Quelltext (TA = object(TB); TB = object(TA)).
  cMaxAncestors = 32;
var
  mBody: TSyntaxNode;
  mTypeName: string;
  mDepth: Integer;
begin
  Result := nil;
  mTypeName := ATypeName;
  mDepth := 0;
  while (mTypeName <> '') and (mDepth < cMaxAncestors) do
  begin
    mBody := RecordBody(ARoot, mTypeName);
    mTypeName := '';
    if mBody <> nil then
    begin
      Result := Result + RecordHeaderNames(mBody);
      mTypeName := ObjectAncestor(mBody);
    end;
    Inc(mDepth);
  end;
end;

/// <summary>Methoden eines Record- oder object-Typs ATypeName aus einer anderen Unit (Index); nil ohne Index oder
/// für andere Typen. Mehrere gleichnamige Typen liefern alle ihre Methoden.</summary>
function IndexRecordMethods(const AIndex: ISymbolIndex; const ATypeName: string): TArray<string>;
var
  mShort: string;
  mLocation: TSymbolLocation;
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  Result := nil;
  if AIndex = nil then
  begin
    Exit;
  end;
  mShort := ShortTypeName(ATypeName);
  for mLocation in AIndex.FindSymbols(mShort) do
  begin
    if not (mLocation.Symbol.Kind in [TIndexSymbolKind.RecordType, TIndexSymbolKind.ObjectType]) or
      (mLocation.Symbol.Container <> '') or not AIndex.FindFile(mLocation.FileName, mUnit) then
    begin
      Continue;
    end;
    for mSymbol in mUnit.Symbols do
    begin
      if (mSymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_]) and
        SameText(mSymbol.Container, mShort) then
      begin
        Result := Result + [mSymbol.Name];
      end;
    end;
  end;
end;

/// <summary>Mitgliedszugriff X.Name mit genau einem Kind X.</summary>
function IsSingleMemberAccess(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.ChildCount = 1);
end;

/// <summary>Ruft ABlock auf AName eine der Methoden AMethods auf?</summary>
function CallsOneOf(ABlock: TSyntaxNode; const AName: string; const AMethods: TArray<string>): Boolean;
var
  mName: string;
  mMethods: TArray<string>;
begin
  if AMethods = nil then
  begin
    Exit(False);
  end;
  mName := AName;
  mMethods := AMethods;
  Result := ABlock.Search(
    function(AVisited: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if not IsSingleMemberAccess(AVisited) then
      begin
        Exit;
      end;
      if IsName(AVisited[0], mName) and MatchText(AVisited.Name, mMethods) then
      begin
        Result := TSyntaxSearchStep.Found;
      end
      // Methode eines Record-Felds (Container.Bag.AddObject): Einträge „Feld.Methode“.
      else if IsSingleMemberAccess(AVisited[0]) and IsName(AVisited[0][0], mName) and
        MatchText(AVisited[0].Name + '.' + AVisited.Name, mMethods) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

{ TFlowRecordMethods }

constructor TFlowRecordMethods.Create(const AContext: TRuleContext);
begin
  inherited Create;
  FContext := AContext;
  FMethods := TDictionary<string, TArray<string>>.Create;
end;

destructor TFlowRecordMethods.Destroy;
begin
  FMethods.Free;
  inherited;
end;

function TFlowRecordMethods.MethodsOf(const ATypeName: string): TArray<string>;
var
  mKey: string;
begin
  mKey := UpperCase(ATypeName);
  if not FMethods.TryGetValue(mKey, Result) then
  begin
    Result := DirectMethodsOf(ATypeName) + FieldMethodsOf(ATypeName);
    FMethods.Add(mKey, Result);
  end;
end;

function TFlowRecordMethods.DirectMethodsOf(const ATypeName: string): TArray<string>;
begin
  Result := RecordMethods(FContext.Tree.Root, ATypeName);
  // Record aus einer anderen Unit (TDisposables aus UMemory): Methoden aus dem Index.
  if Result = nil then
  begin
    Result := IndexRecordMethods(FContext.Index, ATypeName);
  end;
end;

/// <summary>Methoden der Record-Felder eines Records dieser Unit als „Feld.Methode“: Container.Bag.AddObject
/// bekommt das Feld als var-Self wie ein Aufruf auf dem Record selbst. Eine Ebene tief.</summary>
function TFlowRecordMethods.FieldMethodsOf(const ATypeName: string): TArray<string>;
var
  mBody, mField, mType: TSyntaxNode;
  mIndex: Integer;
  mMethods: TArray<string>;
  mFieldName, mMethod: string;
begin
  Result := nil;
  mBody := RecordBody(FContext.Tree.Root, ATypeName);
  if mBody = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mBody.ChildCount - 1 do
  begin
    mField := mBody[mIndex];
    mType := mField.FindChild(TSyntaxKind.TypeReference);
    if (mField.Kind <> TSyntaxKind.Field) or (mType = nil) or SameText(mType.Name, ATypeName) then
    begin
      Continue;
    end;
    mMethods := DirectMethodsOf(mType.Name);
    for mFieldName in mField.Name.Split([',']) do
    begin
      for mMethod in mMethods do
      begin
        Result := Result + [mFieldName.Trim + '.' + mMethod];
      end;
    end;
  end;
end;

function TFlowRecordMethods.Calls(ABlock: TSyntaxNode; const AName, ATypeName: string): Boolean;
begin
  Result := CallsOneOf(ABlock, AName, MethodsOf(ATypeName));
end;

end.
