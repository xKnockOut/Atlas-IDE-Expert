/// <summary>Findet wortgleiche Rümpfe über Units hinweg über Fingerabdrücke der normalisierten Token-Folge
/// (duplicate-routine-body, --check-duplicates).</summary>
/// <remarks>
/// Wortgleiche Rümpfe über Units hinweg (Kopien-Prüfung, Regel duplicate-routine-body und --check-duplicates).
///
/// Je Routine mit Rumpf ein Fingerabdruck über die normalisierte Token-Folge des Rumpfs: alles hinter dem Kopf bis
/// zum Ende der Routine, also auch lokale Deklarationen und lokale Routinen. Normalisiert heißt: ohne Kommentare und
/// Leerraum, Bezeichner, Schlüsselwörter und Direktiven ohne Groß-/Kleinschreibung, Zahlen, Strings und Symbole
/// unverändert. Name und Parameter der Routine zählen nicht: TA.Show und TB.Show mit gleichem Rumpf sind Kopien.
///
/// Find bildet Gruppen gleicher Fingerabdrücke ab einer Mindestzahl von Zeilen, deren Mitglieder in mindestens zwei
/// Units liegen; Kopien nur innerhalb einer Unit zählen nicht. Erzeugte Units (IsGenerated) gehören nicht dazu.
/// Eine lokale Routine bildet keine eigene Gruppe, wenn alle ihre Fassungen in Routinen stehen, die selbst eine
/// Gruppe bilden: Die äußere Gruppe meldet die Kopie schon.
///
/// Strukturgleiche Rümpfe (#3922, --check-duplicates=structure): Mit AShapes bekommt jede Routine zusätzlich die Form
/// aus TDuplicateShapes (lokale Namen, Parameter und Literale normalisiert). FindStructure bildet daraus Gruppen ab
/// einer Mindestzahl von Token wie Find, ohne Gruppen, deren Fassungen alle wortgleich sind und die Find ab seiner
/// Mindestlänge in Zeilen schon meldet. Ihre Fingerabdrücke beginnen mit cStructurePrefix, so stehen beide Arten in
/// derselben Baseline. Ein Rumpf aus nur einer Literal-Liste (TBodyShape.LiteralList, #3989) bekommt keine Form und ist
/// damit nie strukturgleich.</remarks>
unit Atlas.Common.Metrics.DuplicateBodies;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Fingerabdruck des Rumpfs einer Routine.</summary>
  TRoutineBody = record
    /// <summary>Name wie im Kopf (TFoo.Bar); lokale Routinen mit der äußeren davor (TFoo.Bar.Inner).</summary>
    Name: string;
    /// <summary>Zeile des Kopfs, ab 1.</summary>
    Line: Integer;
    /// <summary>Kopf der Routine (vom ersten Token bis zum Ende des Kopfs); dort stehen Treffer der Regel.</summary>
    HeaderRange: TTextRange;
    /// <summary>Zeilen vom ersten bis zum letzten Token des Rumpfs.</summary>
    BodyLines: Integer;
    /// <summary>Fingerabdruck der normalisierten Token-Folge (16 Hex-Ziffern).</summary>
    Hash: string;
    /// <summary>Fingerabdruck der umschließenden Routine; '' für Routinen auf oberster Ebene.</summary>
    OuterHash: string;
    /// <summary>Fingerabdruck der strukturgleichen Form (mit cStructurePrefix); '' ohne AShapes und für eine
    /// Literal-Liste.</summary>
    Shape: string;
    /// <summary>Form der umschließenden Routine; '' auf oberster Ebene und ohne AShapes.</summary>
    OuterShape: string;
    /// <summary>Token des Rumpfs ohne Kommentare; 0 ohne AShapes.</summary>
    Tokens: Integer;
    /// <summary>Lokale Namen und Parameter in der Reihenfolge der ersten Verwendung; nil ohne AShapes.</summary>
    Names: TArray<string>;
  end;

  /// <summary>Die Rümpfe einer Unit.</summary>
  TDuplicateBodyUnit = record
    /// <summary>Pfad, unter dem die Unit gemeldet wird (relativ zur Wurzel, mit „/“).</summary>
    Path: string;
    Bodies: TArray<TRoutineBody>;
    /// <summary>Setzt Path und Bodies unverändert.</summary>
    constructor Create(const APath: string; const ABodies: TArray<TRoutineBody>);
  end;

  /// <summary>Eine Fassung eines Rumpfs in einer Gruppe.</summary>
  TDuplicateBodyMember = record
    Path: string;
    Routine: string;
    /// <summary>Zeile des Kopfs, ab 1.</summary>
    Line: Integer;
    /// <summary>Nur strukturgleiche Gruppen: lokale Namen in der Reihenfolge der ersten Verwendung.</summary>
    Names: TArray<string>;
    /// <summary>"Pfad:Routine", Schlüssel in der Baseline.</summary>
    function Key: string;
  end;

  /// <summary>Routinen mit wortgleichem Rumpf in verschiedenen Units.</summary>
  TDuplicateBodyGroup = record
    Hash: string;
    BodyLines: Integer;
    /// <summary>Nur strukturgleiche Gruppen: Token des Rumpfs.</summary>
    Tokens: Integer;
    /// <summary>Nach Pfad und Routine sortiert.</summary>
    Members: TArray<TDuplicateBodyMember>;
  end;

  TDuplicateBodies = record
  public const
    /// <summary>Vorgabe für die Mindestzahl der Zeilen eines Rumpfs.</summary>
    cMinBodyLines = 6;
    /// <summary>Anfang der Fingerabdrücke strukturgleicher Formen.</summary>
    cStructurePrefix = 's';
  public
    /// <summary>Fingerabdrücke aller Routinen mit begin-Rumpf in ATree (ohne asm-Rümpfe und forward/external), nach
    /// Position; mit AShapes auch die strukturgleichen Formen.</summary>
    class function Bodies(ATree: TSyntaxTree; AShapes: Boolean = False): TArray<TRoutineBody>; static;
    /// <summary>Parst AText und liefert die Fingerabdrücke; nil für erzeugte Units.</summary>
    class function ForText(const AText: string; AShapes: Boolean = False): TArray<TRoutineBody>; static;
    /// <summary>Normalisierte Token-Folge ATokens[AFirst..ALast]: Kommentare fehlen, Bezeichner, Schlüsselwörter und
    /// Direktiven in Kleinbuchstaben, getrennt durch #1.</summary>
    class function Normalized(const ATokens: TArray<TPascalToken>; AFirst, ALast: Integer): string; static;
    /// <summary>64-Bit-Fingerabdruck von AText als 16 Hex-Ziffern (zwei FNV-1a-Läufe über die UTF-16-Zeichen).
    /// </summary>
    class function Fingerprint(const AText: string): string; static;
    /// <summary>Erzeugte Unit: Der Kopf (erste 15 Zeilen) sagt „nicht von Hand ändern“, „do not edit“,
    /// „auto-generated“ oder „automatically generated“.</summary>
    class function IsGenerated(const AText: string): Boolean; static;
    /// <summary>APaths nach Pfad sortiert, ohne Groß-/Kleinschreibung, bei Gleichstand ordinal (TArray.Sort ist
    /// nicht stabil).</summary>
    class function SortedPaths(const APaths: TArray<string>): TArray<string>; static;
    /// <summary>Gruppen in AUnits mit Rümpfen ab AMinLines Zeilen und Mitgliedern in mindestens zwei Units; nach
    /// Zeilen absteigend, dann nach Fingerabdruck.</summary>
    class function Find(const AUnits: TArray<TDuplicateBodyUnit>; AMinLines: Integer): TArray<TDuplicateBodyGroup>;
      static;
    /// <summary>Strukturgleiche Gruppen in AUnits (Rümpfe mit AShapes) ab AMinTokens Token und mit Mitgliedern in
    /// mindestens zwei Units, ohne Gruppen aus lauter wortgleichen Fassungen, die Find mit AMinLines meldet; Reihenfolge
    /// wie bei Find.</summary>
    class function FindStructure(const AUnits: TArray<TDuplicateBodyUnit>; AMinTokens: Integer;
      AMinLines: Integer = cMinBodyLines): TArray<TDuplicateBodyGroup>; static;
    /// <summary>Ist AHash der Fingerabdruck einer strukturgleichen Gruppe?</summary>
    class function IsStructure(const AHash: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Metrics.DuplicateShapes;

const
  /// <summary>Zeilen am Anfang der Unit, in denen IsGenerated die Marke sucht.</summary>
  cHeaderLines = 15;
  /// <summary>Marken erzeugter Units, in Kleinbuchstaben.</summary>
  cGeneratedMarks: array[0..3] of string = ('nicht von hand', // german-ok: Marke im Kopf erzeugter Units
    'do not edit', 'auto-generated', 'automatically generated');
  cFnvPrime = 16777619;
  cFnvOffset = 2166136261;
  /// <summary>Zweiter Startwert, damit die zweite Hälfte des Fingerabdrucks unabhängig von der ersten ist.</summary>
  cFnvOffsetSecond = 3735928559;

{ TDuplicateBodyUnit }

constructor TDuplicateBodyUnit.Create(const APath: string; const ABodies: TArray<TRoutineBody>);
begin
  Path := APath;
  Bodies := ABodies;
end;

{ TDuplicateBodyMember }

function TDuplicateBodyMember.Key: string;
begin
  Result := Path + ':' + Routine;
end;

{ Hilfen }

/// <summary>Letzte Rumpf-Knoten (Block) von ARoutine; nil ohne begin-Rumpf.</summary>
function BlockOf(ARoutine: TSyntaxNode): TSyntaxNode;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := ARoutine.ChildCount - 1 downto 0 do
  begin
    if ARoutine[mIndex].Kind = TSyntaxKind.Block then
    begin
      Exit(ARoutine[mIndex]);
    end;
  end;
end;

/// <summary>Routinen mit begin-Rumpf in ATree, äußere vor inneren, sonst nach Position.</summary>
function FindRoutines(ATree: TSyntaxTree): TArray<TSyntaxNode>;
var
  mStack: TStack<TSyntaxNode>;
  mList: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  mStack := TStack<TSyntaxNode>.Create;
  mList := TList<TSyntaxNode>.Create;
  try
    mStack.Push(ATree.Root);
    while mStack.Count > 0 do
    begin
      mNode := mStack.Pop;
      if (mNode.Kind = TSyntaxKind.RoutineDecl) and (BlockOf(mNode) <> nil) then
      begin
        mList.Add(mNode);
      end;
      // In Rümpfen stehen keine Routinen (anonyme Methoden gehören zur Routine); lokale Routinen sind Kinder der
      // RoutineDecl vor dem Block.
      if not (mNode.Kind in [TSyntaxKind.Block, TSyntaxKind.AsmBlock]) then
      begin
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mStack.Push(mNode[mIndex]);
        end;
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
    mStack.Free;
  end;
end;

/// <summary>Index des letzten Tokens vor AOffset, ab AFirst gesucht.</summary>
function LastTokenBefore(const ATokens: TArray<TPascalToken>; AFirst, AOffset: Integer): Integer;
begin
  Result := TSyntaxTree.FirstTokenOf(ATokens, AOffset) - 1;
  if Result < AFirst then
  begin
    Result := AFirst - 1;
  end;
end;

/// <summary>Strukturgleiche Form von ATokens[AFirst..ALast] in ABody.</summary>
procedure ShapeOf(ARoutine: TSyntaxNode; const ATokens: TArray<TPascalToken>; AFirst, ALast: Integer;
  var ABody: TRoutineBody);
var
  mShape: TBodyShape;
begin
  mShape := TDuplicateShapes.Measure(ARoutine, ATokens, AFirst, ALast);
  if not mShape.LiteralList then
  begin
    ABody.Shape := TDuplicateBodies.cStructurePrefix + TDuplicateBodies.Fingerprint(mShape.Text);
  end;
  ABody.Tokens := mShape.Tokens;
  ABody.Names := mShape.Names;
end;

/// <summary>Fingerabdruck einer Routine ohne OuterHash; False ohne Token im Rumpf.</summary>
function BodyOf(ATree: TSyntaxTree; ARoutine: TSyntaxNode; AShapes: Boolean; out ABody: TRoutineBody): Boolean;
var
  mHeader: TSyntaxNode;
  mStart, mFirst, mLast: Integer;
  mTokens: TArray<TPascalToken>;
begin
  ABody := Default(TRoutineBody);
  mTokens := ATree.Tokens;
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  mStart := ARoutine.StartOffset;
  ABody.HeaderRange := TTextRange.Create(ARoutine.StartPos, ARoutine.StartPos);
  if mHeader <> nil then
  begin
    mStart := mHeader.EndOffset;
    ABody.HeaderRange := TTextRange.Create(ARoutine.StartPos, mHeader.EndPos);
  end;
  mFirst := TSyntaxTree.FirstTokenOf(mTokens, mStart);
  // Kommentare direkt hinter dem Kopf gehören nicht zum Rumpf.
  while (mFirst < Length(mTokens)) and (mTokens[mFirst].Kind = TPascalTokenKind.Comment) do
  begin
    Inc(mFirst);
  end;
  mLast := LastTokenBefore(mTokens, mFirst, ARoutine.EndOffset);
  if (mFirst >= Length(mTokens)) or (mLast < mFirst) then
  begin
    Exit(False);
  end;
  ABody.Name := TSyntaxNodes.RoutinePath(ARoutine);
  ABody.Line := ARoutine.StartPos.Line + 1;
  ABody.BodyLines := mTokens[mLast].EndPos.Line - mTokens[mFirst].StartPos.Line + 1;
  ABody.Hash := TDuplicateBodies.Fingerprint(TDuplicateBodies.Normalized(mTokens, mFirst, mLast));
  if AShapes then
  begin
    ShapeOf(ARoutine, mTokens, mFirst, mLast, ABody);
  end;
  Result := True;
end;

{ TDuplicateBodies }

class function TDuplicateBodies.Normalized(const ATokens: TArray<TPascalToken>; AFirst, ALast: Integer): string;
var
  mBuilder: TStringBuilder;
  mIndex: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mIndex := AFirst to ALast do
    begin
      case ATokens[mIndex].Kind of
        TPascalTokenKind.Comment:
          Continue;
        TPascalTokenKind.Identifier, TPascalTokenKind.Keyword, TPascalTokenKind.Directive:
          mBuilder.Append(LowerCase(ATokens[mIndex].Text));
      else
        mBuilder.Append(ATokens[mIndex].Text);
      end;
      mBuilder.Append(#1);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TDuplicateBodies.Fingerprint(const AText: string): string;
var
  mFirst, mSecond: Cardinal;
  mChar: Char;
begin
  mFirst := cFnvOffset;
  mSecond := cFnvOffsetSecond;
  for mChar in AText do
  begin
    // In 64 Bit gerechnet und abgeschnitten: kein Überlauf, auch mit Überlaufprüfung.
    mFirst := Cardinal((UInt64(mFirst xor Ord(mChar)) * cFnvPrime) and $FFFFFFFF);
    mSecond := Cardinal((UInt64(mSecond xor (Ord(mChar) + 1)) * cFnvPrime) and $FFFFFFFF);
  end;
  Result := LowerCase(IntToHex(mFirst, 8) + IntToHex(mSecond, 8));
end;

class function TDuplicateBodies.IsGenerated(const AText: string): Boolean;
var
  mHead, mMark: string;
  mPosition, mLines: Integer;
begin
  mLines := 0;
  mPosition := 1;
  while (mPosition <= Length(AText)) and (mLines < cHeaderLines) do
  begin
    if AText[mPosition] = #10 then
    begin
      Inc(mLines);
    end;
    Inc(mPosition);
  end;
  mHead := LowerCase(Copy(AText, 1, mPosition - 1));
  for mMark in cGeneratedMarks do
  begin
    if Pos(mMark, mHead) > 0 then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TDuplicateBodies.SortedPaths(const APaths: TArray<string>): TArray<string>;
begin
  Result := Copy(APaths);
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := CompareText(ALeft, ARight);
      if Result = 0 then
      begin
        Result := CompareStr(ALeft, ARight);
      end;
    end));
