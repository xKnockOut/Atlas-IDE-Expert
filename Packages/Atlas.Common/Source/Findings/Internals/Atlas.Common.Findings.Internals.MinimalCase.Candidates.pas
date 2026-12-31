/// <summary>Bereiche einer Unit, die beim Verkleinern zum Minimalfall wegfallen können (#2604), in Stufen von groß nach
/// klein.</summary>
/// <remarks>
/// Was sich aus einer Unit entfernen lässt (#2604, Stufe Reduce): Bereiche des Syntaxbaums, die für sich wegfallen
/// können. Ein Schritt kann mehrere Bereiche haben, die zusammen wegfallen müssen (die Deklaration einer Methode und
/// ihr Rumpf, ein Typ und die Rümpfe seiner Methoden). Stufen, große Schritte zuerst:
///   0 Abschnitte (type, const, var), Routinen samt Deklaration, initialization und finalization
///   1 einzelne Deklarationen eines Abschnitts samt Rümpfen ihrer Methoden
///   2 Mitglieder eines Typs (Felder, Eigenschaften, Methodenköpfe ohne Rumpf)
///   3 Einträge der uses-Klauseln
///   4 Anweisungen in Blöcken
///   5 lokale Deklarationen einer Routine
/// Ob ein Schritt gelingt, entscheidet allein die Prüfung des Aufrufers; die Auswahl hier ist nur ein
/// Vorschlag.</remarks>
unit Atlas.Common.Findings.Internals.MinimalCase.Candidates;

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Bereich im Text: ab Offset StartOffset bis vor EndOffset.</summary>
  TMinimalCaseRange = record
    StartOffset: Integer;
    EndOffset: Integer;
    /// <summary>Bereich von AStartOffset bis vor AEndOffset (Offsets ab 0).</summary>
    class function Make(AStartOffset, AEndOffset: Integer): TMinimalCaseRange; static;
    /// <summary>Zahl der Zeichen im Bereich (EndOffset - StartOffset).</summary>
    function Length: Integer;
    /// <summary>True, wenn sich die beiden halboffenen Bereiche überschneiden; bloßes Aneinanderstoßen zählt
    /// nicht.</summary>
    function Overlaps(const AOther: TMinimalCaseRange): Boolean;
  end;

  /// <summary>Ein Schritt des Verkleinerns: Bereiche, die zusammen wegfallen.</summary>
  TMinimalCaseCandidate = record
    Ranges: TArray<TMinimalCaseRange>;
    Level: Integer;
    /// <summary>Summe der Längen der Bereiche.</summary>
    function Size: Integer;
    /// <summary>True, wenn AOffset in einem der Bereiche des Schritts liegt (Ende ausgeschlossen).</summary>
    function Contains(AOffset: Integer): Boolean;
    /// <summary>True, wenn ein Bereich des Schritts einen der Bereiche ARanges überschneidet.</summary>
    function Overlaps(const ARanges: TArray<TMinimalCaseRange>): Boolean;
  end;

  TMinimalCaseCandidates = class
  public
    /// <summary>Schritte für AText (Baum ATree), nach Stufe aufsteigend, in der Stufe große zuerst.</summary>
    class function Collect(ATree: TSyntaxTree; const AText: string): TArray<TMinimalCaseCandidate>; static;
    /// <summary>AText ohne die Bereiche (beliebige Reihenfolge, Überlappungen werden zusammengefasst).</summary>
    class function Remove(const AText: string; const ARanges: TArray<TMinimalCaseRange>): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  System.Generics.Collections;

const
  cLevelSections = 0;
  cLevelDeclarations = 1;
  cLevelMembers = 2;
  cLevelUses = 3;
  cLevelStatements = 4;
  cLevelLocals = 5;

