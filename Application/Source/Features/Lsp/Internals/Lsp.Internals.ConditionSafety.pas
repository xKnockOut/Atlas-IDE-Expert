/// <summary>Darf der Debugger einen Ausdruck beim Halt ohne Rückfrage auswerten (#3927)?</summary>
/// <remarks>
/// „Bedingung zerlegen“ wertet die Teile einer Bedingung im angehaltenen Programm aus. Ohne Klick darf das nur
/// geschehen, wenn dabei sicher kein Code des Programms läuft. Die Unit führt deshalb eine Liste dessen, was erlaubt
/// ist; alles andere ist unsicher, mit einem Grund:
///   - call: Aufruf, auch ohne Klammern, von Routinen, Methoden, Konstruktoren, Methodenreferenzen und
///     Funktionszeigern (sie rufen schon beim Lesen auf), über Interfaces und Varianten, inherited, as und die
///     Umwandlung von und nach Interfaces.
///   - getter: Property, die nicht direkt ein Feld liest, auch geerbt; indizierte und Default-Property.
///   - operator: Record mit class operator oder Variant als Wert.
///   - unknown: alles, was die Namensauflösung nicht sicher kennt: unbekannter Name oder Typ, Property ohne
///     feststellbares read, Typparameter, ein Name, den eine Unit oder ein Vorfahr ohne Quelltext verdecken kann,
///     und jeder Name eines with-Objekts (der Auswerter des Debuggers kennt den Bereich von with nicht).
///     Ausnahme Typnamen: Dass eine Unit ohne Quelltext sie verdecken kann, prüft die Unit nicht (uses Basis, Fremd:
///     beide haben TPunkt, bei Fremd ist X ein Getter; FPunkt.X gilt dann als safe). Sonst wäre hinter einer einzigen
///     .dcu in uses fast jedes Feld unknown. Vertretbar, weil das Plugin ohne Klick immer mit abgeschalteten
///     Seiteneffekten auswertet.
/// Erlaubt sind Variablen, Felder, Konstanten, Properties mit Feld, Elemente von Arrays und Strings, Ziele von
/// Zeigern, Operatoren auf solchen Werten, die Standardfunktionen aus cIntrinsics und Typumwandlungen. Ein Ausdruck
/// ist sicher, wenn alle seine Teile es sind.</remarks>
unit Lsp.Internals.ConditionSafety;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Internals.ConditionTypes;