end;

/// <summary>Die umschließende Routine von ARoutine; nil auf oberster Ebene.</summary>
function OuterRoutine(ARoutine: TSyntaxNode): TSyntaxNode;
begin
  Result := ARoutine.Parent;
  while (Result <> nil) and (Result.Kind <> TSyntaxKind.RoutineDecl) do
  begin
    Result := Result.Parent;
  end;
end;

class function TDuplicateBodies.Bodies(ATree: TSyntaxTree; AShapes: Boolean): TArray<TRoutineBody>;
var
  mRoutines: TArray<TSyntaxNode>;
  mOuters: TDictionary<TSyntaxNode, TRoutineBody>;
  mList: TList<TRoutineBody>;
  mNode, mOuter: TSyntaxNode;
  mBody, mOuterBody: TRoutineBody;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mRoutines := FindRoutines(ATree);
  mOuters := TDictionary<TSyntaxNode, TRoutineBody>.Create;
  try
    mList := TList<TRoutineBody>.Create;
    try
      for mNode in mRoutines do
      begin
        if not BodyOf(ATree, mNode, AShapes, mBody) then
        begin
          Continue;
        end;
        mOuter := OuterRoutine(mNode);
        if (mOuter <> nil) and mOuters.TryGetValue(mOuter, mOuterBody) then
        begin
          mBody.OuterHash := mOuterBody.Hash;
          mBody.OuterShape := mOuterBody.Shape;
        end;
        mOuters.AddOrSetValue(mNode, mBody);
        mList.Add(mBody);
      end;
      mList.Sort(TComparer<TRoutineBody>.Construct(
        function(const ALeft, ARight: TRoutineBody): Integer
        begin
          Result := ALeft.Line - ARight.Line;
          if Result = 0 then
          begin
            Result := CompareStr(ALeft.Name, ARight.Name);
          end;
        end));
      Result := mList.ToArray;
    finally
      mList.Free;
    end;
  finally
    mOuters.Free;
  end;
