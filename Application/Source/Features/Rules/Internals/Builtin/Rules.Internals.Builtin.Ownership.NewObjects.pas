/// <summary>Neue Objekte im Syntaxbaum: Konstruktoraufrufe erkennen und ob ihr Ergebnis einen Besitzer hat.</summary>
/// <remarks>
/// Gemeinsame Bausteine der Besitzregeln (local-object-not-freed, multiple-create-in-try, create-result-discarded,
/// Hüllen um Streams, stream-read-at-end): Aufrufe T.Create, Klassen ohne Besitzer, Typ und Anfangswert einer
/// Variablendeklaration.
/// </remarks>
unit Rules.Internals.Builtin.Ownership.NewObjects;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Ancestry;

type
  /// <summary>Ein Aufruf T.Create(…) bzw. T.Create: Klasse, ob Argumente folgen, erstes Argument (Name oder nil).
  /// </summary>
  TConstructorCall = record
    Node: TSyntaxNode;
    ClassName: string;
    HasArguments: Boolean;
    FirstArgument: string;
  end;

  /// <summary>Erkennung neuer Objekte ohne Besitzer, gemeinsam für local-object-not-freed, multiple-create-in-try
  /// und create-result-discarded: Klassen, deren Vorfahren bis TObject bekannt sind (Datei, Index oder eine bekannte
  /// RTL-Klasse), Komponenten nur ohne Owner bzw. mit nil.</summary>
  TOwnerlessObjects = record
  private
    FRoot: TSyntaxNode;
    FAncestry: TAncestry;
  public
    /// <summary>ARoot: Wurzel des Syntaxbaums der Datei; AAncestry gehört dem Aufrufer.</summary>
    class function Create(ARoot: TSyntaxNode; AAncestry: TAncestry): TOwnerlessObjects; static;
    /// <summary>Ist AClassName eine Klasse? Records, Arrays und Interfaces der Datei bzw. des Index und bekannte
    /// Records der RTL nicht; unbekannte Namen gelten als Klasse.</summary>
    function IsClass(const AClassName: string): Boolean;
    /// <summary>Steht der Typ ATypeName in dieser Datei?</summary>
    function IsDeclaredHere(const ATypeName: string): Boolean;
    /// <summary>Bleibt das von ACall erzeugte Objekt ohne Besitzer?</summary>
    function IsLost(const ACall: TConstructorCall): Boolean;
    /// <summary>Ist AClassName sicher eine Klasse (Vorfahren bis TObject bekannt oder bekannte RTL-Klasse)?</summary>
    function IsKnownClass(const AClassName: string): Boolean;
  strict private
    /// <summary>Gibt ein Rumpf von AClassName.Create in der Datei Self an seinen ersten Parameter weiter
    /// (AParent.Add(Self))?</summary>
    function PassesSelfToFirstParameter(const AClassName: string): Boolean;
    /// <summary>Meldet sich das Objekt aus ACall bei seinem ersten Argument an, das es dann freigibt?</summary>
    function JoinsParent(const ACall: TConstructorCall): Boolean;
  end;

/// <summary>Ist AValue ein Konstruktoraufruf T.Create(…), T.CreateFmt(…) … über einen Typnamen?</summary>
function ConstructorCall(AValue: TSyntaxNode; out ACall: TConstructorCall): Boolean;

/// <summary>Typ einer Variablendeklaration (VarDecl oder InlineVar); '' ohne Typangabe.</summary>
function DeclaredType(ADecl: TSyntaxNode): string;

/// <summary>Anfangswert einer Inline-Variablen; nil ohne.</summary>
function InlineValue(ADecl: TSyntaxNode): TSyntaxNode;

implementation

uses
  System.StrUtils,
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.RoutineBody;

{$SCOPEDENUMS ON}

type
  /// <summary>Art der erzeugten Klasse: Unknown, wenn die Vorfahrenkette vor TObject abbricht.</summary>
  TLocalClassKind = (Unknown, Plain, Component, Thread, NoClass);

