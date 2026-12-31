unit Lsp.Adapters.GroupAffected.Tests;

// Befehl atlas.server.groupAffected (#565): betroffene Projekte der Gruppe samt Grund und Reihenfolge, Fehler.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspGroupAffectedTests = class
  public
    [Test]
    procedure NothingChangedAnswersAnEmptyList;
    [Test]
    procedure ChangedPackageComesFirstAndPullsItsUser;
    [Test]
    procedure ChangedUserAloneIsBuiltAlone;
    [Test]
    procedure PendingProjectIsNamedAndNotBuilt;
    [Test]
    procedure UnknownStateMeansNeverBuilt;
    [Test]
    procedure ConfigAndPlatformGoToTheCheck;
    [Test]
    procedure NoGroupIsInvalidParams;
    [Test]
    procedure MissingGroupFileIsInvalidParams;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Projects.GroupOrder,
  Lsp.Adapters.GroupAffected;

const
  cGroupFile = 'C:\Work\Grp\Grp.groupproj';
  cArgs = '{"groupFile":"C:\\Work\\Grp\\Grp.groupproj","compiler":"37.0","projects":[' +
    '{"file":"C:\\Work\\Grp\\Common.dproj","config":"Release","platform":"Win64"}]}';

function Project(const AMain: string): string;
begin
  Result := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>' +
    AMain + '</MainSource></PropertyGroup></Project>';
end;

function Reader: TGroupReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := True;
      if SameText(AFileName, cGroupFile) then
      begin
        AText := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><ItemGroup>' +
          '<Projects Include="Windows.dproj"><Dependencies/></Projects>' +
          '<Projects Include="Common.dproj"><Dependencies/></Projects></ItemGroup></Project>';
      end
      else if SameText(AFileName, 'C:\Work\Grp\Windows.dproj') then
      begin
        AText := Project('Windows.dpk');
      end
      else if SameText(AFileName, 'C:\Work\Grp\Windows.dpk') then
      begin
        AText := 'package Windows; requires Common; end.';
      end
      else if SameText(AFileName, 'C:\Work\Grp\Common.dproj') then
      begin
        AText := Project('Common.dpk');
      end
      else if SameText(AFileName, 'C:\Work\Grp\Common.dpk') then
      begin
        AText := 'package Common; end.';
      end
      else
      begin
        Result := False;
      end;
    end;
end;

function Check(const ACommon, AWindows: string): TLspAffectedCheck;
begin
  Result :=
    function(const AProject, AConfig, APlatform, ACompiler: string): TJSONObject
    begin
      if AProject.EndsWith('Common.dproj') then
      begin
        Result := TJSONObject.ParseJSONValue(ACommon) as TJSONObject;
      end
      else
      begin
        Result := TJSONObject.ParseJSONValue(AWindows) as TJSONObject;
      end;
    end;
end;

const
  cQuiet = '{"pending":false,"known":true,"scope":"none","units":[]}';
  cUnits = '{"pending":false,"known":true,"scope":"units","units":["Common.Utils"]}';
  cPending = '{"pending":true,"known":false,"scope":"none","units":[]}';
  cNever = '{"pending":false,"known":false,"scope":"none","units":[]}';

function Run(const ACheck: TLspAffectedCheck; const AOptions: string): TJSONObject;
var
  mArgs: TJSONArray;
  mCommand: TLspGroupAffected;
begin
  mArgs := TJSONObject.ParseJSONValue('[' + AOptions + ']') as TJSONArray;
  mCommand := TLspGroupAffected.Create(ACheck, Reader());
  try
    Result := mCommand.Execute(mArgs) as TJSONObject;
  finally
    mCommand.Free;
    mArgs.Free;
  end;
end;

function NamesOf(AAnswer: TJSONObject): string;
var
  mItem: TJSONValue;
begin
  Result := '';
  for mItem in (AAnswer.GetValue('affected') as TJSONArray) do
  begin
    Result := Result + TJsonRead.Text(mItem as TJSONObject, 'name') + ';';
  end;
end;

procedure TLspGroupAffectedTests.NothingChangedAnswersAnEmptyList;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(Check(cQuiet, cQuiet), cArgs);
  try
    Assert.AreEqual('', NamesOf(mAnswer));
    Assert.AreEqual(2, TJsonRead.Int(mAnswer, 'total'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspGroupAffectedTests.ChangedPackageComesFirstAndPullsItsUser;
var
  mAnswer: TJSONObject;
  mSecond: TJSONObject;
begin
  mAnswer := Run(Check(cUnits, cQuiet), cArgs);
  try
    Assert.AreEqual('Common;Windows;', NamesOf(mAnswer));
    mSecond := TJsonRead.Objects(mAnswer, 'affected')[1];
    Assert.AreEqual('dependsOn', TJsonRead.Text(mSecond, 'reason'));
    Assert.AreEqual('Common', TJsonRead.Text(mSecond, 'detail'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspGroupAffectedTests.ChangedUserAloneIsBuiltAlone;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(Check(cQuiet, cUnits), cArgs);
  try
    Assert.AreEqual('Windows;', NamesOf(mAnswer));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspGroupAffectedTests.PendingProjectIsNamedAndNotBuilt;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(Check(cQuiet, cPending), cArgs);
  try
    Assert.AreEqual('', NamesOf(mAnswer));
    Assert.AreEqual('Windows', TJsonRead.Strings(mAnswer, 'pending')[0]);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspGroupAffectedTests.UnknownStateMeansNeverBuilt;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(Check(cNever, cQuiet), cArgs);
  try
    Assert.AreEqual('Common;Windows;', NamesOf(mAnswer));
    Assert.AreEqual('never', TJsonRead.Text(TJsonRead.Objects(mAnswer, 'affected')[0], 'reason'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspGroupAffectedTests.ConfigAndPlatformGoToTheCheck;
var
  mSeen: string;
  mAnswer: TJSONObject;
begin
  mSeen := '';
  mAnswer := Run(
    function(const AProject, AConfig, APlatform, ACompiler: string): TJSONObject
    begin
      mSeen := mSeen + AConfig + '/' + APlatform + '/' + ACompiler + ';';
      Result := TJSONObject.ParseJSONValue(cQuiet) as TJSONObject;
    end, cArgs);
  try
    Assert.IsTrue(mSeen.Contains('Release/Win64/37.0;'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspGroupAffectedTests.NoGroupIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run(Check(cQuiet, cQuiet), '{}').Free;
    end, EJsonRpcError);
end;

procedure TLspGroupAffectedTests.MissingGroupFileIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      Run(Check(cQuiet, cQuiet), '{"groupFile":"C:\\Nowhere\\X.groupproj"}').Free;
    end, EJsonRpcError);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspGroupAffectedTests);

end.