end;

class function TDuplicateBodies.ForText(const AText: string; AShapes: Boolean): TArray<TRoutineBody>;
var
  mTree: TSyntaxTree;
begin
  Result := nil;
  if IsGenerated(AText) then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := Bodies(mTree, AShapes);
  finally
    mTree.Free;
  end;
end;

type
  /// <summary>Gesammelte Fassungen eines Fingerabdrucks.</summary>
  TCandidate = record
    BodyLines: Integer;
    Members: TArray<TDuplicateBodyMember>;
    /// <summary>Token des Rumpfs (nur strukturgleich).</summary>
    Tokens: Integer;
    /// <summary>OuterHash je Fassung, in der Reihenfolge von Members.</summary>
    OuterHashes: TArray<string>;
    /// <summary>Wortgleicher Fingerabdruck je Fassung, in der Reihenfolge von Members.</summary>
    BodyHashes: TArray<string>;
    /// <summary>Zeilen je Fassung, in der Reihenfolge von Members.</summary>
    Lines: TArray<Integer>;
    /// <summary>Liegen die Fassungen ab AMinLines Zeilen in mindestens zwei Units?</summary>
    function SpansUnits(AMinLines: Integer): Boolean;
    /// <summary>Sind alle Fassungen wortgleich?</summary>
    function AllIdentical: Boolean;
  end;

