unit Core.IndexGapStatus.Tests;

// Tests der Lücken im Index für den Status des Servers (#2993): Zahl und häufigste Lücken aus den uses-Listen der
// Projekt-Units, ohne inaktive Zweige, nach der Generation des Index gemerkt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.ServerStatus,
  Core.IndexGapStatus;

type
  [TestFixture]
  TCoreIndexGapStatusTests = class
  private
    FIndex: ISymbolIndex;
    FStatus: TCoreIndexGapStatus;
    procedure AddUnit(const AName: string; ALibrary: Boolean; const AInterfaceUses: TArray<string>;
      const AInactiveUses: TArray<string> = nil);
    function Filled(const ANamespaces: TArray<string> = nil): TServerStatus;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CountsMissingUnitsOfProjectUnits;
    /// <summary>Nur Projekt-Units geben ihre uses her; inaktive Zweige zählen nicht.</summary>
    [Test]
    procedure IgnoresLibraryUsersAndInactiveBranches;
    /// <summary>Höchstens cMaxIndexGaps, die am häufigsten eingebundenen zuerst.</summary>
    [Test]
    procedure ListsTheMostUsedFirstAndLimited;
    [Test]
    procedure NamespacesResolveShortNames;
    /// <summary>Ein weiterer Aufruf bei gleicher Generation liefert dasselbe; eine neue Unit ändert es.</summary>
    [Test]
    procedure NewGenerationIsEvaluatedAgain;
    [Test]
    procedure WithoutIndexNothingIsKnown;
    [Test]
    procedure CompleteIndexHasNoGaps;
    /// <summary>Bericht für „Ganze Liste“ in der Einrichtung: alle Lücken, nicht nur die ersten 50.</summary>
    [Test]
    procedure ReportListsAllGaps;
    /// <summary>Namensräume gelten auch im Bericht.</summary>
    [Test]
    procedure ReportResolvesNamespaces;
    [Test]
    procedure ReportWithoutIndexIsEmpty;
    /// <summary>Der Stand des Namensindex der Bibliothek steht mit im Bericht (#4020).</summary>
    [Test]
    procedure ReportNamesTheLibraryNameIndex;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.SymbolIndex;

procedure TCoreIndexGapStatusTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FStatus := TCoreIndexGapStatus.Create;
end;

procedure TCoreIndexGapStatusTests.TearDown;
begin
  FreeAndNil(FStatus);
  FIndex := nil;
end;

procedure TCoreIndexGapStatusTests.AddUnit(const AName: string; ALibrary: Boolean;
  const AInterfaceUses, AInactiveUses: TArray<string>);
var
  mUnit: TUnitIndex;
begin
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := AName;
  mUnit.FileName := 'C:\X\' + AName + '.pas';
  mUnit.Library_ := ALibrary;
  mUnit.InterfaceUses := AInterfaceUses;
  mUnit.InactiveUses := AInactiveUses;
  FIndex.AddUnit(mUnit);
end;

function TCoreIndexGapStatusTests.Filled(const ANamespaces: TArray<string>): TServerStatus;
begin
  Result := Default(TServerStatus);
  FStatus.Fill(FIndex, ANamespaces, Result);
end;

procedure TCoreIndexGapStatusTests.CountsMissingUnitsOfProjectUnits;
var
  mStatus: TServerStatus;
begin
  AddUnit('Haupt', False, TArray<string>.Create('Vcl.Forms', 'Zweite'));
  AddUnit('Zweite', False, nil);
  mStatus := Filled;
  Assert.IsTrue(mStatus.IndexGapsKnown);
  Assert.AreEqual(1, mStatus.IndexGapCount);
  Assert.AreEqual(1, Integer(Length(mStatus.IndexGaps)));
  Assert.AreEqual('Vcl.Forms', mStatus.IndexGaps[0].UnitName);
  Assert.AreEqual('notOnPaths', mStatus.IndexGaps[0].Reason);
  Assert.AreEqual(1, mStatus.IndexGaps[0].Users);
end;

procedure TCoreIndexGapStatusTests.IgnoresLibraryUsersAndInactiveBranches;
var
  mStatus: TServerStatus;
begin
  AddUnit('Haupt', False, nil, TArray<string>.Create('Winapi.Nur'));
  AddUnit('Bibliothek', True, TArray<string>.Create('Fehlt.Intern'));
  mStatus := Filled;
  Assert.IsTrue(mStatus.IndexGapsKnown);
  Assert.AreEqual(0, mStatus.IndexGapCount);
  Assert.AreEqual(0, Integer(Length(mStatus.IndexGaps)));
end;

