unit Atlas.Common.Query.Messages.Tests;

// Tests der Meldungsvorlagen gespeicherter Abfragen: Platzhalter finden und füllen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TQueryMessagesTests = class
  public
    /// <summary>Namen in Klammern in ihrer Reihenfolge; eine offene Klammer zählt nicht.</summary>
    [Test]
    procedure PlaceholdersInOrder;
    /// <summary>{query} und {path} werden ersetzt, unbekannte Platzhalter bleiben stehen.</summary>
    [Test]
    procedure FillsQueryAndPath;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Query.Contract,
  Atlas.Common.Query.Messages;

{ TQueryMessagesTests }

procedure TQueryMessagesTests.PlaceholdersInOrder;
begin
  Assert.AreEqual('name line', string.Join(' ', TQueryMessages.Placeholders('{name} in {line}, {x')));
  Assert.AreEqual(0, Integer(Length(TQueryMessages.Placeholders('ohne'))));
end;

procedure TQueryMessagesTests.FillsQueryAndPath;
var
  mResult: TQueryResult;
  mRow: TQueryRow;
begin
  mResult := Default(TQueryResult);
  mResult.Query := 'classes';
  mRow := Default(TQueryRow);
  mRow.Path := 'Src/A.pas';
  Assert.AreEqual('classes: Src/A.pas {foo}', TQueryMessages.Message(mResult, '{query}: {Path} {foo}', mRow));
end;

initialization
  TDUnitX.RegisterTestFixture(TQueryMessagesTests);

end.
