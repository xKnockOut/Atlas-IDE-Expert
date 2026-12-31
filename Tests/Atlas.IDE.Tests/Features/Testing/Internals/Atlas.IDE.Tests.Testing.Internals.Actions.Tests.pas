/// <summary>Tests der Befehlstabelle des Features Testing: Jede Aktion erreicht ihren Teil, ohne Eintrag geschieht
/// nichts.</summary>
unit Atlas.IDE.Tests.Testing.Internals.Actions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Internals.Actions;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestsActionsTests = class
  strict private
    FActions: TAtlasTestsActions;
    /// <summary>Ausgeführte Aktionen, je Aufruf mit Semikolon.</summary>
    FLog: string;
    /// <summary>Antwort der Sichtbarkeit.</summary>
    FOffered: Boolean;
    /// <summary>Hängt AText an FLog.</summary>
    procedure Note(const AText: string);
    /// <summary>Hängt „alle“ an FLog.</summary>
    procedure RunAll;
    /// <summary>Hängt „fehlgeschlagene“ an FLog.</summary>
    procedure RunFailed;
    /// <summary>Liefert FOffered.</summary>
    function Offered: Boolean;
  public
    /// <summary>Tabelle mit zwei Aktionen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Tabelle freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Execute ruft nur den Teil der verlangten Aktion.</summary>
    [Test]
    procedure ExecuteReachesOnlyItsAction;
    /// <summary>Die Sichtbarkeit wird bei jedem Aufruf neu gefragt.</summary>
    [Test]
    procedure VisibleAsksEveryTime;
    /// <summary>Eine Aktion ohne Sichtbarkeit wird immer angeboten.</summary>
    [Test]
    procedure ActionWithoutConditionIsAlwaysOffered;
    /// <summary>Eine Aktion ohne Eintrag ist nicht zu sehen und tut nichts.</summary>
    [Test]
    procedure MissingActionDoesNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Contract.Service;

{ TAtlasTestsActionsTests }

procedure TAtlasTestsActionsTests.Note(const AText: string);
begin
  FLog := FLog + AText + ';';
end;

procedure TAtlasTestsActionsTests.RunAll;
begin
  Note('alle');
end;

procedure TAtlasTestsActionsTests.RunFailed;
begin
  Note('fehlgeschlagene');
end;

function TAtlasTestsActionsTests.Offered: Boolean;
begin
  Result := FOffered;
end;

procedure TAtlasTestsActionsTests.Setup;
begin
  FLog := '';
  FOffered := False;
  FActions := TAtlasTestsActions.Create;
  FActions.Put(TAtlasTestsAction.RunAll, RunAll, Offered);
  FActions.Put(TAtlasTestsAction.RunFailed, RunFailed, nil);
end;

procedure TAtlasTestsActionsTests.TearDown;
begin
  FreeAndNil(FActions);
  FLog := '';
end;

procedure TAtlasTestsActionsTests.ExecuteReachesOnlyItsAction;
begin
  FActions.Execute(TAtlasTestsAction.RunFailed);
  Assert.AreEqual('fehlgeschlagene;', FLog);
  FActions.Execute(TAtlasTestsAction.RunAll);
  Assert.AreEqual('fehlgeschlagene;alle;', FLog);
end;

procedure TAtlasTestsActionsTests.VisibleAsksEveryTime;
begin
  Assert.IsFalse(FActions.Visible(TAtlasTestsAction.RunAll));
  FOffered := True;
  Assert.IsTrue(FActions.Visible(TAtlasTestsAction.RunAll));
end;

procedure TAtlasTestsActionsTests.ActionWithoutConditionIsAlwaysOffered;
begin
  Assert.IsTrue(FActions.Visible(TAtlasTestsAction.RunFailed));
end;

procedure TAtlasTestsActionsTests.MissingActionDoesNothing;
begin
  Assert.IsFalse(FActions.Visible(TAtlasTestsAction.MutateUnit));
  FActions.Execute(TAtlasTestsAction.MutateUnit);
  Assert.AreEqual('', FLog);
end;

end.
