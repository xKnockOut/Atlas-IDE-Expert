/// <summary>Tests für die Namen in issues.notify.scope (#2435, #2461).</summary>
unit Atlas.IDE.Tracker.Framework.Notify.Names.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Lesen, Schreiben und Übersetzen der alten Werte.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueNotifyNamesTests = class
  public
    /// <summary>Liest eine Liste ohne Rücksicht auf Trennzeichen, Schreibung und Reihenfolge.</summary>
    [Test]
    procedure ReadsList;
    /// <summary>Schreibt in fester Reihenfolge.</summary>
    [Test]
    procedure WritesInFixedOrder;
    /// <summary>Leer heißt nichts, nur Unbekanntes heißt Vorgabe.</summary>
    [Test]
    procedure EmptyIsNothingUnknownIsDefault;
    /// <summary>Werte bis 2.5 bleiben gültig.</summary>
    [Test]
    procedure OldValuesStayValid;
    /// <summary>Alte Namen gelten auch in einer Liste; dort meint „watched“ nur die beobachteten.</summary>
    [Test]
    procedure OldNamesInsideList;
  end;

implementation

uses
  Atlas.IDE.Tracker.Framework.Notify.Contract,
  Atlas.IDE.Tracker.Framework.Notify.Names;

{ TAtlasIssueNotifyNamesTests }

procedure TAtlasIssueNotifyNamesTests.ReadsList;
begin
  Assert.AreEqual<TAtlasIssueNotifyParts>([TAtlasIssueNotifyPart.Assigned, TAtlasIssueNotifyPart.Starred],
    TAtlasIssueNotifyNames.Parse(' Starred; ASSIGNED,starred, egal'));
  Assert.AreEqual<TAtlasIssueNotifyParts>([Low(TAtlasIssueNotifyPart)..High(TAtlasIssueNotifyPart)],
    TAtlasIssueNotifyNames.Parse('assigned,created,starred,mentioned'));
end;

procedure TAtlasIssueNotifyNamesTests.WritesInFixedOrder;
begin
  Assert.AreEqual('created,mentioned',
    TAtlasIssueNotifyNames.Text([TAtlasIssueNotifyPart.Mentioned, TAtlasIssueNotifyPart.Created]));
  Assert.AreEqual('', TAtlasIssueNotifyNames.Text([]));
  Assert.AreEqual('assigned,starred', TAtlasIssueNotifyNames.Normalize('starred , Assigned'));
end;

procedure TAtlasIssueNotifyNamesTests.EmptyIsNothingUnknownIsDefault;
begin
  Assert.AreEqual('', TAtlasIssueNotifyNames.Normalize(''));
  Assert.AreEqual('', TAtlasIssueNotifyNames.Normalize('  '));
  Assert.AreEqual(TAtlasIssueNotifyNames.cDefault, TAtlasIssueNotifyNames.Normalize('alles'));
end;

procedure TAtlasIssueNotifyNamesTests.OldValuesStayValid;
begin
  Assert.AreEqual('assigned', TAtlasIssueNotifyNames.Normalize('assigned'));
  Assert.AreEqual(TAtlasIssueNotifyNames.cDefault, TAtlasIssueNotifyNames.Normalize('assignedOrCreated'));
  Assert.AreEqual('assigned,created,starred,mentioned', TAtlasIssueNotifyNames.Normalize(' WATCHED '));
end;

procedure TAtlasIssueNotifyNamesTests.OldNamesInsideList;
begin
  Assert.AreEqual('assigned,starred', TAtlasIssueNotifyNames.Normalize('assigned,watched'));
  Assert.AreEqual('assigned,created,mentioned', TAtlasIssueNotifyNames.Normalize('assignedOrCreated,mentioned'));
  Assert.AreEqual('assigned,created,starred', TAtlasIssueNotifyNames.Normalize('starred; ASSIGNEDORCREATED'));
  // Nur alte Namen: wie allein stehend.
  Assert.AreEqual('assigned,created,starred,mentioned', TAtlasIssueNotifyNames.Normalize('assignedOrCreated,watched'));
  Assert.AreEqual('assigned,created,starred,mentioned', TAtlasIssueNotifyNames.Normalize('watched,'));
  Assert.AreEqual(TAtlasIssueNotifyNames.cDefault, TAtlasIssueNotifyNames.Normalize('assignedOrCreated, egal'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueNotifyNamesTests);

end.