function TCandidate.SpansUnits(AMinLines: Integer): Boolean;
var
  mIndex, mFirst: Integer;
begin
  Result := False;
  mFirst := -1;
  for mIndex := 0 to High(Members) do
  begin
    if Lines[mIndex] < AMinLines then
    begin
      Continue;
    end;
    if mFirst < 0 then
    begin
      mFirst := mIndex;
    end;
    if not TPathKeys.Same(Members[mIndex].Path, Members[mFirst].Path) then
    begin
      Exit(True);
    end;
  end;
end;

function TCandidate.AllIdentical: Boolean;
var
  mHash: string;
begin
  for mHash in BodyHashes do
  begin
    if mHash <> BodyHashes[0] then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Schlüssel einer Fassung: wortgleicher oder strukturgleicher Fingerabdruck.</summary>
function KeyOf(const ABody: TRoutineBody; AStructure: Boolean): string;
begin
  Result := ABody.Hash;
  if AStructure then
  begin
    Result := ABody.Shape;
  end;
end;

/// <summary>Schlüssel der umschließenden Routine wie KeyOf.</summary>
function OuterKeyOf(const ABody: TRoutineBody; AStructure: Boolean): string;
begin
  Result := ABody.OuterHash;
  if AStructure then
  begin
    Result := ABody.OuterShape;
  end;
