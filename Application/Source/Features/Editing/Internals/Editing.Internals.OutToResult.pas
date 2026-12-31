/// <summary>„out-Parameter zum Rückgabewert machen“ und zurück, ohne Index und Protokoll: Angebot am Kopf und
/// Änderungen je Datei.</summary>
/// <remarks>
/// „out-Parameter zum Rückgabewert machen“ und zurück (#2152), ohne Index und Protokoll:
///   - TOutToResult.Offer: was am Kopf einer Routine angeboten wird. Eine Prozedur mit genau einem out-Parameter
///     wird zur Funktion; eine Funktion bekommt statt des Rückgabewerts einen out-Parameter am Ende der Liste.
///     Gesperrt (mit Grund): mehrere out-Parameter, out-Parameter einer Funktion, nur var-Parameter,
///     untypisierter out-Parameter, Standardwert am Ende der Liste (Gegenrichtung).
///   - TOutToResultFile: die Änderungen einer Datei für die Köpfe, Rümpfe und Aufrufe, die das Protokoll aus der
///     Familie der Routine sammelt (Editing.Internals.ChangeSignature.Protocol.Family).
///     Hin: Kopf procedure → function ohne den Parameter, Rumpf über den Syntaxbaum AName → Result (Mitglieder
///     hinter einem Punkt und verschachtelte Routinen nicht), ein inherited ohne Namen ruft die neue Funktion
///     und weist das Ergebnis zu, Aufrufe als Anweisung F(A, X); → X := F(A);.
///     Zurück: Kopf function → procedure mit out AResult: T, Rumpf Result und Zuweisungen an den Funktionsnamen
///     → AResult, Exit(X) → AResult := X; Exit, Aufrufe X := F(A); → F(A, X); (nur, wenn X eine Variable
///     desselben Typs ist, sonst über eine Hilfsvariable), Aufrufe in Ausdrücken über eine Hilfsvariable vor der
///     Anweisung.
/// Geht etwas nicht, wirft TOutToResultFile EOutToResult mit dem Grund. Die Namensauflösung bringt das Protokoll
/// über TOutToResultTargetKind mit.</remarks>
unit Editing.Internals.OutToResult;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Signatures,
  Atlas.Text.Lines;

