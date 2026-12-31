unit Editing.Internals.ExtractClass.Protocol.Tests;

// Tests für „Klasse herauslösen“ über das Protokoll (#2151): Angebot der
// Code-Aktion auf Kopf und Mitglied, Antwort auf prepare mit Vorauswahl,
// WorkspaceEdit in derselben Unit und in einer neuen Unit (über „Klasse
// verschieben“, mit Projekteintrag), Freigabe nach refactoring.freeFieldsStyle,
// Aufrufer in einer anderen Unit umschreiben (rewriteCallers), ungültige Anfrage.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TExtractClassProtocolTests = class
  private
    FIndex: ISymbolIndex;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OffersOnHeaderAndMember;
    [Test]
    procedure PrepareChecksFromMember;
    [Test]
    procedure SameUnitWithFreeAndNil;
    [Test]
    procedure NewUnitJoinsProject;
    [Test]
    procedure RewritesCallersInOtherUnit;
    [Test]
    procedure RefusesBadRequest;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Projects.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver,
  Editing.Internals.ExtractClass.Protocol,
  Atlas.Common.JsonRpc.TestSupport,
  Lsp.Edits.TestSupport;

const
  cKundenFile = 'C:\P\Kunden.pas';
  cNewFile = 'C:\P\KundenAdresse.pas';
  cProgramFile = 'C:\P\Projekt.dpr';
  cProjectFile = 'C:\P\Projekt.dproj';
  cKasseFile = 'C:\P\Kasse.pas';

  cUnitKunden =
    'unit Kunden;'#10 +                                       // 0
    'interface'#10 +                                          // 1
    'uses'#10 +                                               // 2
    '  SysUtils, Classes;'#10 +                               // 3
    'type'#10 +                                               // 4
    '  TKunde = class'#10 +                                   // 5
    '  private'#10 +                                          // 6
    '    FName: string;'#10 +                                 // 7
    '    FZeilen: TStringList;'#10 +                          // 8
    '  public'#10 +                                           // 9
    '    procedure Merke(const AText: string);'#10 +          // 10
    '    function Name: string;'#10 +                         // 11
    '  end;'#10 +                                             // 12
    'implementation'#10 +                                     // 13
    #10 +
    'procedure TKunde.Merke(const AText: string);'#10 +
    'begin'#10 +
    '  FZeilen.Add(AText);'#10 +
    'end;'#10 +
    #10 +
    'function TKunde.Name: string;'#10 +
    'begin'#10 +
    '  Result := FName;'#10 +
    'end;'#10 +
    #10 +
    'end.'#10;
  cUnitKasse =
    'unit Kasse;'#10 +
    'interface'#10 +
    'uses'#10 +
    '  Kunden;'#10 +
    'procedure Buche(AKunde: TKunde);'#10 +
    'implementation'#10 +
    'procedure Buche(AKunde: TKunde);'#10 +
    'begin'#10 +
    '  AKunde.Merke(AKunde.Name);'#10 +
    'end;'#10 +
    'end.'#10;
  cTextProgram =
    'program Projekt;'#10'uses'#10'  Kunden in ''Kunden.pas'';'#10'begin'#10'end.'#10;
  cTextProject =
    '<Project>'#10'  <ItemGroup>'#10'    <DelphiCompile Include="Projekt.dpr"/>'#10 +
    '    <DCCReference Include="Kunden.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10;

function TextOf(const AFileName: string): string;
begin
  Result := '';
  if SameText(AFileName, cKundenFile) then
  begin
    Result := cUnitKunden;
  end
  else if SameText(AFileName, cKasseFile) then
  begin
    Result := cUnitKasse;
  end
  else if SameText(AFileName, cProgramFile) then
  begin
    Result := cTextProgram;
  end
  else if SameText(AFileName, cProjectFile) then
  begin
    Result := cTextProject;
  end;
end;

function Context(const AIndex: ISymbolIndex; const AFreeStyle: string): TExtractClassContext;
var
  mUnit: TProjectUnit;
begin
  Result := Default(TExtractClassContext);
  Result.Index := AIndex;
  Result.HasProject := True;
  Result.Project.FileName := cProjectFile;
  Result.Project.MainSource := cProgramFile;
  mUnit.Name := 'Kunden';
  mUnit.FileName := cKundenFile;
  Result.Project.Units := [mUnit];
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := TextOf(AFileName);
      Result := AText <> '';
    end;
  Result.Exists :=
    function(const AFileName: string): Boolean
    begin
      Result := TextOf(AFileName) <> '';
    end;
  Result.FreeStyle := AFreeStyle;
end;

function Request(const AName, AField, AUnit: string; const AMembers: array of Integer): TJSONObject;
var
  mMembers: TJSONArray;
  mId: Integer;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AName);
  Result.AddPair('field', AField);
  Result.AddPair('unit', AUnit);
  mMembers := TJSONArray.Create;
  for mId in AMembers do
  begin
    mMembers.AddElement(TJSONNumber.Create(mId));
  end;
  Result.AddPair('members', mMembers);
