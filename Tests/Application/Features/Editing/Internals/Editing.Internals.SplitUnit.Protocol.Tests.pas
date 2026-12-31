unit Editing.Internals.SplitUnit.Protocol.Tests;

// Tests für „Unit aufteilen“ über das Protokoll (#2154, Stufe 2): Gruppen aus den Argumenten, Angebot der
// Code-Aktion auf der Zeile unit, WorkspaceEdit mit neuer Unit, umgeschriebener Ausgangsunit, nutzender Unit, .dpr
// und .dproj; Abbruch bei vorhandener Datei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSplitUnitProtocolTests = class
  public
    [Test]
    procedure ReadsGroupsFromOptions;
    [Test]
    procedure OffersActionOnLongUnitsOnly;
    [Test]
    procedure AnalyzeEvaluatesGivenGroups;
    [Test]
    procedure SplitsOverTheProject;
    [Test]
    procedure RefusesExistingUnit;
    [Test]
    procedure FollowsCompanionFiles;
    [Test]
    procedure TestUnitNamesTheNewUnits;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Architecture.UnitSplit,
  Editing.Internals.SplitUnit.Protocol,
  Lsp.Edits.TestSupport;

const
  cLagerFile = 'C:\P\Lager.pas';
  cKasseFile = 'C:\P\Kasse.pas';
  cProgramFile = 'C:\P\Projekt.dpr';
  cProjectFile = 'C:\P\Projekt.dproj';
  cTestProgramFile = 'C:\P\Tests\Tests.dpr';
  cDocFile = 'C:\P\Doku.md';
  cTestUnitFile = 'C:\P\Lager.Tests.pas';
  cTextTestUnit =
    'unit Lager.Tests;'#10'interface'#10'implementation'#10'uses'#10'  Lager;'#10'end.'#10;
  cTextTestProgram =
    'program Tests;'#10'uses'#10'  Lager in ''..\Lager.pas'';'#10'begin'#10'end.'#10;
  cTextDoc = '| Lager | Lager nimmt Waren auf |'#10;

  cUnitLager =
    'unit Lager;'#10 +
    ''#10 +
    'interface'#10 +
    ''#10 +
    'type'#10 +
    '  TStock = class'#10 +
    '    procedure Book;'#10 +
    '  end;'#10 +
    ''#10 +
    '  TShelf = class'#10 +
    '    procedure Fill;'#10 +
    '  end;'#10 +
    ''#10 +
    'implementation'#10 +
    ''#10 +
    'procedure TStock.Book;'#10 +
    'begin'#10 +
    'end;'#10 +
    ''#10 +
    'procedure TShelf.Fill;'#10 +
    'begin'#10 +
    'end;'#10 +
    ''#10 +
    'end.'#10;
  cUnitKasse =
    'unit Kasse;'#10'interface'#10'uses'#10'  Lager;'#10'implementation'#10'procedure Run;'#10'begin'#10 +
    '  TShelf.Create.Fill;'#10'end;'#10'end.'#10;
  cTextProgram =
    'program Projekt;'#10'uses'#10'  Lager in ''Lager.pas'','#10'  Kasse in ''Kasse.pas'';'#10'begin'#10'end.'#10;
  cTextProject =
    '<Project>'#10'  <ItemGroup>'#10'    <DelphiCompile Include="Projekt.dpr"/>'#10 +
    '    <DCCReference Include="Lager.pas"/>'#10'    <DCCReference Include="Kasse.pas"/>'#10'  </ItemGroup>'#10 +
    '</Project>'#10;

function TextOf(const AFileName: string): string;
begin
  Result := '';
  if SameText(AFileName, cLagerFile) then
  begin
    Result := cUnitLager;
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
  end
  else if SameText(AFileName, cTestProgramFile) then
  begin
    Result := cTextTestProgram;
  end
  else if SameText(AFileName, cDocFile) then
  begin
    Result := cTextDoc;
  end
  else if SameText(AFileName, cTestUnitFile) then
  begin
    Result := cTextTestUnit;
  end;
end;

function Context: TSplitUnitContext;
begin
  Result := Default(TSplitUnitContext);
  Result.HasProject := True;
  Result.Project.FileName := cProjectFile;
  Result.Project.MainSource := cProgramFile;
  Result.Files := [cLagerFile, cKasseFile, cProgramFile];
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
end;

function Groups(const AShelfUnit: string): TArray<TUnitSplitPlanGroup>;
var
  mOptions: TJSONValue;
begin
  mOptions := TJSONObject.ParseJSONValue('{"groups": [{"unit": "Lager", "members": ["TStock"]}, {"unit": "' +
    AShelfUnit + '", "members": ["TShelf"]}]}');
  try
    Result := TSplitUnitProtocol.ReadGroups(mOptions);
  finally
    mOptions.Free;
  end;
