/// <summary>Regel stream-read-at-end: Strom ab dem Ende gelesen.</summary>
/// <remarks>
/// Regel stream-read-at-end (#3918): Nach Write, WriteString, WriteBuffer, WriteData, CopyFrom oder SaveToStream
/// steht ein Strom am Ende. Liest derselbe Rumpf ihn danach (LoadFromStream, Read…, CopyFrom(Strom, Anzahl),
/// TStreamReader.Create, TBinaryReader.Create), ohne ihn vorher zurückzusetzen (Position := …, Size := …, Seek,
/// Clear, SetSize(0), neue Belegung, Übergabe an fremden Code), liest der Aufruf nichts. Gemeldet wird nur, wenn
/// Schreiben und Lesen im selben Zweig stehen; ein Rücksetzen in irgendeinem Zweig dazwischen gilt. Still, wenn der
/// Rumpf die Position des Stroms liest (gemerkte Position). CopyFrom(Strom, 0) setzt den Strom selbst auf den
/// Anfang und gilt als Rücksetzen. Angemeldet wird die Regel in Rules.Builtin.Platform.
/// </remarks>
unit Rules.Builtin.Platform.StreamReadAtEnd;

interface

uses
  Rules.Contract;

const
  cStreamReadAtEndRuleId = 'stream-read-at-end';

type
  TStreamReadAtEndRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Derived,
  Rules.Trees,
  Rules.Builtin.Ownership.LocalObjects;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TStreamReadText = (Title, AtEnd, FixPosition);

  /// <summary>Wirkung eines Vorkommens des Stroms auf seine Position.</summary>
  TStreamEvent = (Neutral, Write, Read, Reset);

const
  cTexts: array[TStreamReadText] of TAtlasText = (
    (De: 'Strom wird ab dem Ende gelesen'; En: 'Stream is read from its end'),
    (De: '%s wird ab dem Ende gelesen (zuletzt geschrieben in Zeile %d). Vorher %s.Position := 0 setzen.';
     En: '%s is read from its end (last written in line %d). Set %s.Position := 0 first.'),
    (De: '%s.Position := 0 davor einfügen'; En: 'Insert %s.Position := 0 before'));

{$SCOPEDENUMS OFF}

const
  cStreamClasses: array[0..9] of string = ('TStream', 'THandleStream', 'TFileStream', 'TBufferedFileStream',
    'TCustomMemoryStream', 'TMemoryStream', 'TBytesStream', 'TStringStream', 'TResourceStream', 'TPointerStream');
  // Methoden des Stroms, die schreiben und die Position ans Ende setzen.
  cWriteMethods: array[0..4] of string = ('Write', 'WriteBuffer', 'WriteString', 'WriteData', 'CopyFrom');
  // Methoden des Stroms, die ab der Position lesen.
  cReadMethods: array[0..3] of string = ('Read', 'ReadBuffer', 'ReadString', 'ReadData');
  // Klassen, deren Create den übergebenen Strom ab der Position liest.
  cReaderClasses: array[0..1] of string = ('TStreamReader', 'TBinaryReader');
  // Knoten, deren Kinder nicht alle ausgeführt werden: Schreiben und Lesen müssen im selben Kind liegen.
  cBranchKinds = [TSyntaxKind.IfStatement, TSyntaxKind.CaseItem, TSyntaxKind.ForStatement,
    TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement];
  // Schleifen: Liest eine davon den vorher geschriebenen Strom, gehört Position := 0 davor.
  cLoopKinds = [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement,
    TSyntaxKind.RepeatStatement];
  // Knoten, die vielleicht gar nicht ausgeführt werden: Lesen muss darin liegen.
  cOptionalKinds = [TSyntaxKind.CaseElse, TSyntaxKind.ExceptBlock, TSyntaxKind.ExceptionHandler,
    TSyntaxKind.AnonymousMethod];