{$SCOPEDENUMS OFF}

const
  // Konstruktoren; Klassenfunktionen wie CreateIssue liefern womöglich etwas anderes.
  cConstructorNames: array[0..9] of string = ('Create', 'CreateNew', 'CreateFmt', 'CreateRes', 'CreateResFmt',
    'CreateHelp', 'CreateFmtHelp', 'CreateResHelp', 'CreateParented', 'CreateSize');
  // Klassen der RTL, die ohne Index als Klassen ohne Owner gelten (Datei und Index kennen die RTL nicht).
  cRtlClasses: array[0..33] of string = ('TObject', 'TStringList', 'TList', 'TObjectList', 'TDictionary',
    'TObjectDictionary', 'TQueue', 'TStack', 'TObjectQueue', 'TObjectStack', 'THashSet', 'TThreadList',
    'TMemoryStream', 'TFileStream', 'TStringStream', 'TBytesStream', 'TResourceStream', 'TBufferedFileStream',
    'TStreamReader', 'TStreamWriter', 'TStringReader', 'TStringWriter', 'TBinaryReader', 'TBinaryWriter',
    'TStringBuilder', 'TJSONObject', 'TJSONArray', 'TIniFile', 'TMemIniFile', 'TRegistry', 'TCriticalSection',
    'TEvent', 'TBitmap', 'TPicture');
  // Bekannte Records, dynamische Arrays und Typen, deren Create ein Interface liefert.
  cNoObjectTypes: array[0..27] of string = ('TPoint', 'TPointF', 'TRect', 'TRectF', 'TSize', 'TSizeF', 'TStopwatch',
    'TTimeSpan', 'TRegEx', 'TFormatSettings', 'TArray', 'TBytes', 'TTask', 'TGUID', 'TValue', 'TSpinLock',
    'TSpinWait', 'TLightweightMREW', 'TMatch', 'TColorRec', 'TAlphaColorRec', 'TVector', 'TMatrix', 'TPointerStream',
    'TEncoding', 'TPath', 'TDirectory', 'TCompareResult');

function InList(const AName: string; const AList: array of string): Boolean;
begin
  Result := MatchText(AName, AList);
end;

/// <summary>Folgt AName der Namensregel für Typen (TName)?</summary>
function LooksLikeType(const AName: string): Boolean;
begin
  Result := (Length(AName) > 1) and (AName[1] = 'T') and CharInSet(AName[2], ['A'..'Z']);
end;

function ConstructorCall(AValue: TSyntaxNode; out ACall: TConstructorCall): Boolean;
var
  mAccess: TSyntaxNode;