end;

/// <summary>documentChanges der Antwort; prüft, dass sie vorhanden sind.</summary>
function ChangesOf(AAnswer: TJSONObject): TJSONArray;
var
  mEdit: TJSONObject;
begin
  Result := nil;
  Assert.IsTrue(AAnswer.TryGetValue<TJSONObject>('edit', mEdit), 'edit fehlt');
  Assert.IsTrue(mEdit.TryGetValue<TJSONArray>('documentChanges', Result), 'documentChanges fehlen');
end;

/// <summary>Hinweise der Antwort als JSON-Text.</summary>
function WarningsOf(AAnswer: TJSONObject): string;
var
  mWarnings: TJSONArray;
begin
  Assert.IsTrue(AAnswer.TryGetValue<TJSONArray>('warnings', mWarnings), 'warnings fehlen');
  Result := mWarnings.ToJSON;
end;

{ TSplitUnitProtocolTests }

procedure TSplitUnitProtocolTests.ReadsGroupsFromOptions;
var
  mGroups: TArray<TUnitSplitPlanGroup>;
begin
  mGroups := Groups('Lager.Shelf');
  Assert.AreEqual(2, Integer(Length(mGroups)));
  Assert.AreEqual('Lager.Shelf', mGroups[1].UnitName);
  Assert.AreEqual('TShelf', mGroups[1].Members[0]);
  Assert.AreEqual(0, Integer(Length(TSplitUnitProtocol.ReadGroups(nil))));
end;

procedure TSplitUnitProtocolTests.OffersActionOnLongUnitsOnly;
var
  mTree: TSyntaxTree;
  mActions: TArray<TJSONObject>;
begin
  mTree := TSyntaxTreeCache.Parse(cUnitLager);
  try
    // Nicht auf anderen Zeilen und nicht unter der Grenze.
    Assert.AreEqual(0, Integer(Length(TSplitUnitProtocol.Actions(mTree, 'u', TTextPosition.Create(5, 2), 10))));
    Assert.AreEqual(0, Integer(Length(TSplitUnitProtocol.Actions(mTree, 'u', TTextPosition.Create(0, 0), 1000))));
    // 24 Zeilen, davon 17 Codezeilen: Leerzeilen zählen wie bei metric-unit-length nicht (#4158).
    Assert.AreEqual(0, Integer(Length(TSplitUnitProtocol.Actions(mTree, 'u', TTextPosition.Create(0, 0), 17))));
    mActions := TSplitUnitProtocol.Actions(mTree, 'u', TTextPosition.Create(0, 0), 10);
    try
      Assert.AreEqual(1, Integer(Length(mActions)));
      Assert.AreEqual('Unit aufteilen (17 Codezeilen, Grenze 10) …', mActions[0].GetValue('title').Value);
      Assert.AreEqual(TSplitUnitProtocol.cClientCommand,
        (mActions[0].GetValue('command') as TJSONObject).GetValue('command').Value);
    finally
      mActions[0].Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TSplitUnitProtocolTests.AnalyzeEvaluatesGivenGroups;
var
  mTree: TSyntaxTree;
  mAnswer: TJSONObject;
  mGroups: TJSONArray;
begin
  mTree := TSyntaxTreeCache.Parse(cUnitLager);
  try
    mAnswer := TSplitUnitProtocol.Analyze(mTree, cLagerFile, 10, Groups('Lager.Shelf'));
    try
      mGroups := mAnswer.GetValue('groups') as TJSONArray;
      Assert.AreEqual(2, Integer(mGroups.Count));
      Assert.AreEqual('Lager.Shelf', (mGroups.Items[1] as TJSONObject).GetValue('unit').Value);
      Assert.AreEqual(2, Integer((mAnswer.GetValue('declarations') as TJSONArray).Count));
    finally
      mAnswer.Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TSplitUnitProtocolTests.SplitsOverTheProject;
var
  mTree: TSyntaxTree;
  mAnswer, mDocument: TJSONObject;
  mItem: TJSONValue;
  mUri, mResults: string;