type
  {$SCOPEDENUMS ON}
  TOutToResultDirection = (OutToResult, ResultToOut);
  /// <summary>Was das Ziel einer Zuweisung X := F(A) ist: Variable mit genau dem Rückgabetyp (darf als out-Argument
  /// stehen), etwas anderes (Property, anderer Typ) oder unbekannt.</summary>
  TOutToResultTargetKind = (SameTypeVariable, Other);
  {$SCOPEDENUMS OFF}

  EOutToResult = class(Exception);

  /// <summary>Art des Ziels einer Zuweisung an AOffset (Offset des Bezeichners) in der Datei.</summary>
  TOutToResultTargetLookup = reference to function(AOffset: Integer): TOutToResultTargetKind;

  TOutToResultOffer = record
    Direction: TOutToResultDirection;
    /// <summary>Name der Routine im Kopf an der Stelle.</summary>
    NamePosition: TTextPosition;
    RoutineName: string;
    /// <summary>Stelle des out-Parameters (hin); bei der Gegenrichtung die Zahl der Parameter.</summary>
    Parameter: Integer;
    /// <summary>Name des out-Parameters; zurück der Name des neuen Parameters.</summary>
    ParameterName: string;
    /// <summary>Typ des out-Parameters bzw. Rückgabetyp.</summary>
    TypeName: string;
    Title: string;
    /// <summary>Grund, warum es nicht geht; '' = ausführbar.</summary>
    Disabled: string;
  end;

  /// <summary>Lokale Variable, die nach dem Umbau mit X := F(A) beginnt: Kandidat für eine Inline-Variable.
  /// Routine: Nummer der Routine in TSyntaxNode.PreOrder (ändert sich durch den Umbau nicht).</summary>
  TOutToResultLocal = record
    Routine: Integer;
    Name: string;
  end;

  TOutToResultOptions = record
    /// <summary>Hilfsvariablen als Inline-Variable (refactoring.inlineVar und Sprachversion).</summary>
    InlineVar: Boolean;
    /// <summary>Zurück: Art des Ziels einer Zuweisung; nil = immer über eine Hilfsvariable.</summary>
    Targets: TOutToResultTargetLookup;
  end;

  TOutToResult = class
  public
    /// <summary>Angebot am Kopf an APosition (Name, Schlüsselwort oder Parameter); False ohne Kopf oder ohne
    /// passende Parameter.</summary>
    class function Offer(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
      out AOffer: TOutToResultOffer): Boolean; static;
  end;

  /// <summary>Eine Änderung über Offsets (ab 0, Ende ausschließlich).</summary>
  TOutToResultEdit = record
    StartOffset: Integer;
    EndOffset: Integer;
    NewText: string;
    /// <summary>Ersetzung des Bereichs AStart (einschließlich) bis AEnd (ausschließlich) durch ANewText.</summary>
    class function Create(AStart, AEnd: Integer; const ANewText: string): TOutToResultEdit; static;
  end;

  /// <summary>Änderungen in einer Datei; ATree gehört dem Aufrufer.</summary>
  TOutToResultFile = class
  private
    FFileName: string;
    FText: string;
    FTree: TSyntaxTree;
    FLines: TLineTable;
    FOffer: TOutToResultOffer;
    FOptions: TOutToResultOptions;
    FEdits: TList<TOutToResultEdit>;
    FRenames: TList<TOutToResultEdit>;
    FLocals: TArray<TOutToResultLocal>;
    FWarnings: TArray<string>;
    FCalls: Integer;
    FPreOrder: TArray<TSyntaxNode>;
    FTemporaries: TList<Integer>;
    FNames: TArray<string>;
    /// <summary>Ortsangabe „Datei, Zeile“ für AOffset, Zeile 1-basiert.</summary>
    function Where(AOffset: Integer): string;
    /// <summary>Bricht mit EOutToResult und dem Grund AReason ab.</summary>
    procedure Fail(const AReason: string);
    /// <summary>Index des Tokens genau an ANamePos; -1 ohne.</summary>
    function NameToken(const ANamePos: TTextPosition): Integer;
    /// <summary>Routine, deren Kopf das Token ANameToken enthält (vor ihrem Block); nil ohne.</summary>
    function RoutineOfHeader(ANameToken: Integer): TSyntaxNode;
    /// <summary>Aufruf, dessen aufgerufener Ausdruck mit dem Namen an ANameOffset endet (F(…), X.F(…), inherited F(…));
    /// nil ohne.</summary>
    function CallAt(ANameOffset: Integer): TSyntaxNode;
    /// <summary>Text von AFrom bis ATo mit den Umbenennungen darin.</summary>
    function Slice(AFrom, ATo: Integer): string;
    /// <summary>Index von ARoutine in der Vorordnung des Baums; -1 ohne.</summary>
    function RoutineNumber(ARoutine: TSyntaxNode): Integer;
    /// <summary>Merkt vor, ANode durch ANewText zu ersetzen (Umbenennung im Rumpf).</summary>
    procedure AddRename(ANode: TSyntaxNode; const ANewText: string);
    /// <summary>Hin: macht aus dem Kopf procedure eine function ohne den out-Parameter, mit dessen Typ als
    /// Rückgabetyp.</summary>
    procedure AddForwardHeader(const AHeader: TSignatureHeader);
    /// <summary>Hin: benennt im Rumpf den out-Parameter in Result um (ohne Mitglieder hinter einem Punkt und
    /// verschachtelte Routinen).</summary>
    procedure AddForwardBody(ARoutine: TSyntaxNode; const AHeader: TSignatureHeader);
    /// <summary>Hin: ein inherited ohne Namen im Rumpf ruft die neue Funktion mit allen Parametern und weist das
    /// Ergebnis zu.</summary>
    procedure AddBareInherited(ABody: TSyntaxNode; const AHeader: TSignatureHeader);
    /// <summary>Hin: macht aus dem Aufruf F(A, X); die Zuweisung X := F(A);; Fehler, wenn der Aufruf in einem Ausdruck
    /// steht oder das Argument fehlt.</summary>
    procedure AddForwardCall(ACall: TSyntaxNode);
    /// <summary>Zurück: macht aus dem Kopf function eine procedure mit out-Parameter am Ende der Liste.</summary>
    procedure AddReverseHeader(const AHeader: TSignatureHeader);
    /// <summary>Zurück: benennt Result und Zuweisungen an den Funktionsnamen im Rumpf in den out-Parameter
    /// um.</summary>
    procedure AddReverseBody(ARoutine: TSyntaxNode; const AHeader: TSignatureHeader);
    /// <summary>Zurück: formt Exit(X) im Rumpf in Zuweisung an den out-Parameter und Exit um.</summary>
    procedure AddExitValues(ABody: TSyntaxNode);
    /// <summary>Zurück: stellt den Aufruf um, als Zuweisung direkt, sonst über eine Hilfsvariable.</summary>
    procedure AddReverseCall(ACall: TSyntaxNode);
    /// <summary>Zurück: macht aus X := F(A); den Aufruf F(A, X);, wenn X Result oder eine Variable desselben Typs ist,
    /// sonst über eine Hilfsvariable.</summary>
    procedure AddReverseAssignment(ACall, AStatement: TSyntaxNode);
    /// <summary>Zurück: ruft F vor der Anweisung mit einer neuen Hilfsvariablen auf und setzt diese an die Stelle des
    /// Aufrufs.</summary>
    procedure AddReverseTemporary(ACall, AStatement: TSyntaxNode);
    /// <summary>Text des Aufrufs ACall mit AArgument als zusätzlichem letzten Argument.</summary>
    function CallWithArgument(ACall: TSyntaxNode; const AArgument: string): string;
    /// <summary>Freier Name für eine Hilfsvariable: m und Name der Routine, bei Bedarf mit Nummer.</summary>
    function TemporaryName: string;
    /// <summary>Fehler, wenn der Aufruf ANode nicht vor AStatement gezogen werden kann (Schleifenkopf, hinter and/or,
    /// Zweig eines bedingten Ausdrucks).</summary>
    procedure CheckPlace(ANode, AStatement: TSyntaxNode);
  public
    /// <summary>Änderungen für AFileName mit Text AText und Syntaxbaum ATree (gehört dem Aufrufer) für das Angebot
    /// AOffer.</summary>
    constructor Create(const AFileName, AText: string; ATree: TSyntaxTree; const AOffer: TOutToResultOffer;
      const AOptions: TOutToResultOptions);
    destructor Destroy; override;
    /// <summary>Kopf (Deklaration oder Rumpf) mit dem Namen an ANamePos.</summary>
    procedure AddHeader(const ANamePos: TTextPosition; AIsBody: Boolean);
    /// <summary>Aufruf mit dem Namen an ANamePos.</summary>
    procedure AddCall(const ANamePos: TTextPosition);
    /// <summary>Text nach allen Änderungen.</summary>
    function NewText: string;
    /// <summary>Datei, deren Änderungen gesammelt werden.</summary>
    property FileName: string read FFileName;
    /// <summary>Hin: Variablen, die mit dem neuen X := F(A) beginnen.</summary>
    property Locals: TArray<TOutToResultLocal> read FLocals;
    /// <summary>Hinweise für den Benutzer, z. B. zu Hilfsvariablen.</summary>
    property Warnings: TArray<string> read FWarnings;
    /// <summary>Zahl der umgestellten Aufrufe.</summary>
    property Calls: Integer read FCalls;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Defaults,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TOutToResultText = (OutTitle, ResultTitle, SeveralOut, AlreadyFunction, OnlyVar, Untyped, DefaultAtEnd,
    NoHeader, NotOut, NestedUse, ResultTaken, NoCall, CallInExpression, NotAssignable, ReadBeforeWrite,
    NameTaken, LoopCondition, ShortCircuit, NotInList, NoArgument, TwoCalls, PlaceIn);

