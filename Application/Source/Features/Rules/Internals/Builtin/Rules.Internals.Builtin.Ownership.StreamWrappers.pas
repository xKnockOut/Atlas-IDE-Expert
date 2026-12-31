/// <summary>Regel stream-wrapper-owns-nothing: Leser oder Schreiber gibt den Strom nicht frei.</summary>
/// <remarks>
/// Leckregel für Leser und Schreiber, die ihren Strom nicht freigeben (#3836):
///   stream-wrapper-owns-nothing  TStreamReader, TStreamWriter, TBinaryReader und TBinaryWriter (und die Klassen der
///                                Option wrapperClasses) geben den übergebenen Strom nur frei, wenn der Besitz
///                                ausdrücklich verlangt wird: OwnStream nach dem Create bei TStreamReader und
///                                TStreamWriter, AOwnsStream = True bei TBinaryReader und TBinaryWriter. Gemeldet wird
///                                ein Strom, der an so einen Wrapper geht und nirgends freigegeben wird: ein neuer
///                                Strom als Argument (TFileStream.Create(…)) oder eine lokale Stromvariable, die nur
///                                Stromobjekte erhält, nur an Wrapper geht und nie freigegeben wird. Still bei
///                                Besitzangabe, bei einem Dateinamen statt eines Stroms, bei Strömen aus Parametern,
///                                Feldern und Rückgabewerten und wenn der Wrapper nicht in einer lokalen Variablen
///                                (oder Result) landet. Korrektur (sicher): OwnStream nach der Anweisung bzw.
///                                AOwnsStream = True; für Klassen der Option nur die Meldung.
/// </remarks>
unit Rules.Internals.Builtin.Ownership.StreamWrappers;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cStreamWrapperOwnsNothingRuleId = 'stream-wrapper-owns-nothing';

type
  TStreamWrapperOwnsNothingRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Registriert stream-wrapper-owns-nothing.</summary>
procedure RegisterOwnershipStreamWrapperRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.ObjectUses,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Derived,
  Rules.Internals.GenericLists.Syntax,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Ownership.NewObjects,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TStreamWrapperText = (Title, Leak, FixOwnStream, FixOwnsParameter);

  /// <summary>Wie ein Wrapper den Besitz übernimmt: Methode OwnStream, Parameter AOwnsStream, nicht bekannt.</summary>
  TWrapperKind = (OwnStreamMethod, OwnsParameter, Other);

const
  cTexts: array[TStreamWrapperText] of TAtlasText = (
    (De: 'Leser oder Schreiber gibt den Strom nicht frei';
     En: 'Reader or writer does not release the stream'),
    (De: '%s geht an %s, der den Strom nicht freigibt. Der Strom leckt und die Datei bleibt offen.';
     En: '%s is passed to %s, which does not release the stream. The stream leaks and the file stays open.'),
    (De: '%s.OwnStream nach dem Create aufrufen'; En: 'Call %s.OwnStream after the Create'),
    (De: 'Besitz übernehmen lassen (AOwnsStream = True)'; En: 'Let it take ownership (AOwnsStream = True)'));

{$SCOPEDENUMS OFF}

const
  cStreamClasses: array[0..7] of string = ('TFileStream', 'TMemoryStream', 'TStringStream', 'TBytesStream',
    'TResourceStream', 'TBufferedFileStream', 'TCustomMemoryStream', 'THandleStream');
  cOwnStreamWrappers: array[0..1] of string = ('TStreamReader', 'TStreamWriter');
  cOwnsParameterWrappers: array[0..1] of string = ('TBinaryReader', 'TBinaryWriter');

type
  /// <summary>Eine Prüfung einer Datei.</summary>
  TStreamWrapperCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FDerived: IRuleDerivedCache;
    FAncestry: TAncestry;
    FExtra: TArray<string>;
    FLines: TArray<string>;
    FLineBreak: string;
    function KindOf(const AClassName: string): TWrapperKind;
    function WrapperOf(ACall: TSyntaxNode; out AClassName: string): Boolean;
    function IsStreamConstructor(AValue: TSyntaxNode): Boolean;
    function LocalDecl(ARoutine: TSyntaxNode; const AName: string): TSyntaxNode;
    function OnlyStreamUses(ARoutine, ADecl: TSyntaxNode; const AName: string): Boolean;
    function LostStream(ACall, ARoutine: TSyntaxNode): Boolean;
    function TargetOf(ACall, ARoutine: TSyntaxNode): string;
    function HasOwnStream(ARoutine: TSyntaxNode; const ATarget: string): Boolean;
    function IsOwned(ACall, ARoutine: TSyntaxNode; const AClassName: string): Boolean;
    function AfterStatement(AStatement: TSyntaxNode): TTextPosition;
    function FixFor(ACall: TSyntaxNode; const AClassName, ATarget: string): TArray<TRuleFix>;
    function OwnsParameterFix(ACall: TSyntaxNode): TArray<TRuleFix>;
    function OwnStreamFix(ACall: TSyntaxNode; const ATarget: string): TArray<TRuleFix>;
    procedure CheckCall(ACall: TSyntaxNode);
    function Calls: TArray<TSyntaxNode>;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TStreamWrapperCheck }