begin
  ACall := Default(TConstructorCall);
  mAccess := AValue;
  if (AValue <> nil) and (AValue.Kind = TSyntaxKind.Call) and (AValue.ChildCount > 0) then
  begin
    mAccess := AValue[0];
    ACall.HasArguments := AValue.ChildCount > 1;
    if ACall.HasArguments and (AValue[1].Kind in [TSyntaxKind.Identifier, TSyntaxKind.Literal]) then
    begin
      ACall.FirstArgument := AValue[1].Name;
    end;
  end;
  Result := (mAccess <> nil) and (mAccess.Kind = TSyntaxKind.MemberAccess) and
    InList(mAccess.Name, cConstructorNames) and (mAccess.ChildCount > 0) and
    (mAccess[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and LooksLikeType(mAccess[0].Name);
  if Result then
  begin
    ACall.Node := AValue;
    ACall.ClassName := mAccess[0].Name;
  end;
end;

function DeclaredType(ADecl: TSyntaxNode): string;
begin
  Result := '';
  if (ADecl.ChildCount > 0) and (ADecl[0].Kind = TSyntaxKind.TypeReference) then
  begin
    Result := ADecl[0].Name;
  end;
end;

/// <summary>Anfangswert einer Inline-Variablen; nil ohne.</summary>
function InlineValue(ADecl: TSyntaxNode): TSyntaxNode;
begin
  Result := nil;
  if (ADecl.ChildCount > 0) and (ADecl[ADecl.ChildCount - 1].Kind <> TSyntaxKind.TypeReference) then
  begin
    Result := ADecl[ADecl.ChildCount - 1];
  end;
end;

{ TOwnerlessObjects }

class function TOwnerlessObjects.Create(ARoot: TSyntaxNode; AAncestry: TAncestry): TOwnerlessObjects;
begin
  Result.FRoot := ARoot;
  Result.FAncestry := AAncestry;
end;

function TOwnerlessObjects.IsClass(const AClassName: string): Boolean;
var
  mBody: TSyntaxNode;
  mType: TSymbolLocation;
begin
  mBody := TRoutineBody.TypeBody(FRoot, AClassName);
  if mBody <> nil then
  begin
    Result := mBody.Kind = TSyntaxKind.ClassType;
  end
  else
  begin
    Result := not FAncestry.FindAnyType(AClassName, mType) or (mType.Symbol.Kind = TIndexSymbolKind.ClassType);
  end;
  // Bekannte RTL-Klassen auch dann, wenn ein anderes RTL (FPC) sie als Alias führt (TStringBuilder).
  Result := (Result or InList(AClassName, cRtlClasses)) and not InList(AClassName, cNoObjectTypes);
end;

function TOwnerlessObjects.IsDeclaredHere(const ATypeName: string): Boolean;
begin
  Result := TRoutineBody.TypeBody(FRoot, ATypeName) <> nil;
end;

/// <summary>Art der Klasse über die Vorfahren in Datei und Index; Unknown, wenn die Kette vor TObject abbricht.
/// </summary>
function KindOf(const AObjects: TOwnerlessObjects; const AClassName: string): TLocalClassKind;
var
  mName: string;
  mDepth: Integer;
begin
  Result := TLocalClassKind.NoClass;
  if not AObjects.IsClass(AClassName) then
  begin
    Exit;
  end;
  Result := TLocalClassKind.Unknown;
  mName := AClassName;
  mDepth := 0;
  while (Result = TLocalClassKind.Unknown) and (mName <> '') and (mDepth < 64) do
  begin
    if SameText(mName, 'TComponent') then
    begin
      Result := TLocalClassKind.Component;
    end
    else if SameText(mName, 'TThread') then
    begin
      Result := TLocalClassKind.Thread;
    end
    else if SameText(mName, 'TObject') then
    begin
      Result := TLocalClassKind.Plain;
    end;
    mName := AObjects.FAncestry.ParentOf(mName);
    Inc(mDepth);
  end;
end;

/// <summary>Name des ersten Parameters im Kopf ASignature (constructor Create(const AParent: TNode; …)); '' ohne.
/// </summary>
function FirstParameterName(const ASignature: string): string;
var
  mOpen: Integer;
begin
  Result := '';
  mOpen := Pos('(', ASignature);
  if mOpen > 0 then
  begin
    Result := Copy(ASignature, mOpen + 1, PosEx(':', ASignature + ':', mOpen) - mOpen - 1);
    Result := Trim(Copy(Result, 1, Pos(',', Result + ',') - 1));
    Result := Copy(Result, LastDelimiter(' ', Result) + 1, MaxInt);
  end;
end;

/// <summary>Gibt der Rumpf der Routine ARoutine Self an ein Mitglied ihres ersten Parameters weiter?</summary>
function GivesSelfToFirstParameter(ARoutine: TSyntaxNode): Boolean;
var
  mHeader, mParams: TSyntaxNode;
  mName: string;
  mGiven: Boolean;
begin
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  mParams := nil;
  if mHeader <> nil then
  begin
    mParams := mHeader.FindChild(TSyntaxKind.Parameters);
  end;
  if (mParams = nil) or (mParams.ChildCount = 0) then
  begin
    Exit(False);
  end;
  mName := Trim(Copy(mParams[0].Name, 1, Pos(',', mParams[0].Name + ',') - 1));
  mGiven := False;
  ARoutine.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) and (ANode[0].Kind = TSyntaxKind.MemberAccess) and
        (ANode[0].ChildCount > 0) and (ANode[0][0].Kind = TSyntaxKind.Identifier) and
        SameText(ANode[0][0].Name, mName) and (ANode[1].Kind = TSyntaxKind.Identifier) and
        SameText(ANode[1].Name, 'Self') then
      begin
        mGiven := True;
      end;
      Result := not mGiven;
    end);
  Result := mGiven;