const
  cTexts: array[TOutToResultText] of TAtlasText = (
    (De: 'out-Parameter %s zum Rückgabewert machen'; En: 'Make out parameter %s the result'),
    (De: 'Rückgabewert zum out-Parameter machen'; En: 'Make the result an out parameter'),
    (De: 'Mehrere out-Parameter: erst Parameterobjekt einführen'; En: 'Several out parameters: introduce a ' +
      'parameter object first'),
    (De: 'Hat schon einen Rückgabewert'; En: 'Already has a result'),
    (De: 'var-Parameter (liest den alten Wert) statt out'; En: 'var parameter (reads the old value) instead of out'),
    (De: 'Der out-Parameter %s hat keinen Typ'; En: 'The out parameter %s has no type'),
    (De: 'Der letzte Parameter hat einen Standardwert; ein out-Parameter dahinter geht nicht';
     En: 'The last parameter has a default value; an out parameter after it is not possible'),
    (De: '%s: Kopf der Routine nicht gefunden'; En: '%s: routine header not found'),
    (De: '%s: %s ist dort kein out-Parameter'; En: '%s: %s is not an out parameter there'),
    (De: '%s: Eine verschachtelte Routine verwendet %s'; En: '%s: a nested routine uses %s'),
    (De: '%s: Der Rumpf verwendet schon den Namen %s'; En: '%s: the body already uses the name %s'),
    (De: '%s: Aufruf von %s nicht gefunden'; En: '%s: call of %s not found'),
    (De: '%s: %s steht nicht als eigene Anweisung'; En: '%s: %s is not a statement of its own'),
    (De: '%s: Das Argument für %s lässt sich nicht zuweisen'; En: '%s: the argument for %s cannot be assigned'),
    (De: '%s: %s wird gelesen, bevor es zugewiesen ist; Result hat dort keinen festen Startwert, bitte prüfen';
     En: '%s: %s is read before it is assigned; Result has no fixed initial value there, please check'),
    (De: '%s: Der Name %s ist dort schon vergeben'; En: '%s: the name %s is already taken there'),
    (De: '%s: Aufruf in der Bedingung einer Schleife'; En: '%s: call in the condition of a loop'),
    (De: '%s: Aufruf hinter and/or oder in einem bedingten Ausdruck (würde sonst immer ausgewertet)';
     En: '%s: call after and/or or in a conditional expression (would otherwise always be evaluated)'),
    (De: '%s: Die Anweisung steht nicht in einer Anweisungsliste (erst begin … end setzen)';
     En: '%s: the statement is not in a statement list (add begin … end first)'),
    (De: '%s: Der Aufruf übergibt kein Argument für %s'; En: '%s: the call passes no argument for %s'),
    (De: '%s: Zwei Aufrufe von %s in einer Anweisung'; En: '%s: two calls of %s in one statement'),
    (De: '%s, Zeile %d'; En: '%s, line %d'));

{$SCOPEDENUMS OFF}

const
  cResult = 'Result';
  cOutName = 'AResult';

{ Hilfen }

function IsOut(const AParameter: TSignatureParameter): Boolean;
begin
  Result := EndsText('out', Trim(AParameter.Modifier));
end;

function IsVar(const AParameter: TSignatureParameter): Boolean;
begin
  Result := EndsText('var', Trim(AParameter.Modifier));
end;

/// <summary>Bezeichner AName unter ARoot ohne verschachtelte Routinen und anonyme Methoden (dort meinen Result
/// und Exit etwas anderes).</summary>
function OwnUses(ARoot: TSyntaxNode; const AName: string): TArray<TSyntaxNode>;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.IsIdentifierUse(AName) then
      begin
        Result := Result + [mNode];
      end;
      if (mNode = ARoot) or not (mNode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]) then
      begin
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Kopf-Knoten (Deklaration oder Routine), der AOffset vor dem Rumpf enthält; innerster gewinnt.</summary>
function HeaderNodeAt(ATree: TSyntaxTree; AOffset: Integer): TSyntaxNode;
var
  mNode, mBlock: TSyntaxNode;
  mEnd: Integer;
begin
  Result := nil;
  for mNode in TSyntaxNode.PreOrder(ATree.Root) do
  begin
    if not (mNode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.RoutineHeader]) then
    begin
      Continue;
    end;
    mEnd := mNode.EndOffset;
    mBlock := mNode.FindChild(TSyntaxKind.Block);
    if mBlock <> nil then
    begin
      mEnd := mBlock.StartOffset;
    end;
    if (AOffset >= mNode.StartOffset) and (AOffset <= mEnd) then
    begin
      Result := mNode;
    end;
  end;
end;

/// <summary>Stelle des Parameters, auf dessen Namen ATokens[AToken] steht; -1 sonst.</summary>
function ParameterAt(const ATokens: TArray<TPascalToken>; const AHeader: TSignatureHeader; AToken: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if (AToken < 0) or (AHeader.OpenToken < 0) or (AToken <= AHeader.OpenToken) or (AToken >= AHeader.CloseToken) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AHeader.Parameters) do
  begin
    if SameText(AHeader.Parameters[mIndex].Name, ATokens[AToken].Text) then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Name des neuen out-Parameters: AResult, AResult2 …, nicht unter den Parametern.</summary>
function OutParameterName(const AParameters: TArray<TSignatureParameter>): string;
var
  mNumber: Integer;
  mTaken: Boolean;
  mParameter: TSignatureParameter;
begin
  Result := cOutName;
  mNumber := 1;
  repeat
    mTaken := False;
    for mParameter in AParameters do
    begin
      mTaken := mTaken or SameText(mParameter.Name, Result);
    end;
    if mTaken then
    begin
      Inc(mNumber);
      Result := cOutName + IntToStr(mNumber);
    end;
  until not mTaken;
end;

procedure OfferProcedure(const AHeader: TSignatureHeader; ASelected: Integer; var AOffer: TOutToResultOffer;
  var AFound: Boolean);
var
  mIndex, mOuts: Integer;
