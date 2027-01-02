/// <summary>Regel sorted-list-modify: Insert, Move, Exchange oder Zuweisung an eine sortierte TStringList.</summary>
/// <remarks>
/// Regel sorted-list-modify (#3389, Gruppe Fehler finden, Fehler): Eine TStringList mit Sorted := True lehnt Insert,
/// InsertObject, Move, Exchange und das Setzen von Strings[I] mit EStringListError "Operation not allowed on sorted
/// list"
/// ab, ebenso Values[Name] := Wert (setzt einen vorhandenen Eintrag über Strings[I]; der Wert '' löscht ihn nur); mit
/// Duplicates = dupError scheitert außerdem jedes Add eines Werts, der schon drin ist.
///   Die Sortierung gilt nur, solange sie sicher ist: Der Lauf beginnt hinter X.Sorted := True bzw. X :=
///   TStringList.Create(
///   Duplicates, True, …) in derselben Routine (lokale Variable) oder Methode (Feld) und folgt dem geraden Stück Code
///   wie
///   Rules.Internals.Builtin.Lists.Shared. Er endet bei Sorted := False und bei jedem Gebrauch der Liste, der nicht
/// bekannt ist
///   (Übergabe als Argument, Zuweisung an eine andere Variable, Assign, LoadFrom…, Sort, with, Schleifen, die sie
///   nennen,
///   und bei Feldern jeder Aufruf einer eigenen Methode). Add, AddObject, Find, IndexOf, Delete, Clear, Count,
///   Objects[I] und
///   das Lesen von Strings[I] stören die Sortierung nicht. Duplikate: Add desselben Zeichenketten-Literals ein zweites
///   Mal,
///   solange Duplicates = dupError gilt (aus dem Konstruktor, aus Duplicates := dupError davor oder dahinter).
///   Unbekannte Typen und eigene Ableitungen (die Insert überschreiben können) bleiben still. Korrektur: Insert(I, S)
///   wird zu
///   Add(S), InsertObject(I, S, O) zu AddObject(S, O); Move und Exchange haben keine.
/// </remarks>
unit Rules.Internals.Builtin.Lists.SortedModify;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cSortedListModifyRuleId = 'sorted-list-modify';

type
  TSortedListModifyRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet die Regel in ARegistry an.</summary>
procedure RegisterSortedListModifyRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.Lists.Shared,
  Rules.Internals.TypedScope,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen und der Korrektur in beiden Sprachen.</summary>
  TSortedText = (Title, Modify, Duplicate, ReplaceInsert, ReplaceInsertObject, ElementWrite, ValuesWrite);

const
  cTexts: array[TSortedText] of TAtlasText = (
    (De: 'Insert, Move, Exchange oder Zuweisung an eine sortierte TStringList';
     En: 'Insert, Move, Exchange or assignment on a sorted TStringList'),
    (De: '%s ist sortiert (Zeile %d); %s löst EStringListError aus (Operation not allowed on sorted list). Verwenden ' +
      'Sie Add oder setzen Sie vorher Sorted := False.';
     En: '%s is sorted (line %d); %s raises EStringListError (Operation not allowed on sorted list). Use Add, or set ' +
      'Sorted := False first.'),
    (De: '%s ist sortiert und erlaubt keine Duplikate (Zeile %d); das zweite Add von %s löst EStringListError aus ' +
      '(List does not allow duplicates).';
     En: '%s is sorted and does not allow duplicates (line %d); the second Add of %s raises EStringListError (List ' +
      'does not allow duplicates).'),
    (De: 'Insert durch Add ersetzen'; En: 'Replace Insert with Add'),
    (De: 'InsertObject durch AddObject ersetzen'; En: 'Replace InsertObject with AddObject'),
    (De: 'Strings[I] :='; En: 'Strings[I] :='),
    (De: 'Values[Name] :='; En: 'Values[Name] :='));

{$SCOPEDENUMS OFF}

  cHarmlessMembers: array[0..8] of string = ('AddObject', 'Count', 'Find', 'IndexOf', 'IndexOfName', 'IndexOfObject',
    'Capacity', 'Names', 'Values');
  cForgettingMembers: array[0..1] of string = ('Delete', 'Clear');
  cModifyingMembers: array[0..3] of string = ('Insert', 'InsertObject', 'Move', 'Exchange');