type
  /// <summary>Urteil über einen Ausdruck.</summary>
  TLspConditionVerdict = record
    /// <summary>Warum er nur auf Klick auszuwerten ist (TLspConditionSafety.cCall …); '' = sicher.</summary>
    Reason: string;
    /// <summary>Literal, Konstante, Aufzählungswert oder Typname: Sein Wert steht schon im Quelltext.</summary>
    Constant: Boolean;
    /// <summary>Läuft beim Auswerten sicher kein Code des Programms?</summary>
    function Safe: Boolean;
  end;

  /// <summary>Beurteilt die Ausdrücke einer Datei; Gründe siehe Unit-Kopf.</summary>
  TLspConditionSafety = class
  public const
    cCall = 'call';
    cGetter = 'getter';
    cOperator = 'operator';
    cUnknown = 'unknown';
  private type
    /// <summary>Was ein Ausdruck bezeichnet: einen Wert oder nur einen Typ bzw. eine Unit vor dem Punkt.</summary>
    TRole = (rlValue, rlType, rlUnit);
    /// <summary>Ein gelesener Ausdruck: Der Wert selbst darf noch unbekannt sein (Assigned braucht ihn nicht).
    /// </summary>
    TReading = record
      /// <summary>Grund aus dem Weg zum Wert; '' ohne.</summary>
      Reason: string;
      /// <summary>Steht der Wert schon im Quelltext?</summary>
      Constant: Boolean;
      /// <summary>Wert, Typ oder Unit?</summary>
      Role: TRole;
      /// <summary>Typ des Werts bzw. der genannte Typ.</summary>
      Value: TLspValueType;
    end;
    /// <summary>Unit aus den uses-Listen in der Reihenfolge, in der Delphi sie durchsucht.</summary>
    TUsedUnit = record
      /// <summary>Name, bei Units im Index der volle (System.Classes statt Classes).</summary>
      Name: string;
      /// <summary>Steht sie im Index?</summary>
      Known: Boolean;
    end;
  private
    FResolver: TNameResolver;
    FTree: TSyntaxTree;
    FFileName: string;
    FTypes: TLspConditionTypes;
    // Je Knoten einmal: Jeder Teil einer Bedingung wird einzeln beurteilt, seine Unterteile stecken im Ganzen.
    FReadings: TDictionary<TSyntaxNode, TReading>;
    FUsedUnits: TArray<TUsedUnit>;
    /// <summary>Lesen ohne Annahme über den Typ des Ergebnisses; gemerkt je Knoten.</summary>
    function Read(ANode: TSyntaxNode): TReading;
    /// <summary>Lesen je nach Art des Knotens; nicht erlaubte Arten sind unknown.</summary>
    function ReadNode(ANode: TSyntaxNode): TReading;
    /// <summary>ANode als Wert, mit dem gerechnet, verglichen oder der gezeigt wird: Sein Typ muss bekannt sein und
    /// darf beim Lesen nichts aufrufen.</summary>
    function AsValue(ANode: TSyntaxNode): TReading;
    /// <summary>Einfacher Wert aus den Kindern von ANode, alle als Werte gelesen.</summary>
    function ReadOperands(ANode: TSyntaxNode): TReading;
    /// <summary>Zahl, Text oder nil; eine Include-Direktive an dieser Stelle ist unbekannt.</summary>
    function ReadLiteral(ANode: TSyntaxNode): TReading;
    /// <summary>Einzelner Name: Self, eingebauter Typ, Deklaration, Anfang eines Unit-Namens.</summary>
    function ReadIdentifier(ANode: TSyntaxNode): TReading;
    /// <summary>Self: Die Namensauflösung nennt dafür den Typ, gemeint ist der Wert.</summary>
    function ReadSelf(ANode: TSyntaxNode): TReading;
    /// <summary>Lesen der Deklaration ASymbol: Variable, Feld, Konstante, Property, Typ, Unit; Routinen sind
    /// Aufrufe.</summary>
    function ReadSymbol(const ASymbol: TResolvedSymbol): TReading;
    /// <summary>Property: nur mit read auf ein Feld sicher.</summary>
    function ReadProperty(const AProperty: TResolvedSymbol): TReading;
    /// <summary>A.B mit A als Wert, Typ oder Unit.</summary>
    function ReadMember(ANode: TSyntaxNode): TReading;
    /// <summary>Deklaration des Mitglieds ANode.Name; notfalls am selbst bestimmten Typ von AOwner (P.X mit
    /// P: ^TRec). Found False ohne.</summary>
    function MemberOf(ANode: TSyntaxNode; const AOwner: TReading): TResolvedSymbol;
    /// <summary>Aufruf mit Klammern: Typumwandlung, erlaubte Standardfunktion, sonst call.</summary>
    function ReadCall(ANode: TSyntaxNode): TReading;
    /// <summary>Typumwandlung von AArgument in den Typ ATarget.</summary>
    function ReadCast(ATarget: TReading; AArgument: TSyntaxNode): TReading;
    /// <summary>Meint der Aufruf ANode die Standardfunktion aus cIntrinsics und keine eigene Routine?</summary>
    function IsIntrinsic(ANode: TSyntaxNode): Boolean;
    /// <summary>Standardfunktion aus cIntrinsics mit ihrem einen Argument.</summary>
    function ReadIntrinsic(ANode: TSyntaxNode): TReading;
    /// <summary>A[I]: Element eines Arrays, Strings oder Zeigers; sonst Default-Property.</summary>
    function ReadIndex(ANode: TSyntaxNode): TReading;
    /// <summary>P^: Ziel eines Zeigers.</summary>
    function ReadDereference(ANode: TSyntaxNode): TReading;
    /// <summary>@X: Adresse einer Variablen, auch einer Methodenreferenz.</summary>
    function ReadAddress(ANode: TSyntaxNode): TReading;
    /// <summary>Operator mit zwei Operanden.</summary>
    function ReadBinary(ANode: TSyntaxNode): TReading;
    /// <summary>is und is not: links eine Klasse, rechts Klassentyp oder Klassenreferenz.</summary>
    function ReadTypeTest(ANode: TSyntaxNode): TReading;
    /// <summary>Kann der Bezeichner ANode etwas anderes meinen als ASymbol: ein Mitglied eines with-Objekts oder eines
    /// Vorfahren ohne Quelltext, eine Deklaration in einer Unit ohne Quelltext?</summary>
    function IsHidden(ANode: TSyntaxNode; const ASymbol: TResolvedSymbol): Boolean;
    /// <summary>Steht in A.B.C vor dem Namen an ANamePos ein Kommentar oder eine Direktive? Die Namensauflösung sieht
    /// die Kette davor dann nicht und nähme das gleichnamige Mitglied der eigenen Klasse.</summary>
    function IsInterrupted(ANode: TSyntaxNode; const ANamePos: TTextPosition): Boolean;
    /// <summary>Durchsucht Delphi vor der Unit von ASymbol eine Unit, die nicht im Index steht?</summary>
    function UnknownUnitBefore(const ASymbol: TResolvedSymbol): Boolean;
    /// <summary>Liest die uses-Listen der Datei in Suchreihenfolge (implementation vor interface, hinten vor vorn).
    /// </summary>
    procedure LoadUsedUnits;
  public
    /// <summary>AResolver und ATree gehören dem Aufrufer; der Baum bleibt bis zum Freigeben gepinnt.</summary>
    constructor Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string);
    destructor Destroy; override;
    /// <summary>Urteil über den Ausdruck ANode mit allen seinen Teilen.</summary>
    function Check(ANode: TSyntaxNode): TLspConditionVerdict;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.ExpressionText,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Semantics.StepCalls,
  Atlas.Common.Semantics.TypeKinds;