begin
  mOuts := 0;
  for mIndex := 0 to High(AHeader.Parameters) do
  begin
    if IsOut(AHeader.Parameters[mIndex]) then
    begin
      Inc(mOuts);
      AOffer.Parameter := mIndex;
    end;
  end;
  AFound := mOuts > 0;
  if mOuts = 0 then
  begin
    // Nur var-Parameter: der Hinweis nur, wenn der Cursor darauf steht.
    AFound := (ASelected >= 0) and IsVar(AHeader.Parameters[ASelected]);
    AOffer.Title := cTexts[TOutToResultText.OutTitle].Fmt(['']);
    AOffer.Disabled := cTexts[TOutToResultText.OnlyVar].Text;
    Exit;
  end;
  AOffer.ParameterName := AHeader.Parameters[AOffer.Parameter].Name;
  AOffer.TypeName := AHeader.Parameters[AOffer.Parameter].TypeName;
  AOffer.Title := cTexts[TOutToResultText.OutTitle].Fmt([AOffer.ParameterName]);
  if mOuts > 1 then
  begin
    AOffer.Disabled := cTexts[TOutToResultText.SeveralOut].Text;
  end
  else if Trim(AOffer.TypeName) = '' then
  begin
    AOffer.Disabled := cTexts[TOutToResultText.Untyped].Fmt([AOffer.ParameterName]);
  end;
end;

procedure OfferFunction(const AHeader: TSignatureHeader; ASelected: Integer; var AOffer: TOutToResultOffer);
var
  mCount: Integer;
begin
  if (ASelected >= 0) and IsOut(AHeader.Parameters[ASelected]) then
  begin
    AOffer.Parameter := ASelected;
    AOffer.ParameterName := AHeader.Parameters[ASelected].Name;
    AOffer.Title := cTexts[TOutToResultText.OutTitle].Fmt([AOffer.ParameterName]);
    AOffer.Disabled := cTexts[TOutToResultText.AlreadyFunction].Text;
    Exit;
  end;
  AOffer.Direction := TOutToResultDirection.ResultToOut;
  mCount := Length(AHeader.Parameters);
  AOffer.Parameter := mCount;
  AOffer.ParameterName := OutParameterName(AHeader.Parameters);
  AOffer.TypeName := AHeader.ResultType;
  AOffer.Title := cTexts[TOutToResultText.ResultTitle].Text;
  if (mCount > 0) and (AHeader.Parameters[mCount - 1].DefaultValue <> '') then
  begin
    AOffer.Disabled := cTexts[TOutToResultText.DefaultAtEnd].Text;
  end;
end;

{ TOutToResult }

class function TOutToResult.Offer(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  out AOffer: TOutToResultOffer): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mNode: TSyntaxNode;
  mName, mAt, mSelected: Integer;
  mHeader: TSignatureHeader;
begin
  AOffer := Default(TOutToResultOffer);
  Result := False;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mTokens := ATree.Tokens;
  mNode := HeaderNodeAt(ATree, TLineTable.Build(AText).OffsetAt(APosition));
  if mNode = nil then
  begin
    Exit;
  end;
  mName := TPascalSignatures.HeaderNameToken(mTokens, mNode.StartOffset);
  if (mName < 0) or not TPascalSignatures.ReadHeader(AText, mTokens, mName, mHeader) or
    mHeader.HasDirective('message') then
  begin
    Exit;
  end;
  mAt := IdentifierAt(mTokens, APosition);
  mSelected := ParameterAt(mTokens, mHeader, mAt);
  AOffer.NamePosition := mTokens[mName].StartPos;
  AOffer.RoutineName := mHeader.QualifiedName;
  if mHeader.Keyword = 'procedure' then
  begin
    OfferProcedure(mHeader, mSelected, AOffer, Result);
  end
  else if mHeader.Keyword = 'function' then
  begin
    OfferFunction(mHeader, mSelected, AOffer);
    Result := True;
  end;
end;

{ TOutToResultEdit }

class function TOutToResultEdit.Create(AStart, AEnd: Integer; const ANewText: string): TOutToResultEdit;
begin
  Result.StartOffset := AStart;
  Result.EndOffset := AEnd;
  Result.NewText := ANewText;
end;

/// <summary>AText mit AEdits (dürfen sich nicht überlappen).</summary>
function ApplyEdits(const AText: string; const AEdits: TArray<TOutToResultEdit>): string;
var
  mSorted: TArray<TOutToResultEdit>;
  mIndex: Integer;
begin
  mSorted := Copy(AEdits);
  TArray.Sort<TOutToResultEdit>(mSorted, TComparer<TOutToResultEdit>.Construct(
    function(const A, B: TOutToResultEdit): Integer
    begin
      Result := B.StartOffset - A.StartOffset;
      if Result = 0 then
      begin
        Result := B.EndOffset - A.EndOffset;
      end;
    end));
  Result := AText;
  for mIndex := 0 to High(mSorted) do
  begin
    Result := Copy(Result, 1, mSorted[mIndex].StartOffset) + mSorted[mIndex].NewText +
      Copy(Result, mSorted[mIndex].EndOffset + 1, MaxInt);
  end;
end;

{ TOutToResultFile }

constructor TOutToResultFile.Create(const AFileName, AText: string; ATree: TSyntaxTree;
  const AOffer: TOutToResultOffer; const AOptions: TOutToResultOptions);
begin
  inherited Create;
  FFileName := AFileName;
  FText := AText;
  FTree := ATree;
  FOffer := AOffer;
  FOptions := AOptions;
  FLines := TLineTable.Build(AText);
  FEdits := TList<TOutToResultEdit>.Create;
  FRenames := TList<TOutToResultEdit>.Create;
  FTemporaries := TList<Integer>.Create;
  FPreOrder := TSyntaxNode.PreOrder(ATree.Root);
end;

destructor TOutToResultFile.Destroy;
begin
  FTemporaries.Free;
  FRenames.Free;
  FEdits.Free;
  inherited;
end;

function TOutToResultFile.Where(AOffset: Integer): string;
begin
  Result := cTexts[TOutToResultText.PlaceIn].Fmt([ExtractFileName(FFileName), FLines.PositionAt(AOffset).Line + 1]);
end;

procedure TOutToResultFile.Fail(const AReason: string);
begin
  raise EOutToResult.Create(AReason);
end;