type
  TSortedEvent = reference to procedure(AAccess: TSyntaxNode);

  /// <summary>Lauf mit einer sortierten Liste: meldet Insert, Move, Exchange, Zuweisungen an Strings[I] und das zweite Add
  /// desselben Literals bei dupError; jeder andere Gebrauch der Liste beendet den Lauf.</summary>
  TSortedWalk = class(TStatementWalk)
  private
    FOnViolation: TSortedEvent;
    FDupError: Boolean;
    FAdded: TList<string>;
    function ElementRole(AMention, AAccess: TSyntaxNode): TMentionRole;
    function AssignRole(AMember: TSyntaxNode; out AAccess: TSyntaxNode): TMentionRole;
    function AddRole(ACall: TSyntaxNode): TMentionRole;
    /// <summary>Ist die Nennung AMention das X in X.Values[Name] := …? Dann ist AAccess X.Values[Name].</summary>
    function WritesValue(AMention: TSyntaxNode; out AAccess: TSyntaxNode): Boolean;
    /// <summary>Rolle der Zuweisung an AAccess (X.Values[Name]).</summary>
    function ValuesRole(AAccess: TSyntaxNode): TMentionRole;
    function MemberRole(AMember: TSyntaxNode; out AAccess: TSyntaxNode): TMentionRole;
  protected
    function Mark: Integer; override;
    procedure Restore(AMark: Integer); override;
    function RoleOf(AMention: TSyntaxNode; out AAccess: TSyntaxNode): TMentionRole; override;
    function Simple(AStatement: TSyntaxNode): Boolean; override;
    function Expression(ANode: TSyntaxNode): Boolean; override;
  public
    constructor Create(AScope: TTypedScope; ATree: TSyntaxTree; const AName: string; AStrict, ADupError: Boolean;
      const AOnViolation: TSortedEvent);
    destructor Destroy; override;
  end;

  /// <summary>Eine Prüfung einer Datei.</summary>
  TSortedRun = class(TListRun)
  private
    function SortedStart(AStatement: TSyntaxNode; out ASubject: TSyntaxNode; out ADupError: Boolean): Boolean;
    function DupErrorBefore(AStatement: TSyntaxNode; ASubject: TSyntaxNode): Boolean;
    function MemberLabel(AAccess: TSyntaxNode): string;
    function FixesFor(AAccess: TSyntaxNode): TArray<TRuleFix>;
    procedure Report(AAccess: TSyntaxNode; const AName: string; ALine: Integer);
    procedure Follow(AStatement: TSyntaxNode);
  public
    procedure Run;
  end;

function IsTrueLiteral(ANode: TSyntaxNode): Boolean;
begin
  Result := SameText(TSyntaxNodes.Unparen(ANode).Name, 'True') and
    (TSyntaxNodes.Unparen(ANode).Kind in [TSyntaxKind.Literal, TSyntaxKind.Identifier]);
end;

{ TSortedWalk }

constructor TSortedWalk.Create(AScope: TTypedScope; ATree: TSyntaxTree; const AName: string; AStrict,
  ADupError: Boolean; const AOnViolation: TSortedEvent);
begin
  inherited Create(AScope, ATree, AName, AStrict);
  FDupError := ADupError;
  FOnViolation := AOnViolation;
  FAdded := TList<string>.Create;
end;

destructor TSortedWalk.Destroy;
begin
  FAdded.Free;
  inherited Destroy;
end;

function TSortedWalk.Mark: Integer;
begin
  Result := FAdded.Count * 2 + Ord(FDupError);
end;

procedure TSortedWalk.Restore(AMark: Integer);
begin
  FDupError := Odd(AMark);
  while FAdded.Count > AMark div 2 do
  begin
    FAdded.Delete(FAdded.Count - 1);
  end;
end;

/// <summary>X[I] oder X.Strings[I]: Lesen und Objects[I] stören nicht, Schreiben auf Strings (auch die Standard-
/// eigenschaft) ist ein Fehler.</summary>
function TSortedWalk.ElementRole(AMention, AAccess: TSyntaxNode): TMentionRole;
var
  mProperty: string;
  mWrite: Boolean;
