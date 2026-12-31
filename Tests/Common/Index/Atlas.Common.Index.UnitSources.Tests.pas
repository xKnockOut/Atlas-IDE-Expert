unit Atlas.Common.Index.UnitSources.Tests;

// Tests der Verbindung von Symbolindex und Unit-Suche für den Suchpfad-Doktor (#2624): welche Units das Projekt
// verwendet und der Bericht dazu.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup;

type
  [TestFixture]
  TIndexUnitSourcesTests = class
  private
    FIndex: ISymbolIndex;
    FLookup: IUnitLookup;
    procedure AddUnit(const AName: string; ALibrary: Boolean; const AInterfaceUses: TArray<string>;
      const AImplementationUses: TArray<string> = nil);
    procedure OpenLookup(const AFiles: TArray<string>);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UsedUnitsAreTheNamesProjectUnitsUse;
    [Test]
    procedure ReportCoversUsedUnitsWithTheirFindings;
    [Test]
    procedure ExplicitUnitsReplaceTheUsedUnits;
    [Test]
    procedure WithoutLookupTheReportIsEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.Contract.UnitSources,
  Atlas.Common.Projects.Providers.UnitLookup,
  Atlas.Common.Index.UnitSources;

{ TIndexUnitSourcesTests }

procedure TIndexUnitSourcesTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
end;

procedure TIndexUnitSourcesTests.TearDown;
begin
  FLookup := nil;
  FIndex := nil;
end;

procedure TIndexUnitSourcesTests.AddUnit(const AName: string; ALibrary: Boolean; const AInterfaceUses,
  AImplementationUses: TArray<string>);
var
  mUnit: TUnitIndex;
begin
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := AName;
  mUnit.FileName := 'C:\P\' + AName + '.pas';
  mUnit.Library_ := ALibrary;
  mUnit.InterfaceUses := AInterfaceUses;
  mUnit.ImplementationUses := AImplementationUses;
  FIndex.AddUnit(mUnit);
end;

procedure TIndexUnitSourcesTests.OpenLookup(const AFiles: TArray<string>);
var
  mSetup: TUnitLookupSetup;
begin
  mSetup := Default(TUnitLookupSetup);
  mSetup.Project.FileName := 'C:\P\App.dproj';
  mSetup.Project.SearchPaths := ['C:\P\A', 'C:\P\B'];
  mSetup.LibraryKnown := True;
  mSetup.ListFiles :=
    function(AFolder: string): TArray<string>
    var
      mFile: string;
    begin
      Result := nil;
      for mFile in AFiles do
      begin
        if SameText(TProjectPaths.DirectoryOf(mFile), AFolder) then
        begin
          Result := Result + [mFile];
        end;
      end;
    end;
  FLookup := TUnitLookup.Create(mSetup);
end;

procedure TIndexUnitSourcesTests.UsedUnitsAreTheNamesProjectUnitsUse;
var
  mUsed: TArray<string>;
begin
  AddUnit('Main', False, ['Zwei', 'Eins'], ['Drei']);
  AddUnit('Other', False, ['eins', 'Vier']);
  AddUnit('Lib.Unit', True, ['Nur.Bibliothek']);
  mUsed := TIndexUnitSources.UsedUnits(FIndex);
  Assert.AreEqual(Integer(4), Integer(Length(mUsed)), 'Namen ohne Doppelte, ohne die der Bibliothek');
  Assert.AreEqual('Drei', mUsed[0]);
  Assert.AreEqual('Eins', mUsed[1]);
  Assert.AreEqual('Vier', mUsed[2]);
  Assert.AreEqual('Zwei', mUsed[3]);
  Assert.AreEqual(Integer(0), Integer(Length(TIndexUnitSources.UsedUnits(nil))));
end;

procedure TIndexUnitSourcesTests.ReportCoversUsedUnitsWithTheirFindings;
var
  mReport: TUnitSourceReport;
begin
  AddUnit('Main', False, ['Eins', 'Zwei', 'Fehlt']);
  OpenLookup(['C:\P\A\Eins.pas', 'C:\P\B\Eins.pas', 'C:\P\A\Zwei.pas']);
  mReport := TIndexUnitSources.Report(FLookup, FIndex, nil, False);
  Assert.AreEqual(Integer(2), mReport.Examined, 'Fehlt liegt nirgends');
  Assert.AreEqual(Integer(1), mReport.IssueCount);
  Assert.AreEqual('Eins', mReport.Entries[0].UnitName);
  Assert.AreEqual('C:\P\App.dproj', mReport.ProjectFile);
end;

procedure TIndexUnitSourcesTests.ExplicitUnitsReplaceTheUsedUnits;
var
  mReport: TUnitSourceReport;
begin
  AddUnit('Main', False, ['Eins']);
  OpenLookup(['C:\P\A\Eins.pas', 'C:\P\B\Eins.pas', 'C:\P\A\Zwei.pas']);
  mReport := TIndexUnitSources.Report(FLookup, FIndex, ['Zwei'], True);
  Assert.AreEqual(Integer(1), mReport.Examined);
  Assert.AreEqual(Integer(1), Integer(Length(mReport.Entries)), 'alle verlangt: auch ohne Auffälligkeit');
  Assert.AreEqual('Zwei', mReport.Entries[0].UnitName);
  Assert.IsTrue(mReport.Entries[0].Issues = []);
end;

procedure TIndexUnitSourcesTests.WithoutLookupTheReportIsEmpty;
var
  mReport: TUnitSourceReport;
begin
  AddUnit('Main', False, ['Eins']);
  mReport := TIndexUnitSources.Report(nil, FIndex, nil, False);
  Assert.AreEqual(Integer(0), mReport.Examined);
  Assert.AreEqual('', mReport.ProjectFile);
end;

end.
