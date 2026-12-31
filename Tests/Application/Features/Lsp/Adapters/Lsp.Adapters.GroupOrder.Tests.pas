unit Lsp.Adapters.GroupOrder.Tests;

// Befehl atlas.server.groupOrder (#557): Befunde als JSON, Korrektur als neuer Text der Gruppe, Fehler.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspGroupOrderTests = class
  public
    [Test]
    procedure CorrectGroupHasNoFinding;
    [Test]
    procedure WrongOrderIsAnsweredWithNamesAndIncludes;
    [Test]
    procedure ApplyReturnsFixedText;
    [Test]
    procedure ApplyOfUnknownProjectChangesNothing;
    [Test]
    procedure OutputDirsAreOnlyAnsweredOnRequest;
    [Test]
    procedure SharedDcuFolderIsAnswered;
    [Test]
    procedure NoGroupIsInvalidParams;
    [Test]
    procedure MissingGroupFileIsInvalidParams;
    [Test]
    procedure InvalidXmlIsInvalidParams;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Projects.GroupOrder,
  Lsp.Adapters.GroupOrder;

const
  cGroupFile = 'C:\Work\Grp\Grp.groupproj';

function GroupText(const AFirst, ASecond: string): string;
begin
  Result := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><ItemGroup>' +
    '<Projects Include="' + AFirst + '.dproj"><Dependencies/></Projects>' +
    '<Projects Include="' + ASecond + '.dproj"><Dependencies/></Projects></ItemGroup></Project>';
end;

function Project(const AMain: string): string;
begin
  Result := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>' +
    AMain + '</MainSource></PropertyGroup></Project>';
end;

function ReaderFor(const AFirst, ASecond: string): TGroupReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := True;
      if SameText(AFileName, cGroupFile) then
      begin
        AText := GroupText(AFirst, ASecond);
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

function Args(const AOptions: string): TJSONArray;
begin
  Result := TJSONObject.ParseJSONValue('[' + AOptions + ']') as TJSONArray;
end;

procedure TLspGroupOrderTests.CorrectGroupHasNoFinding;
var
  mArgs: TJSONArray;
  mAnswer: TJSONObject;
begin
  mArgs := Args('{"groupFile":"C:\\Work\\Grp\\Grp.groupproj"}');
  try
    mAnswer := TLspGroupOrder.Run(mArgs, ReaderFor('Common', 'Windows'));
    try
      Assert.AreEqual(0, Integer((mAnswer.GetValue('findings') as TJSONArray).Count));
      Assert.AreEqual(2, Integer((mAnswer.GetValue('members') as TJSONArray).Count));
      Assert.IsNull(mAnswer.GetValue('fixedText'));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspGroupOrderTests.WrongOrderIsAnsweredWithNamesAndIncludes;
var
  mArgs: TJSONArray;
  mAnswer, mFinding: TJSONObject;
begin
  mArgs := Args('{"groupFile":"C:\\Work\\Grp\\Grp.groupproj"}');
  try
    mAnswer := TLspGroupOrder.Run(mArgs, ReaderFor('Windows', 'Common'));
    try
      Assert.AreEqual(1, Integer((mAnswer.GetValue('findings') as TJSONArray).Count));
      mFinding := (mAnswer.GetValue('findings') as TJSONArray).Items[0] as TJSONObject;
      Assert.AreEqual('wrongOrder', mFinding.GetValue<string>('kind'));
      Assert.AreEqual('Windows', mFinding.GetValue<string>('projectName'));
      Assert.AreEqual('Common', mFinding.GetValue<string>('packageName'));
      Assert.AreEqual('Windows.dproj', mFinding.GetValue<string>('projectInclude'));
      Assert.AreEqual('Common.dproj', mFinding.GetValue<string>('packageInclude'));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspGroupOrderTests.ApplyReturnsFixedText;
var
  mArgs: TJSONArray;
  mAnswer: TJSONObject;
begin
  mArgs := Args('{"groupFile":"C:\\Work\\Grp\\Grp.groupproj","apply":[{"project":"Windows.dproj",' +
    '"dependency":"Common.dproj"}]}');
  try
    mAnswer := TLspGroupOrder.Run(mArgs, ReaderFor('Windows', 'Common'));
    try
      Assert.AreEqual(1, mAnswer.GetValue<Integer>('applied'));
      Assert.IsTrue(Pos('<Dependencies>Common.dproj</Dependencies>', mAnswer.GetValue<string>('fixedText')) > 0);
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspGroupOrderTests.ApplyOfUnknownProjectChangesNothing;
var
  mArgs: TJSONArray;
  mAnswer: TJSONObject;
