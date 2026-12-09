unit Atlas.Common.ExeSize.Tests;

// Größe der exe nach Units (#559): Segmentzeilen der detaillierten Map (Win32 und Win64), Summen je Klasse und Unit,
// Module ohne Unit, Herkunft, Schwelle, Sortierung und Summen je Herkunft.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TExeSizeTests = class
  public
    [Test]
    procedure ParsesWin32SegmentLine;
    [Test]
    procedure ParsesWin64SegmentLine;
    [Test]
    procedure IgnoresOtherLines;
    [Test]
    procedure SumsSegmentsPerUnitAndClass;
    [Test]
    procedure ObjectModulesShareOneEntry;
    [Test]
    procedure MapWithoutSegmentsIsNotDetailed;
    [Test]
    procedure ReportSortsBySizeAndGroupsByOrigin;
    [Test]
    procedure ReportMarksSmallUnitsAndInitializationOnes;
    [Test]
    procedure TotalMatchesSegmentSizes;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.ExeSize.Contract,
  Atlas.Common.ExeSize.Map,
  Atlas.Common.ExeSize.Report;

const
  cWin32Code = ' 0001:00001000 00000620 C=CODE     S=.text    G=(none)   M=System   ACBP=A9';
  cWin64Code = ' 0001:00001000 000A0000 C=CODE     S=.text    G=(none)   M=Vcl.Forms ACBP=A9';
  cSystemData = ' 0002:00000000 00000100 C=DATA     S=.data    G=(none)   M=System   ACBP=A9';
  cSystemBss = ' 0003:00000000 00000040 C=BSS      S=.bss     G=(none)   M=System   ACBP=A9';
  cSystemTls = ' 0004:00000000 00000008 C=TLS      S=.tls     G=(none)   M=System   ACBP=A9';
  cMainCode = ' 0001:00002000 00000200 C=CODE     S=.text    G=(none)   M=MainForm   ACBP=A9';
  cTinyCode = ' 0001:00003000 00000010 C=CODE     S=.text    G=(none)   M=Tiny.Init   ACBP=A9';
  cObject = ' 0001:00004000 00000300 C=CODE     S=.text    G=(none)   M=C:\Obj\sqlite3.obj   ACBP=A9';

function MapOf(const ALines: array of string): TExeSizeMap;
var
  mLine: string;
begin
  Result := TExeSizeMap.Create;
  for mLine in ALines do
  begin
    Result.Add(mLine);
  end;
end;

function Find(const AUnits: TArray<TExeSizeUnit>; const AName: string): TExeSizeUnit;
var
  mUnit: TExeSizeUnit;
begin
  Result := Default(TExeSizeUnit);
  for mUnit in AUnits do
  begin
    if SameText(mUnit.Name, AName) then
    begin
      Result := mUnit;
    end;
  end;
end;

{ TExeSizeTests }

procedure TExeSizeTests.ParsesWin32SegmentLine;
var
  mClass, mModule: string;
  mLength: Int64;
begin
  Assert.IsTrue(TExeSizeMap.ParseLine(cWin32Code, mClass, mModule, mLength));
  Assert.AreEqual('CODE', mClass);
  Assert.AreEqual('System', mModule);
  Assert.AreEqual(Int64($620), mLength);
end;

procedure TExeSizeTests.ParsesWin64SegmentLine;
var
  mClass, mModule: string;
  mLength: Int64;
begin
  Assert.IsTrue(TExeSizeMap.ParseLine(cWin64Code, mClass, mModule, mLength));
  Assert.AreEqual('Vcl.Forms', mModule);
  Assert.AreEqual(Int64($A0000), mLength);
end;

procedure TExeSizeTests.IgnoresOtherLines;
var
  mClass, mModule: string;
  mLength: Int64;
begin
  Assert.IsFalse(TExeSizeMap.ParseLine('Detailed map of segments', mClass, mModule, mLength));
  Assert.IsFalse(TExeSizeMap.ParseLine(' Start         Length     Name                   Class', mClass, mModule,
    mLength));
  Assert.IsFalse(TExeSizeMap.ParseLine(' 0001:00401000 0009A6A8H  .text                  CODE', mClass, mModule,
    mLength));
  Assert.IsFalse(TExeSizeMap.ParseLine('', mClass, mModule, mLength));
end;

