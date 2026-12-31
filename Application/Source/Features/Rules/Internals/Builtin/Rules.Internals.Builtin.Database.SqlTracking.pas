/// <summary>Welches SQL eine Datenmenge an einer Stelle der Unit hat, aus den Stellen, die es setzen oder
/// ändern.</summary>
/// <remarks>
/// Welches SQL hat eine Datenmenge an einer Stelle der Unit (#3399, fieldbyname-not-selected)? Die Unit sammelt die
/// Stellen, an denen Code das SQL einer Datenmenge setzt oder verändert (SQL.Text := …, SQL.Clear, SQL.Add(…),
/// Open('…'), CommandText := …) oder die Datenmenge aus der Hand gibt (Argument, Zuweisung, with, SQL weitergereicht),
/// und rechnet daraus das SQL an einer Zugriffsstelle aus. Es zählen nur Stellen, die sicher vor dem Zugriff laufen:
/// nicht in einem anderen Zweig, einer Schleife, einem try oder einer anonymen Methode. Was sich nicht sicher
/// auswerten lässt, ist Unknown; die Regel bleibt dann still.
/// </remarks>
unit Rules.Internals.Builtin.Database.SqlTracking;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.TypedScope,
  Rules.Internals.Builtin.ConstantStrings;

type
{$SCOPEDENUMS ON}
  /// <summary>Was der Code über das SQL einer Datenmenge an einer Stelle weiß: nichts (Untouched), den Text (Known)
  /// oder nur, dass er sich ändern kann (Unknown).</summary>
  TSqlKnowledge = (Untouched, Known, Unknown);
  TSqlEventKind = (Assign, Add, Clear, Unknown);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Stelle, die das SQL einer Datenmenge setzt, ergänzt, leert oder unbekannt macht.</summary>
  TSqlEvent = record
    Kind: TSqlEventKind;
    /// <summary>Die Bezeichnerkette, an der das Ereignis hängt (K.SQL.Add, K.SQL.Text, K).</summary>
    Node: TSyntaxNode;
    /// <summary>Ende des Ereignisses im Quelltext; ab hier wirkt es.</summary>
    EndOffset: Integer;
    /// <summary>Text, den Assign und Add liefern; Evaluated: Er steht sicher fest.</summary>
    Text: string;
    Evaluated: Boolean;
  end;

  TSqlTracking = class
  private type
    TChain = record
      Node: TSyntaxNode;
      Text: string;
    end;
    TState = record
      Knowledge: TSqlKnowledge;
      Text: string;
    end;
  private
    FScope: TTypedScope;
    FTree: TSyntaxTree;
    FStrings: TConstantStrings;
    FChains: TArray<TChain>;
    FChainsRead: Boolean;
    FEvents: TDictionary<string, TArray<TSqlEvent>>;
    function IsChainRoot(ANode: TSyntaxNode): Boolean;
    /// <summary>Sammelt einmal die Bezeichnerketten des Baums mit ihrem Text.</summary>
    procedure ReadChains;
    function IsAssignTarget(ANode: TSyntaxNode): Boolean;
    function CallOf(AChain: TSyntaxNode): TSyntaxNode;
    /// <summary>Setzt den Text von AEvent auf den Wert des Ausdrucks ANode und merkt, ob er sicher feststeht.</summary>
    procedure SetText(var AEvent: TSqlEvent; ANode: TSyntaxNode);
    function AssignEvent(AChain: TSyntaxNode; var AEvent: TSqlEvent): Boolean;
    function AddEvent(AChain: TSyntaxNode; var AEvent: TSqlEvent): Boolean;
    function OpenEvent(AChain: TSyntaxNode; const ASub: string; var AEvent: TSqlEvent): Boolean;
    function WholeSqlEvent(AChain: TSyntaxNode; var AEvent: TSqlEvent): Boolean;
    function SubEvent(AChain: TSyntaxNode; const ASub: string; var AEvent: TSqlEvent): Boolean;
    /// <summary>Ereignis der Kette AChain für die Datenmenge AKey; False, wenn die Kette sie nicht betrifft.</summary>
    function EventOf(const AChain: TChain; const AKey: string; out AEvent: TSqlEvent): Boolean;
    function EventsOf(const AKey: string): TArray<TSqlEvent>;
    class function BranchConditional(ACommon, AEventChild, AAccessChild: TSyntaxNode): Boolean; static;
    function IsConditional(AEvent, AAccess: TSyntaxNode): Boolean;
    function LoopCarried(const AEvent: TSqlEvent; AAccess, AScope: TSyntaxNode): Boolean;
    /// <summary>Wendet AEvent auf den Stand AState an; bedingt oder unbekannt macht das SQL unbekannt.</summary>
    class procedure Apply(var AState: TState; const AEvent: TSqlEvent; AConditional: Boolean); static;
  public
    /// <summary>Verfolgung über den Typbereich AScope und den Baum ATree.</summary>
    constructor Create(AScope: TTypedScope; ATree: TSyntaxTree);
    destructor Destroy; override;
    /// <summary>Schlüssel der Datenmenge ANode: Bezeichnerkette in Kleinbuchstaben ohne führendes Self; '' bei
    /// anderen Ausdrücken (Aufruf, Index).</summary>
    function KeyOf(ANode: TSyntaxNode): string;
    /// <summary>Das SQL der Datenmenge AKey an der Stelle AAccess aus dem Code der umgebenden Routine bzw. anonymen
    /// Methode; ASql nur bei Known.</summary>
    function SqlAt(AAccess: TSyntaxNode; const AKey: string; out ASql: string): TSqlKnowledge;
    /// <summary>Setzt, ändert oder gibt der Code der Unit AKey irgendwo weiter?</summary>
    function ChangedAnywhere(const AKey: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.SyntaxNodes;

const
  /// <summary>Zugriffe auf K.SQL, die den Text nicht ändern.</summary>
  cHarmlessSqlMembers: array[0..4] of string = ('count', 'beginupdate', 'endupdate', 'savetofile', 'indexof');
  /// <summary>Anweisungen, hinter denen der Code sich verzweigt oder wiederholt: Ein Ereignis darin läuft nicht
  /// sicher.</summary>
  cConditionalKinds: TSyntaxKinds = [TSyntaxKind.IfStatement, TSyntaxKind.CaseStatement, TSyntaxKind.CaseItem,
    TSyntaxKind.CaseElse, TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement,
    TSyntaxKind.RepeatStatement, TSyntaxKind.TryStatement, TSyntaxKind.ExceptBlock, TSyntaxKind.ExceptionHandler,
    TSyntaxKind.FinallyBlock, TSyntaxKind.AnonymousMethod, TSyntaxKind.IfExpr];
  cLoopKinds: TSyntaxKinds = [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement, TSyntaxKind.WhileStatement,
    TSyntaxKind.RepeatStatement];

{ TSqlTracking }

constructor TSqlTracking.Create(AScope: TTypedScope; ATree: TSyntaxTree);
begin
  inherited Create;
  FScope := AScope;
  FTree := ATree;
  FStrings := TConstantStrings.Create(AScope, ATree);
  FEvents := TDictionary<string, TArray<TSqlEvent>>.Create;
end;

destructor TSqlTracking.Destroy;
begin
  FEvents.Free;
  FStrings.Free;
  inherited Destroy;
end;

function TSqlTracking.KeyOf(ANode: TSyntaxNode): string;
begin
  Result := LowerCase(TSyntaxNodes.DottedName(ANode));
  if StartsStr('self.', Result) then
  begin
    Delete(Result, 1, Length('self.'));
  end;
end;

/// <summary>Ist ANode das äußerste Glied einer Bezeichnerkette (nicht der Empfänger eines weiteren Zugriffs)?
/// </summary>
function TSqlTracking.IsChainRoot(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Parent = nil) or (ANode.Parent.Kind <> TSyntaxKind.MemberAccess) or (ANode.Parent[0] <> ANode);
end;

procedure TSqlTracking.ReadChains;
var
  mNode: TSyntaxNode;
  mChain: TChain;
begin
  if FChainsRead then
  begin
    Exit;
  end;
  FChainsRead := True;
  for mNode in TSyntaxNodes.OfKinds(FTree.Root, [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) do
  begin
    mChain.Text := KeyOf(mNode);
    if (mChain.Text <> '') and IsChainRoot(mNode) then
    begin
      mChain.Node := mNode;
      FChains := FChains + [mChain];
    end;
  end;
end;

/// <summary>Steht ANode links von := ?</summary>
function TSqlTracking.IsAssignTarget(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.AssignStatement) and
    (ANode.Parent.ChildCount = 2) and (ANode.Parent[0] = ANode);
end;

/// <summary>Der Aufruf, dessen Ziel AChain ist (K.SQL.Add in K.SQL.Add('…')); nil ohne Klammern.</summary>
function TSqlTracking.CallOf(AChain: TSyntaxNode): TSyntaxNode;
begin
  Result := nil;
  if (AChain.Parent <> nil) and (AChain.Parent.Kind = TSyntaxKind.Call) and (AChain.Parent[0] = AChain) then
  begin
    Result := AChain.Parent;
  end;
end;

procedure TSqlTracking.SetText(var AEvent: TSqlEvent; ANode: TSyntaxNode);
begin
  AEvent.Evaluated := FStrings.TextOf(ANode, AEvent.Text);
end;

/// <summary>K.SQL.Text := … und K.CommandText := …</summary>
function TSqlTracking.AssignEvent(AChain: TSyntaxNode; var AEvent: TSqlEvent): Boolean;
begin
  Result := IsAssignTarget(AChain);
  if Result then
  begin
    AEvent.Kind := TSqlEventKind.Assign;
    AEvent.EndOffset := AChain.Parent.EndOffset;
    SetText(AEvent, AChain.Parent[1]);
  end;
end;

/// <summary>K.SQL.Add(…) und K.SQL.Append(…); ohne genau ein Argument ist das Ergebnis unbekannt.</summary>
function TSqlTracking.AddEvent(AChain: TSyntaxNode; var AEvent: TSqlEvent): Boolean;
var
  mCall: TSyntaxNode;
begin
  Result := True;
  mCall := CallOf(AChain);
  AEvent.Kind := TSqlEventKind.Unknown;
  if (mCall <> nil) and (mCall.ChildCount = 2) then
  begin
    AEvent.Kind := TSqlEventKind.Add;
    AEvent.EndOffset := mCall.EndOffset;
    SetText(AEvent, mCall[1]);
  end;
end;

/// <summary>K.Open('…') setzt das SQL (FireDAC), K.ExecSQL('…') ändert es; ohne Argumente nichts.</summary>
function TSqlTracking.OpenEvent(AChain: TSyntaxNode; const ASub: string; var AEvent: TSqlEvent): Boolean;
var
  mCall: TSyntaxNode;
begin
  mCall := CallOf(AChain);
  Result := (mCall <> nil) and (mCall.ChildCount >= 2);
  if not Result then
  begin
    Exit;
  end;
  AEvent.EndOffset := mCall.EndOffset;
  AEvent.Kind := TSqlEventKind.Unknown;
  if ASub = 'open' then
  begin
    AEvent.Kind := TSqlEventKind.Assign;
    SetText(AEvent, mCall[1]);
  end;
end;

/// <summary>K.SQL allein: K.SQL[I] lesen schadet nicht; jede andere Verwendung (Zuweisung, Argument) macht das SQL
/// unbekannt.</summary>
function TSqlTracking.WholeSqlEvent(AChain: TSyntaxNode; var AEvent: TSqlEvent): Boolean;
var
  mParent: TSyntaxNode;
begin
  mParent := AChain.Parent;
  AEvent.Kind := TSqlEventKind.Unknown;
  Result := True;
  if (mParent <> nil) and (mParent.Kind = TSyntaxKind.IndexAccess) and (mParent[0] = AChain) then
  begin
    Result := IsAssignTarget(mParent);
    AEvent.EndOffset := mParent.EndOffset;
  end;
end;

/// <summary>Das Ereignis des Zugriffs K.ASub; False, wenn er das SQL nicht berührt.</summary>
function TSqlTracking.SubEvent(AChain: TSyntaxNode; const ASub: string; var AEvent: TSqlEvent): Boolean;
begin
  Result := False;
  if (ASub = 'sql.text') or (ASub = 'commandtext') then
  begin
    Result := AssignEvent(AChain, AEvent);
  end
  else if ASub = 'sql.clear' then
  begin
    AEvent.Kind := TSqlEventKind.Clear;
    Result := True;
  end
  else if (ASub = 'sql.add') or (ASub = 'sql.append') then
  begin
    Result := AddEvent(AChain, AEvent);
  end
  else if ASub = 'sql' then
  begin
    Result := WholeSqlEvent(AChain, AEvent);
  end
  else if StartsStr('sql.', ASub) then
  begin
    AEvent.Kind := TSqlEventKind.Unknown;
    Result := not MatchStr(Copy(ASub, Length('sql.') + 1, MaxInt), cHarmlessSqlMembers);
  end
  else if (ASub = 'open') or (ASub = 'execsql') then
  begin
    Result := OpenEvent(AChain, ASub, AEvent);
  end;
end;

function TSqlTracking.EventOf(const AChain: TChain; const AKey: string; out AEvent: TSqlEvent): Boolean;
begin
  AEvent := Default(TSqlEvent);
  AEvent.Node := AChain.Node;
  AEvent.EndOffset := AChain.Node.EndOffset;
  AEvent.Kind := TSqlEventKind.Unknown;
  Result := AChain.Text = AKey;
  if not Result and StartsStr(AKey + '.', AChain.Text) then
  begin
    Result := SubEvent(AChain.Node, Copy(AChain.Text, Length(AKey) + 2, MaxInt), AEvent);
  end;
end;

/// <summary>Alle Ereignisse von AKey in der Unit, in Quelltextreihenfolge.</summary>
function TSqlTracking.EventsOf(const AKey: string): TArray<TSqlEvent>;
var
  mChain: TChain;
  mEvent: TSqlEvent;
begin
  if FEvents.TryGetValue(AKey, Result) then
  begin
    Exit;
  end;
  ReadChains;
  Result := nil;
  for mChain in FChains do
  begin
    if EventOf(mChain, AKey, mEvent) then
    begin
      Result := Result + [mEvent];
    end;
  end;
  FEvents.Add(AKey, Result);
end;

function TSqlTracking.ChangedAnywhere(const AKey: string): Boolean;
begin
  Result := Length(EventsOf(AKey)) > 0;
end;

/// <summary>Sind Ereignis und Zugriff, die unter ACommon in verschiedenen Zweigen AEventChild und AAccessChild liegen,
/// nicht sicher nacheinander? Bei if, case, while und for ist nur die Bedingung (erster Zweig) sicher, beim try nur der
/// Rumpf; bei repeat und beim Bedingungsausdruck ist es nie sicher.</summary>
class function TSqlTracking.BranchConditional(ACommon, AEventChild, AAccessChild: TSyntaxNode): Boolean;
begin
  if ACommon = nil then
  begin
    Result := True;
  end
  else if ACommon.Kind = TSyntaxKind.TryStatement then
  begin
    Result := (AEventChild.Kind in [TSyntaxKind.FinallyBlock, TSyntaxKind.ExceptBlock]) or
      ((AAccessChild <> nil) and (AAccessChild.Kind in [TSyntaxKind.FinallyBlock, TSyntaxKind.ExceptBlock]));
  end
  else if ACommon.Kind in [TSyntaxKind.RepeatStatement, TSyntaxKind.IfExpr] then
  begin
    Result := True;
  end
  else
  begin
    Result := (ACommon.Kind in [TSyntaxKind.IfStatement, TSyntaxKind.CaseStatement, TSyntaxKind.WhileStatement,
      TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement]) and (TSyntaxNodes.IndexOf(ACommon, AEventChild) <> 0);
  end;
end;

/// <summary>Läuft das Ereignis AEvent nicht sicher, bevor AAccess läuft? Das gilt, wenn auf dem Weg vom Ereignis
/// zur gemeinsamen Anweisung eine Verzweigung, Schleife, ein try oder eine anonyme Methode liegt, oder wenn beide in
/// verschiedenen Zweigen derselben Anweisung stehen (siehe BranchConditional).</summary>
function TSqlTracking.IsConditional(AEvent, AAccess: TSyntaxNode): Boolean;
var
  mCurrent, mChild, mAncestor: TSyntaxNode;
  mAncestors: TList<TSyntaxNode>;
  mIndex: Integer;
begin
  mAncestors := TList<TSyntaxNode>.Create;
  try
    mAncestor := AAccess;
    while mAncestor <> nil do
    begin
      mAncestors.Add(mAncestor);
      mAncestor := mAncestor.Parent;
    end;
    mCurrent := AEvent;
    mChild := nil;
    while (mCurrent <> nil) and not mAncestors.Contains(mCurrent) do
    begin
      if mCurrent.Kind in cConditionalKinds then
      begin
        Exit(True);
      end;
      mChild := mCurrent;
      mCurrent := mCurrent.Parent;
    end;
    mIndex := mAncestors.IndexOf(mCurrent);
    mAncestor := nil;
    if mIndex > 0 then
    begin
      mAncestor := mAncestors[mIndex - 1];
    end;
    Result := (mChild <> nil) and BranchConditional(mCurrent, mChild, mAncestor);
  finally
    mAncestors.Free;
  end;
end;

/// <summary>Steht AAccess in einer Schleife (innerhalb von AScope), die auch das spätere Ereignis AEvent enthält? Dann
/// läuft es vor dem nächsten Durchgang.</summary>
function TSqlTracking.LoopCarried(const AEvent: TSqlEvent; AAccess, AScope: TSyntaxNode): Boolean;
var
  mLoop: TSyntaxNode;
begin
  Result := False;
  mLoop := TSyntaxNodes.Enclosing(AAccess, cLoopKinds, AScope);
  while (mLoop <> nil) and not Result do
  begin
    Result := (mLoop.StartOffset <= AEvent.Node.StartOffset) and (AEvent.Node.EndOffset <= mLoop.EndOffset);
    mLoop := TSyntaxNodes.Enclosing(mLoop, cLoopKinds, AScope);
  end;
end;

class procedure TSqlTracking.Apply(var AState: TState; const AEvent: TSqlEvent; AConditional: Boolean);
begin
  if AConditional or (AEvent.Kind = TSqlEventKind.Unknown) or not (AEvent.Evaluated or
    (AEvent.Kind = TSqlEventKind.Clear)) or ((AEvent.Kind = TSqlEventKind.Add) and
    (AState.Knowledge <> TSqlKnowledge.Known)) then
  begin
    AState.Knowledge := TSqlKnowledge.Unknown;
    AState.Text := '';
    Exit;
  end;
  AState.Knowledge := TSqlKnowledge.Known;
  case AEvent.Kind of
    TSqlEventKind.Assign:
      AState.Text := AEvent.Text;
    TSqlEventKind.Add:
      AState.Text := IfThen(AState.Text = '', AEvent.Text, AState.Text + #10 + AEvent.Text);
  else
    AState.Text := '';
  end;
end;

function TSqlTracking.SqlAt(AAccess: TSyntaxNode; const AKey: string; out ASql: string): TSqlKnowledge;
var
  mScope: TSyntaxNode;
  mEvent: TSqlEvent;
  mState: TState;
begin
  ASql := '';
  Result := TSqlKnowledge.Untouched;
  mScope := TSyntaxNodes.Enclosing(AAccess, [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]);
  if mScope = nil then
  begin
    Exit;
  end;
  mState.Knowledge := TSqlKnowledge.Untouched;
  mState.Text := '';
  for mEvent in EventsOf(AKey) do
  begin
    if (mEvent.Node.StartOffset < mScope.StartOffset) or (mEvent.Node.EndOffset > mScope.EndOffset) then
    begin
      Continue;
    end;
    if mEvent.EndOffset <= AAccess.StartOffset then
    begin
      Apply(mState, mEvent, IsConditional(mEvent.Node, AAccess));
    end
    else if LoopCarried(mEvent, AAccess, mScope) then
    begin
      Apply(mState, mEvent, True);
    end;
  end;
  Result := mState.Knowledge;
  if Result = TSqlKnowledge.Known then
  begin
    ASql := mState.Text;
  end;
end;

end.