begin
  mTree := TSyntaxTreeCache.Parse(cUnitLager);
  try
    mAnswer := TSplitUnitProtocol.Execute(mTree, cLagerFile, cUnitLager, 10, Groups('Lager.Shelf'), Context);
    try
      Assert.AreEqual(1, Integer((mAnswer.GetValue('warnings') as TJSONArray).Count), mAnswer.ToJSON);
      Assert.Contains(WarningsOf(mAnswer), 'unused-uses', 'Hinweis auf die übernommenen uses');
      Assert.AreEqual(TDocumentUris.FromPath('C:\P\Lager.Shelf.pas'),
        (mAnswer.GetValue('files') as TJSONArray).Items[0].Value);
      mResults := '';
      for mItem in (mAnswer.GetValue('edit') as TJSONObject).GetValue('documentChanges') as TJSONArray do
      begin
        mDocument := TJSONObject(mItem);
        if mDocument.GetValue('textDocument') = nil then
        begin
          Continue;
        end;
        mUri := (mDocument.GetValue('textDocument') as TJSONObject).GetValue('uri').Value;
        mResults := mResults + ExtractFileName(TDocumentUris.ToPath(mUri)) + '|';
        if mUri = TDocumentUris.FromPath(cLagerFile) then
        begin
          Assert.AreEqual(0, Pos('TShelf', ApplyDocument(cUnitLager, mDocument)));
        end
        else if mUri = TDocumentUris.FromPath(cKasseFile) then
        begin
          Assert.Contains(ApplyDocument(cUnitKasse, mDocument), '  Lager, Lager.Shelf;');
        end
        else if mUri = TDocumentUris.FromPath(cProjectFile) then
        begin
          Assert.Contains(ApplyDocument(cTextProject, mDocument), '<DCCReference Include="Lager.Shelf.pas"/>');
        end;
      end;
      Assert.AreEqual('Lager.Shelf.pas|Lager.pas|Kasse.pas|Projekt.dpr|Projekt.dproj|', mResults);
    finally
      mAnswer.Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TSplitUnitProtocolTests.RefusesExistingUnit;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cUnitLager);
  try
    Assert.WillRaise(
      procedure
      begin
        TSplitUnitProtocol.Execute(mTree, cLagerFile, cUnitLager, 10, Groups('Kasse'), Context).Free;
      end, EJsonRpcError);
  finally
    mTree.Free;
  end;
end;

procedure TSplitUnitProtocolTests.FollowsCompanionFiles;
var
  mTree: TSyntaxTree;
  mAnswer, mDocument: TJSONObject;
  mItem: TJSONValue;
  mContext: TSplitUnitContext;
  mWarnings: string;
  mFound: Boolean;
begin
  mTree := TSyntaxTreeCache.Parse(cUnitLager);
  try
    mContext := Context;
    mContext.Companions := [cTestProgramFile, cDocFile, cProgramFile];
    mAnswer := TSplitUnitProtocol.Execute(mTree, cLagerFile, cUnitLager, 10, Groups('Lager.Shelf'), mContext);
    try
      mFound := False;
      for mItem in ChangesOf(mAnswer) do
      begin
        mDocument := TJSONObject(mItem);
        if (mDocument.GetValue('textDocument') <> nil) and
          ((mDocument.GetValue('textDocument') as TJSONObject).GetValue('uri').Value =
          TDocumentUris.FromPath(cTestProgramFile)) then
        begin
          mFound := True;
          Assert.AreEqual('program Tests;'#10'uses'#10'  Lager in ''..\Lager.pas'','#10 +
            '  Lager.Shelf in ''..\Lager.Shelf.pas'';'#10'begin'#10'end.'#10, ApplyDocument(cTextTestProgram, mDocument));
        end;
      end;
      Assert.IsTrue(mFound, 'Tests.dpr ohne Änderung');
      mWarnings := WarningsOf(mAnswer);
      Assert.Contains(mWarnings, 'Doku.md');
      Assert.AreEqual(0, Pos('Projekt.dpr', mWarnings), 'Das Hauptprogramm des Projekts trägt RegisterUnit ein');
    finally
      mAnswer.Free;
    end;
  finally
    mTree.Free;
  end;
end;

procedure TSplitUnitProtocolTests.TestUnitNamesTheNewUnits;
var
  mTree: TSyntaxTree;
  mAnswer, mDocument: TJSONObject;
  mItem: TJSONValue;
  mContext: TSplitUnitContext;
  mFound: Boolean;
begin
  mTree := TSyntaxTreeCache.Parse(cUnitLager);
  try
    mContext := Context;
    mContext.TestUnit := cTestUnitFile;
    mAnswer := TSplitUnitProtocol.Execute(mTree, cLagerFile, cUnitLager, 10, Groups('Lager.Shelf'), mContext);
    try
      mFound := False;
      for mItem in ChangesOf(mAnswer) do
      begin
        mDocument := TJSONObject(mItem);
        if (mDocument.GetValue('textDocument') <> nil) and
          ((mDocument.GetValue('textDocument') as TJSONObject).GetValue('uri').Value =
          TDocumentUris.FromPath(cTestUnitFile)) then
        begin
          mFound := True;
          Assert.Contains(ApplyDocument(cTextTestUnit, mDocument), '  Lager, Lager.Shelf;');
        end;
      end;
      Assert.IsTrue(mFound, 'Testunit ohne Änderung');
    finally
      mAnswer.Free;
    end;
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSplitUnitProtocolTests);

end.