procedure TExeSizeTests.SumsSegmentsPerUnitAndClass;
var
  mMap: TExeSizeMap;
  mUnit: TExeSizeUnit;
begin
  mMap := MapOf([cWin32Code, cSystemData, cSystemBss, cSystemTls]);
  try
    Assert.IsTrue(mMap.Detailed);
    mUnit := Find(mMap.Units, 'System');
    Assert.AreEqual(Int64($620), mUnit.Code);
    Assert.AreEqual(Int64($100), mUnit.Data);
    Assert.AreEqual(Int64($40), mUnit.Bss);
    Assert.AreEqual(Int64(8), mUnit.Tls);
    Assert.AreEqual(Int64($620 + $100 + $40 + 8), mUnit.Total);
  finally
    mMap.Free;
  end;
end;

procedure TExeSizeTests.ObjectModulesShareOneEntry;
var
  mMap: TExeSizeMap;
begin
  mMap := MapOf([cObject, ' 0001:00005000 00000100 C=CODE     S=.text    G=(none)   M=C:\Obj\zlib.obj   ACBP=A9']);
  try
    Assert.AreEqual(1, Integer(Length(mMap.Units)));
    Assert.AreEqual(Int64($400), Find(mMap.Units, TExeSizeMap.ObjectsName).Total);
  finally
    mMap.Free;
  end;
end;

procedure TExeSizeTests.MapWithoutSegmentsIsNotDetailed;
var
  mMap: TExeSizeMap;
begin
  mMap := MapOf([' Start         Length     Name                   Class', ' 0001:00401000 0009A6A8H  .text   CODE']);
  try
    Assert.IsFalse(mMap.Detailed);
  finally
    mMap.Free;
  end;
end;

procedure TExeSizeTests.ReportSortsBySizeAndGroupsByOrigin;
var
  mMap: TExeSizeMap;
  mReport: TExeSizeReport;
begin
  mMap := MapOf([cWin32Code, cMainCode, cWin64Code]);
  try
    mReport := TExeSizeReports.Build(mMap.Units, -1,
      function(const AUnitName: string): TExeSizeOrigin
      begin
        Result := TExeSizeOrigin.Installation;
        if SameText(AUnitName, 'MainForm') then
        begin
          Result := TExeSizeOrigin.Project;
        end;
      end, nil);
    Assert.AreEqual('Vcl.Forms', mReport.Units[0].Name);
    Assert.AreEqual('MainForm', mReport.Units[1].Name);
    Assert.AreEqual('System', mReport.Units[2].Name);
    Assert.AreEqual(2, Integer(Length(mReport.Groups)));
    Assert.IsTrue(mReport.Groups[0].Origin = TExeSizeOrigin.Project);
    Assert.AreEqual(Int64($200), mReport.Groups[0].Total);
    Assert.AreEqual(2, mReport.Groups[1].Units);
    Assert.AreEqual(Int64(cExeSizeDefaultThreshold), mReport.Threshold);
  finally
    mMap.Free;
  end;
end;

procedure TExeSizeTests.ReportMarksSmallUnitsAndInitializationOnes;
var
  mMap: TExeSizeMap;
  mReport: TExeSizeReport;
begin
  mMap := MapOf([cMainCode, cTinyCode]);
  try
    mReport := TExeSizeReports.Build(mMap.Units, 64, nil,
      function(const AUnitName: string): Boolean
      begin
        Result := True;
      end);
    Assert.IsFalse(Find(mReport.Units, 'MainForm').Small);
    Assert.IsTrue(Find(mReport.Units, 'Tiny.Init').Small);
    Assert.IsTrue(Find(mReport.Units, 'Tiny.Init').InitOnly);
    Assert.IsFalse(Find(mReport.Units, 'MainForm').InitOnly);
  finally
    mMap.Free;
  end;
end;

procedure TExeSizeTests.TotalMatchesSegmentSizes;
var
  mMap: TExeSizeMap;
  mReport: TExeSizeReport;
begin
  mMap := MapOf([cWin32Code, cSystemData, cMainCode, cTinyCode, cObject]);
  try
    mReport := TExeSizeReports.Build(mMap.Units, 0, nil, nil);
    Assert.AreEqual(Int64($620 + $100 + $200 + $10 + $300), mReport.Total);
  finally
    mMap.Free;
  end;
end;

end.