end;

/// <summary>Größe für die Mindestgröße: Zeilen oder (strukturgleich) Token.</summary>
function SizeFor(const ABody: TRoutineBody; AStructure: Boolean): Integer;
begin
  Result := ABody.BodyLines;
  if AStructure then
  begin
    Result := ABody.Tokens;
  end;
end;

function MemberOrder(const ALeft, ARight: TDuplicateBodyMember): Integer;
begin
  Result := CompareText(ALeft.Path, ARight.Path);
  if Result = 0 then
  begin
    Result := CompareText(ALeft.Routine, ARight.Routine);
  end;
  if Result = 0 then
  begin
    Result := ALeft.Line - ARight.Line;
  end;
end;

function GroupOrder(const ALeft, ARight: TDuplicateBodyGroup): Integer;
begin
  Result := ARight.BodyLines - ALeft.BodyLines;
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Hash, ARight.Hash);
  end;
end;

/// <summary>Sammelt die Fassungen je Fingerabdruck (KeyOf) in ACandidates; AIndex führt vom Fingerabdruck zur
/// Stelle.</summary>
procedure Gather(const AUnits: TArray<TDuplicateBodyUnit>; AStructure: Boolean; AMinSize: Integer;
  AIndex: TDictionary<string, Integer>; ACandidates: TList<TCandidate>);