end;

function After(AAnswer: TJSONObject; const AFileName: string): string;
begin
  Result := ApplyWorkspaceEdit(AAnswer, AFileName, TextOf(AFileName));
end;

function Run(const AIndex: ISymbolIndex; ARequest: TJSONObject; const AContext: TExtractClassContext): TJSONObject;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mContext: TExtractClassContext;
begin
  mTree := TSyntaxTreeCache.Parse(cUnitKunden);
  mResolver := TNameResolver.Create(AIndex, nil);
  try
    mContext := AContext;
    mContext.Resolver := mResolver;
    Result := TExtractClassProtocol.Execute(mTree, cKundenFile, cUnitKunden, TTextPosition.Create(8, 4), ARequest,
      mContext);
  finally
    mResolver.Free;
    mTree.Free;
    ARequest.Free;
  end;
end;

{ TExtractClassProtocolTests }

procedure TExtractClassProtocolTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitKunden, cKundenFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitKasse, cKasseFile, nil));
end;

procedure TExtractClassProtocolTests.TearDown;
begin
  FIndex := nil;
end;

procedure TExtractClassProtocolTests.OffersOnHeaderAndMember;
var
  mTree: TSyntaxTree;
  mActions: TArray<TJSONObject>;
  mLine: Integer;
begin
  mTree := TSyntaxTreeCache.Parse(cUnitKunden);
  try
    for mLine in [5, 8] do
    begin
      mActions := TExtractClassProtocol.Actions(mTree, cUnitKunden, 'file:///C:/P/Kunden.pas',
        TTextPosition.Create(mLine, 4));
      try
        Assert.AreEqual(1, Integer(Length(mActions)));
        Assert.AreEqual('Klasse aus TKunde herauslösen …', mActions[0].GetValue('title').Value);
        Assert.AreEqual(TExtractClassProtocol.cClientCommand,
          (mActions[0].GetValue('command') as TJSONObject).GetValue('command').Value);
      finally
        TJsonRpcTestSupport.FreeAll(mActions);
      end;
    end;
    Assert.AreEqual(0, Integer(Length(TExtractClassProtocol.Actions(mTree, cUnitKunden, 'u',
      TTextPosition.Create(16, 2)))), 'nicht im Rumpf');
  finally
    mTree.Free;
  end;
end;

procedure TExtractClassProtocolTests.PrepareChecksFromMember;
var
  mTree: TSyntaxTree;
  mAnswer, mItem: TJSONObject;
  mCandidates: TJSONArray;
begin
  mTree := TSyntaxTreeCache.Parse(cUnitKunden);
  mAnswer := nil;
  try
    mAnswer := TExtractClassProtocol.Prepare(mTree, cUnitKunden, TTextPosition.Create(8, 4), Context(FIndex, 'free'));
    Assert.AreEqual('TKundeZeilen', mAnswer.GetValue('name').Value);
    Assert.AreEqual('FKundeZeilen', mAnswer.GetValue('field').Value);
    Assert.AreEqual('Kunden', mAnswer.GetValue('ownUnit').Value);
    Assert.AreEqual('', mAnswer.GetValue('unit').Value);
    mCandidates := mAnswer.GetValue('candidates') as TJSONArray;
    Assert.AreEqual(4, Integer(mCandidates.Count));
    // FZeilen (1) und Merke (2) vorausgewählt, FName (0) und Name (3) nicht.
    mItem := mCandidates.Items[2] as TJSONObject;
    Assert.AreEqual('Merke', mItem.GetValue('name').Value);
    Assert.IsTrue((mItem.GetValue('checked') as TJSONBool).AsBoolean);
    Assert.IsTrue(((mCandidates.Items[1] as TJSONObject).GetValue('checked') as TJSONBool).AsBoolean);
    Assert.IsFalse(((mCandidates.Items[3] as TJSONObject).GetValue('checked') as TJSONBool).AsBoolean);
    Assert.AreEqual('method', mItem.GetValue('kind').Value);
  finally
    mAnswer.Free;
    mTree.Free;
  end;
end;

procedure TExtractClassProtocolTests.SameUnitWithFreeAndNil;
var
  mAnswer: TJSONObject;
  mText: string;