begin
  mArgs := Args('{"groupFile":"C:\\Work\\Grp\\Grp.groupproj","apply":[{"project":"Gone.dproj",' +
    '"dependency":"Common.dproj"}]}');
  try
    mAnswer := TLspGroupOrder.Run(mArgs, ReaderFor('Windows', 'Common'));
    try
      Assert.AreEqual(0, mAnswer.GetValue<Integer>('applied'));
      Assert.IsNull(mAnswer.GetValue('fixedText'));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

/// <summary>Beide Projekte schreiben ihre .dcu nach Dcu; Common definiert zusätzlich SHARED.</summary>
function ReaderWithSharedDcu: TGroupReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := True;
      if SameText(AFileName, cGroupFile) then
      begin
        AText := GroupText('Common', 'Windows');
      end
      else if SameText(AFileName, 'C:\Work\Grp\Windows.dproj') then
      begin
        AText := StringReplace(Project('Windows.dpk'), '</PropertyGroup>',
          '<DCC_DcuOutput>Dcu</DCC_DcuOutput></PropertyGroup>', []);
      end
      else if SameText(AFileName, 'C:\Work\Grp\Common.dproj') then
      begin
        AText := StringReplace(Project('Common.dpk'), '</PropertyGroup>',
          '<DCC_DcuOutput>Dcu</DCC_DcuOutput><DCC_Define>SHARED</DCC_Define></PropertyGroup>', []);
      end
      else
      begin
        Result := False;
      end;
    end;
end;

procedure TLspGroupOrderTests.OutputDirsAreOnlyAnsweredOnRequest;
var
  mArgs: TJSONArray;
  mAnswer: TJSONObject;
begin
  mArgs := Args('{"groupFile":"C:\\Work\\Grp\\Grp.groupproj"}');
  try
    mAnswer := TLspGroupOrder.Run(mArgs, ReaderWithSharedDcu());
    try
      Assert.IsNull(mAnswer.GetValue('outputDirs'));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspGroupOrderTests.SharedDcuFolderIsAnswered;
var
  mArgs: TJSONArray;
  mAnswer: TJSONObject;
  mItems: TJSONArray;
  mItem: TJSONObject;
  mDifference: TJSONObject;
begin
  mArgs := Args('{"groupFile":"C:\\Work\\Grp\\Grp.groupproj","outputDirs":true}');
  try
    mAnswer := TLspGroupOrder.Run(mArgs, ReaderWithSharedDcu());
    try
      mItems := mAnswer.GetValue('outputDirs') as TJSONArray;
      Assert.AreEqual(1, Integer(mItems.Count));
      mItem := mItems.Items[0] as TJSONObject;
      Assert.AreEqual('sharedDcu', mItem.GetValue<string>('kind'));
      Assert.AreEqual('C:\Work\Grp\Dcu', mItem.GetValue<string>('target'));
      Assert.AreEqual('Common', (mItem.GetValue('a') as TJSONObject).GetValue<string>('projectName'));
      mDifference := (mItem.GetValue('differences') as TJSONArray).Items[0] as TJSONObject;
      Assert.AreEqual('defines', mDifference.GetValue<string>('kind'));
    finally
      mAnswer.Free;
    end;
  finally
    mArgs.Free;
  end;
end;

procedure TLspGroupOrderTests.NoGroupIsInvalidParams;
begin
  Assert.WillRaise(
    procedure
    begin
      TLspGroupOrder.Run(nil, ReaderFor('A', 'B')).Free;
    end, EJsonRpcError);
end;

procedure TLspGroupOrderTests.MissingGroupFileIsInvalidParams;
var
  mArgs: TJSONArray;
begin
  mArgs := Args('{"groupFile":"C:\\Work\\Gone\\Gone.groupproj"}');
  try
    Assert.WillRaise(
      procedure
      begin
        TLspGroupOrder.Run(mArgs, ReaderFor('A', 'B')).Free;
      end, EJsonRpcError);
  finally
    mArgs.Free;
  end;
end;

procedure TLspGroupOrderTests.InvalidXmlIsInvalidParams;
var
  mArgs: TJSONArray;
begin
  mArgs := Args('{"groupFile":"C:\\Work\\Grp\\Grp.groupproj"}');
  try
    Assert.WillRaise(
      procedure
      begin
        TLspGroupOrder.Run(mArgs,
          function(const AFileName: string; out AText: string): Boolean
          begin
            AText := '<Project><ItemGroup>';
            Result := True;
          end).Free;
      end, EJsonRpcError);
  finally
    mArgs.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspGroupOrderTests);

end.