type
  /// <summary>Sammelt die Schritte in einem Lauf über den Baum.</summary>
  TCandidateCollector = class
  private
    FText: string;
    FList: TList<TMinimalCaseCandidate>;
    /// <summary>Rümpfe und Köpfe von Methoden und Routinen nach Namen (klein, "typ.name").</summary>
    FBodies: TObjectDictionary<string, TList<TMinimalCaseRange>>;
    FHeaders: TObjectDictionary<string, TList<TMinimalCaseRange>>;
    /// <summary>Typen auf oberster Ebene mit ihrem Bereich; die Rümpfe ihrer Methoden stehen erst später im Text.
    /// </summary>
    FTypes: TList<TMinimalCaseCandidate>;
    FTypeNames: TList<string>;
    function IsTopLevel(ANode: TSyntaxNode): Boolean;
    function InsideRoutine(ANode: TSyntaxNode): Boolean;
    function CharAt(AOffset: Integer): Char;
    function SkipBlanks(AOffset: Integer): Integer;
    function Expanded(ANode: TSyntaxNode): TMinimalCaseRange;
    procedure Add(ALevel: Integer; const ARanges: TArray<TMinimalCaseRange>);
    procedure AddRange(ALevel: Integer; const ARange: TMinimalCaseRange);
    procedure Note(ADictionary: TObjectDictionary<string, TList<TMinimalCaseRange>>; const AKey: string;
      const ARange: TMinimalCaseRange);
    procedure VisitRoutine(ANode: TSyntaxNode);
    procedure VisitMember(ANode: TSyntaxNode);
    procedure VisitDeclaration(ANode: TSyntaxNode);
    procedure VisitUses(ANode: TSyntaxNode);
    procedure VisitStatement(ANode: TSyntaxNode);
    procedure Visit(ANode: TSyntaxNode);
    procedure AddRoutines;
    procedure AddTypes;
    procedure AddOrphanHeaders;
    function BodiesOfType(const APrefix: string): TArray<TMinimalCaseRange>;
  public
    constructor Create(const AText: string);
    destructor Destroy; override;
    function Run(ATree: TSyntaxTree): TArray<TMinimalCaseCandidate>;
  end;

{ TMinimalCaseRange }

class function TMinimalCaseRange.Make(AStartOffset, AEndOffset: Integer): TMinimalCaseRange;
begin
  Result.StartOffset := AStartOffset;
  Result.EndOffset := AEndOffset;
end;

function TMinimalCaseRange.Length: Integer;
begin
  Result := EndOffset - StartOffset;
end;

function TMinimalCaseRange.Overlaps(const AOther: TMinimalCaseRange): Boolean;
begin
  Result := (StartOffset < AOther.EndOffset) and (AOther.StartOffset < EndOffset);
end;

{ TMinimalCaseCandidate }

function TMinimalCaseCandidate.Size: Integer;
var
  mRange: TMinimalCaseRange;
begin
  Result := 0;
  for mRange in Ranges do
  begin
    Inc(Result, mRange.Length);
  end;
end;

function TMinimalCaseCandidate.Contains(AOffset: Integer): Boolean;
var
  mRange: TMinimalCaseRange;
begin
  Result := False;
  for mRange in Ranges do
  begin
    if (AOffset >= mRange.StartOffset) and (AOffset < mRange.EndOffset) then
    begin
      Exit(True);
    end;
  end;
end;

function TMinimalCaseCandidate.Overlaps(const ARanges: TArray<TMinimalCaseRange>): Boolean;
var
  mOwn, mOther: TMinimalCaseRange;
begin
  Result := False;
  for mOwn in Ranges do
  begin
    for mOther in ARanges do
    begin
      if mOwn.Overlaps(mOther) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

