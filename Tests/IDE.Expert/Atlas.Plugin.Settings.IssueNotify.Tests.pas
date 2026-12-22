/// <summary>Tests für die Namen in issues.notify.scope (#2435, #2461).</summary>
unit Atlas.Plugin.Settings.IssueNotify.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Lesen, Schreiben und Übersetzen der alten Werte.</summary>
  [TestFixture]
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
  end;

implementation

uses
  Atlas.Plugin.Settings.Contract.IssueNotify,
  Atlas.Plugin.Settings.IssueNotify;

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

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueNotifyNamesTests);

end.