procedure TCoreIndexGapStatusTests.ListsTheMostUsedFirstAndLimited;
var
  mStatus: TServerStatus;
  mIndex, mUser: Integer;
begin
  for mIndex := 1 to 7 do
  begin
    for mUser := 1 to mIndex do
    begin
      AddUnit(Format('U%d_%d', [mIndex, mUser]), False, TArray<string>.Create(Format('Fehlt%d', [mIndex])));
    end;
  end;
  mStatus := Filled;
  Assert.AreEqual(7, mStatus.IndexGapCount);
  Assert.AreEqual(Integer(TServerStatus.cMaxIndexGaps), Integer(Length(mStatus.IndexGaps)));
  Assert.AreEqual('Fehlt7', mStatus.IndexGaps[0].UnitName);
  Assert.AreEqual(7, mStatus.IndexGaps[0].Users);
  Assert.AreEqual('Fehlt3', mStatus.IndexGaps[4].UnitName);
end;

procedure TCoreIndexGapStatusTests.NamespacesResolveShortNames;
var
  mStatus: TServerStatus;
begin
  AddUnit('Haupt', False, TArray<string>.Create('Forms'));
  AddUnit('Vcl.Forms', True, nil);
  Assert.AreEqual(1, Filled.IndexGapCount, 'ohne Namensraum fehlt Forms');
  mStatus := Filled(TArray<string>.Create('Vcl'));
  Assert.AreEqual(0, mStatus.IndexGapCount, 'mit Namensraum Vcl gefunden');
end;

procedure TCoreIndexGapStatusTests.NewGenerationIsEvaluatedAgain;
begin
  AddUnit('Haupt', False, TArray<string>.Create('Fehlt'));
  Assert.AreEqual(1, Filled.IndexGapCount);
  Assert.AreEqual(1, Filled.IndexGapCount, 'gemerkt');
  AddUnit('Fehlt', False, nil);
  Assert.AreEqual(0, Filled.IndexGapCount, 'neue Generation, neu ausgewertet');
end;

procedure TCoreIndexGapStatusTests.WithoutIndexNothingIsKnown;
var
  mStatus: TServerStatus;
begin
  mStatus := Default(TServerStatus);
  FStatus.Fill(nil, nil, mStatus);
  Assert.IsFalse(mStatus.IndexGapsKnown);
end;

procedure TCoreIndexGapStatusTests.CompleteIndexHasNoGaps;
var
  mStatus: TServerStatus;
begin
  AddUnit('Haupt', False, TArray<string>.Create('Zweite'));
  AddUnit('Zweite', False, nil);
  mStatus := Filled;
  Assert.IsTrue(mStatus.IndexGapsKnown, 'erhoben, aber nichts fehlt');
  Assert.AreEqual(0, mStatus.IndexGapCount);
end;

procedure TCoreIndexGapStatusTests.ReportListsAllGaps;
var
  mReport: string;
  mIndex: Integer;
begin
  for mIndex := 1 to 60 do
  begin
    AddUnit(Format('Nutzer%d', [mIndex]), False, TArray<string>.Create(Format('Fehlt%d', [mIndex])));
  end;
  mReport := FStatus.Report(FIndex, nil, Default(TLibraryNameStage));
  for mIndex := 1 to 60 do
  begin
    Assert.IsTrue(Pos(Format('`Fehlt%d`', [mIndex]), mReport) > 0, Format('Fehlt%d im Bericht', [mIndex]));
  end;
end;

procedure TCoreIndexGapStatusTests.ReportResolvesNamespaces;
var
  mReport: string;
begin
  AddUnit('Haupt', False, TArray<string>.Create('Forms', 'Fehlt'));
  AddUnit('Vcl.Forms', True, nil);
  mReport := FStatus.Report(FIndex, TArray<string>.Create('Vcl'), Default(TLibraryNameStage));
  Assert.IsTrue(Pos('`Fehlt`', mReport) > 0, 'Fehlt steht drin');
  Assert.AreEqual(0, Pos('`Forms`', mReport), 'Forms über den Namensraum gefunden');
end;

procedure TCoreIndexGapStatusTests.ReportWithoutIndexIsEmpty;
begin
  Assert.AreEqual('', FStatus.Report(nil, nil, Default(TLibraryNameStage)));
end;

procedure TCoreIndexGapStatusTests.ReportNamesTheLibraryNameIndex;
begin
  AddUnit('Nutzer', False, TArray<string>.Create('Fehlt'));
  Assert.Contains(FStatus.Report(FIndex, nil, TLibraryNameStage.Make(TLibraryNameState.Ready, 5, 77)), '77');
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreIndexGapStatusTests);

end.
