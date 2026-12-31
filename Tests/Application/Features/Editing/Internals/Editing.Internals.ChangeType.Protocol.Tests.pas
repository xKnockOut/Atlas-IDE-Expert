unit Editing.Internals.ChangeType.Protocol.Tests;

// Tests für „Typ ändern“ über das Protokoll (#2153): Angebot der Code-Aktion, Kandidaten der Vorbereitung mit
// Nummern und weiteren Köpfen derselben Routine (aus „Signatur ändern“), WorkspaceEdit mit und ohne abgewählte
// Kandidaten, ungültige Anfrage. Der Datenfluss ist nachgebaut: FBestand ↔ AMenge.

interface

uses
  Editing.Contract.ChangeType,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Editing.Internals.ChangeType.Protocol;

type
  [TestFixture]
  TChangeTypeProtocolTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function Context: TChangeTypeProtocolContext;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OffersOnDeclaration;
    [Test]
    procedure PrepareNumbersCandidates;
    [Test]
    procedure ExecuteKeepsUnchosen;
    [Test]
    procedure ExecuteChangesAllHeaders;
    [Test]
    procedure RefusesBadRequest;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Tests.SourceText,
  Editing.Internals.ChangeType;

const
  cFile = 'Lager.pas';
  cUri = 'file:///Lager.pas';
  cLager =
    'unit Lager;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TLager = class'#10 +
    '  private'#10 +
    '    FBestand: Integer;'#10 +
    '  public'#10 +
    '    procedure Buchen(AMenge: Integer); virtual;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TLager.Buchen(AMenge: Integer);'#10 +
    'begin'#10 +
    '  FBestand := AMenge;'#10 +
    'end;'#10 +
    'end.'#10;

function SamePlace(const A, B: TTextPosition): Boolean;
begin
  Result := (A.Line = B.Line) and (A.Character = B.Character);
end;

/// <summary>Kante zur Deklaration AMarker in cLager.</summary>
function LinkTo(const AMarker: string): TChangeTypeLink;
begin
  Result := Default(TChangeTypeLink);
  Result.Kind := TChangeTypeLinkKind.Symbol;
  Result.Name := AMarker;
  Result.FileName := cFile;
  Result.Position := TTestSource.PositionOf(cLager, AMarker);
  Result.Place := TChangeTypePlace.Create(cFile, TTestSource.PositionOf(cLager, 'FBestand := '), 'FBestand := AMenge;');
end;

{ TChangeTypeProtocolTests }

procedure TChangeTypeProtocolTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cLager, cFile, nil));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TChangeTypeProtocolTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

function TChangeTypeProtocolTests.Context: TChangeTypeProtocolContext;
begin
  Result := Default(TChangeTypeProtocolContext);
  Result.Index := FIndex;
  Result.Files := TArray<string>.Create(cFile);
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cLager;
      Result := SameText(AFileName, cFile);
    end;
  Result.Flow :=
    function(const AFileName: string; const APosition: TTextPosition): TArray<TChangeTypeLink>
    begin
      Result := nil;
      if SamePlace(APosition, TTestSource.PositionOf(cLager, 'FBestand')) then
      begin
        Result := TArray<TChangeTypeLink>.Create(LinkTo('AMenge'));
      end
      else if SamePlace(APosition, TTestSource.PositionOf(cLager, 'AMenge')) then
      begin
        Result := TArray<TChangeTypeLink>.Create(LinkTo('FBestand'));
      end;
    end;
end;

procedure TChangeTypeProtocolTests.OffersOnDeclaration;
var
  mTree: TSyntaxTree;
  mActions: TArray<TJSONObject>;
begin
  mTree := TSyntaxTreeCache.Parse(cLager);
  try
    mActions := TChangeTypeProtocol.Actions(mTree, cLager, cUri, TTestSource.PositionOf(cLager, 'FBestand'));
    try
      Assert.AreEqual(1, Integer(Length(mActions)));
      Assert.IsTrue(ContainsStr(mActions[0].GetValue<string>('title'), '(FBestand: Integer)'));
      Assert.AreEqual(TChangeTypeProtocol.cClientCommand, mActions[0].GetValue<TJSONObject>('command').GetValue<string>('command'));
    finally
      mActions[0].Free;
    end;
    Assert.AreEqual(0, Integer(Length(TChangeTypeProtocol.Actions(mTree, cLager, cUri,
      TTestSource.PositionOf(cLager, 'begin')))));
  finally
    mTree.Free;
  end;