begin
  mWrite := (AAccess.Parent <> nil) and (AAccess.Parent.Kind = TSyntaxKind.AssignStatement) and
    (AAccess.Parent[0] = AAccess);
  mProperty := '';
  if (AMention.Parent <> nil) and (AMention.Parent.Kind = TSyntaxKind.MemberAccess) and (AMention.Parent[0] = AMention) then
  begin
    mProperty := AMention.Parent.Name;
  end;
  Result := TMentionRole.Harmless;
  if not mWrite then
  begin
    Exit;
  end;
  if (mProperty = '') or SameText(mProperty, 'Strings') then
  begin
    Result := TMentionRole.Violating;
  end
  else if not SameText(mProperty, 'Objects') then
  begin
    Result := TMentionRole.Unknown;
  end;
end;

/// <summary>X.Sorted := True (bleibt sortiert) und X.Duplicates := … (merkt dupError); Sorted := False beendet den Lauf.
/// </summary>
function TSortedWalk.AssignRole(AMember: TSyntaxNode; out AAccess: TSyntaxNode): TMentionRole;
var
  mAssign: TSyntaxNode;
begin
  AAccess := AMember;
  Result := TMentionRole.Unknown;
  mAssign := AMember.Parent;
  if (mAssign = nil) or (mAssign.Kind <> TSyntaxKind.AssignStatement) or (mAssign[0] <> AMember) then
  begin
    Exit;
  end;
  if SameText(AMember.Name, 'Sorted') and IsTrueLiteral(mAssign[1]) then
  begin
    Result := TMentionRole.Harmless;
  end
  else if SameText(AMember.Name, 'Duplicates') then
  begin
    FDupError := SameText(FScope.Text(mAssign[1]), 'dupError');
    Result := TMentionRole.Harmless;
  end;
end;

/// <summary>Add(S): Ein Literal, das schon eingetragen ist, ist bei dupError ein Fehler.</summary>
function TSortedWalk.AddRole(ACall: TSyntaxNode): TMentionRole;
var
  mText: string;
begin
  Result := TMentionRole.Harmless;
  if (ACall.ChildCount <> 2) or (ACall[1].Kind <> TSyntaxKind.Literal) then
  begin
    Exit;
  end;
  mText := FScope.Text(ACall[1]);
  if FDupError and FAdded.Contains(mText) then
  begin
    Result := TMentionRole.Violating;
  end
  else if not FAdded.Contains(mText) then
  begin
    FAdded.Add(mText);
  end;
end;

/// <summary>Die Rolle von X.Name.</summary>
function TSortedWalk.MemberRole(AMember: TSyntaxNode; out AAccess: TSyntaxNode): TMentionRole;
var
  mCall: TSyntaxNode;
begin
  AAccess := AMember;
  Result := TMentionRole.Unknown;
  mCall := AMember.Parent;
  if (mCall <> nil) and (mCall.Kind = TSyntaxKind.Call) and (mCall[0] = AMember) then
  begin
    AAccess := mCall;
    if MatchText(AMember.Name, cModifyingMembers) then
    begin
      Result := TMentionRole.Violating;
    end
    else if SameText(AMember.Name, 'Add') then
    begin
      Result := AddRole(mCall);
    end
    else if MatchText(AMember.Name, cForgettingMembers) then
    begin
      FAdded.Clear;
      Result := TMentionRole.Harmless;
    end
    else if MatchText(AMember.Name, cHarmlessMembers) then
    begin
      Result := TMentionRole.Harmless;
    end;
  end
  else if MatchText(AMember.Name, cHarmlessMembers) then
  begin
    Result := TMentionRole.Harmless;
  end
  else
  begin
    Result := AssignRole(AMember, AAccess);
  end;
end;

function TSortedWalk.WritesValue(AMention: TSyntaxNode; out AAccess: TSyntaxNode): Boolean;
var
  mMember: TSyntaxNode;
begin
  AAccess := nil;
  mMember := AMention.Parent;
  Result := (mMember <> nil) and (mMember.Kind = TSyntaxKind.MemberAccess) and (mMember[0] = AMention) and
    SameText(mMember.Name, 'Values') and (mMember.Parent <> nil) and
    (mMember.Parent.Kind = TSyntaxKind.IndexAccess) and (mMember.Parent[0] = mMember);
  if Result then
  begin
    AAccess := mMember.Parent;
    Result := (AAccess.Parent <> nil) and (AAccess.Parent.Kind = TSyntaxKind.AssignStatement) and
      (AAccess.Parent[0] = AAccess);
  end;
end;