type
  TReading = TLspConditionSafety.TReading;

const
  /// <summary>Standardfunktionen, die der Debugger selbst rechnet und die kein Code des Programms sind.</summary>
  cIntrinsics: array[0..11] of string = ('Assigned', 'Length', 'High', 'Low', 'SizeOf', 'Ord', 'Chr', 'Odd', 'Succ',
    'Pred', 'Abs', 'Sqr');
  /// <summary>Arten mit Mitgliedern hinter dem Punkt.</summary>
  cObjects = [TResolvedTypeKind.Class_, TResolvedTypeKind.Object_, TResolvedTypeKind.Record_,
    TResolvedTypeKind.Interface_];

/// <summary>Unsicherer Ausdruck mit dem Grund AReason.</summary>
function Unsafe(const AReason: string): TReading;
begin
  Result := Default(TReading);
  Result.Reason := AReason;
end;

/// <summary>Sicher gelesener Wert des Typs AType.</summary>
function ValueOf(const AType: TLspValueType): TReading;
begin
  Result := Default(TReading);
  Result.Value := AType;
end;

/// <summary>Konstanter Wert des Typs AType.</summary>
function ConstantOf(const AType: TLspValueType): TReading;
begin
  Result := ValueOf(AType);
  Result.Constant := True;
end;

