unit Atlas.Text.LeakReport.Contract.Tests;

// Tests der Werttypen des Leckberichts (#1875, #3093): leerer Bericht, Zählen je Name, Stapel, Gruppen nach Name
// und Stapel, Erzeugungsstelle außerhalb von RTL und FastMM.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLeakReportContractTests = class
  public
    [Test]
    procedure EmptyReport;
    [Test]
    procedure CountOfAddsUpIgnoringCase;
    [Test]
    procedure GroupsByNameAndStack;
    [Test]
    procedure SiteSkipsMemoryUnits;
  end;

implementation

uses
  Atlas.Text.LeakReport.Contract;

function Frame(AAddress: UInt64; const AUnitName: string): TLeakFrame;
begin
  Result := Default(TLeakFrame);
  Result.Address := AAddress;
  Result.UnitName := AUnitName;
end;

function Block(const AName: string; ASize: Integer; const AFrames: TArray<TLeakFrame>): TLeakBlock;
begin
  Result := Default(TLeakBlock);
  Result.Name := AName;
  Result.Size := ASize;
  Result.Kind := TLeakKind.Instance;
  Result.Frames := AFrames;
end;

procedure TLeakReportContractTests.EmptyReport;
var
  mReport: TLeakReport;
begin
  mReport := Default(TLeakReport);
  Assert.IsTrue(mReport.IsEmpty);
  Assert.IsFalse(mReport.HasStacks);
  Assert.AreEqual(0, Integer(Length(mReport.Groups)));
end;

procedure TLeakReportContractTests.CountOfAddsUpIgnoringCase;
var
  mReport: TLeakReport;
begin
  mReport := Default(TLeakReport);
  SetLength(mReport.Counts, 2);
  mReport.Counts[0].Name := 'TKunde';
  mReport.Counts[0].Count := 3;
  mReport.Counts[1].Name := 'tkunde';
  mReport.Counts[1].Count := 2;
  Assert.AreEqual(5, mReport.CountOf('TKunde'));
  Assert.AreEqual(0, mReport.CountOf('TAuftrag'));
  Assert.IsFalse(mReport.IsEmpty);
end;

procedure TLeakReportContractTests.GroupsByNameAndStack;
var
  mReport: TLeakReport;
  mGroups: TArray<TLeakGroup>;
begin
  mReport := Default(TLeakReport);
  mReport.Blocks := [Block('TKunde', 20, [Frame($10, 'System'), Frame($20, 'Kunden')]),
    Block('TKunde', 20, [Frame($10, 'System'), Frame($20, 'Kunden')]),
    Block('TAuftrag', 40, [Frame($30, 'Auftraege')])];
  Assert.IsTrue(mReport.HasStacks);
  mGroups := mReport.Groups;
  Assert.AreEqual(2, Integer(Length(mGroups)));
  Assert.AreEqual('TKunde', mGroups[0].Name);
  Assert.AreEqual(2, mGroups[0].Count);
  Assert.AreEqual(Int64(40), mGroups[0].TotalSize);
  Assert.AreEqual(1, mGroups[0].Site);
  Assert.AreEqual('TAuftrag', mGroups[1].Name);
  Assert.AreEqual(0, mGroups[1].Site);
end;

procedure TLeakReportContractTests.SiteSkipsMemoryUnits;
begin
  Assert.AreEqual(2, TLeakGroup.SiteOf([Frame(1, 'System.SysUtils'), Frame(2, 'FastMM4'), Frame(3, 'Kunden')]));
  Assert.AreEqual(-1, TLeakGroup.SiteOf([Frame(1, 'SysInit'), Frame(2, '')]));
end;

initialization
  TDUnitX.RegisterTestFixture(TLeakReportContractTests);

end.
