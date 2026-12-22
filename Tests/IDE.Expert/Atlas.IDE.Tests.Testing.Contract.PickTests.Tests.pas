/// <summary>Tests der Auswahlliste „Tests wählen“: Suche, Obergrenze und Mehrfachauswahl.</summary>
/// <remarks>Gewählte Tests stehen vorn, und wer sucht, verliert seine Auswahl nicht.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.PickTests.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Contract.PickTests;

type
  /// <summary>Tests von TAtlasTestPickList.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestPickListTests = class
  private
    FList: TAtlasTestPickList;
    /// <summary>Gezeigte Tests zum Suchtext AFilter, höchstens AMax, durch Komma getrennt.</summary>
    function ShownText(const AFilter: string; AMax: Integer): string;
  public
    /// <summary>Drei Tests aus zwei Units.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Felder leeren.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der volle Name zerfällt in Unit und Fixture.Methode.</summary>
    [Test]
    procedure RowSplitsTheName;
    /// <summary>Ohne Suchtext stehen alle Tests da.</summary>
    [Test]
    procedure EmptyFilterShowsAll;
    /// <summary>Jedes Wort muss vorkommen, Schreibweise und Reihenfolge zählen nicht.</summary>
    [Test]
    procedure EveryWordMustMatch;
    /// <summary>Gewählte Tests stehen vorn.</summary>
    [Test]
    procedure ChosenComeFirst;
    /// <summary>Die Obergrenze kürzt die Liste, die Zahl der Treffer bleibt bekannt.</summary>
    [Test]
    procedure LimitKeepsTheTotal;
    /// <summary>Wählen und Abwählen ohne Doppelte.</summary>
    [Test]
    procedure ChooseAndRelease;
    /// <summary>Eine Verknüpfung zu einem Test, den es hier nicht gibt, bleibt gewählt.</summary>
    [Test]
    procedure UnknownNamesStayChosen;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Tests;

function TAtlasTestPickListTests.ShownText(const AFilter: string; AMax: Integer): string;
var
  mNames: TArray<string>;
  mIndex, mTotal: Integer;
begin
  mNames := nil;
  for mIndex in FList.Shown(AFilter, AMax, mTotal) do
  begin
    mNames := mNames + [FList.Rows[mIndex].Test];
  end;
  Result := string.Join(',', mNames) + '|' + IntToStr(mTotal);
end;

procedure TAtlasTestPickListTests.Setup;
begin
  FList := Default(TAtlasTestPickList);
  FList.Rows := TArray<TAtlasTestPickRow>.Create(
    TAtlasTestPickRow.Make('Laden.Tests.TLadenTests.OhneDatei', TAtlasNamedTestState.Passed),
    TAtlasTestPickRow.Make('Laden.Tests.TLadenTests.MitDatei', TAtlasNamedTestState.Failed),
    TAtlasTestPickRow.Make('Kasse.Tests.TKasseTests.Summe', TAtlasNamedTestState.NotRun));
end;

procedure TAtlasTestPickListTests.TearDown;
begin
  FList := Default(TAtlasTestPickList);
end;

procedure TAtlasTestPickListTests.RowSplitsTheName;
begin
  Assert.AreEqual('Laden.Tests', FList.Rows[0].UnitName);
  Assert.AreEqual('TLadenTests.OhneDatei', FList.Rows[0].Test);
  Assert.AreEqual('A.B', TAtlasTestPickRow.Make('A.B', TAtlasNamedTestState.NotRun).Test);
  Assert.AreEqual('', TAtlasTestPickRow.Make('A.B', TAtlasNamedTestState.NotRun).UnitName);
end;

procedure TAtlasTestPickListTests.EmptyFilterShowsAll;
begin
  Assert.AreEqual('TLadenTests.OhneDatei,TLadenTests.MitDatei,TKasseTests.Summe|3', ShownText('  ', 10));
end;

procedure TAtlasTestPickListTests.EveryWordMustMatch;
begin
  Assert.AreEqual('TLadenTests.OhneDatei|1', ShownText('ohne LADEN', 10));
  Assert.AreEqual('|0', ShownText('ohne kasse', 10));
end;

procedure TAtlasTestPickListTests.ChosenComeFirst;
begin
  FList.Choose('kasse.tests.tkassetests.summe', True);
  Assert.AreEqual('TKasseTests.Summe,TLadenTests.OhneDatei,TLadenTests.MitDatei|3', ShownText('', 10));
end;

procedure TAtlasTestPickListTests.LimitKeepsTheTotal;
begin
  FList.Choose('Kasse.Tests.TKasseTests.Summe', True);
  Assert.AreEqual('TKasseTests.Summe,TLadenTests.OhneDatei|3', ShownText('', 2));
end;

procedure TAtlasTestPickListTests.ChooseAndRelease;
begin
  FList.Choose('Kasse.Tests.TKasseTests.Summe', True);
  FList.Choose('KASSE.Tests.TKasseTests.Summe', True);
  Assert.AreEqual(1, Integer(Length(FList.Chosen)));
  Assert.IsTrue(FList.IsChosen('Kasse.Tests.TKasseTests.Summe'));
  FList.Choose('kasse.Tests.TKasseTests.Summe', False);
  Assert.AreEqual(0, Integer(Length(FList.Chosen)));
  Assert.IsFalse(FList.IsChosen('Kasse.Tests.TKasseTests.Summe'));
end;

procedure TAtlasTestPickListTests.UnknownNamesStayChosen;
begin
  FList.Chosen := TArray<string>.Create('Weg.Tests.TWegTests.Alt');
  FList.Choose('Kasse.Tests.TKasseTests.Summe', True);
  Assert.AreEqual('Weg.Tests.TWegTests.Alt,Kasse.Tests.TKasseTests.Summe', string.Join(',', FList.Chosen));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestPickListTests);

end.