constructor TStreamWrapperCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FDerived := TRuleDerived.Open(AContext);
  FAncestry := TAncestry.Create(AContext.Index, TRuleDerived.UnitIndex(FDerived, AContext));
  FExtra := TRuleOptions.Strings(AContext.Options, 'wrapperClasses', nil);
  FLines := TTextLines.SplitLines(AContext.Text, FLineBreak);
end;

destructor TStreamWrapperCheck.Destroy;
begin
  FAncestry.Free;
  inherited Destroy;
end;

/// <summary>Wie die Klasse den Besitz am Strom übernimmt.</summary>
function TStreamWrapperCheck.KindOf(const AClassName: string): TWrapperKind;
begin
  Result := TWrapperKind.Other;
  if MatchText(AClassName, cOwnStreamWrappers) then
  begin
    Result := TWrapperKind.OwnStreamMethod;
  end
  else if MatchText(AClassName, cOwnsParameterWrappers) then
  begin
    Result := TWrapperKind.OwnsParameter;
  end;
end;

/// <summary>Ist ACall ein W.Create(Strom, …) eines Wrappers W (eingebaut oder aus der Option)?</summary>
function TStreamWrapperCheck.WrapperOf(ACall: TSyntaxNode; out AClassName: string): Boolean;
var
  mCallee: TSyntaxNode;
begin
  AClassName := '';
  mCallee := ACall[0];
  Result := (ACall.Kind = TSyntaxKind.Call) and (ACall.ChildCount > 1) and (mCallee.Kind = TSyntaxKind.MemberAccess) and
    SameText(mCallee.Name, 'Create') and (mCallee.ChildCount > 0) and
    (mCallee[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]);
  if Result then
  begin
    AClassName := mCallee[0].Name;
    Result := (KindOf(AClassName) <> TWrapperKind.Other) or MatchText(AClassName, FExtra);
  end;
end;

/// <summary>Ist AValue ein neuer Strom (TFileStream.Create(…), eigene Stromklasse)?</summary>
function TStreamWrapperCheck.IsStreamConstructor(AValue: TSyntaxNode): Boolean;
var
  mCall: TConstructorCall;
begin
  Result := (AValue <> nil) and ConstructorCall(AValue, mCall) and
    (MatchText(mCall.ClassName, cStreamClasses) or FAncestry.DescendsFrom(mCall.ClassName, 'TStream'));
end;

/// <summary>Deklaration (VarDecl oder InlineVar) der lokalen Variablen AName der Routine; nil, wenn es keine ist.
/// </summary>
function TStreamWrapperCheck.LocalDecl(ARoutine: TSyntaxNode; const AName: string): TSyntaxNode;
var
  mFound: TSyntaxNode;
begin
  mFound := ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.Kind = TSyntaxKind.InlineVar) and SameText(ANode.Name, AName) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end);
  if mFound = nil then
  begin
    mFound := ARoutine.Search(
      function(ANode: TSyntaxNode): TSyntaxSearchStep
      begin
        Result := TSyntaxSearchStep.Descend;
        if (ANode.Kind = TSyntaxKind.VarDecl) and (ANode.Parent <> nil) and (ANode.Parent.Parent = ARoutine) and
          MatchText(AName, SplitString(StringReplace(ANode.Name, ' ', '', [rfReplaceAll]), ',')) then
        begin
          Result := TSyntaxSearchStep.Found;
        end;
      end);
  end;
  Result := mFound;
end;

/// <summary>Kommt die Variable AName nur als Strom vor, der nur an Wrapper geht: neu belegt mit Stromobjekten,
/// sonst nur gelesen oder als erstes Argument eines Wrappers, nie freigegeben oder weitergegeben?</summary>
function TStreamWrapperCheck.OnlyStreamUses(ARoutine, ADecl: TSyntaxNode; const AName: string): Boolean;
var
  mNode: TSyntaxNode;
  mUse: TObjectUse;
  mClass: string;
  mInitial: TSyntaxNode;
  mCreated: Boolean;