var
  mUnit: TDuplicateBodyUnit;
  mBody: TRoutineBody;
  mCandidate: TCandidate;
  mMember: TDuplicateBodyMember;
  mAt: Integer;
begin
  for mUnit in AUnits do
  begin
    for mBody in mUnit.Bodies do
    begin
      if (SizeFor(mBody, AStructure) < AMinSize) or (KeyOf(mBody, AStructure) = '') then
      begin
        Continue;
      end;
      if not AIndex.TryGetValue(KeyOf(mBody, AStructure), mAt) then
      begin
        mCandidate := Default(TCandidate);
        mCandidate.BodyLines := mBody.BodyLines;
        mCandidate.Tokens := mBody.Tokens;
        mAt := ACandidates.Add(mCandidate);
        AIndex.Add(KeyOf(mBody, AStructure), mAt);
      end;
      mMember := Default(TDuplicateBodyMember);
      mMember.Path := mUnit.Path;
      mMember.Routine := mBody.Name;
      mMember.Line := mBody.Line;
      if AStructure then
      begin
        mMember.Names := mBody.Names;
      end;
      mCandidate := ACandidates[mAt];
      mCandidate.Members := mCandidate.Members + [mMember];
      mCandidate.OuterHashes := mCandidate.OuterHashes + [OuterKeyOf(mBody, AStructure)];
      mCandidate.BodyHashes := mCandidate.BodyHashes + [mBody.Hash];
      mCandidate.Lines := mCandidate.Lines + [mBody.BodyLines];
      ACandidates[mAt] := mCandidate;
    end;
  end;
end;

/// <summary>Alle Fassungen stehen in Routinen, die selbst eine Gruppe bilden.</summary>
function CoveredByOuter(const ACandidate: TCandidate; AGroups: TDictionary<string, Boolean>): Boolean;
var
  mOuter: string;
begin
  for mOuter in ACandidate.OuterHashes do
  begin
    if (mOuter = '') or not AGroups.ContainsKey(mOuter) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Trägt die Fingerabdrücke aus AIndex in ASpanning ein, deren Fassungen in mindestens zwei Units liegen.
