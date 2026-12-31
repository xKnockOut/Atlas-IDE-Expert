unit Lsp.Adapters.ProjectChanges.Tests;

// Befehl atlas.server.projectChanges (#561): JSON der Änderungen, neuer Stand von der Platte, Fehler ohne Datei, ohne
// früheren Stand und bei ungültigem XML.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspProjectChangesTests = class
  public
    [Test]
    procedure AnswersChangesWithColumnsAndText;
    [Test]
    procedure ReadsTheNewStateFromDiskWithoutNewText;
    [Test]
    procedure AnswersHiddenCount;
    [Test]
    procedure KindNamesAreDistinct;
    [Test]
    procedure NoFileIsInvalidParams;
    [Test]
    procedure NoBaselineIsInvalidParams;
    [Test]
    procedure UnreadableFileIsInvalidParams;
    [Test]
    procedure InvalidXmlIsInvalidParams;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Projects.Changes,
  Lsp.Adapters.ProjectChanges;

const
  cFile = 'C:\P\App.dproj';
  cHead =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <PropertyGroup>'#10 +
    '    <Base>true</Base>'#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#10 +
    '  </PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''"><Base>true</Base></PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#10 +
    '    <Cfg_1>true</Cfg_1><Base>true</Base></PropertyGroup>'#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">'#10 +
    '    <Cfg_2>true</Cfg_2><Base>true</Base></PropertyGroup>'#10;
  cTail =
    '  <ItemGroup>'#10 +
    '    <BuildConfiguration Include="Debug"><Key>Cfg_1</Key></BuildConfiguration>'#10 +
    '    <BuildConfiguration Include="Release"><Key>Cfg_2</Key></BuildConfiguration>'#10 +
    '    <DCCReference Include="A.pas"/>'#10 +
    '    <DCCReference Include="B.pas"/>'#10 +
    '  </ItemGroup>'#10 +
    '  <ProjectExtensions><BorlandProject><Platforms>'#10 +
    '    <Platform value="Win32">True</Platform>'#10 +
    '  </Platforms></BorlandProject></ProjectExtensions>'#10 +
    '</Project>';
  cOld = cHead + '  <PropertyGroup Condition="''$(Cfg_2)''!=''''"><DCC_Define>RELEASE;TRACE;$(DCC_Define)</DCC_Define>' +
    '</PropertyGroup>'#10 + cTail;
  cNew = cHead + '  <PropertyGroup Condition="''$(Cfg_2)''!=''''"><DCC_Define>RELEASE;$(DCC_Define)</DCC_Define>' +
    '</PropertyGroup>'#10 + cTail;

/// <summary>cNew mit vertauschten DCCReference.</summary>
function Reordered: string;
begin
  Result := StringReplace(cNew, '<DCCReference Include="A.pas"/>'#10 + '    <DCCReference Include="B.pas"/>',
    '<DCCReference Include="B.pas"/>'#10 + '    <DCCReference Include="A.pas"/>', []);
end;

function Reader(const AFileName: string; out AText: string): Boolean;
begin
  AText := cNew;
  Result := not SameText(AFileName, 'C:\P\Missing.dproj');
end;

function Arguments(const AFile, AOld, ANew: string): TJSONArray;
var
  mOptions: TJSONObject;
begin
  mOptions := TJSONObject.Create;
  mOptions.AddPair('file', AFile);
  if AOld <> '' then
  begin
    mOptions.AddPair('oldText', AOld);
  end;
  if ANew <> '' then
  begin
    mOptions.AddPair('newText', ANew);
  end;
  Result := TJSONArray.Create;
  Result.AddElement(mOptions);
end;

function Run(const AFile, AOld, ANew: string): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := Arguments(AFile, AOld, ANew);
  try
    Result := TLspProjectChanges.Run(mArguments, Reader);
  finally
    mArguments.Free;
  end;
end;

{ TLspProjectChangesTests }

procedure TLspProjectChangesTests.AnswersChangesWithColumnsAndText;
var
  mAnswer, mChange, mColumn, mSite: TJSONObject;
begin
  mAnswer := Run(cFile, cOld, cNew);
  try
    Assert.AreEqual(1, (mAnswer.GetValue('changes') as TJSONArray).Count);
    mChange := (mAnswer.GetValue('changes') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('entryRemoved', (mChange.GetValue('kind') as TJSONString).Value);
    Assert.AreEqual('DCC_Define', (mChange.GetValue('option') as TJSONString).Value);
    Assert.AreEqual('TRACE', (mChange.GetValue('item') as TJSONString).Value);
    Assert.AreEqual('Release', (mChange.GetValue('scope') as TJSONString).Value);
    Assert.AreEqual('Bedingtes Symbol `TRACE` entfernt (Release)', (mChange.GetValue('text') as TJSONString).Value);
    Assert.IsTrue((mChange.GetValue('list') as TJSONBool).AsBoolean);
    Assert.IsTrue((mChange.GetValue('undo') as TJSONBool).AsBoolean);
    Assert.AreEqual(1, (mChange.GetValue('columns') as TJSONArray).Count);
    mColumn := (mChange.GetValue('columns') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('Release', (mColumn.GetValue('config') as TJSONString).Value);
    mSite := mColumn.GetValue('site') as TJSONObject;
    Assert.IsFalse((mSite.GetValue('base') as TJSONBool).AsBoolean);
    Assert.AreEqual('Release', (mSite.GetValue('config') as TJSONString).Value);
    Assert.AreEqual('', (mSite.GetValue('platform') as TJSONString).Value);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectChangesTests.ReadsTheNewStateFromDiskWithoutNewText;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(cFile, cOld, '');
  try
    Assert.AreEqual(1, (mAnswer.GetValue('changes') as TJSONArray).Count);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectChangesTests.AnswersHiddenCount;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(cFile, cNew, Reordered);
  try
    Assert.AreEqual(0, (mAnswer.GetValue('changes') as TJSONArray).Count);
    Assert.AreEqual(1, Integer((mAnswer.GetValue('hidden') as TJSONNumber).AsInt));
    Assert.AreEqual('1 Änderung ohne Wirkung ausgeblendet', (mAnswer.GetValue('hiddenText') as TJSONString).Value);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspProjectChangesTests.KindNamesAreDistinct;
var
  mKind: TProjectChangeKind;
  mNames: TDictionary<string, Boolean>;
begin
  mNames := TDictionary<string, Boolean>.Create;
  try
    for mKind := Low(TProjectChangeKind) to High(TProjectChangeKind) do
    begin
      Assert.IsFalse(mNames.ContainsKey(TLspProjectChanges.KindName(mKind)), TLspProjectChanges.KindName(mKind));
      mNames.Add(TLspProjectChanges.KindName(mKind), True);
    end;
    Assert.AreEqual(Ord(High(TProjectChangeKind)) + 1, Integer(mNames.Count));
  finally
    mNames.Free;
  end;
end;

procedure TLspProjectChangesTests.NoFileIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run('', cOld, cNew).Free;
    end, EJsonRpcError);
end;

procedure TLspProjectChangesTests.NoBaselineIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run(cFile, '', cNew).Free;
    end, EJsonRpcError);
end;

procedure TLspProjectChangesTests.UnreadableFileIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run('C:\P\Missing.dproj', cOld, '').Free;
    end, EJsonRpcError);
end;

procedure TLspProjectChangesTests.InvalidXmlIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run(cFile, '<Project><PropertyGroup></Project>', cNew).Free;
    end, EJsonRpcError);
end;

end.