function IsBlank(AChar: Char): Boolean;
begin
  Result := (AChar = ' ') or (AChar = #9);
end;

{ TCandidateCollector }

constructor TCandidateCollector.Create(const AText: string);
begin
  inherited Create;
  FText := AText;
  FList := TList<TMinimalCaseCandidate>.Create;
  FBodies := TObjectDictionary<string, TList<TMinimalCaseRange>>.Create([doOwnsValues]);
  FHeaders := TObjectDictionary<string, TList<TMinimalCaseRange>>.Create([doOwnsValues]);
  FTypes := TList<TMinimalCaseCandidate>.Create;
  FTypeNames := TList<string>.Create;
end;

destructor TCandidateCollector.Destroy;
begin
  FTypeNames.Free;
  FTypes.Free;
  FHeaders.Free;
  FBodies.Free;
  FList.Free;
  inherited Destroy;
end;

function TCandidateCollector.IsTopLevel(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Parent <> nil) and
    (ANode.Parent.Kind in [TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection,
    TSyntaxKind.UnitFile, TSyntaxKind.ProgramFile, TSyntaxKind.LibraryFile]);
end;

function TCandidateCollector.InsideRoutine(ANode: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
begin
  Result := False;
  mParent := ANode.Parent;
  while mParent <> nil do
  begin
    if mParent.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod] then
    begin
      Exit(True);
    end;
    mParent := mParent.Parent;
  end;
end;

/// <summary>Zeichen an Offset AOffset (ab 0); #0 außerhalb des Textes.</summary>
function TCandidateCollector.CharAt(AOffset: Integer): Char;
begin
  Result := #0;
  if (AOffset >= 0) and (AOffset < Length(FText)) then
  begin
    Result := FText[AOffset + 1];
  end;
end;

/// <summary>Erster Offset ab AOffset, an dem kein Leerzeichen und kein Tabulator steht.</summary>
function TCandidateCollector.SkipBlanks(AOffset: Integer): Integer;
begin
  Result := AOffset;
  while IsBlank(CharAt(Result)) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Bereich des Knotens samt einem folgenden ";"; stehen davor und dahinter nur Leerzeichen in der Zeile,
/// die ganze Zeile samt Zeilenende.</summary>
function TCandidateCollector.Expanded(ANode: TSyntaxNode): TMinimalCaseRange;
var
  mStart, mEnd, mAfter, mBefore: Integer;
begin
  mStart := ANode.StartOffset;
  mEnd := ANode.EndOffset;
  mAfter := SkipBlanks(mEnd);
  if CharAt(mAfter) = ';' then
  begin
    mEnd := mAfter + 1;
    mAfter := SkipBlanks(mEnd);
  end;
  mBefore := mStart;
  while (mBefore > 0) and IsBlank(CharAt(mBefore - 1)) do
  begin
    Dec(mBefore);
  end;
  if ((mBefore = 0) or (CharAt(mBefore - 1) = #10)) and
    ((mAfter >= Length(FText)) or (CharAt(mAfter) = #13) or (CharAt(mAfter) = #10)) then
  begin
    mStart := mBefore;
    mEnd := mAfter;
    if CharAt(mEnd) = #13 then
    begin
      Inc(mEnd);
    end;
    if CharAt(mEnd) = #10 then
    begin
      Inc(mEnd);
    end;
  end;
  Result := TMinimalCaseRange.Make(mStart, mEnd);
end;

procedure TCandidateCollector.Add(ALevel: Integer; const ARanges: TArray<TMinimalCaseRange>);
var
  mCandidate: TMinimalCaseCandidate;
begin
  mCandidate.Level := ALevel;
  mCandidate.Ranges := ARanges;
  FList.Add(mCandidate);
end;

procedure TCandidateCollector.AddRange(ALevel: Integer; const ARange: TMinimalCaseRange);
begin
  Add(ALevel, TArray<TMinimalCaseRange>.Create(ARange));
end;

procedure TCandidateCollector.Note(ADictionary: TObjectDictionary<string, TList<TMinimalCaseRange>>;
  const AKey: string; const ARange: TMinimalCaseRange);
var
  mList: TList<TMinimalCaseRange>;
begin
  if not ADictionary.TryGetValue(AKey, mList) then
  begin
    mList := TList<TMinimalCaseRange>.Create;
    ADictionary.Add(AKey, mList);
  end;
  mList.Add(ARange);
end;

procedure TCandidateCollector.VisitRoutine(ANode: TSyntaxNode);
var
  mKey: string;
begin
  if InsideRoutine(ANode) or not IsTopLevel(ANode) then
  begin
    Exit;
  end;
  mKey := LowerCase(ANode.Name);
  if (ANode.FindChild(TSyntaxKind.Block) <> nil) or (ANode.FindChild(TSyntaxKind.AsmBlock) <> nil) then
  begin
    Note(FBodies, mKey, Expanded(ANode));
  end
  else
  begin
    Note(FHeaders, mKey, Expanded(ANode));
  end;
end;

procedure TCandidateCollector.VisitMember(ANode: TSyntaxNode);
var
  mKey: string;
begin
  if (ANode.Kind = TSyntaxKind.RoutineHeader) and (ANode.EnclosingTypeName <> '') then
  begin
    mKey := LowerCase(ANode.EnclosingTypeName + '.' + ANode.Name);
    Note(FHeaders, mKey, Expanded(ANode));
  end
  else if ANode.Kind in [TSyntaxKind.Field, TSyntaxKind.PropertyDecl] then
  begin
    AddRange(cLevelMembers, Expanded(ANode));
  end;
end;

/// <summary>Rümpfe der Methoden des Typs APrefix (klein, "typ."), auch verschachtelter Typen.</summary>
function TCandidateCollector.BodiesOfType(const APrefix: string): TArray<TMinimalCaseRange>;
var
  mPair: TPair<string, TList<TMinimalCaseRange>>;
begin
  Result := nil;
  for mPair in FBodies do
  begin
    if Pos(APrefix, mPair.Key) = 1 then
    begin
      Result := Result + mPair.Value.ToArray;
    end;
  end;
end;

procedure TCandidateCollector.VisitDeclaration(ANode: TSyntaxNode);
var
  mParent: TSyntaxNode;
  mTopLevel: Boolean;
  mType: TMinimalCaseCandidate;
begin
  mParent := ANode.Parent;
  if (mParent = nil) or (mParent.Parent = nil) then
  begin
    Exit;
  end;
  mTopLevel := IsTopLevel(mParent);
  if ANode.Kind = TSyntaxKind.TypeDecl then
  begin
    if mTopLevel then
    begin
      mType.Level := cLevelDeclarations;
      mType.Ranges := TArray<TMinimalCaseRange>.Create(Expanded(ANode));
      FTypes.Add(mType);
      FTypeNames.Add(LowerCase(ANode.EnclosingTypeName) + '.');
    end;
    Exit;
  end;
  if mTopLevel then
  begin
    AddRange(cLevelDeclarations, Expanded(ANode));
  end
  else if InsideRoutine(ANode) then
  begin
    AddRange(cLevelLocals, Expanded(ANode));
  end;
end;

procedure TCandidateCollector.VisitUses(ANode: TSyntaxNode);
var
  mIndex: Integer;
  mRange: TMinimalCaseRange;
begin
  if ANode.ChildCount = 1 then
  begin
    AddRange(cLevelUses, Expanded(ANode));
    Exit;
  end;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if mIndex = 0 then
    begin
      mRange := TMinimalCaseRange.Make(ANode[0].StartOffset, ANode[1].StartOffset);
    end
    else
    begin
      mRange := TMinimalCaseRange.Make(ANode[mIndex - 1].EndOffset, ANode[mIndex].EndOffset);
    end;
    AddRange(cLevelUses, mRange);
  end;
end;

procedure TCandidateCollector.VisitStatement(ANode: TSyntaxNode);
begin
  if (ANode.Parent <> nil) and (ANode.Parent.Kind in [TSyntaxKind.Block, TSyntaxKind.TryStatement,
    TSyntaxKind.FinallyBlock, TSyntaxKind.ExceptBlock, TSyntaxKind.ExceptionHandler, TSyntaxKind.RepeatStatement,
    TSyntaxKind.CaseItem, TSyntaxKind.CaseElse, TSyntaxKind.InitializationSection,
    TSyntaxKind.FinalizationSection]) then
  begin
    AddRange(cLevelStatements, Expanded(ANode));
  end;
end;

procedure TCandidateCollector.Visit(ANode: TSyntaxNode);
begin
  case ANode.Kind of
    TSyntaxKind.TypeSection, TSyntaxKind.ConstSection, TSyntaxKind.VarSection:
      begin
        if IsTopLevel(ANode) then
        begin
          AddRange(cLevelSections, Expanded(ANode));
        end
        else if InsideRoutine(ANode) then
        begin
          AddRange(cLevelLocals, Expanded(ANode));
        end;
      end;
    TSyntaxKind.InitializationSection, TSyntaxKind.FinalizationSection:
      AddRange(cLevelSections, Expanded(ANode));
    TSyntaxKind.TypeDecl, TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl:
      VisitDeclaration(ANode);
    TSyntaxKind.RoutineDecl:
      VisitRoutine(ANode);
    TSyntaxKind.RoutineHeader, TSyntaxKind.Field, TSyntaxKind.PropertyDecl:
      VisitMember(ANode);
    TSyntaxKind.UsesClause:
      VisitUses(ANode);
    TSyntaxKind.AssignStatement, TSyntaxKind.CallStatement, TSyntaxKind.IfStatement, TSyntaxKind.CaseStatement,
    TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement,
    TSyntaxKind.WithStatement, TSyntaxKind.TryStatement, TSyntaxKind.RaiseStatement, TSyntaxKind.GotoStatement,
    TSyntaxKind.LabeledStatement, TSyntaxKind.InlineVar, TSyntaxKind.InlineConst, TSyntaxKind.Block,
    TSyntaxKind.AsmBlock:
      VisitStatement(ANode);
  end;
end;

/// <summary>Routinen: Kopf und Rumpf (Deklaration im interface oder im Typ, Implementierung) fallen zusammen weg.
/// </summary>
procedure TCandidateCollector.AddRoutines;
var
  mPair: TPair<string, TList<TMinimalCaseRange>>;
  mHeaders: TList<TMinimalCaseRange>;
  mRanges: TArray<TMinimalCaseRange>;
begin
  for mPair in FBodies do
  begin
    mRanges := mPair.Value.ToArray;
    if FHeaders.TryGetValue(mPair.Key, mHeaders) then
    begin
      mRanges := mRanges + mHeaders.ToArray;
    end;
    Add(cLevelSections, mRanges);
  end;
end;

/// <summary>Typen samt den Rümpfen ihrer Methoden.</summary>
procedure TCandidateCollector.AddTypes;
var
  mIndex: Integer;
begin
  for mIndex := 0 to FTypes.Count - 1 do
  begin
    Add(cLevelDeclarations, FTypes[mIndex].Ranges + BodiesOfType(FTypeNames[mIndex]));
  end;
end;

/// <summary>Köpfe ohne Rumpf in der Datei (abstrakte und externe Methoden, Interface-Methoden): einzeln.</summary>
procedure TCandidateCollector.AddOrphanHeaders;
var
  mPair: TPair<string, TList<TMinimalCaseRange>>;
  mRange: TMinimalCaseRange;
begin
  for mPair in FHeaders do
  begin
    if FBodies.ContainsKey(mPair.Key) then
    begin
      Continue;
    end;
    for mRange in mPair.Value do
    begin
      AddRange(cLevelMembers, mRange);
    end;
  end;
end;

function TCandidateCollector.Run(ATree: TSyntaxTree): TArray<TMinimalCaseCandidate>;
var
  mCompare: IComparer<TMinimalCaseCandidate>;
begin
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Visit(ANode);
      Result := True;
    end);
  AddRoutines;
  AddTypes;
  AddOrphanHeaders;
  mCompare := TComparer<TMinimalCaseCandidate>.Construct(
    function(const ALeft, ARight: TMinimalCaseCandidate): Integer
    begin
      Result := ALeft.Level - ARight.Level;
      if Result = 0 then
      begin
        Result := ARight.Size - ALeft.Size;
      end;
      if Result = 0 then
      begin
        Result := ALeft.Ranges[0].StartOffset - ARight.Ranges[0].StartOffset;
      end;
    end);
  FList.Sort(mCompare);
  Result := FList.ToArray;
end;

{ TMinimalCaseCandidates }

class function TMinimalCaseCandidates.Collect(ATree: TSyntaxTree;
  const AText: string): TArray<TMinimalCaseCandidate>;
var
  mCollector: TCandidateCollector;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mCollector := TCandidateCollector.Create(AText);
  try
    Result := mCollector.Run(ATree);
  finally
    mCollector.Free;
  end;
end;

class function TMinimalCaseCandidates.Remove(const AText: string; const ARanges: TArray<TMinimalCaseRange>): string;
var
  mSorted: TArray<TMinimalCaseRange>;
  mBuilder: TStringBuilder;
  mRange: TMinimalCaseRange;
  mPosition: Integer;
begin
  mSorted := Copy(ARanges);
  TArray.Sort<TMinimalCaseRange>(mSorted, TComparer<TMinimalCaseRange>.Construct(
    function(const ALeft, ARight: TMinimalCaseRange): Integer
    begin
      Result := ALeft.StartOffset - ARight.StartOffset;
      if Result = 0 then
      begin
        Result := ALeft.EndOffset - ARight.EndOffset;
      end;
    end));
  mBuilder := TStringBuilder.Create;
  try
    mPosition := 0;
    for mRange in mSorted do
    begin
      if mRange.StartOffset > mPosition then
      begin
        mBuilder.Append(Copy(AText, mPosition + 1, mRange.StartOffset - mPosition));
      end;
      if mRange.EndOffset > mPosition then
      begin
        mPosition := mRange.EndOffset;
      end;
    end;
    mBuilder.Append(Copy(AText, mPosition + 1, MaxInt));
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

end.
