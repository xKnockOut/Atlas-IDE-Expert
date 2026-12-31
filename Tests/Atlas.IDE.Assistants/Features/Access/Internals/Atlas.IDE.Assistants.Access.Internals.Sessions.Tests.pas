unit Atlas.IDE.Assistants.Access.Internals.Sessions.Tests;

// Assistenten dieser IDE-Sitzung (#2616): Nummern in der Reihenfolge des Auftretens, gleiche Sitzung gleiche Nummer,
// unbekannte Herkunft ohne Nummer. Die Farben je Nummer prüft Atlas.IDE.Assistants.Access.Hosting.LogModel.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAssistantSessionsTests = class
  public
    [Test]
    procedure NumbersInOrderOfAppearance;
    [Test]
    procedure SameClientTwoSessionsAreTwoAssistants;
    [Test]
    procedure UnknownOriginHasNoNumber;
    [Test]
    procedure KnownDoesNotAdd;
  end;

implementation

uses
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.IDE.Assistants.Access.Internals.Sessions;

{ TAtlasAssistantSessionsTests }

procedure TAtlasAssistantSessionsTests.NumbersInOrderOfAppearance;
var
  mSessions: TAtlasAssistantSessions;
begin
  mSessions := TAtlasAssistantSessions.Create;
  try
    Assert.AreEqual(0, mSessions.IndexOf(TAtlasAssistantOrigin.Make('Assistent A', '3f2a')));
    Assert.AreEqual(1, mSessions.IndexOf(TAtlasAssistantOrigin.Make('Assistent B', 'a91b')));
    Assert.AreEqual(0, mSessions.IndexOf(TAtlasAssistantOrigin.Make('Assistent A', '3f2a')));
    Assert.AreEqual(2, Integer(mSessions.Count));
    Assert.AreEqual('Assistent B', mSessions.Origins[1].Client);
  finally
    mSessions.Free;
  end;
end;

procedure TAtlasAssistantSessionsTests.SameClientTwoSessionsAreTwoAssistants;
var
  mSessions: TAtlasAssistantSessions;
begin
  mSessions := TAtlasAssistantSessions.Create;
  try
    Assert.AreEqual(0, mSessions.IndexOf(TAtlasAssistantOrigin.Make('Assistent A', '3f2a')));
    Assert.AreEqual(1, mSessions.IndexOf(TAtlasAssistantOrigin.Make('Assistent A', '77c0')));
    // Erst nur die Sitzung, später mit Name: derselbe Assistent, der Name wird nachgetragen.
    Assert.AreEqual(2, mSessions.IndexOf(TAtlasAssistantOrigin.Make('', 'b001')));
    Assert.AreEqual(2, mSessions.IndexOf(TAtlasAssistantOrigin.Make('Assistent C', 'b001')));
    Assert.AreEqual('Assistent C', mSessions.Origins[2].Client);
  finally
    mSessions.Free;
  end;
end;

procedure TAtlasAssistantSessionsTests.UnknownOriginHasNoNumber;
var
  mSessions: TAtlasAssistantSessions;
begin
  mSessions := TAtlasAssistantSessions.Create;
  try
    Assert.AreEqual(-1, mSessions.IndexOf(Default(TAtlasAssistantOrigin)));
    Assert.AreEqual(0, Integer(mSessions.Count));
  finally
    mSessions.Free;
  end;
end;

procedure TAtlasAssistantSessionsTests.KnownDoesNotAdd;
var
  mSessions: TAtlasAssistantSessions;
begin
  mSessions := TAtlasAssistantSessions.Create;
  try
    Assert.AreEqual(-1, mSessions.Known(TAtlasAssistantOrigin.Make('Assistent A', '3f2a')));
    Assert.AreEqual(0, Integer(mSessions.Count));
    mSessions.IndexOf(TAtlasAssistantOrigin.Make('Assistent A', '3f2a'));
    Assert.AreEqual(0, mSessions.Known(TAtlasAssistantOrigin.Make('Assistent A', '3f2a')));
  finally
    mSessions.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAssistantSessionsTests);

end.