function TOutToResultFile.NameToken(const ANamePos: TTextPosition): Integer;
begin
  Result := TokenExactly(FTree.Tokens, FLines.OffsetAt(ANamePos));
end;

function TOutToResultFile.RoutineOfHeader(ANameToken: Integer): TSyntaxNode;
var
  mOffset: Integer;
  mNode, mBlock: TSyntaxNode;
begin
  Result := nil;
  mOffset := FTree.Tokens[ANameToken].Offset;
  for mNode in FPreOrder do
  begin
    if mNode.Kind <> TSyntaxKind.RoutineDecl then
    begin
      Continue;
    end;
    mBlock := mNode.FindChild(TSyntaxKind.Block);
    if (mBlock <> nil) and (mOffset >= mNode.StartOffset) and (mOffset < mBlock.StartOffset) then
    begin
      Result := mNode;
    end;
  end;
end;

function TOutToResultFile.CallAt(ANameOffset: Integer): TSyntaxNode;
var
  mNode, mCallee: TSyntaxNode;
  mToken, mEnd: Integer;
begin
  // Der Aufruf, dessen aufgerufener Ausdruck mit dem Namen endet (F(…), X.F(…), inherited F(…)).
  Result := nil;
  mToken := TokenExactly(FTree.Tokens, ANameOffset);
  if mToken < 0 then
  begin
    Exit;
  end;
  mEnd := ANameOffset + Length(FTree.Tokens[mToken].Text);
  for mNode in FPreOrder do
  begin
    if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount > 0) then
    begin
      mCallee := mNode[0];
      if (mCallee.EndOffset = mEnd) and (mCallee.StartOffset <= ANameOffset) then
      begin
        Result := mNode;
      end;
    end;
  end;
end;

function TOutToResultFile.Slice(AFrom, ATo: Integer): string;
var
  mInside: TArray<TOutToResultEdit>;
  mEdit: TOutToResultEdit;
begin
  mInside := nil;
  for mEdit in FRenames do
  begin
    if (mEdit.StartOffset >= AFrom) and (mEdit.EndOffset <= ATo) then
    begin
      mInside := mInside + [TOutToResultEdit.Create(mEdit.StartOffset - AFrom, mEdit.EndOffset - AFrom,
        mEdit.NewText)];
    end;
  end;
  Result := ApplyEdits(Copy(FText, AFrom + 1, ATo - AFrom), mInside);
end;

function TOutToResultFile.RoutineNumber(ARoutine: TSyntaxNode): Integer;
begin
  Result := High(FPreOrder);
  while (Result >= 0) and (FPreOrder[Result] <> ARoutine) do
  begin
    Dec(Result);
  end;
end;

procedure TOutToResultFile.AddRename(ANode: TSyntaxNode; const ANewText: string);
begin
  FRenames.Add(TOutToResultEdit.Create(ANode.StartOffset, ANode.EndOffset, ANewText));
end;

procedure TOutToResultFile.AddHeader(const ANamePos: TTextPosition; AIsBody: Boolean);
var
  mToken: Integer;
  mHeader: TSignatureHeader;
  mRoutine: TSyntaxNode;
begin
  mToken := NameToken(ANamePos);
  if (mToken < 0) or not TPascalSignatures.ReadHeader(FText, FTree.Tokens, mToken, mHeader) then
  begin
    Fail(cTexts[TOutToResultText.NoHeader].Fmt([Where(FLines.OffsetAt(ANamePos))]));
  end;
  mRoutine := nil;
  if AIsBody then
  begin
    mRoutine := RoutineOfHeader(mToken);
  end;
  if FOffer.Direction = TOutToResultDirection.OutToResult then
  begin
    AddForwardHeader(mHeader);
    if mRoutine <> nil then
    begin
      AddForwardBody(mRoutine, mHeader);
    end;
  end
  else
  begin
    AddReverseHeader(mHeader);
    if mRoutine <> nil then
    begin
      AddReverseBody(mRoutine, mHeader);
    end;
  end;
end;

