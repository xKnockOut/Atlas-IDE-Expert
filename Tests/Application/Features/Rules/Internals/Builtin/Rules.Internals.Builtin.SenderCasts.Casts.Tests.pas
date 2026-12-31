unit Rules.Internals.Builtin.SenderCasts.Casts.Tests;

// Tests der Umwandlungen von Sender (#3401): der Sender-Parameter, as und harte Umwandlung mit bekanntem Klassentyp,
// kein Treffer bei unbekannten Typen und Aufrufen, jede Art von Prüfung davor oder darum, verschachtelte Routinen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSenderCastsTests = class
  public
    [Test]
    procedure SenderParamIsTheFirstTObjectParameter;
    [Test]
    procedure AsCastAndHardCastAreFound;
    [Test]
    procedure UnknownTypesAndCallsAreNoCasts;
    [Test]
    procedure ChecksBeforeOrAroundSilenceTheCast;
    [Test]
    procedure CastInsideTheOnlyConditionIsNotChecked;
    [Test]
    procedure CheckAfterTheCastDoesNotCount;
    [Test]
    procedure NestedRoutinesAndAnonymousMethodsAreSkipped;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.Ancestry,
  Rules.Internals.Builtin.SenderCasts.Casts;

/// <summary>Unit mit dem Handler Klick, dessen Kopf AHead und Rumpf ABody (Anweisungen) sind.</summary>
function UnitOf(const AHead, ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'uses'#10'  Vcl.Forms, Vcl.StdCtrls;'#10'type'#10'  TfrmU = class(TForm)'#10 +
    '    procedure Klick' + AHead + ';'#10'  end;'#10'implementation'#10'procedure TfrmU.Klick' + AHead + ';'#10 +
    'begin'#10 + ABody + 'end;'#10'end.';
end;

/// <summary>Routine TfrmU.Klick des Baums.</summary>
function HandlerOf(ATree: TSyntaxTree): TSyntaxNode;
var
  mFound: TSyntaxNode;
begin
  mFound := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := True;
      if (ANode.Kind = TSyntaxKind.RoutineDecl) and SameText(ANode.Name, 'TfrmU.Klick') and
        (ANode.FindChild(TSyntaxKind.Block) <> nil) then
      begin
        mFound := ANode;
      end;
    end);
  Result := mFound;
end;

/// <summary>Namen und Typen der ungeprüften Umwandlungen von Sender in Klick: "as:TButton | hard:TMemo".</summary>
function Unguarded(const AHead, ABody: string): string;
const
  cKinds: array[Boolean] of string = ('as:', 'hard:');
var
  mSource: string;
  mTree: TSyntaxTree;
  mAncestry: TAncestry;
  mCasts: TSenderCasts;
  mCast: TSenderCast;
  mParam: string;
begin
  Result := '';
  mSource := UnitOf(AHead, ABody);
  mTree := TSyntaxTreeCache.Parse(mSource, nil);
  mAncestry := TAncestry.Create(nil, TIndexExtractor.Extract(mTree, ''));
  mCasts := TSenderCasts.Create(mSource, mAncestry);
  try
    mParam := TSenderCasts.SenderParam(HandlerOf(mTree));
    for mCast in mCasts.Unguarded(HandlerOf(mTree), mParam) do
    begin
      Result := Result + IfThen(Result = '', '', ' | ') + cKinds[mCast.Hard] + mCast.TypeName;
    end;
  finally
    mCasts.Free;
    mAncestry.Free;
    mTree.Free;
  end;
end;

function ParamOf(const AHead: string): string;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(UnitOf(AHead, ''), nil);
  try
    Result := TSenderCasts.SenderParam(HandlerOf(mTree));
  finally
    mTree.Free;
  end;
end;

{ TSenderCastsTests }

procedure TSenderCastsTests.SenderParamIsTheFirstTObjectParameter;
begin
  Assert.AreEqual('Sender', ParamOf('(Sender: TObject)'));
  Assert.AreEqual('ASender', ParamOf('(ASender: TObject)'));
  Assert.AreEqual('Sender', ParamOf('(Sender: TObject; var Key: Word)'));
  Assert.AreEqual('', ParamOf('(Sender: TButton)'));
  Assert.AreEqual('', ParamOf('(Key: Word; Sender: TObject)'));
  Assert.AreEqual('', ParamOf(''));
end;

procedure TSenderCastsTests.AsCastAndHardCastAreFound;
begin
  Assert.AreEqual('as:TButton | hard:TMemo', Unguarded('(Sender: TObject)',
    '  (Sender as TButton).Enabled := False;'#10'  TMemo(Sender).Clear;'#10));
  Assert.AreEqual('hard:Vcl.StdCtrls.TButton', Unguarded('(Sender: TObject)',
    '  Vcl.StdCtrls.TButton(Sender).Enabled := False;'#10));
  Assert.AreEqual('as:TButton', Unguarded('(ASender: TObject)', '  (ASender as TButton).Enabled := False;'#10));
end;

procedure TSenderCastsTests.UnknownTypesAndCallsAreNoCasts;
begin
  Assert.AreEqual('', Unguarded('(Sender: TObject)', '  (Sender as TMeinDing).Tag := 1;'#10 +
    '  (Sender as IUnknown)._AddRef;'#10'  Beschriften(Sender);'#10'  Integer(Sender);'#10));
end;

procedure TSenderCastsTests.ChecksBeforeOrAroundSilenceTheCast;
begin
  Assert.AreEqual('', Unguarded('(Sender: TObject)', '  if Sender is TButton then'#10 +
    '    TButton(Sender).Enabled := False;'#10));
  Assert.AreEqual('', Unguarded('(Sender: TObject)', '  if Sender = btnOK then'#10 +
    '    (Sender as TButton).Enabled := False;'#10));
  Assert.AreEqual('', Unguarded('(Sender: TObject)', '  if not (Sender is TButton) then'#10'    Exit;'#10 +
    '  (Sender as TButton).Enabled := False;'#10));
  Assert.AreEqual('', Unguarded('(Sender: TObject)', '  Assert(Sender is TButton);'#10 +
    '  (Sender as TButton).Enabled := False;'#10));
  Assert.AreEqual('', Unguarded('(Sender: TObject)', '  if (Sender is TButton) and (Sender as TButton).Enabled ' +
    'then'#10'    Exit;'#10));
end;

procedure TSenderCastsTests.CastInsideTheOnlyConditionIsNotChecked;
begin
  Assert.AreEqual('as:TButton', Unguarded('(Sender: TObject)', '  if (Sender as TButton).Enabled then'#10 +
    '    Exit;'#10));
end;

procedure TSenderCastsTests.CheckAfterTheCastDoesNotCount;
begin
  Assert.AreEqual('as:TButton', Unguarded('(Sender: TObject)', '  (Sender as TButton).Enabled := False;'#10 +
    '  if Sender is TButton then'#10'    Exit;'#10));
end;

procedure TSenderCastsTests.NestedRoutinesAndAnonymousMethodsAreSkipped;
begin
  // Die anonyme Methode hat ihren eigenen Sender.
  Assert.AreEqual('', Unguarded('(Sender: TObject)', '  Aufruf(procedure(Sender: TObject)'#10'    begin'#10 +
    '      (Sender as TButton).Enabled := False;'#10'    end);'#10));
end;

initialization
  TDUnitX.RegisterTestFixture(TSenderCastsTests);

end.