end;

procedure TChangeTypeProtocolTests.PrepareNumbersCandidates;
var
  mAnswer: TJSONObject;
  mCandidates: TJSONArray;
begin
  mAnswer := TChangeTypeProtocol.Prepare(FResolver, cFile, TTestSource.PositionOf(cLager, 'FBestand'), Context);
  try
    Assert.AreEqual('FBestand', mAnswer.GetValue<string>('name'));
    Assert.AreEqual('field', mAnswer.GetValue<string>('kind'));
    Assert.AreEqual('Integer', mAnswer.GetValue<string>('oldType'));
    mCandidates := mAnswer.GetValue<TJSONArray>('candidates');
    Assert.AreEqual(3, Integer(mCandidates.Count), mAnswer.ToJSON);
    Assert.AreEqual(0, mCandidates.Items[0].GetValue<Integer>('id'));
    Assert.AreEqual('AMenge', mCandidates.Items[1].GetValue<string>('name'));
    Assert.AreEqual('parameter', mCandidates.Items[1].GetValue<string>('kind'));
    Assert.IsTrue(mCandidates.Items[1].GetValue<Boolean>('enabled'));
    Assert.AreEqual(Integer(TTestSource.LineOf(cLager, 'FBestand := ')),
      mCandidates.Items[1].GetValue<TJSONObject>('via').GetValue<Integer>('line'));
    Assert.IsFalse(mCandidates.Items[2].GetValue<Boolean>('enabled'));
    Assert.IsTrue(ContainsStr(mCandidates.Items[2].GetValue<string>('reason'), 'virtual'),
      mCandidates.Items[2].ToJSON);
  finally
    mAnswer.Free;
  end;
end;

procedure TChangeTypeProtocolTests.ExecuteKeepsUnchosen;
var
  mOptions: TJSONValue;
  mAnswer: TJSONObject;
  mEdit: string;
begin
  mOptions := TJSONObject.ParseJSONValue('{"newType": "Int64", "members": [0]}');
  try
    mAnswer := TChangeTypeProtocol.Execute(FResolver, cFile, TTestSource.PositionOf(cLager, 'FBestand'), mOptions,
      Context);
    try
      Assert.AreEqual(1, mAnswer.GetValue<Integer>('declarations'), mAnswer.ToJSON);
      Assert.AreEqual(1, mAnswer.GetValue<Integer>('files'));
      mEdit := mAnswer.GetValue<TJSONObject>('edit').ToJSON;
      Assert.IsTrue(ContainsStr(mEdit, 'changeType'), mEdit);
    finally
      mAnswer.Free;
    end;
  finally
    mOptions.Free;
  end;
end;

procedure TChangeTypeProtocolTests.ExecuteChangesAllHeaders;
var
  mOptions: TJSONValue;
  mAnswer: TJSONObject;
  mEdit: string;
begin
  mOptions := TJSONObject.ParseJSONValue('{"newType": "Int64"}');
  try
    mAnswer := TChangeTypeProtocol.Execute(FResolver, cFile, TTestSource.PositionOf(cLager, 'AMenge', 2), mOptions,
      Context);
    try
      Assert.AreEqual(3, mAnswer.GetValue<Integer>('declarations'));
      Assert.AreEqual(1, mAnswer.GetValue<Integer>('files'));
      mEdit := mAnswer.GetValue<string>('preview');
      Assert.IsTrue(ContainsStr(mEdit, 'AMenge: Integer'), mEdit);
      Assert.IsTrue(ContainsStr(mEdit, 'Int64'), mEdit);
    finally
      mAnswer.Free;
    end;
  finally
    mOptions.Free;
  end;
end;

procedure TChangeTypeProtocolTests.RefusesBadRequest;
var
  mOptions: TJSONValue;
begin
  mOptions := TJSONObject.ParseJSONValue('{"members": [0]}');
  try
    Assert.WillRaise(
      procedure
      begin
        TChangeTypeProtocol.Execute(FResolver, cFile, TTestSource.PositionOf(cLager, 'FBestand'), mOptions,
          Context).Free;
      end, EJsonRpcError);
    Assert.WillRaise(
      procedure
      begin
        TChangeTypeProtocol.Prepare(FResolver, cFile, TTestSource.PositionOf(cLager, 'begin'), Context).Free;
      end, EJsonRpcError);
  finally
    mOptions.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TChangeTypeProtocolTests);

end.