type
  /// <summary>Eine Prüfung einer Datei.</summary>
  TStreamReadCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTypes: TDeclaredTypes;
    FAncestry: TAncestry;
    function IsStreamClass(const AClassName: string): Boolean;
    function IsStream(const AUses: TArray<TSyntaxNode>): Boolean;
    function EventOf(AUse: TSyntaxNode; out AAt: TSyntaxNode): TStreamEvent;
    function ArgumentEvent(ACall, AUse: TSyntaxNode): TStreamEvent;
    function MemberEvent(AAccess: TSyntaxNode; out AAt: TSyntaxNode): TStreamEvent;
    function PositionRead(const AUses: TArray<TSyntaxNode>): Boolean;
    function FixFor(AWrite, ARead, ABody: TSyntaxNode; const AName: string): TArray<TRuleFix>;
    procedure CheckStream(ABody: TSyntaxNode; const AName: string);
    function WrittenNames(ABody: TSyntaxNode): TArray<string>;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure CheckRoutine(ARoutine: TSyntaxNode);
  end;

/// <summary>Kind von AAncestor, in dem ANode liegt; nil, wenn ANode nicht darunter liegt.</summary>
function ChildToward(AAncestor, ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := ANode;
  while (Result <> nil) and (Result.Parent <> AAncestor) do
  begin
    Result := Result.Parent;
  end;
end;

/// <summary>Wird ARead sicher ausgeführt, wenn AWrite ausgeführt wurde (selber Zweig, selbe Schleifenrunde)?
/// </summary>
function SameBranch(AWrite, ARead, ABody: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  mNode := AWrite.Parent;
  while (mNode <> nil) and (mNode <> ABody) do
  begin
    if mNode.Kind in cBranchKinds then
    begin
      Exit(TRoutineBody.Within(ARead, ChildToward(mNode, AWrite)));
    end;
    if mNode.Kind in cOptionalKinds then
    begin
      Exit(TRoutineBody.Within(ARead, mNode));
    end;
    mNode := mNode.Parent;
  end;
  Result := True;
end;

/// <summary>Anweisung, vor der die Position zurückgesetzt wird: die mit dem Lesen ARead bzw. die äußerste Schleife
/// darum, die das Schreiben AWrite nicht enthält. In dieser Schleife läse sonst jeder Durchlauf wieder vom Anfang.
/// nil ohne Anweisung in ABody.</summary>
function RewindPlace(AWrite, ARead, ABody: TSyntaxNode): TSyntaxNode;
var
  mNode: TSyntaxNode;
begin
  Result := nil;
  mNode := ARead;
  while (mNode <> nil) and (mNode <> ABody) and not TRoutineBody.Within(AWrite, mNode) do
  begin
    if (mNode.Kind in cLoopKinds) or ((Result = nil) and TRoutineBody.IsStatement(mNode)) then
    begin
      Result := mNode;
    end;
    mNode := mNode.Parent;
  end;
end;

/// <summary>Ist ANode das Literal 0?</summary>
function IsZero(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode <> nil) and (ANode.Kind = TSyntaxKind.Literal) and (ANode.Name = '0');
end;

{ TStreamReadCheck }

constructor TStreamReadCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FTypes := TDeclaredTypes.Create(AContext.Tree, AContext.Text);
  FAncestry := TAncestry.Create(AContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(AContext), AContext));
end;

destructor TStreamReadCheck.Destroy;
begin
  FAncestry.Free;
  FTypes.Free;
  inherited Destroy;
end;

function TStreamReadCheck.IsStreamClass(const AClassName: string): Boolean;
begin
  Result := (AClassName <> '') and (MatchText(AClassName, cStreamClasses) or
    FAncestry.DescendsFrom(AClassName, 'TStream'));
end;

/// <summary>Ist der Name ein Strom: als Strom deklariert oder im Rumpf mit einem neuen Strom belegt?</summary>
function TStreamReadCheck.IsStream(const AUses: TArray<TSyntaxNode>): Boolean;
var
  mUse, mParent: TSyntaxNode;
  mCall: TConstructorCall;
begin
  Result := IsStreamClass(FTypes.DeclaredType(AUses[0].Name, AUses[0].StartPos));
  for mUse in AUses do
  begin
    if Result then
    begin
      Exit;
    end;
    mParent := mUse.Parent;
    Result := (mParent <> nil) and (mParent.Kind = TSyntaxKind.AssignStatement) and (mParent.ChildCount = 2) and
      (mParent[0] = mUse) and ConstructorCall(mParent[1], mCall) and IsStreamClass(mCall.ClassName);
  end;
end;

/// <summary>AUse ist Argument von ACall (Aufruf mit Argumenten).</summary>
function TStreamReadCheck.ArgumentEvent(ACall, AUse: TSyntaxNode): TStreamEvent;
var
  mCallee: TSyntaxNode;
begin
  Result := TStreamEvent.Reset;
  mCallee := ACall[0];
  if (mCallee.Kind <> TSyntaxKind.MemberAccess) or (mCallee.ChildCount = 0) or (ACall[1] <> AUse) then
  begin
    Exit;
  end;
  if SameText(mCallee.Name, 'SaveToStream') then
  begin
    Result := TStreamEvent.Write;
  end
  else if SameText(mCallee.Name, 'LoadFromStream') then
  begin
    Result := TStreamEvent.Read;
  end
  // CopyFrom(Strom, 0) setzt den Strom selbst auf den Anfang.
  else if SameText(mCallee.Name, 'CopyFrom') and (ACall.ChildCount > 2) and not IsZero(ACall[2]) then
  begin
    Result := TStreamEvent.Read;
  end
  else if SameText(mCallee.Name, 'Create') and MatchText(mCallee[0].Name, cReaderClasses) then
  begin
    Result := TStreamEvent.Read;
  end;
end;

/// <summary>AAccess ist Strom.Mitglied.</summary>
function TStreamReadCheck.MemberEvent(AAccess: TSyntaxNode; out AAt: TSyntaxNode): TStreamEvent;
var
  mParent: TSyntaxNode;
  mMember: string;
begin
  Result := TStreamEvent.Neutral;
  mParent := AAccess.Parent;
  mMember := AAccess.Name;
  AAt := AAccess;
  if mParent = nil then
  begin
    Exit;
  end;
  if (mParent.Kind = TSyntaxKind.AssignStatement) and (mParent[0] = AAccess) then
  begin
    if MatchText(mMember, ['Position', 'Size']) then
    begin
      Result := TStreamEvent.Reset;
    end;
  end
  else if (mParent.Kind = TSyntaxKind.Call) and (mParent[0] = AAccess) then
  begin
    AAt := mParent;
    if MatchText(mMember, cWriteMethods) then
    begin
      Result := TStreamEvent.Write;
    end
    else if MatchText(mMember, cReadMethods) then
    begin
      Result := TStreamEvent.Read;
    end
    else if not SameText(mMember, 'SetSize') or IsZero(mParent[1]) then
    begin
      // Seek, SetSize(0), LoadFromFile und alles Unbekannte: Position danach nicht mehr am Ende.
      Result := TStreamEvent.Reset;
    end;
  end
  else if mParent.Kind = TSyntaxKind.CallStatement then
  begin
    // Clear und andere Methoden ohne Klammern.
    Result := TStreamEvent.Reset;
  end;
end;

/// <summary>Wirkung des Vorkommens AUse (Bezeichner des Stroms); AAt ist der Knoten für Meldung und Zweig.</summary>
function TStreamReadCheck.EventOf(AUse: TSyntaxNode; out AAt: TSyntaxNode): TStreamEvent;
var
  mParent: TSyntaxNode;
begin
  mParent := AUse.Parent;
  AAt := AUse;
  if mParent = nil then
  begin
    Result := TStreamEvent.Reset;
  end
  else if (mParent.Kind = TSyntaxKind.MemberAccess) and (mParent[0] = AUse) then
  begin
    Result := MemberEvent(mParent, AAt);
  end
  else if (mParent.Kind = TSyntaxKind.Call) and (mParent[0] <> AUse) then
  begin
    AAt := mParent;
    Result := ArgumentEvent(mParent, AUse);
  end
  else
  begin
    // Neue Belegung, Übergabe an fremden Code, with, Zuweisung an eine andere Variable.
    Result := TStreamEvent.Reset;
  end;
end;

/// <summary>Liest der Rumpf die Position des Stroms (Anhängen ab einer gemerkten Position)?</summary>
function TStreamReadCheck.PositionRead(const AUses: TArray<TSyntaxNode>): Boolean;
var
  mUse, mParent: TSyntaxNode;
begin
  for mUse in AUses do
  begin
    mParent := mUse.Parent;
    if (mParent <> nil) and (mParent.Kind = TSyntaxKind.MemberAccess) and SameText(mParent.Name, 'Position') and
      not ((mParent.Parent <> nil) and (mParent.Parent.Kind = TSyntaxKind.AssignStatement) and
      (mParent.Parent[0] = mParent)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Sichere Korrektur: Strom.Position := 0; vor der Anweisung mit dem Lesen bzw. vor der Schleife darum
/// (RewindPlace); nil, wenn dort keine weitere Anweisung stehen kann.</summary>
function TStreamReadCheck.FixFor(AWrite, ARead, ABody: TSyntaxNode; const AName: string): TArray<TRuleFix>;
var
  mStatement: TSyntaxNode;
begin
  Result := nil;
  mStatement := RewindPlace(AWrite, ARead, ABody);
  if (mStatement = nil) or not TRoutineBody.InList(mStatement) then
  begin
    Exit;
  end;
  Result := [TRuleFix.Create(cTexts[TStreamReadText.FixPosition].Fmt([AName]),
    [TRoutineBody.InsertBefore(FContext.Text, mStatement, AName + '.Position := 0;')], True)];
end;

procedure TStreamReadCheck.CheckStream(ABody: TSyntaxNode; const AName: string);
var
  mUses: TArray<TSyntaxNode>;
  mUse, mAt, mWrite: TSyntaxNode;
begin
  mUses := TSyntaxNode.IdentifierUsesOutsideNested(ABody, AName);
  if (Length(mUses) = 0) or PositionRead(mUses) or not IsStream(mUses) then
  begin
    Exit;
  end;
  mWrite := nil;
  for mUse in mUses do
  begin
    case EventOf(mUse, mAt) of
      TStreamEvent.Write:
        mWrite := mAt;
      TStreamEvent.Reset:
        mWrite := nil;
      TStreamEvent.Read:
        begin
          if (mWrite <> nil) and SameBranch(mWrite, mAt, ABody) then
          begin
            FReport.Add(TTextRange.Create(mAt.StartPos, mAt.EndPos), cTexts[TStreamReadText.AtEnd].Fmt([AName,
              mWrite.StartPos.Line + 1, AName]), TRuleConfidence.High, FixFor(mWrite, mAt, ABody, AName));
          end;
          mWrite := nil;
        end;
    end;
  end;
end;

/// <summary>Bezeichner, die im Rumpf als Strom beschrieben werden (Empfänger von Write… oder Argument von
/// SaveToStream).</summary>
function TStreamReadCheck.WrittenNames(ABody: TSyntaxNode): TArray<string>;
var
  mNames: TArray<string>;
begin
  mNames := nil;
  ABody.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mName: string;
    begin
      Result := ANode.Kind <> TSyntaxKind.RoutineDecl;
      if (ANode.Kind <> TSyntaxKind.Call) or (ANode.ChildCount < 2) or (ANode[0].Kind <> TSyntaxKind.MemberAccess) or
        (ANode[0].ChildCount = 0) then
      begin
        Exit;
      end;
      mName := '';
      if MatchText(ANode[0].Name, cWriteMethods) and (ANode[0][0].Kind = TSyntaxKind.Identifier) then
      begin
        mName := ANode[0][0].Name;
      end
      else if SameText(ANode[0].Name, 'SaveToStream') and (ANode[1].Kind = TSyntaxKind.Identifier) then
      begin
        mName := ANode[1].Name;
      end;
      if (mName <> '') and not MatchText(mName, mNames) then
      begin
        mNames := mNames + [mName];
      end;
    end);
  Result := mNames;
end;

procedure TStreamReadCheck.CheckRoutine(ARoutine: TSyntaxNode);
var
  mBody: TSyntaxNode;
  mName: string;
begin
  mBody := TRoutineBody.BodyOf(ARoutine);
  if mBody = nil then
  begin
    Exit;
  end;
  for mName in WrittenNames(mBody) do
  begin
    CheckStream(mBody, mName);
  end;
end;

{ TStreamReadAtEndRule }

function TStreamReadAtEndRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cStreamReadAtEndRuleId, TRuleSeverity.Warning, cTexts[TStreamReadText.Title].Text);
end;

procedure TStreamReadAtEndRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TStreamReadCheck;
  mRoutine: TSyntaxNode;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'Write') and
    not ContainsText(AContext.Text, 'CopyFrom') and not ContainsText(AContext.Text, 'SaveToStream') then
  begin
    Exit;
  end;
  mCheck := TStreamReadCheck.Create(AContext, AReport);
  try
    for mRoutine in TRuleDerived.Routines(TRuleDerived.Open(AContext), AContext) do
    begin
      mCheck.CheckRoutine(mRoutine);
    end;
  finally
    mCheck.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Platform.StreamReadAtEnd', cTexts);

end.