/// <summary>Values[Name] := '' löscht den Eintrag (wie Delete), jeder andere Wert schreibt über Strings[I].</summary>
function TSortedWalk.ValuesRole(AAccess: TSyntaxNode): TMentionRole;
begin
  Result := TMentionRole.Violating;
  if FScope.Text(TSyntaxNodes.Unparen(AAccess.Parent[1])) = '''''' then
  begin
    FAdded.Clear;
    Result := TMentionRole.Harmless;
  end;
end;

function TSortedWalk.RoleOf(AMention: TSyntaxNode; out AAccess: TSyntaxNode): TMentionRole;
var
  mIndex: TSyntaxNode;
begin
  AAccess := nil;
  Result := TMentionRole.Unknown;
  if WritesValue(AMention, AAccess) then
  begin
    Result := ValuesRole(AAccess);
  end
  else if ElementOf(AMention, AAccess, mIndex) then
  begin
    Result := ElementRole(AMention, AAccess);
  end
  else if (AMention.Parent <> nil) and (AMention.Parent.Kind = TSyntaxKind.MemberAccess) and
    (AMention.Parent[0] = AMention) then
  begin
    Result := MemberRole(AMention.Parent, AAccess);
  end;
end;

function TSortedWalk.Expression(ANode: TSyntaxNode): Boolean;
var
  mViolations: TArray<TSyntaxNode>;
  mViolation: TSyntaxNode;
begin
  Result := Judge(ANode, mViolations);
  if Result then
  begin
    for mViolation in mViolations do
    begin
      FOnViolation(mViolation);
    end;
  end;
end;

function TSortedWalk.Simple(AStatement: TSyntaxNode): Boolean;
begin
  Result := Expression(AStatement);
end;

{ TSortedRun }

/// <summary>Beginnt hinter AStatement eine sortierte Liste? X.Sorted := True oder X := TStringList.Create(Duplicates,
/// True, …) mit einer TStringList X, die der Lauf verfolgen kann.</summary>
function TSortedRun.SortedStart(AStatement: TSyntaxNode; out ASubject: TSyntaxNode; out ADupError: Boolean): Boolean;
var
  mTarget, mValue: TSyntaxNode;
begin
  ASubject := nil;
  ADupError := False;
  Result := (AStatement.Kind = TSyntaxKind.AssignStatement) and (AStatement.ChildCount = 2);
  if not Result then
  begin
    Exit;
  end;
  mTarget := AStatement[0];
  mValue := AStatement[1];
  if (mTarget.Kind = TSyntaxKind.MemberAccess) and (mTarget.ChildCount = 1) and SameText(mTarget.Name, 'Sorted') then
  begin
    ASubject := mTarget[0];
    Result := IsTrueLiteral(mValue);
    ADupError := Result and DupErrorBefore(AStatement, ASubject);
  end
  else
  begin
    ASubject := mTarget;
    Result := (mValue.Kind = TSyntaxKind.Call) and (mValue.ChildCount = 4) and
      EndsText('.create', LowerCase(FScope.Text(mValue[0]))) and IsTrueLiteral(mValue[2]);
    ADupError := Result and SameText(FScope.Text(mValue[1]), 'dupError');
  end;
end;

/// <summary>Setzt die Liste vor AStatement in derselben Folge Duplicates := dupError (die letzte Zuweisung gilt)?
/// </summary>
function TSortedRun.DupErrorBefore(AStatement: TSyntaxNode; ASubject: TSyntaxNode): Boolean;
var
  mParent, mPrevious: TSyntaxNode;
  mIndex: Integer;
  mTarget: string;
begin
  Result := False;
  mParent := AStatement.Parent;
  if (mParent = nil) or (mParent.Kind <> TSyntaxKind.Block) then
  begin
    Exit;
  end;
  mTarget := FScope.Text(ASubject) + '.Duplicates';
  for mIndex := 0 to TSyntaxNodes.IndexOf(mParent, AStatement) - 1 do
  begin
    mPrevious := mParent[mIndex];
    if (mPrevious.Kind = TSyntaxKind.AssignStatement) and (mPrevious.ChildCount = 2) and
      SameText(FScope.Text(mPrevious[0]), mTarget) then
    begin
      Result := SameText(FScope.Text(mPrevious[1]), 'dupError');
    end;
  end;
end;