/// </summary>
procedure CollectSpanning(AIndex: TDictionary<string, Integer>; ACandidates: TList<TCandidate>;
  ASpanning: TDictionary<string, Boolean>);
var
  mPair: TPair<string, Integer>;
begin
  for mPair in AIndex do
  begin
    if ACandidates[mPair.Value].SpansUnits(0) then
    begin
      ASpanning.Add(mPair.Key, True);
    end;
  end;
end;

/// <summary>Gruppen aus den Fassungen in ACandidates: über Units hinweg (ASpanning), nicht schon von der
/// umschließenden Routine gemeldet und (AStructure) nicht lauter wortgleiche Fassungen, die Find ab AMinLines Zeilen
/// meldet.</summary>
function GroupsOf(AIndex: TDictionary<string, Integer>; ACandidates: TList<TCandidate>;
  ASpanning: TDictionary<string, Boolean>; AStructure: Boolean; AMinLines: Integer): TArray<TDuplicateBodyGroup>;
var
  mList: TList<TDuplicateBodyGroup>;
  mPair: TPair<string, Integer>;
  mCandidate: TCandidate;
  mGroup: TDuplicateBodyGroup;
begin
  mList := TList<TDuplicateBodyGroup>.Create;
  try
    for mPair in AIndex do
    begin
      mCandidate := ACandidates[mPair.Value];
      if not ASpanning.ContainsKey(mPair.Key) or CoveredByOuter(mCandidate, ASpanning) or
        (AStructure and mCandidate.AllIdentical and mCandidate.SpansUnits(AMinLines)) then
      begin
        Continue;
      end;
      mGroup.Hash := mPair.Key;
      mGroup.BodyLines := mCandidate.BodyLines;
      mGroup.Tokens := mCandidate.Tokens;
      mGroup.Members := Copy(mCandidate.Members);
      TArray.Sort<TDuplicateBodyMember>(mGroup.Members, TComparer<TDuplicateBodyMember>.Construct(MemberOrder));
      mList.Add(mGroup);
    end;
    mList.Sort(TComparer<TDuplicateBodyGroup>.Construct(GroupOrder));
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

/// <summary>Gruppen nach KeyOf ab AMinSize (Zeilen bzw. Token), siehe Find und FindStructure; AMinLines: Mindestlänge
/// von Find.</summary>
function FindGroups(const AUnits: TArray<TDuplicateBodyUnit>; AStructure: Boolean; AMinSize,
  AMinLines: Integer): TArray<TDuplicateBodyGroup>;
var
  mIndex: TDictionary<string, Integer>;
  mCandidates: TList<TCandidate>;
  mSpanning: TDictionary<string, Boolean>;
begin
  mIndex := TDictionary<string, Integer>.Create;
  try
    mCandidates := TList<TCandidate>.Create;
    try
      Gather(AUnits, AStructure, AMinSize, mIndex, mCandidates);
      mSpanning := TDictionary<string, Boolean>.Create;
      try
        CollectSpanning(mIndex, mCandidates, mSpanning);
        Result := GroupsOf(mIndex, mCandidates, mSpanning, AStructure, AMinLines);
      finally
        mSpanning.Free;
      end;
    finally
      mCandidates.Free;
    end;
  finally
    mIndex.Free;
  end;
end;

class function TDuplicateBodies.Find(const AUnits: TArray<TDuplicateBodyUnit>;
  AMinLines: Integer): TArray<TDuplicateBodyGroup>;
begin
  Result := FindGroups(AUnits, False, AMinLines, AMinLines);
end;

class function TDuplicateBodies.FindStructure(const AUnits: TArray<TDuplicateBodyUnit>; AMinTokens,
  AMinLines: Integer): TArray<TDuplicateBodyGroup>;
begin
  Result := FindGroups(AUnits, True, AMinTokens, AMinLines);
end;

class function TDuplicateBodies.IsStructure(const AHash: string): Boolean;
begin
  Result := AHash.StartsWith(cStructurePrefix);
end;

end.