/// <summary>Token des Schlüsselworts AWord zwischen AFirst und ALast; -1 ohne.</summary>
function KeywordToken(const ATokens: TArray<TPascalToken>; AFirst, ALast: Integer; const AWord: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := AFirst to ALast do
  begin
    if SameText(ATokens[mIndex].Text, AWord) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

procedure TOutToResultFile.AddForwardHeader(const AHeader: TSignatureHeader);
var
  mTokens: TArray<TPascalToken>;
  mKeyword: Integer;
  mParameters: TArray<TSignatureParameter>;
  mIndex: Integer;
begin
  mTokens := FTree.Tokens;
  if (FOffer.Parameter > High(AHeader.Parameters)) or not IsOut(AHeader.Parameters[FOffer.Parameter]) or
    (AHeader.OpenToken < 0) then
  begin
    Fail(cTexts[TOutToResultText.NotOut].Fmt([Where(mTokens[AHeader.NameToken].Offset), FOffer.ParameterName]));
  end;
  mKeyword := KeywordToken(mTokens, AHeader.StartToken, AHeader.NameToken, 'procedure');
  FEdits.Add(TOutToResultEdit.Create(mTokens[mKeyword].Offset, mTokens[mKeyword].Offset +
    Length(mTokens[mKeyword].Text), 'function'));
  mParameters := nil;
  for mIndex := 0 to High(AHeader.Parameters) do
  begin
    if mIndex <> FOffer.Parameter then
    begin
      mParameters := mParameters + [AHeader.Parameters[mIndex]];
    end;
  end;
  FEdits.Add(TOutToResultEdit.Create(mTokens[AHeader.OpenToken].Offset, mTokens[AHeader.CloseToken].Offset + 1,
    TPascalSignatures.ParameterList(mParameters, True) + ': ' + FOffer.TypeName));
end;

/// <summary>Ist ANode das Ziel einer Zuweisung (X := …)?</summary>
function IsAssigned(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.AssignStatement) and
    (ANode.Parent[0] = ANode);
end;

procedure TOutToResultFile.AddForwardBody(ARoutine: TSyntaxNode; const AHeader: TSignatureHeader);
var
  mBody, mUse: TSyntaxNode;
  mName: string;
  mUses: TArray<TSyntaxNode>;
begin
  mBody := TRoutineBody.BodyOf(ARoutine);
  mName := AHeader.Parameters[FOffer.Parameter].Name;
  if TSyntaxNode.UsedInNestedRoutine(ARoutine, mName) then
  begin
    Fail(cTexts[TOutToResultText.NestedUse].Fmt([Where(ARoutine.StartOffset), mName]));
  end;
  if OwnUses(mBody, cResult) <> nil then
  begin
    Fail(cTexts[TOutToResultText.ResultTaken].Fmt([Where(ARoutine.StartOffset), cResult]));
  end;
  mUses := OwnUses(mBody, mName);
  if (mUses <> nil) and not IsAssigned(mUses[0]) then
  begin
    FWarnings := FWarnings + [cTexts[TOutToResultText.ReadBeforeWrite].Fmt([Where(mUses[0].StartOffset), mName])];
  end;
  for mUse in mUses do
  begin
    AddRename(mUse, cResult);
  end;
  AddBareInherited(mBody, AHeader);
end;

procedure TOutToResultFile.AddBareInherited(ABody: TSyntaxNode; const AHeader: TSignatureHeader);
var
  mTokens: TArray<TPascalToken>;
  mIndex, mNext: Integer;
  mArguments: TArray<string>;
  mParameter: Integer;
  mName: string;
begin
  // inherited; übergibt alle Parameter; als Funktion liefert es das Ergebnis nur mit Zuweisung.
  mTokens := FTree.Tokens;
  mArguments := nil;
  for mParameter := 0 to High(AHeader.Parameters) do
  begin
    if mParameter <> FOffer.Parameter then
    begin
      mArguments := mArguments + [AHeader.Parameters[mParameter].Name];
    end;
  end;
  mName := mTokens[AHeader.NameToken].Text;
  if mArguments <> nil then
  begin
    mName := mName + '(' + string.Join(', ', mArguments) + ')';
  end;
  for mIndex := TokenFrom(mTokens, ABody.StartOffset) to TokenFrom(mTokens, ABody.EndOffset) - 1 do
  begin
    mNext := NextCodeAfter(mTokens, mIndex);
    if SameText(mTokens[mIndex].Text, 'inherited') and (mNext <= High(mTokens)) and
      (mTokens[mNext].IsSymbol(';') or IsKeywordIn(mTokens[mNext], ['end', 'else', 'until', 'except', 'finally']))
    then
    begin
      FEdits.Add(TOutToResultEdit.Create(mTokens[mIndex].Offset, mTokens[mIndex].Offset + Length(mTokens[mIndex].Text),
        cResult + ' := inherited ' + mName));
    end;
  end;
end;

procedure TOutToResultFile.AddCall(const ANamePos: TTextPosition);
var
  mCall: TSyntaxNode;
begin
  mCall := CallAt(FLines.OffsetAt(ANamePos));
  if mCall = nil then
  begin
    Fail(cTexts[TOutToResultText.NoCall].Fmt([Where(FLines.OffsetAt(ANamePos)), FOffer.RoutineName]));
  end;
  Inc(FCalls);
  if FOffer.Direction = TOutToResultDirection.OutToResult then
  begin
    AddForwardCall(mCall);
  end
  else
  begin
    AddReverseCall(mCall);
  end;
end;

/// <summary>Anweisung, die nur aus ACall besteht (auch inherited F(…)); nil sonst.</summary>
function OwnStatement(ACall: TSyntaxNode): TSyntaxNode;
var
  mNode: TSyntaxNode;
begin
  Result := nil;
  mNode := ACall;
  if (mNode.Parent <> nil) and (mNode.Parent.Kind = TSyntaxKind.InheritedExpr) then
  begin
    mNode := mNode.Parent;
  end;
  if (mNode.Parent <> nil) and (mNode.Parent.Kind = TSyntaxKind.CallStatement) and (mNode.Parent[0] = mNode) then
  begin
    Result := mNode.Parent;
  end;
end;

procedure TOutToResultFile.AddForwardCall(ACall: TSyntaxNode);
var
  mStatement, mArgument, mRoutine: TSyntaxNode;
  mFrom, mTo: Integer;
  mLocal: TOutToResultLocal;
begin
  mStatement := OwnStatement(ACall);
  if mStatement = nil then
  begin
    Fail(cTexts[TOutToResultText.CallInExpression].Fmt([Where(ACall.StartOffset), FOffer.RoutineName]));
  end;
  if ACall.ChildCount <= FOffer.Parameter + 1 then
  begin
    Fail(cTexts[TOutToResultText.NoArgument].Fmt([Where(ACall.StartOffset), FOffer.ParameterName]));
  end;
  mArgument := ACall[FOffer.Parameter + 1];
  if not (mArgument.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess,
    TSyntaxKind.Dereference]) then
  begin
    Fail(cTexts[TOutToResultText.NotAssignable].Fmt([Where(mArgument.StartOffset), FOffer.ParameterName]));
  end;
  // Das Argument samt Komma entfernen: hinter dem vorigen bis zu seinem Ende, sonst bis zum nächsten.
  if FOffer.Parameter > 0 then
  begin
    mFrom := ACall[FOffer.Parameter].EndOffset;
    mTo := mArgument.EndOffset;
  end
  else if ACall.ChildCount > 2 then
  begin
    mFrom := mArgument.StartOffset;
    mTo := ACall[2].StartOffset;
  end
  else
  begin
    mFrom := ACall[0].EndOffset;
    mTo := ACall.EndOffset;
  end;
  FEdits.Add(TOutToResultEdit.Create(mStatement.StartOffset, ACall.EndOffset, Slice(mArgument.StartOffset,
    mArgument.EndOffset) + ' := ' + Slice(mStatement.StartOffset, mFrom) + Slice(mTo, ACall.EndOffset)));
  mRoutine := TRoutineBody.RoutineAt(FTree, mStatement.StartOffset);
  if (mArgument.Kind = TSyntaxKind.Identifier) and (mRoutine <> nil) then
  begin
    mLocal.Routine := RoutineNumber(mRoutine);
    mLocal.Name := mArgument.Name;
    FLocals := FLocals + [mLocal];
  end;