begin
  mInitial := nil;
  if ADecl.Kind = TSyntaxKind.InlineVar then
  begin
    mInitial := InlineValue(ADecl);
  end;
  // Jeder Wert muss ein neuer Strom sein (oder nil): Ein vorhandener gehört jemand anderem.
  mCreated := IsStreamConstructor(mInitial);
  Result := mCreated or (mInitial = nil) or TGenericListSyntax.IsNil(mInitial);
  if TSyntaxNode.UsedInNestedRoutine(ARoutine, AName) then
  begin
    Exit(False);
  end;
  for mNode in TSyntaxNode.IdentifierUses(TRoutineBody.BodyOf(ARoutine), AName) do
  begin
    mUse := TObjectUses.Classify(mNode);
    case mUse.Kind of
      TObjectUseKind.Use:
        Continue;
      TObjectUseKind.Assigned:
        if IsStreamConstructor(mUse.Node[1]) then
        begin
          mCreated := True;
        end
        else
        begin
          Result := Result and TGenericListSyntax.IsNil(mUse.Node[1]);
        end;
      TObjectUseKind.Argument:
        Result := Result and WrapperOf(mUse.Node, mClass) and (mUse.Argument = 0);
    else
      Result := False;
    end;
    if (TSyntaxNodes.Enclosing(mNode, [TSyntaxKind.AnonymousMethod], ARoutine) <> nil) or not Result then
    begin
      Exit(False);
    end;
  end;
  Result := Result and mCreated;
end;

/// <summary>Geht an ACall ein Strom, den niemand freigibt: ein neuer Strom oder eine lokale Stromvariable?</summary>
function TStreamWrapperCheck.LostStream(ACall, ARoutine: TSyntaxNode): Boolean;
var
  mDecl: TSyntaxNode;
begin
  Result := IsStreamConstructor(ACall[1]);
  if not Result and (ACall[1].Kind = TSyntaxKind.Identifier) then
  begin
    mDecl := LocalDecl(ARoutine, ACall[1].Name);
    Result := (mDecl <> nil) and OnlyStreamUses(ARoutine, mDecl, ACall[1].Name);
  end;
end;

/// <summary>Name der lokalen Variablen (oder Result), die den Wrapper erhält; '' bei anderem Ziel oder Verbleib.
/// </summary>
function TStreamWrapperCheck.TargetOf(ACall, ARoutine: TSyntaxNode): string;
var
  mParent: TSyntaxNode;
begin
  Result := '';
  mParent := ACall.Parent;
  if (mParent <> nil) and (mParent.Kind = TSyntaxKind.InlineVar) then
  begin
    Result := mParent.Name;
  end
  else if (mParent <> nil) and (mParent.Kind = TSyntaxKind.AssignStatement) and (mParent.ChildCount > 1) and
    (mParent[1] = ACall) and (mParent[0].Kind = TSyntaxKind.Identifier) then
  begin
    Result := mParent[0].Name;
    if not SameText(Result, 'Result') and (LocalDecl(ARoutine, Result) = nil) then
    begin
      Result := '';
    end;
  end;
end;

/// <summary>Ruft die Routine ATarget.OwnStream auf?</summary>
function TStreamWrapperCheck.HasOwnStream(ARoutine: TSyntaxNode; const ATarget: string): Boolean;
begin
  Result := ARoutine.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.Kind = TSyntaxKind.MemberAccess) and SameText(ANode.Name, 'OwnStream') and (ANode.ChildCount > 0) and
        SameText(TRoutineBody.TextOf(FContext.Text, ANode[0]), ATarget) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end) <> nil;
end;

/// <summary>Hat der Wrapper den Besitz am Strom (oder ist es nicht zu entscheiden)?</summary>
function TStreamWrapperCheck.IsOwned(ACall, ARoutine: TSyntaxNode; const AClassName: string): Boolean;
var
  mTarget: string;
begin
  if KindOf(AClassName) = TWrapperKind.OwnsParameter then
  begin
    Result := (ACall.ChildCount > 3) and not SameText(Trim(TRoutineBody.TextOf(FContext.Text, ACall[3])), 'False');
    Exit;
  end;
  mTarget := TargetOf(ACall, ARoutine);
  // Ein Wrapper, der in einem Feld, als Argument oder als Rückgabe von etwas anderem landet: wer den Besitz setzt,
  // ist nicht zu sehen.
  Result := (mTarget = '') or HasOwnStream(ARoutine, mTarget);
end;

/// <summary>Stelle hinter der Anweisung AStatement samt ihrem Semikolon.</summary>
function TStreamWrapperCheck.AfterStatement(AStatement: TSyntaxNode): TTextPosition;
var
  mEnd: TTextPosition;
