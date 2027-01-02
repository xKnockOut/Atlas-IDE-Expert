/// <summary>Regel exception-in-destructor: raise im Destruktor, das kein except im Destruktor abfängt.</summary>
/// <remarks>
/// Regel exception-in-destructor aus Rules.Internals.Builtin.Exceptions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Exceptions.ExceptionInDestructor;

interface

uses
  Rules.Contract;

type
  TExceptionInDestructorRule = class(TInterfacedObject, IRule)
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
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Exceptions.Shared;

type
  /// <summary>Ein Lauf von exception-in-destructor über eine Unit.</summary>
  TDestructorRaiseScan = class
  private
    /// <summary>Datei, Baum und Optionen der geprüften Unit.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Befunde auf.</summary>
    FReport: IRuleReport;
    /// <summary>Name des geprüften Destruktors ohne Klasse.</summary>
    FRoutineName: string;
    /// <summary>Offset des ersten inherited im geprüften Destruktor; MaxInt ohne.</summary>
    FInheritedOffset: Integer;
    /// <summary>Quelltext von ANode ohne Leerraum am Rand.</summary>
    function RoutineText(ANode: TSyntaxNode): string;
    /// <summary>Beginnt ARoutine mit destructor, auch als class destructor?</summary>
    function IsDestructor(ARoutine: TSyntaxNode): Boolean;
    /// <summary>Merkt sich in FInheritedOffset das erste inherited unter ARoot, ohne eingebettete Routinen und anonyme
    /// Methoden.</summary>
    procedure FindInherited(ARoot: TSyntaxNode);
    /// <summary>Meldet das raise ANode; vor dem ersten inherited mit dem Hinweis, dass dieses entfällt.</summary>
    procedure ReportRaise(ANode: TSyntaxNode);
    /// <summary>Meldet jedes raise unter ARoot, dessen Ausnahme den Destruktor verlässt.</summary>
    procedure Visit(ARoot: TSyntaxNode);
    /// <summary>Prüft jeden Destruktor unter ARoot, auch in eingebetteten Routinen und Klassen.</summary>
    procedure Search(ARoot: TSyntaxNode);
  public
    /// <summary>Übernimmt, was die Prüfschritte gemeinsam brauchen.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Prüft die Unit und meldet die Befunde.</summary>
    procedure Run;
  end;

{ TDestructorRaiseScan }

constructor TDestructorRaiseScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

function TDestructorRaiseScan.RoutineText(ANode: TSyntaxNode): string;
begin
  Result := Trim(Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset));
end;

function TDestructorRaiseScan.IsDestructor(ARoutine: TSyntaxNode): Boolean;
var
  mHead: string;
begin
  mHead := RoutineText(ARoutine);
  if StartsText('class', mHead) then
  begin
    mHead := TrimLeft(Copy(mHead, Length('class') + 1, MaxInt));
  end;
  Result := StartsText('destructor', mHead) and ((Length(mHead) = Length('destructor')) or
    CharInSet(mHead[Length('destructor') + 1], [' ', #9, #10, #13]));
end;

procedure TDestructorRaiseScan.FindInherited(ARoot: TSyntaxNode);
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind in [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl] then
      begin
        Continue;
      end;
      if (mNode.Kind = TSyntaxKind.InheritedExpr) and (mNode.StartOffset < FInheritedOffset) then
      begin
        FInheritedOffset := mNode.StartOffset;
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TDestructorRaiseScan.ReportRaise(ANode: TSyntaxNode);
var
  mMessage: string;
begin
  // Ohne inherited im Destruktor wird auch keins übersprungen.
  if (FInheritedOffset <> MaxInt) and (ANode.StartOffset < FInheritedOffset) then
  begin
    mMessage := cTexts[TExceptionsText.InheritedSkipped].Fmt([FRoutineName]);
  end
  else
  begin
    mMessage := cTexts[TExceptionsText.LeavesDestructor].Fmt([FRoutineName]);
  end;
  FReport.Add(TTextRange.Create(ANode.StartPos, TTextPosition.Create(ANode.StartPos.Line,
    ANode.StartPos.Character + Length('raise'))), mMessage, TRuleConfidence.High);
end;

procedure TDestructorRaiseScan.Visit(ARoot: TSyntaxNode);
var
  mIndex: Integer;
  mNode, mChild: TSyntaxNode;
  mActive, mCaught: Boolean;
  mPending: TStack<TSyntaxNode>;
  mPendingActive: TStack<Boolean>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  mPendingActive := TStack<Boolean>.Create;
  try
    mPending.Push(ARoot);
    mPendingActive.Push(True);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mActive := mPendingActive.Pop;
      if (mNode.Kind = TSyntaxKind.RaiseStatement) and mActive then
      begin
        ReportRaise(mNode);
      end;
      if mNode.Kind in [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl, TSyntaxKind.RaiseStatement] then
      begin
        Continue;
      end;
      // Im try-Teil fängt ein eigenes except die Ausnahme ab; except- und finally-Teil nicht.
      mCaught := (mNode.Kind = TSyntaxKind.TryStatement) and (mNode.FindChild(TSyntaxKind.ExceptBlock) <> nil);
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mChild := mNode[mIndex];
        mPending.Push(mChild);
        mPendingActive.Push(mActive and (not mCaught or
          (mChild.Kind in [TSyntaxKind.ExceptBlock, TSyntaxKind.FinallyBlock])));
      end;
    end;
  finally
    mPendingActive.Free;
    mPending.Free;
  end;
end;

procedure TDestructorRaiseScan.Search(ARoot: TSyntaxNode);
var
  mIndex: Integer;
  mNode, mBody: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.RoutineDecl) and IsDestructor(mNode) then
      begin
        FRoutineName := mNode.Name;
        if LastDelimiter('.', FRoutineName) > 0 then
        begin
          FRoutineName := Copy(FRoutineName, LastDelimiter('.', FRoutineName) + 1, MaxInt);
        end;
        mBody := mNode.FindChild(TSyntaxKind.Block);
        if mBody <> nil then
        begin
          FInheritedOffset := MaxInt;
          FindInherited(mBody);
          Visit(mBody);
        end;
      end;
      // Auch eingebettete Routinen und Klassen in Routinen.
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TDestructorRaiseScan.Run;
begin
  Search(FContext.Tree.Root);
end;

{ TExceptionInDestructorRule }
function TExceptionInDestructorRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('exception-in-destructor', TRuleSeverity.Warning,
    cTexts[TExceptionsText.DestructorTitle].Text);
end;

procedure TExceptionInDestructorRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TDestructorRaiseScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mScan := TDestructorRaiseScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