end;

function TOwnerlessObjects.PassesSelfToFirstParameter(const AClassName: string): Boolean;
var
  mFound: Boolean;
begin
  mFound := False;
  FRoot.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if (ANode.Kind = TSyntaxKind.RoutineDecl) and SameText(ANode.Name, AClassName + '.Create') then
      begin
        mFound := mFound or GivesSelfToFirstParameter(ANode);
      end;
      Result := not mFound and (ANode.Kind <> TSyntaxKind.Block);
    end);
  Result := mFound;
end;

function TOwnerlessObjects.JoinsParent(const ACall: TConstructorCall): Boolean;
var
  mClass: TSymbolLocation;
  mMethod: TIndexSymbol;
  mType, mParameter: string;
begin
  if PassesSelfToFirstParameter(ACall.ClassName) then
  begin
    Exit(True);
  end;
  Result := False;
  if not FAncestry.FindClass(ACall.ClassName, mClass) then
  begin
    Exit;
  end;
  for mMethod in FAncestry.Methods(mClass) do
  begin
    if (mMethod.Kind <> TIndexSymbolKind.Constructor_) or (Length(mMethod.ParamTypes) = 0) then
    begin
      Continue;
    end;
    mType := mMethod.ParamTypes[0];
    mParameter := FirstParameterName(mMethod.Signature);
    if (ContainsText(mParameter, 'Parent') or ContainsText(mParameter, 'Owner')) and not SameText(mType, 'TObject') and
      (SameText(mType, ACall.ClassName) or FAncestry.DescendsFrom(ACall.ClassName, mType)) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Bleibt das erzeugte Objekt ohne Besitzer? Nur Klassen, deren Vorfahren bis TObject bekannt sind (Datei,
/// Index oder eine bekannte RTL-Klasse); Komponenten nur ohne Owner bzw. mit nil.</summary>
function TOwnerlessObjects.IsLost(const ACall: TConstructorCall): Boolean;
var
  mKind: TLocalClassKind;
begin
  mKind := KindOf(Self, ACall.ClassName);
  if (mKind = TLocalClassKind.Unknown) and InList(ACall.ClassName, cRtlClasses) then
  begin
    mKind := TLocalClassKind.Plain;
  end;
  // Unbekannte Klassen können Records mit einer Funktion Create sein oder sich selbst verwalten.
  if not (mKind in [TLocalClassKind.Plain, TLocalClassKind.Component]) then
  begin
    Exit(False);
  end;
  Result := not ACall.HasArguments or SameText(ACall.FirstArgument, 'nil') or ((mKind = TLocalClassKind.Plain) and
    not MatchText(ACall.FirstArgument, ['Self', 'Owner', 'AOwner', 'Application']) and not JoinsParent(ACall));
end;

function TOwnerlessObjects.IsKnownClass(const AClassName: string): Boolean;
begin
  Result := (KindOf(Self, AClassName) in [TLocalClassKind.Plain, TLocalClassKind.Component, TLocalClassKind.Thread]) or
    (IsClass(AClassName) and InList(AClassName, cRtlClasses));
end;

end.
