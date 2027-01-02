unit Atlas.IDE.Search.UnitSearch.Hosting.Data.Tests;

// Tests für das Klappen der Gruppen im Fenster „Units suchen“ (TAtlasUnitSearchData): „Zuletzt“ klappt auch ohne
// Gruppierung, die Zeilen darunter haben dann keine Gruppe.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Search.UnitSearch.Hosting.Data;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasUnitSearchDataTests = class
  private
    FData: TAtlasUnitSearchData;
    /// <summary>Zeilen als Text: [Gruppe], [Gruppe+] zugeklappt, sonst der Name; mit Leerzeichen getrennt.</summary>
    function Rows: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Gruppierung klappt „Zuletzt“ auf seinem Kopf und auf einer seiner Zeilen zu und wieder auf.
    /// </summary>
    [Test]
    procedure RecentTogglesWithoutGrouping;
    /// <summary>Eine Zeile unter „Zuletzt“ gehört ohne Gruppierung zu keiner Gruppe: Es klappt nichts.</summary>
    [Test]
    procedure FlatRowsToggleNothing;
  end;

implementation

uses
  Atlas.IDE.Search.UnitSearch.Contract,
  Atlas.IDE.Search.UnitSearch.Providers.Logic;

function Entry(const AName: string; ARecent: Integer): TAtlasUnitEntry;
begin
  Result := Default(TAtlasUnitEntry);
  Result.Name := AName;
  Result.FileName := 'C:\Src\' + AName + '.pas';
  Result.Origin := TAtlasUnitOrigin.Active;
  Result.Recent := ARecent;
end;

{ TAtlasUnitSearchDataTests }

procedure TAtlasUnitSearchDataTests.Setup;
var
  mOptions: TAtlasUnitSearchOptions;
begin
  mOptions := Default(TAtlasUnitSearchOptions);
  mOptions.Logic := TAtlasUnitSearchLogic.Create;
  mOptions.Grouping := TAtlasUnitGrouping.None;
  mOptions.DefaultOrigins := [TAtlasUnitOrigin.Active];
  mOptions.Recent := 5;
  FData := TAtlasUnitSearchData.Create(mOptions, mOptions.Logic.NewState);
  FData.SetEntries(TAtlasUnitEntries.Create(Entry('uA', 0), Entry('uB', 1)));
  FData.Refilter(False);
end;

procedure TAtlasUnitSearchDataTests.TearDown;
begin
  FData.Free;
  FData := nil;
end;

function TAtlasUnitSearchDataTests.Rows: string;
var
  mRow: TAtlasUnitRow;
begin
  Result := '';
  for mRow in FData.List.Rows do
  begin
    if not mRow.IsGroup then
    begin
      Result := Result + FData.Entries[mRow.Entry].Name + ' ';
    end
    else if mRow.Collapsed then
    begin
      Result := Result + '[+] ';
    end
    else
    begin
      Result := Result + '[-] ';
    end;
  end;
end;

procedure TAtlasUnitSearchDataTests.RecentTogglesWithoutGrouping;
begin
  Assert.AreEqual('[-] uB uB uA ', Rows);
  Assert.IsTrue(FData.ToggleGroup(0, True), 'Kopf');
  Assert.AreEqual('[+] uB uA ', Rows);
  Assert.IsTrue(FData.ToggleGroup(0, False));
  Assert.AreEqual('[-] uB uB uA ', Rows);
  FData.Select(1);
  Assert.IsTrue(FData.ToggleSelectedGroup(True), 'Zeile unter „Zuletzt“');
  Assert.AreEqual('[+] uB uA ', Rows);
  Assert.AreEqual(0, FData.List.Selected, 'Auswahl bleibt auf dem Kopf');
end;

procedure TAtlasUnitSearchDataTests.FlatRowsToggleNothing;
begin
  FData.Select(2);
  FData.ToggleSelectedGroup(True);
  Assert.AreEqual('[-] uB uB uA ', Rows);
  Assert.AreEqual(2, FData.List.Selected);
  Assert.IsFalse(FData.ToggleGroup(2, True));
end;

end.