end;

procedure TOutToResultFile.AddReverseHeader(const AHeader: TSignatureHeader);
var
  mTokens: TArray<TPascalToken>;
  mKeyword, mFrom: Integer;
  mParameters: TArray<TSignatureParameter>;
  mNew: TSignatureParameter;
begin
  mTokens := FTree.Tokens;
  if AHeader.Keyword <> 'function' then
  begin
    Fail(cTexts[TOutToResultText.NoHeader].Fmt([Where(mTokens[AHeader.NameToken].Offset)]));
  end;
  mKeyword := KeywordToken(mTokens, AHeader.StartToken, AHeader.NameToken, 'function');
  FEdits.Add(TOutToResultEdit.Create(mTokens[mKeyword].Offset, mTokens[mKeyword].Offset +
    Length(mTokens[mKeyword].Text), 'procedure'));
  mNew := Default(TSignatureParameter);
  mNew.Modifier := 'out';
  mNew.Name := FOffer.ParameterName;
  mNew.TypeName := FOffer.TypeName;
  mNew.Group := -1;
  mParameters := AHeader.Parameters + [mNew];
  // Von der Klammer (bzw. dem Ende des Namens) bis vor das ";" hinter dem Rückgabetyp.
  if AHeader.OpenToken >= 0 then
  begin
    mFrom := mTokens[AHeader.OpenToken].Offset;
  end
  else
  begin
    mFrom := TPascalSignatures.SkipGenerics(mTokens, NextCodeAfter(mTokens, AHeader.NameToken));
    mFrom := mTokens[PreviousCode(mTokens, mFrom)].Offset + Length(mTokens[PreviousCode(mTokens, mFrom)].Text);
  end;
  FEdits.Add(TOutToResultEdit.Create(mFrom, mTokens[AHeader.EndToken].Offset,
    TPascalSignatures.ParameterList(mParameters, True)));
end;

procedure TOutToResultFile.AddReverseBody(ARoutine: TSyntaxNode; const AHeader: TSignatureHeader);
var
  mBody, mUse: TSyntaxNode;
  mName: string;
begin
  mBody := TRoutineBody.BodyOf(ARoutine);
  if TSyntaxNode.IdentifierUses(ARoutine, FOffer.ParameterName) <> nil then
  begin
    Fail(cTexts[TOutToResultText.NameTaken].Fmt([Where(ARoutine.StartOffset), FOffer.ParameterName]));
  end;
  for mUse in OwnUses(mBody, cResult) do
  begin
    AddRename(mUse, FOffer.ParameterName);
  end;
  // Alte Schreibweise: Zuweisung an den Funktionsnamen.
  mName := FTree.Tokens[AHeader.NameToken].Text;
  for mUse in OwnUses(mBody, mName) do
  begin
    if IsAssigned(mUse) then
    begin
      AddRename(mUse, FOffer.ParameterName);
    end;
  end;
  AddExitValues(mBody);
end;

procedure TOutToResultFile.AddExitValues(ABody: TSyntaxNode);
var
  mExit, mCall, mStatement: TSyntaxNode;
  mText: string;
begin
  for mExit in OwnUses(ABody, 'Exit') do
  begin
    mCall := mExit.Parent;
    if (mCall = nil) or (mCall.Kind <> TSyntaxKind.Call) or (mCall.ChildCount <> 2) or (mCall[0] <> mExit) then
    begin
      Continue;
    end;
    mStatement := OwnStatement(mCall);
    if mStatement = nil then
    begin
      Continue;
    end;
    mText := FOffer.ParameterName + ' := ' + Slice(mCall[1].StartOffset, mCall[1].EndOffset) + '; Exit';
    if not TRoutineBody.InList(mStatement) then
    begin
      mText := 'begin ' + mText + '; end';
    end;
    FEdits.Add(TOutToResultEdit.Create(mStatement.StartOffset, mStatement.EndOffset, mText));
  end;
end;

function TOutToResultFile.CallWithArgument(ACall: TSyntaxNode; const AArgument: string): string;
var
  mLast: Integer;
begin
  if ACall.ChildCount > 1 then
  begin
    mLast := ACall[ACall.ChildCount - 1].EndOffset;
    Result := Slice(ACall.StartOffset, mLast) + ', ' + AArgument + Slice(mLast, ACall.EndOffset);
  end
  else
  begin
    Result := Slice(ACall.StartOffset, ACall[0].EndOffset) + '(' + AArgument + ')';
  end;
end;

procedure TOutToResultFile.AddReverseCall(ACall: TSyntaxNode);
var
  mNode: TSyntaxNode;
begin
  mNode := ACall;
  if (mNode.Parent <> nil) and (mNode.Parent.Kind = TSyntaxKind.InheritedExpr) then
  begin
    mNode := mNode.Parent;
  end;
  if (mNode.Parent <> nil) and (mNode.Parent.Kind = TSyntaxKind.AssignStatement) and (mNode.Parent.ChildCount = 2)
    and (mNode.Parent[1] = mNode) then
  begin
    AddReverseAssignment(ACall, mNode.Parent);
  end
  else
  begin
    AddReverseTemporary(ACall, mNode);
  end;
end;

procedure TOutToResultFile.AddReverseAssignment(ACall, AStatement: TSyntaxNode);
var
  mTarget: TSyntaxNode;
  mDirect: Boolean;
begin
  mTarget := AStatement[0];
  // Ein Ziel, das auch in den Argumenten steht, wäre Eingabe und Ausgabe zugleich: Verwaltete Typen leert schon der
  // Aufruf (#4528).
  mDirect := (mTarget.Kind = TSyntaxKind.Identifier) and
    (TSyntaxNode.IdentifierUses(ACall, mTarget.Name) = nil);
  if mDirect and Assigned(FOptions.Targets) then
  begin
    mDirect := FOptions.Targets(mTarget.StartOffset) = TOutToResultTargetKind.SameTypeVariable;
  end
  else if mDirect then
  begin
    mDirect := SameText(mTarget.Name, cResult);
  end;
  if not mDirect then
  begin
    AddReverseTemporary(ACall, AStatement);
    Exit;
  end;
  FEdits.Add(TOutToResultEdit.Create(AStatement.StartOffset, ACall.EndOffset,
    Slice(AStatement[1].StartOffset, ACall.StartOffset) + CallWithArgument(ACall, Slice(mTarget.StartOffset,
    mTarget.EndOffset))));