/// <summary>Was der Zugriff tut, für die Meldung: Insert, Move, Exchange, Strings[I] := oder
/// Values[Name] :=.</summary>
function TSortedRun.MemberLabel(AAccess: TSyntaxNode): string;
begin
  Result := cTexts[TSortedText.ElementWrite].Text;
  if AAccess.Kind = TSyntaxKind.Call then
  begin
    Result := AAccess[0].Name;
  end
  else if (AAccess[0].Kind = TSyntaxKind.MemberAccess) and SameText(AAccess[0].Name, 'Values') then
  begin
    Result := cTexts[TSortedText.ValuesWrite].Text;
  end;
end;

/// <summary>Insert(I, S) wird zu Add(S), InsertObject(I, S, O) zu AddObject(S, O).</summary>
function TSortedRun.FixesFor(AAccess: TSyntaxNode): TArray<TRuleFix>;
var
  mName, mArguments, mTitle: string;
begin
  Result := nil;
  if (AAccess.Kind <> TSyntaxKind.Call) or (AAccess[0].Kind <> TSyntaxKind.MemberAccess) then
  begin
    Exit;
  end;
  mName := AAccess[0].Name;
  if SameText(mName, 'Insert') and (AAccess.ChildCount = 3) then
  begin
    mName := 'Add';
    mArguments := FScope.Text(AAccess[2]);
    mTitle := cTexts[TSortedText.ReplaceInsert].Text;
  end
  else if SameText(mName, 'InsertObject') and (AAccess.ChildCount = 4) then
  begin
    mName := 'AddObject';
    mArguments := FScope.Text(AAccess[2]) + ', ' + FScope.Text(AAccess[3]);
    mTitle := cTexts[TSortedText.ReplaceInsertObject].Text;
  end
  else
  begin
    Exit;
  end;
  Result := [TRuleFix.Create(mTitle, [TTextEdit.Create(TTextRange.Create(AAccess.StartPos, AAccess.EndPos),
    FScope.Text(AAccess[0][0]) + '.' + mName + '(' + mArguments + ')')], False)];
end;

procedure TSortedRun.Report(AAccess: TSyntaxNode; const AName: string; ALine: Integer);
var
  mMessage: string;
begin
  if (AAccess.Kind = TSyntaxKind.Call) and SameText(AAccess[0].Name, 'Add') then
  begin
    mMessage := cTexts[TSortedText.Duplicate].Fmt([AName, ALine, FScope.Text(AAccess[1])]);
  end
  else
  begin
    mMessage := cTexts[TSortedText.Modify].Fmt([AName, ALine, MemberLabel(AAccess)]);
  end;
  FReport.Add(TTextRange.Create(AAccess.StartPos, AAccess.EndPos), mMessage, TRuleConfidence.High, FixesFor(AAccess));
end;

/// <summary>Läuft hinter dem Beginn der Sortierung AStatement über die folgenden Anweisungen.</summary>
procedure TSortedRun.Follow(AStatement: TSyntaxNode);
var
  mSubject: TSyntaxNode;
  mName: string;
  mStrict, mDupError: Boolean;
  mWalk: TSortedWalk;
  mLine: Integer;
  mText: string;
begin
  if not SortedStart(AStatement, mSubject, mDupError) or (KindOf(mSubject) <> TListKind.Strings) or
    not Trackable(mSubject, mName, mStrict) then
  begin
    Exit;
  end;
  mLine := AStatement.StartPos.Line + 1;
  mText := FScope.Text(mSubject);
  mWalk := TSortedWalk.Create(FScope, FContext.Tree, mName, mStrict, mDupError,
    procedure(AAccess: TSyntaxNode)
    begin
      Report(AAccess, mText, mLine);
    end);
  try
    mWalk.Run(AStatement, Following(AStatement));
  finally
    mWalk.Free;
  end;
end;

procedure TSortedRun.Run;
var
  mStatement: TSyntaxNode;
begin
  for mStatement in TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.AssignStatement]) do
  begin
    Follow(mStatement);
  end;
end;

{ TSortedListModifyRule }

function TSortedListModifyRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cSortedListModifyRuleId, TRuleSeverity.Error, cTexts[TSortedText.Title].Text);
end;

procedure TSortedListModifyRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mRun: TSortedRun;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'Sorted') and
    not ContainsText(AContext.Text, 'Create(') then
  begin
    Exit;
  end;
  mRun := TSortedRun.Create(AContext, AReport);
  try
    mRun.Run;
  finally
    mRun.Free;
  end;
end;

procedure RegisterSortedListModifyRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TSortedListModifyRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Lists.SortedModify', cTexts);

end.
