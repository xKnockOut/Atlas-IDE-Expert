/// <summary>Anfragen des Gliederungsfensters: Befehl, Argumente und Antwort.</summary>
unit Atlas.IDE.Editor.Outline.Hosting.Requests.Tests;

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.IDE.Editor.Outline.Contract;

type
  /// <summary>Ein Serverbefehl, der seine Antwort erst auf Zuruf liefert.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineRequestsTests = class
  private
    FCommand: string;
    FArguments: string;
    FTaken: string;
    FDone: TProc<string>;
    /// <summary>Merkt Befehl, Argumente und den Rückruf der Antwort.</summary>
    function Run: TAtlasOutlineRunCommand;
    /// <summary>Merkt die weitergegebene Antwort.</summary>
    function Take: TProc<string>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Beide Anfragen nennen Befehl und Argumente und geben die Antwort weiter.</summary>
    [Test]
    procedure SendsCommandAndTakesAnswer;
    /// <summary>Was beim Freigeben noch unterwegs ist, kommt nicht mehr an.</summary>
    [Test]
    procedure AnswerAfterFreeIsDropped;
    /// <summary>Ohne Serverbefehle fragt das Fenster nicht.</summary>
    [Test]
    procedure WithoutServiceNotAvailable;
  end;

implementation

uses
  Atlas.IDE.Editor.Outline.Hosting.Requests;

{ TAtlasOutlineRequestsTests }

procedure TAtlasOutlineRequestsTests.Setup;
begin
  FTaken := '';
end;

procedure TAtlasOutlineRequestsTests.TearDown;
begin
  FDone := nil;
  FCommand := '';
  FArguments := '';
  FTaken := '';
end;

function TAtlasOutlineRequestsTests.Run: TAtlasOutlineRunCommand;
begin
  Result :=
    procedure(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>)
    begin
      FCommand := ACommand;
      FArguments := AArgumentsJson;
      FDone := ADone;
    end;
end;

function TAtlasOutlineRequestsTests.Take: TProc<string>;
begin
  Result :=
    procedure(AText: string)
    begin
      FTaken := AText;
    end;
end;

procedure TAtlasOutlineRequestsTests.SendsCommandAndTakesAnswer;
var
  mRequests: TAtlasOutlineRequests;
begin
  mRequests := TAtlasOutlineRequests.Create(Run());
  try
    Assert.IsTrue(mRequests.Available);
    mRequests.UnitCalls('C:\Src\A.pas', Take());
    Assert.AreEqual('atlas.server.unitCalls', FCommand);
    Assert.IsFalse(FArguments.Contains('TForm'));
    FDone('eins');
    Assert.AreEqual('eins', FTaken);
    mRequests.InheritedMembers('C:\Src\A.pas', 'TForm1', Take());
    Assert.AreEqual('atlas.server.inheritedMembers', FCommand);
    Assert.IsTrue(FArguments.Contains('"TForm1"'), FArguments);
    FDone('zwei');
    Assert.AreEqual('zwei', FTaken);
  finally
    mRequests.Free;
  end;
end;

procedure TAtlasOutlineRequestsTests.AnswerAfterFreeIsDropped;
var
  mRequests: TAtlasOutlineRequests;
begin
  mRequests := TAtlasOutlineRequests.Create(Run());
  try
    mRequests.UnitCalls('C:\Src\A.pas', Take());
  finally
    mRequests.Free;
  end;
  FDone('zu spät');
  Assert.AreEqual('', FTaken);
end;

procedure TAtlasOutlineRequestsTests.WithoutServiceNotAvailable;
var
  mRequests: TAtlasOutlineRequests;
begin
  mRequests := TAtlasOutlineRequests.Create(nil);
  try
    Assert.IsFalse(mRequests.Available);
  finally
    mRequests.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineRequestsTests);

end.