/// <summary>Ist ANode das Wort nil?</summary>
function IsNil(ANode: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  mNode := TSyntaxNodes.Unparen(ANode);
  Result := (mNode.Kind = TSyntaxKind.Literal) and SameText(mNode.Name, 'nil');
end;

/// <summary>Ist ANode das, was in A(B) vor der Klammer steht?</summary>
function IsCallTarget(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.Call) and (ANode.Parent[0] = ANode);
end;

{ TLspConditionVerdict }

function TLspConditionVerdict.Safe: Boolean;
begin
  Result := Reason = '';
end;

{ TLspConditionSafety }

constructor TLspConditionSafety.Create(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string);
begin
  inherited Create;
  FResolver := AResolver;
  FTree := ATree;
  FFileName := AFileName;
  FReadings := TDictionary<TSyntaxNode, TReading>.Create;
  FTypes := TLspConditionTypes.Create(AResolver, ATree, AFileName);
  FResolver.PinTree(FTree, FFileName);
  LoadUsedUnits;
end;

destructor TLspConditionSafety.Destroy;
begin
  if FTypes <> nil then
  begin
    FResolver.UnpinTree;
  end;
  FTypes.Free;
  FReadings.Free;
  inherited Destroy;
end;

procedure TLspConditionSafety.LoadUsedUnits;
var
  mUnit, mFound: TUnitIndex;
  mNames: TArray<string>;
  mIndex: Integer;
begin
  mUnit := FResolver.ExtractedUnit(FTree, FFileName);
  mNames := mUnit.InterfaceUses + mUnit.ImplementationUses;
  SetLength(FUsedUnits, Length(mNames));
  for mIndex := 0 to High(mNames) do
  begin
    FUsedUnits[mIndex].Name := mNames[High(mNames) - mIndex];
    FUsedUnits[mIndex].Known := FResolver.FindUnit(FUsedUnits[mIndex].Name, mFound);
    if FUsedUnits[mIndex].Known then
    begin
      FUsedUnits[mIndex].Name := mFound.UnitName;
    end;
  end;
end;

function TLspConditionSafety.Check(ANode: TSyntaxNode): TLspConditionVerdict;
var
  mReading: TReading;
begin
  FTypes.EnterScope(ANode);
  mReading := AsValue(ANode);
  Result.Reason := mReading.Reason;
  Result.Constant := mReading.Constant and (mReading.Reason = '');
end;

function TLspConditionSafety.Read(ANode: TSyntaxNode): TReading;
begin
  if not FReadings.TryGetValue(ANode, Result) then
  begin
    Result := ReadNode(ANode);
    FReadings.Add(ANode, Result);
  end;
end;

function TLspConditionSafety.ReadNode(ANode: TSyntaxNode): TReading;
begin
  Result := Unsafe(cUnknown);
  case ANode.Kind of
    TSyntaxKind.Literal:
      Result := ReadLiteral(ANode);
    TSyntaxKind.Identifier:
      Result := ReadIdentifier(ANode);
    TSyntaxKind.MemberAccess:
      Result := ReadMember(ANode);
    TSyntaxKind.Call:
      Result := ReadCall(ANode);
    TSyntaxKind.IndexAccess:
      Result := ReadIndex(ANode);
    TSyntaxKind.Dereference:
      Result := ReadDereference(ANode);
    TSyntaxKind.AddressOf:
      Result := ReadAddress(ANode);
    TSyntaxKind.BinaryExpr:
      Result := ReadBinary(ANode);
    TSyntaxKind.UnaryExpr, TSyntaxKind.SetConstructor, TSyntaxKind.RangeExpr:
      Result := ReadOperands(ANode);
    TSyntaxKind.ParenExpr:
      if ANode.ChildCount = 1 then
      begin
        Result := Read(ANode[0]);
      end;
    TSyntaxKind.InheritedExpr:
      Result := Unsafe(cCall);
  else
    // Anonyme Methode, bedingter Ausdruck, Fehler …: bleibt unknown.
  end;
end;

function TLspConditionSafety.AsValue(ANode: TSyntaxNode): TReading;
begin
  Result := Read(ANode);
  if (Result.Reason <> '') or (Result.Role = rlType) then
  begin
    Exit;
  end;
  if Result.Role = rlUnit then
  begin
    Exit(Unsafe(cUnknown));
  end;
  case Result.Value.Kind of
    TResolvedTypeKind.Unknown, TResolvedTypeKind.Helper, TResolvedTypeKind.File_:
      Result := Unsafe(cUnknown);
    TResolvedTypeKind.Variant_:
      Result := Unsafe(cOperator);
    TResolvedTypeKind.Procedure_:
      Result := Unsafe(cCall);
    TResolvedTypeKind.Record_:
      if Result.Value.Operators then
      begin
        Result := Unsafe(cOperator);
      end;
  else
    // Übrige Arten sind nur Speicher.
  end;
end;

function TLspConditionSafety.ReadOperands(ANode: TSyntaxNode): TReading;
var
  mIndex: Integer;
  mOperand: TReading;
begin
  Result := ConstantOf(TLspValueType.Simple);
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    mOperand := AsValue(ANode[mIndex]);
    if mOperand.Reason <> '' then
    begin
      Exit(Unsafe(mOperand.Reason));
    end;
    Result.Constant := Result.Constant and mOperand.Constant;
  end;
end;

function TLspConditionSafety.ReadLiteral(ANode: TSyntaxNode): TReading;
begin
  if ANode.Name.StartsWith('{') or ANode.Name.StartsWith('(*') then
  begin
    // {$I Teil.inc} an der Stelle eines Operanden: Was dort steht, ist nicht gelesen.
    Result := Unsafe(cUnknown);
  end
  else if IsNil(ANode) then
  begin
    Result := ConstantOf(TLspValueType.Of_(TResolvedTypeKind.Pointer_));
  end
  else
  begin
    Result := ConstantOf(TLspValueType.Simple);
  end;
end;

function TLspConditionSafety.ReadIdentifier(ANode: TSyntaxNode): TReading;
var
  mSymbol: TResolvedSymbol;
begin
  if TExpressionText.IsBooleanLiteral(ANode) then
  begin
    Exit(ConstantOf(TLspValueType.Simple));
  end;
  if SameText(ANode.Name, 'Self') then
  begin
    Exit(ReadSelf(ANode));
  end;
  mSymbol := FResolver.Resolve(FTree, FFileName, ANode.StartPos);
  // Currency(X) wandelt um; Currency allein kann auch die Property eines Vorfahren ohne Quelltext sein.
  if not mSymbol.Found and FTypes.OfBuiltin(ANode.Name).Known and
    (IsCallTarget(ANode) or not IsHidden(ANode, mSymbol)) then
  begin
    Result := ConstantOf(FTypes.OfBuiltin(ANode.Name));
    Result.Role := rlType;
  end
  else if not mSymbol.Found and FResolver.IsUnitPrefix(ANode.Name) then
  begin
    // Atlas in Atlas.Core.Wert: Erst der ganze Name ist eine Unit.
    Result := Default(TReading);
    Result.Role := rlUnit;
  end
  else if not mSymbol.Found or (not mSymbol.IsType and IsHidden(ANode, mSymbol)) then
  begin
    Result := Unsafe(cUnknown);
  end
  else
  begin
    Result := ReadSymbol(mSymbol);
  end;
end;

function TLspConditionSafety.ReadSelf(ANode: TSyntaxNode): TReading;
var
  mSymbol: TResolvedSymbol;
begin
  mSymbol := FResolver.Resolve(FTree, FFileName, ANode.StartPos);
  if mSymbol.IsType then
  begin
    Result := ValueOf(FTypes.OfType(mSymbol));
  end
  else
  begin
    Result := Unsafe(cUnknown);
  end;
end;

function TLspConditionSafety.ReadSymbol(const ASymbol: TResolvedSymbol): TReading;
begin
  if ASymbol.Kind = TResolvedKind.UnitName then
  begin
    Result := Default(TReading);
    Result.Role := rlUnit;
  end
  else if ASymbol.IsType or ASymbol.IsTypeParameter then
  begin
    Result := ConstantOf(FTypes.OfType(ASymbol));
    Result.Role := rlType;
  end
  else
  begin
    case ASymbol.SymbolKind of
      TIndexSymbolKind.Constant, TIndexSymbolKind.EnumMember:
        Result := ConstantOf(FTypes.OfSymbol(ASymbol));
      TIndexSymbolKind.Variable, TIndexSymbolKind.Field:
        Result := ValueOf(FTypes.OfSymbol(ASymbol));
      TIndexSymbolKind.Property_:
        Result := ReadProperty(ASymbol);
    else
      // Methode, Konstruktor, Routine: auch ohne Klammern ein Aufruf.
      Result := Unsafe(cCall);
    end;
  end;
end;

function TLspConditionSafety.ReadProperty(const AProperty: TResolvedSymbol): TReading;
var
  mReadsField: Boolean;
begin
  if AProperty.MaxArgs > 0 then
  begin
    // Indizierte Property: Delphi lässt dort nur eine Methode zu.
    Result := Unsafe(cGetter);
  end
  else if not FResolver.PropertyReadsField(AProperty, mReadsField) then
  begin
    Result := Unsafe(cUnknown);
  end
  else if mReadsField then
  begin
    Result := ValueOf(FTypes.OfSymbol(AProperty));
  end
  else
  begin
    Result := Unsafe(cGetter);
  end;
end;

function TLspConditionSafety.MemberOf(ANode: TSyntaxNode; const AOwner: TReading): TResolvedSymbol;
var
  mPosition: TTextPosition;
  mType: TLspValueType;
begin
  Result := TResolvedSymbol.Empty;
  if TStepCalls.NamePosition(ANode, mPosition) and not IsInterrupted(ANode, mPosition) then
  begin
    Result := FResolver.Resolve(FTree, FFileName, mPosition);
  end;
  if Result.Found or (AOwner.Role = rlUnit) then
  begin
    Exit;
  end;
  mType := AOwner.Value;
  if mType.Kind = TResolvedTypeKind.Pointer_ then
  begin
    // P.X liest wie P^.X.
    mType := FTypes.ElementOf(mType);
  end;
  if (mType.Kind in cObjects) and mType.Symbol.IsType and
    not FResolver.FindMember(mType.Symbol, ANode.Name, Result) then
  begin
    Result := TResolvedSymbol.Empty;
  end;
end;

function TLspConditionSafety.ReadMember(ANode: TSyntaxNode): TReading;
var
  mOwner: TReading;
  mSymbol: TResolvedSymbol;
begin
  if ANode.ChildCount <> 1 then
  begin
    Exit(Unsafe(cUnknown));
  end;
  mOwner := Read(ANode[0]);
  if mOwner.Reason <> '' then
  begin
    Exit(Unsafe(mOwner.Reason));
  end;
  if mOwner.Value.Kind in [TResolvedTypeKind.Variant_, TResolvedTypeKind.Procedure_] then
  begin
    // Spät gebundener Zugriff bzw. Aufruf der Methodenreferenz vor dem Punkt.
    Exit(Unsafe(cCall));
  end;
  mSymbol := MemberOf(ANode, mOwner);
  if not mSymbol.Found or ((mOwner.Role <> rlUnit) and (not mOwner.Value.Known or (mSymbol.Container = ''))) then
  begin
    Result := Unsafe(cUnknown);
  end
  else
  begin
    Result := ReadSymbol(mSymbol);
  end;
end;

function TLspConditionSafety.ReadCall(ANode: TSyntaxNode): TReading;
var
  mCallee: TReading;
begin
  if (ANode.ChildCount = 2) and IsIntrinsic(ANode) then
  begin
    Exit(ReadIntrinsic(ANode));
  end;
  Result := Unsafe(cCall);
  if ANode.ChildCount = 2 then
  begin
    mCallee := Read(ANode[0]);
    if (mCallee.Reason = '') and (mCallee.Role = rlType) then
    begin
      Result := ReadCast(mCallee, ANode[1]);
    end;
  end;
end;

function TLspConditionSafety.ReadCast(ATarget: TReading; AArgument: TSyntaxNode): TReading;
begin
  Result := AsValue(AArgument);
  if Result.Reason <> '' then
  begin
    Exit;
  end;
  if (Result.Value.Kind = TResolvedTypeKind.Interface_) or (ATarget.Value.Kind = TResolvedTypeKind.Interface_) then
  begin
    // Von und nach Interfaces ruft Delphi QueryInterface bzw. die Klasse dahinter.
    Exit(Unsafe(cCall));
  end;
  Result := ValueOf(ATarget.Value);
  case ATarget.Value.Kind of
    TResolvedTypeKind.Unknown, TResolvedTypeKind.Helper, TResolvedTypeKind.File_:
      Result := Unsafe(cUnknown);
    TResolvedTypeKind.Variant_:
      Result := Unsafe(cOperator);
    TResolvedTypeKind.Record_:
      if ATarget.Value.Operators then
      begin
        Result := Unsafe(cOperator);
      end;
  else
    // Übrige Arten deuten nur den Speicher um.
  end;
end;

function TLspConditionSafety.IsIntrinsic(ANode: TSyntaxNode): Boolean;
var
  mCallee: TSyntaxNode;
  mSymbol: TResolvedSymbol;
begin
  mCallee := ANode[0];
  if (mCallee.Kind <> TSyntaxKind.Identifier) or not MatchText(mCallee.Name, cIntrinsics) then
  begin
    Exit(False);
  end;
  mSymbol := FResolver.Resolve(FTree, FFileName, mCallee.StartPos);
  Result := (not mSymbol.Found or SameText(mSymbol.UnitName, 'System')) and not IsHidden(mCallee, mSymbol);
end;

function TLspConditionSafety.ReadIntrinsic(ANode: TSyntaxNode): TReading;
begin
  if MatchText(ANode[0].Name, ['Assigned', 'SizeOf']) then
  begin
    // Nur die Stelle zählt, nicht ihr Wert: Assigned(FOnClick) ruft FOnClick nicht auf.
    Result := Read(ANode[1]);
    if (Result.Reason = '') and (Result.Role = rlUnit) then
    begin
      Result := Unsafe(cUnknown);
    end;
  end
  else
  begin
    Result := AsValue(ANode[1]);
  end;
  if Result.Reason = '' then
  begin
    Result := ValueOf(TLspValueType.Simple);
  end;
end;

function TLspConditionSafety.ReadIndex(ANode: TSyntaxNode): TReading;
var
  mIndex: Integer;
  mReading: TReading;
begin
  Result := Read(ANode[0]);
  if (Result.Reason = '') and (Result.Role <> rlValue) then
  begin
    Result := Unsafe(cUnknown);
  end;
  for mIndex := 1 to ANode.ChildCount - 1 do
  begin
    if Result.Reason <> '' then
    begin
      Exit(Unsafe(Result.Reason));
    end;
    mReading := AsValue(ANode[mIndex]);
    if mReading.Reason <> '' then
    begin
      Exit(Unsafe(mReading.Reason));
    end;
    case Result.Value.Kind of
      TResolvedTypeKind.Array_, TResolvedTypeKind.Pointer_:
        Result := ValueOf(FTypes.ElementOf(Result.Value));
      TResolvedTypeKind.String_:
        Result := ValueOf(TLspValueType.Simple);
      TResolvedTypeKind.Variant_:
        Result := Unsafe(cOperator);
      TResolvedTypeKind.Procedure_:
        Result := Unsafe(cCall);
      TResolvedTypeKind.Class_, TResolvedTypeKind.Object_, TResolvedTypeKind.Record_, TResolvedTypeKind.Interface_:
        // Default-Property.
        Result := Unsafe(cGetter);
    else
      Result := Unsafe(cUnknown);
    end;
  end;
end;

function TLspConditionSafety.ReadDereference(ANode: TSyntaxNode): TReading;
begin
  Result := Read(ANode[0]);
  if Result.Reason <> '' then
  begin
    Exit(Unsafe(Result.Reason));
  end;
  case Result.Value.Kind of
    TResolvedTypeKind.Pointer_:
      Result := ValueOf(FTypes.ElementOf(Result.Value));
    TResolvedTypeKind.Variant_:
      Result := Unsafe(cOperator);
    TResolvedTypeKind.Procedure_:
      Result := Unsafe(cCall);
  else
    Result := Unsafe(cUnknown);
  end;
end;

function TLspConditionSafety.ReadAddress(ANode: TSyntaxNode): TReading;
begin
  Result := Read(ANode[0]);
  if (Result.Reason = '') and (Result.Role = rlValue) then
  begin
    // @FOnClick liest die Methodenreferenz, ohne sie aufzurufen.
    Result := ValueOf(TLspValueType.Of_(TResolvedTypeKind.Pointer_));
  end
  else if Result.Reason = '' then
  begin
    Result := Unsafe(cUnknown);
  end;
end;

function TLspConditionSafety.ReadTypeTest(ANode: TSyntaxNode): TReading;
var
  mLeft, mRight: TReading;
begin
  mLeft := AsValue(ANode[0]);
  mRight := AsValue(ANode[1]);
  if mLeft.Reason <> '' then
  begin
    Result := Unsafe(mLeft.Reason);
  end
  else if mRight.Reason <> '' then
  begin
    Result := Unsafe(mRight.Reason);
  end
  else if (mLeft.Value.Kind = TResolvedTypeKind.Interface_) or (mRight.Value.Kind = TResolvedTypeKind.Interface_) then
  begin
    // Fragt das Objekt über QueryInterface.
    Result := Unsafe(cCall);
  end
  else if (mLeft.Role = rlValue) and (mLeft.Value.Kind = TResolvedTypeKind.Class_) and
    (((mRight.Role = rlType) and (mRight.Value.Kind = TResolvedTypeKind.Class_)) or
    (mRight.Value.Kind = TResolvedTypeKind.ClassReference)) then
  begin
    Result := ValueOf(TLspValueType.Simple);
  end
  else
  begin
    Result := Unsafe(cUnknown);
  end;
end;

function TLspConditionSafety.ReadBinary(ANode: TSyntaxNode): TReading;
var
  mLeft, mRight: TResolvedTypeKind;
begin
  if ANode.ChildCount <> 2 then
  begin
    Result := Unsafe(cUnknown);
  end
  else if MatchText(ANode.Name, ['is', 'is not']) then
  begin
    Result := ReadTypeTest(ANode);
  end
  else
  begin
    Result := ReadOperands(ANode);
  end;
  if (Result.Reason <> '') or (ANode.ChildCount <> 2) then
  begin
    Exit;
  end;
  mLeft := Read(ANode[0]).Value.Kind;
  mRight := Read(ANode[1]).Value.Kind;
  if SameText(ANode.Name, 'as') or
    ((mLeft = TResolvedTypeKind.Interface_) and (mRight <> TResolvedTypeKind.Interface_) and not IsNil(ANode[1])) or
    ((mRight = TResolvedTypeKind.Interface_) and (mLeft <> TResolvedTypeKind.Interface_) and not IsNil(ANode[0])) then
  begin
    // as prüft zur Laufzeit; ein Objekt neben einem Interface wandelt Delphi vorher um.
    Result := Unsafe(cCall);
  end;
end;

function TLspConditionSafety.IsHidden(ANode: TSyntaxNode; const ASymbol: TResolvedSymbol): Boolean;
var
  mWith: TResolvedWithMember;
  mSymbol: TResolvedSymbol;
begin
  mSymbol := ASymbol;
  if (mSymbol.SymbolKind = TIndexSymbolKind.EnumMember) and (Pos('.', mSymbol.Container) = 0) then
  begin
    // Container ist die Aufzählung, der Name gilt aber auf Unit-Ebene; nur in einer Klasse geschachtelte Werte gehen
    // ihren Vorfahren vor.
    mSymbol.Container := '';
  end;
  Result := FResolver.Queries.WithMember(FTree, FFileName, ANode.Name, ANode.StartOffset, mWith) or mWith.Unknown or
    FResolver.MayBeHiddenMember(FTree, FFileName, ANode, mSymbol) or UnknownUnitBefore(ASymbol);
end;

function TLspConditionSafety.IsInterrupted(ANode: TSyntaxNode; const ANamePos: TTextPosition): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  mIndex := FTree.FirstTokenFrom(ANode.StartOffset);
  while not Result and (mIndex <= High(FTree.Tokens)) and (FTree.Tokens[mIndex].Offset < ANode.EndOffset) and
    not (FTree.Tokens[mIndex].StartPos = ANamePos) do
  begin
    Result := FTree.Tokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive];
    Inc(mIndex);
  end;
end;

function TLspConditionSafety.UnknownUnitBefore(const ASymbol: TResolvedSymbol): Boolean;
var
  mUsed: TUsedUnit;
begin
  if (ASymbol.Kind <> TResolvedKind.Symbol) or TPathKeys.Same(ASymbol.FileName, FFileName) or
    ((ASymbol.Container <> '') and (ASymbol.SymbolKind <> TIndexSymbolKind.EnumMember)) then
  begin
    Exit(False);
  end;
  for mUsed in FUsedUnits do
  begin
    if not mUsed.Known then
    begin
      Exit(True);
    end;
    if SameText(mUsed.Name, ASymbol.UnitName) then
    begin
      Exit(False);
    end;
  end;
  Result := False;
end;

end.