end;

procedure TOutToResultFile.CheckPlace(ANode, AStatement: TSyntaxNode);
var
  mChild, mParent: TSyntaxNode;
begin
  // Vor die Anweisung gezogen würde der Aufruf genau einmal ausgewertet: nicht in Schleifenköpfen, nicht hinter
  // and/or (Kurzschluss) und nicht in einem Zweig eines bedingten Ausdrucks.
  if AStatement.Kind in [TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement, TSyntaxKind.ForStatement,
    TSyntaxKind.ForInStatement] then
  begin
    Fail(cTexts[TOutToResultText.LoopCondition].Fmt([Where(ANode.StartOffset)]));
  end;
  mChild := ANode;
  mParent := ANode.Parent;
  while (mParent <> nil) and (mChild <> AStatement) do
  begin
    if (mParent.Kind = TSyntaxKind.IfExpr) or ((mParent.Kind = TSyntaxKind.BinaryExpr) and
      MatchText(mParent.Name, ['and', 'or']) and (mParent.ChildCount > 1) and (mParent[0] <> mChild)) then
    begin
      Fail(cTexts[TOutToResultText.ShortCircuit].Fmt([Where(ANode.StartOffset)]));
    end;
    mChild := mParent;
    mParent := mParent.Parent;
  end;
end;

function TOutToResultFile.TemporaryName: string;
var
  mBase: string;
  mNumber: Integer;
begin
  mBase := FOffer.RoutineName;
  if Pos('.', mBase) > 0 then
  begin
    mBase := Copy(mBase, LastDelimiter('.', mBase) + 1, MaxInt);
  end;
  mBase := 'm' + mBase;
  Result := TRoutineBody.UniqueName(FTree.Tokens, mBase);
  mNumber := 1;
  while IndexText(Result, FNames) >= 0 do
  begin
    Inc(mNumber);
    Result := TRoutineBody.UniqueName(FTree.Tokens, mBase + IntToStr(mNumber));
  end;
  FNames := FNames + [Result];
end;

/// <summary>Anfang des Aufrufs samt inherited davor.</summary>
function InheritedStart(ACall: TSyntaxNode): Integer;
begin
  Result := ACall.StartOffset;
  if (ACall.Parent <> nil) and (ACall.Parent.Kind = TSyntaxKind.InheritedExpr) then
  begin
    Result := ACall.Parent.StartOffset;
  end;
end;

procedure TOutToResultFile.AddReverseTemporary(ACall, AStatement: TSyntaxNode);
var
  mStatement, mRoutine: TSyntaxNode;
  mName, mLead: string;
  mVariable: TTextEdit;
  mAt: Integer;
begin
  mStatement := AStatement;
  while (mStatement <> nil) and not TRoutineBody.IsStatement(mStatement) do
  begin
    mStatement := mStatement.Parent;
  end;
  mRoutine := TRoutineBody.RoutineAt(FTree, ACall.StartOffset);
  if (mStatement = nil) or (mRoutine = nil) or not TRoutineBody.InList(mStatement) then
  begin
    Fail(cTexts[TOutToResultText.NotInList].Fmt([Where(ACall.StartOffset)]));
  end;
  CheckPlace(ACall, mStatement);
  mName := TemporaryName;
  mLead := '';
  if FOptions.InlineVar then
  begin
    mLead := 'var ' + mName + ': ' + FOffer.TypeName + ';' + TTextLines.LineBreakOf(FText) +
      TTextLines.IndentOf(FText, mStatement.StartPos.Line);
  end
  else
  begin
    mVariable := TRoutineBody.AddVariable(FText, mRoutine, mName, FOffer.TypeName, TFormatStyle.Default);
    FEdits.Add(TOutToResultEdit.Create(FLines.OffsetAt(mVariable.Range.StartPos),
      FLines.OffsetAt(mVariable.Range.EndPos), mVariable.NewText));
  end;
  if OwnStatement(ACall) = mStatement then
  begin
    // Aufruf als Anweisung: Das Ergebnis wurde verworfen, die Hilfsvariable nimmt es auf.
    FEdits.Add(TOutToResultEdit.Create(mStatement.StartOffset, mStatement.EndOffset, mLead +
      Slice(mStatement.StartOffset, ACall.StartOffset) + CallWithArgument(ACall, mName)));
    Exit;
  end;
  mAt := mStatement.StartOffset;
  if FTemporaries.IndexOf(mAt) >= 0 then
  begin
    Fail(cTexts[TOutToResultText.TwoCalls].Fmt([Where(ACall.StartOffset), FOffer.RoutineName]));
  end;
  FTemporaries.Add(mAt);
  FEdits.Add(TOutToResultEdit.Create(mAt, mAt, mLead + Slice(InheritedStart(ACall), ACall.StartOffset) +
    CallWithArgument(ACall, mName) + ';' + TTextLines.LineBreakOf(FText) +
    TTextLines.IndentOf(FText, mStatement.StartPos.Line)));
  FRenames.Add(TOutToResultEdit.Create(InheritedStart(ACall), ACall.EndOffset, mName));
end;

function TOutToResultFile.NewText: string;
var
  mEdits: TArray<TOutToResultEdit>;
  mRename: TOutToResultEdit;
  mInside: Boolean;
  mEdit: TOutToResultEdit;
begin
  mEdits := FEdits.ToArray;
  for mRename in FRenames do
  begin
    mInside := False;
    for mEdit in FEdits do
    begin
      mInside := mInside or ((mRename.StartOffset >= mEdit.StartOffset) and (mRename.EndOffset <= mEdit.EndOffset) and
        (mEdit.EndOffset > mEdit.StartOffset));
    end;
    if not mInside then
    begin
      mEdits := mEdits + [mRename];
    end;
  end;
  Result := ApplyEdits(FText, mEdits);
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.OutToResult', cTexts);

end.