begin
  mAnswer := Run(FIndex, Request('TKundenZeilen', 'FAblage', '', [1, 2]), Context(FIndex, 'freeAndNil'));
  try
    mText := After(mAnswer, cKundenFile);
    Assert.IsTrue(ContainsStr(mText, '  TKundenZeilen = class'#10'  private'#10'    FZeilen: TStringList;'#10 +
      '  public'#10'    procedure Merke(const AText: string);'#10'  end;'), mText);
    Assert.IsTrue(ContainsStr(mText, '  FAblage.Merke(AText);'), mText);
    Assert.IsTrue(ContainsStr(mText, '  FreeAndNil(FAblage);'#10'  inherited;'), mText);
    Assert.IsTrue(SameText(cKundenFile, TDocumentUris.ToPath(mAnswer.GetValue('file').Value)));
    Assert.AreEqual(5, (mAnswer.GetValue('line') as TJSONNumber).AsInt);
    Assert.AreEqual(1, (mAnswer.GetValue('moved') as TJSONNumber).AsInt);
    Assert.AreEqual(1, (mAnswer.GetValue('forwarded') as TJSONNumber).AsInt);
    Assert.IsTrue(ContainsStr(((mAnswer.GetValue('edit') as TJSONObject).GetValue('changeAnnotations') as
      TJSONObject).ToJSON, 'needsConfirmation'));
  finally
    mAnswer.Free;
  end;
end;

procedure TExtractClassProtocolTests.NewUnitJoinsProject;
var
  mAnswer: TJSONObject;
  mCreated, mText: string;
begin
  mAnswer := Run(FIndex, Request('TKundenAdresse', 'FAdresse', 'KundenAdresse', [1, 2]), Context(FIndex, 'free'));
  try
    Assert.IsTrue(SameText(cNewFile, TDocumentUris.ToPath(mAnswer.GetValue('file').Value)));
    mCreated := After(mAnswer, cNewFile);
    Assert.IsTrue(ContainsStr(mCreated, 'unit KundenAdresse;'), mCreated);
    Assert.IsTrue(ContainsStr(mCreated, 'TKundenAdresse = class'), mCreated);
    Assert.IsTrue(ContainsStr(mCreated, 'procedure TKundenAdresse.Merke(const AText: string);'), mCreated);
    // Aus einer anderen Unit erreicht die alte Klasse nur Öffentliches.
    Assert.IsTrue(ContainsStr(mCreated, '  public'#10'    procedure Merke'), mCreated);
    mText := After(mAnswer, cKundenFile);
    Assert.IsFalse(ContainsStr(mText, 'TKundenAdresse = class'), mText);
    Assert.IsTrue(ContainsStr(mText, 'KundenAdresse'), mText);
    Assert.IsTrue(ContainsStr(mText, 'FAdresse: TKundenAdresse;'), mText);
    Assert.IsTrue(ContainsStr(After(mAnswer, cProgramFile), 'KundenAdresse in ''KundenAdresse.pas'''));
    Assert.IsTrue(ContainsStr(After(mAnswer, cProjectFile), '<DCCReference Include="KundenAdresse.pas"/>'));
  finally
    mAnswer.Free;
  end;
end;

procedure TExtractClassProtocolTests.RewritesCallersInOtherUnit;
var
  mRequest: TJSONObject;
  mContext: TExtractClassContext;
  mAnswer: TJSONObject;
  mText: string;
begin
  mRequest := Request('TKundenZeilen', 'FAblage', '', [1, 2]);
  mRequest.AddPair('rewriteCallers', TJSONBool.Create(True));
  mContext := Context(FIndex, 'free');
  mContext.Files := TArray<string>.Create(cKundenFile, cKasseFile);
  mAnswer := Run(FIndex, mRequest, mContext);
  try
    Assert.AreEqual(0, (mAnswer.GetValue('forwarded') as TJSONNumber).AsInt, mAnswer.ToJSON);
    Assert.AreEqual('Ablage', mAnswer.GetValue('accessor').Value);
    mText := After(mAnswer, cKasseFile);
    // Nur das herausgelöste Merke geht über die Property; Name bleibt in TKunde.
    Assert.IsTrue(ContainsStr(mText, '  AKunde.Ablage.Merke(AKunde.Name);'), mText);
    mText := After(mAnswer, cKundenFile);
    Assert.IsTrue(ContainsStr(mText, '    property Ablage: TKundenZeilen read FAblage;'), mText);
    Assert.IsFalse(ContainsStr(mText, 'procedure TKunde.Merke'), mText);
  finally
    mAnswer.Free;
  end;
end;

procedure TExtractClassProtocolTests.RefusesBadRequest;
begin
  Assert.WillRaiseWithMessage(
    procedure
    begin
      Run(FIndex, Request('TKunde', 'FAdresse', '', [1]), Context(FIndex, 'free')).Free;
    end, EJsonRpcError, 'Klasse herauslösen: Die neue Klasse darf nicht wie die Klasse heißen.');
  Assert.WillRaiseWithMessage(
    procedure
    begin
      Run(FIndex, Request('TAblage', 'FAblage', '1x', [1]), Context(FIndex, 'free')).Free;
    end, EJsonRpcError, 'Klasse herauslösen: "1x" ist kein gültiger Unit-Name.');
end;

initialization
  TDUnitX.RegisterTestFixture(TExtractClassProtocolTests);

end.
