unit Atlas.IDE.SelfTest.Adapters.FaultPlan.Tests;

// Tests für den Vorrat an Störungen (#4013): Art und Name entscheiden, Anzahl wird verbraucht, zwischen zwei Störungen
// einer Funktion liegt genug Zeit für die Sicherungen, eine zurückgehaltene Serverantwort ist ein Zeitfenster.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.IDE.Base.Foundation.FaultInjection,
  Atlas.IDE.SelfTest.Adapters.FaultPlan;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasFaultPlanTests = class
  private
    FNow: Int64;
    FPlan: TAtlasFaultPlan;
    FInjection: IAtlasFaultInjection;
    /// <summary>Nimmt die Störung AKind für AName jetzt.</summary>
    function Takes(AKind: TAtlasFaultKind; const AName: string): Boolean;
    /// <summary>Legt eine Störung in den Vorrat.</summary>
    procedure AddFault(AKind: TAtlasFaultKind; const AName: string; AMs, ACount: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ein leerer Vorrat gibt nichts her.</summary>
    [Test]
    procedure EmptyPlanHasNothing;
    /// <summary>Nur die passende Art und der passende Name nehmen die Störung; Groß- und Kleinschreibung ist gleich.
    /// </summary>
    [Test]
    procedure KindAndNameDecide;
    /// <summary>Eine Datenquelle wirft so oft wie verlangt, ohne Pause.</summary>
    [Test]
    procedure ProviderThrowsCountTimes;
    /// <summary>Zwischen zwei Ausnahmen einer Funktion liegt mehr als eine Sekunde: Die Sicherung zählt gleiche Fehler
    /// innerhalb einer Sekunde nur einmal.</summary>
    [Test]
    procedure FeatureThrowsAreSpaced;
    /// <summary>Nach einem Hänger wartet der nächste, bis der vorige vorbei ist.</summary>
    [Test]
    procedure StallsWaitForThePreviousOne;
    /// <summary>Die Störung trägt ihre Dauer.</summary>
    [Test]
    procedure StallCarriesItsDuration;
    /// <summary>Eine zurückgehaltene Antwort gilt ab dem Auslösen für ihre Dauer und nennt den Rest.</summary>
    [Test]
    procedure ServerStallIsATimeWindow;
    /// <summary>EndStall beendet das Zeitfenster und lässt die anderen Störungen stehen.</summary>
    [Test]
    procedure EndStallKeepsTheOthers;
    /// <summary>Clear verwirft alles.</summary>
    [Test]
    procedure ClearDropsEverything;
    /// <summary>Anzahl 0 zählt als eine Störung.</summary>
    [Test]
    procedure CountZeroMeansOnce;
    /// <summary>Zwei Störungen für verschiedene Namen stehen sich nicht im Weg.</summary>
    [Test]
    procedure FaultsForDifferentNamesAreIndependent;
  end;

implementation

{ TAtlasFaultPlanTests }

procedure TAtlasFaultPlanTests.Setup;
begin
  FNow := 1000;
  FPlan := TAtlasFaultPlan.Create(
    function: Int64
    begin
      Result := FNow;
    end);
  FInjection := FPlan;
end;

procedure TAtlasFaultPlanTests.TearDown;
begin
  FInjection := nil;
  FPlan := nil;
end;

function TAtlasFaultPlanTests.Takes(AKind: TAtlasFaultKind; const AName: string): Boolean;
var
  mFault: TAtlasFault;
begin
  Result := FInjection.Take(AKind, AName, mFault);
end;

procedure TAtlasFaultPlanTests.AddFault(AKind: TAtlasFaultKind; const AName: string; AMs, ACount: Integer);
var
  mFault: TAtlasFault;
begin
  mFault := Default(TAtlasFault);
  mFault.Kind := AKind;
  mFault.Name := AName;
  mFault.Ms := AMs;
  mFault.Count := ACount;
  FPlan.Add(mFault);
end;

procedure TAtlasFaultPlanTests.EmptyPlanHasNothing;
var
  mKind: TAtlasFaultKind;
begin
  for mKind := Low(TAtlasFaultKind) to High(TAtlasFaultKind) do
  begin
    Assert.IsFalse(Takes(mKind, ''));
  end;
end;

procedure TAtlasFaultPlanTests.KindAndNameDecide;
begin
  AddFault(TAtlasFaultKind.TimerThrow, 'DesignerBar', 0, 1);
  Assert.IsFalse(Takes(TAtlasFaultKind.TimerStall, 'DesignerBar'));
  Assert.IsFalse(Takes(TAtlasFaultKind.TimerThrow, 'Hover'));
  Assert.IsTrue(Takes(TAtlasFaultKind.TimerThrow, 'designerbar'));
  Assert.IsFalse(Takes(TAtlasFaultKind.TimerThrow, 'DesignerBar'));
end;

procedure TAtlasFaultPlanTests.ProviderThrowsCountTimes;
begin
  AddFault(TAtlasFaultKind.ProviderThrow, 'Snippets', 0, 3);
  Assert.IsTrue(Takes(TAtlasFaultKind.ProviderThrow, 'Snippets'));
  Assert.IsTrue(Takes(TAtlasFaultKind.ProviderThrow, 'Snippets'));
  Assert.IsTrue(Takes(TAtlasFaultKind.ProviderThrow, 'Snippets'));
  Assert.IsFalse(Takes(TAtlasFaultKind.ProviderThrow, 'Snippets'));
end;

procedure TAtlasFaultPlanTests.FeatureThrowsAreSpaced;
begin
  AddFault(TAtlasFaultKind.TimerThrow, 'DesignerBar', 0, 2);
  Assert.IsTrue(Takes(TAtlasFaultKind.TimerThrow, 'DesignerBar'));
  FNow := FNow + 1000;
  Assert.IsFalse(Takes(TAtlasFaultKind.TimerThrow, 'DesignerBar'));
  FNow := FNow + 100;
  Assert.IsTrue(Takes(TAtlasFaultKind.TimerThrow, 'DesignerBar'));
end;

procedure TAtlasFaultPlanTests.StallsWaitForThePreviousOne;
begin
  AddFault(TAtlasFaultKind.TimerStall, 'DesignerBar', 2500, 2);
  Assert.IsTrue(Takes(TAtlasFaultKind.TimerStall, 'DesignerBar'));
  FNow := FNow + 2500;
  Assert.IsFalse(Takes(TAtlasFaultKind.TimerStall, 'DesignerBar'));
  FNow := FNow + 1100;
  Assert.IsTrue(Takes(TAtlasFaultKind.TimerStall, 'DesignerBar'));
end;

procedure TAtlasFaultPlanTests.StallCarriesItsDuration;
var
  mFault: TAtlasFault;
begin
  AddFault(TAtlasFaultKind.TimerStall, 'DesignerBar', 2500, 1);
  Assert.IsTrue(FInjection.Take(TAtlasFaultKind.TimerStall, 'DesignerBar', mFault));
  Assert.AreEqual(2500, mFault.Ms);
end;

procedure TAtlasFaultPlanTests.ServerStallIsATimeWindow;
var
  mFault: TAtlasFault;
begin
  AddFault(TAtlasFaultKind.ServerStall, '', 5000, 1);
  Assert.IsTrue(FInjection.Take(TAtlasFaultKind.ServerStall, '', mFault));
  Assert.AreEqual(5000, mFault.Ms);
  FNow := FNow + 4000;
  Assert.IsTrue(FInjection.Take(TAtlasFaultKind.ServerStall, '', mFault));
  Assert.AreEqual(1000, mFault.Ms);
  FNow := FNow + 1000;
  Assert.IsFalse(FInjection.Take(TAtlasFaultKind.ServerStall, '', mFault));
end;

procedure TAtlasFaultPlanTests.EndStallKeepsTheOthers;
begin
  AddFault(TAtlasFaultKind.ServerStall, '', 5000, 1);
  AddFault(TAtlasFaultKind.ProviderThrow, 'Snippets', 0, 1);
  FPlan.EndStall;
  Assert.IsFalse(Takes(TAtlasFaultKind.ServerStall, ''));
  Assert.IsTrue(Takes(TAtlasFaultKind.ProviderThrow, 'Snippets'));
end;

procedure TAtlasFaultPlanTests.ClearDropsEverything;
begin
  AddFault(TAtlasFaultKind.ServerStall, '', 5000, 1);
  AddFault(TAtlasFaultKind.ProviderThrow, 'Snippets', 0, 1);
  FPlan.Clear;
  Assert.IsFalse(Takes(TAtlasFaultKind.ServerStall, ''));
  Assert.IsFalse(Takes(TAtlasFaultKind.ProviderThrow, 'Snippets'));
end;

procedure TAtlasFaultPlanTests.CountZeroMeansOnce;
begin
  AddFault(TAtlasFaultKind.ProviderThrow, 'Snippets', 0, 0);
  Assert.IsTrue(Takes(TAtlasFaultKind.ProviderThrow, 'Snippets'));
  Assert.IsFalse(Takes(TAtlasFaultKind.ProviderThrow, 'Snippets'));
end;

procedure TAtlasFaultPlanTests.FaultsForDifferentNamesAreIndependent;
begin
  AddFault(TAtlasFaultKind.TimerThrow, 'DesignerBar', 0, 2);
  AddFault(TAtlasFaultKind.TimerThrow, 'Hover', 0, 1);
  Assert.IsTrue(Takes(TAtlasFaultKind.TimerThrow, 'DesignerBar'));
  Assert.IsTrue(Takes(TAtlasFaultKind.TimerThrow, 'Hover'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFaultPlanTests);

end.