begin
  mEnd := AStatement.EndPos;
  Result := mEnd;
  if (mEnd.Line < Length(FLines)) and (mEnd.Character < Length(FLines[mEnd.Line])) and
    (FLines[mEnd.Line][mEnd.Character + 1] = ';') then
  begin
    Result := TTextPosition.Create(mEnd.Line, mEnd.Character + 1);
  end;
end;

/// <summary>Korrektur: ATarget.OwnStream; hinter der Anweisung, die den Wrapper anlegt.</summary>
function TStreamWrapperCheck.OwnStreamFix(ACall: TSyntaxNode; const ATarget: string): TArray<TRuleFix>;
var
  mStatement: TSyntaxNode;
  mPos: TTextPosition;
begin
  Result := nil;
  mStatement := ACall.Parent;
  if (ATarget = '') or not TRoutineBody.InList(mStatement) then
  begin
    Exit;
  end;
  mPos := AfterStatement(mStatement);
  Result := [TRuleFix.Create(cTexts[TStreamWrapperText.FixOwnStream].Fmt([ATarget]),
    [TTextEdit.Create(TTextRange.Create(mPos, mPos), FLineBreak + TTextLines.IndentOf(FLines[mStatement.StartPos.Line]) +
    ATarget + '.OwnStream;')], True)];
end;

/// <summary>Korrektur: AOwnsStream = True als drittes Argument von TBinaryReader und TBinaryWriter.</summary>
function TStreamWrapperCheck.OwnsParameterFix(ACall: TSyntaxNode): TArray<TRuleFix>;
var
  mLast: TSyntaxNode;
  mEdit: TTextEdit;
begin
  mLast := ACall[ACall.ChildCount - 1];
  if ACall.ChildCount > 3 then
  begin
    mEdit := TTextEdit.Create(TTextRange.Create(mLast.StartPos, mLast.EndPos), 'True');
  end
  else if ACall.ChildCount = 3 then
  begin
    mEdit := TTextEdit.Create(TTextRange.Create(mLast.EndPos, mLast.EndPos), ', True');
  end
  else
  begin
    mEdit := TTextEdit.Create(TTextRange.Create(mLast.EndPos, mLast.EndPos), ', nil, True');
  end;
  Result := [TRuleFix.Create(cTexts[TStreamWrapperText.FixOwnsParameter].Text, [mEdit], True)];
end;

function TStreamWrapperCheck.FixFor(ACall: TSyntaxNode; const AClassName, ATarget: string): TArray<TRuleFix>;
begin
  Result := nil;
  case KindOf(AClassName) of
    TWrapperKind.OwnStreamMethod:
      Result := OwnStreamFix(ACall, ATarget);
    TWrapperKind.OwnsParameter:
      Result := OwnsParameterFix(ACall);
  end;
end;

procedure TStreamWrapperCheck.CheckCall(ACall: TSyntaxNode);
var
  mClass: string;
  mRoutine: TSyntaxNode;
begin
  mRoutine := TSyntaxNodes.Enclosing(ACall, [TSyntaxKind.RoutineDecl]);
  if (mRoutine = nil) or (TRoutineBody.BodyOf(mRoutine) = nil) or not WrapperOf(ACall, mClass) or
    not LostStream(ACall, mRoutine) or IsOwned(ACall, mRoutine, mClass) then
  begin
    Exit;
  end;
  FReport.Add(TTextRange.Create(ACall[1].StartPos, ACall[1].EndPos),
    cTexts[TStreamWrapperText.Leak].Fmt([TRoutineBody.TextOf(FContext.Text, ACall[1]), mClass]),
    TRuleConfidence.Medium, FixFor(ACall, mClass, TargetOf(ACall, mRoutine)));
end;

/// <summary>Alle Aufrufe der Datei.</summary>
function TStreamWrapperCheck.Calls: TArray<TSyntaxNode>;
var
  mFound: TArray<TSyntaxNode>;
begin
  mFound := nil;
  FContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 1) then
      begin
        mFound := mFound + [ANode];
      end;
      Result := True;
    end);
  Result := mFound;
end;

procedure TStreamWrapperCheck.Run;
var
  mCall: TSyntaxNode;
begin
  for mCall in Calls do
  begin
    CheckCall(mCall);
  end;
end;

{ TStreamWrapperOwnsNothingRule }

function TStreamWrapperOwnsNothingRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cStreamWrapperOwnsNothingRuleId, TRuleSeverity.Warning,
    cTexts[TStreamWrapperText.Title].Text);
end;

procedure TStreamWrapperOwnsNothingRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TStreamWrapperCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, '.Create') then
  begin
    Exit;
  end;
  mCheck := TStreamWrapperCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterOwnershipStreamWrapperRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TStreamWrapperOwnsNothingRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Ownership.StreamWrappers', cTexts);

end.
