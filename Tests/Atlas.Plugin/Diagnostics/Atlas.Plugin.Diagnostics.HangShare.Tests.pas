unit Atlas.Plugin.Diagnostics.HangShare.Tests;

// Anteil der Funktionen an einem Hänger (#4009): Folgen von Blicken des Einfrier-Wächters, wie sie ein Hänger der IDE,
// einer Funktion oder beider nacheinander ergibt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.HangShare;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasHangShareTests = class
  private const
    /// <summary>Beginn der Hänger.</summary>
    cStart = 1000;
    /// <summary>Abstand der Blicke.</summary>
    cStep = 25;
  private
    FShare: TAtlasHangShare;
    FAt: Int64;
    /// <summary>Läuft die Funktion bei den nächsten Blicken in einem Befehl des Benutzers?</summary>
    FCommand: Boolean;
    /// <summary>So viele Blicke AFeature (Name aus dem Protokoll); '' = keine Funktion läuft.</summary>
    procedure Runs(const AFeature: string; ALooks: Integer);
    /// <summary>Funktion mit dem größten Anteil und ihre Zeit als „Name ms“, wenn der Hänger ATailMs nach dem letzten
    /// Blick endet; '' ohne.</summary>
    function Blamed(ATailMs: Integer = 0): string;
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure HangOfTheIdeBlamesNobody;
    /// <summary>Acht Sekunden der IDE, dazwischen einen Blick lang eine Funktion: Nur diese Zeit ist ihre.</summary>
    [Test]
    procedure ShortFeatureDoesNotCarryTheIde;
    /// <summary>Beginnt die Funktion erst spät, zählt ihre ganze Zeit.</summary>
    [Test]
    procedure LateFeatureIsFound;
    [Test]
    procedure LongestFeatureWins;
    /// <summary>Unterbrochene Zeit derselben Funktion zählt zusammen.</summary>
    [Test]
    procedure TimeOfAFeatureAddsUp;
    [Test]
    procedure TimeAfterTheLastLookCounts;
    /// <summary>Lief die Funktion den größeren Teil ihrer Zeit in einem Befehl, gehört der Hänger zu ihm.</summary>
    [Test]
    procedure MostOfTheTimeDecidesAboutTheCommand;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract;

{ TAtlasHangShareTests }

procedure TAtlasHangShareTests.Setup;
begin
  FAt := cStart;
  FCommand := False;
  FShare := TAtlasHangShare.StartedAt(cStart);
end;

procedure TAtlasHangShareTests.Runs(const AFeature: string; ALooks: Integer);
var
  mFeature: TAtlasFeature;
  mIndex: Integer;
begin
  mFeature := TAtlasFeature.Outline;
  if AFeature = 'Problems' then
  begin
    mFeature := TAtlasFeature.Problems;
  end;
  for mIndex := 1 to ALooks do
  begin
    Inc(FAt, cStep);
    FShare.Look(AFeature <> '', mFeature, FCommand, FAt);
  end;
end;

function TAtlasHangShareTests.Blamed(ATailMs: Integer): string;
var
  mFeature: TAtlasFeature;
  mMs: Int64;
begin
  Result := '';
  if FShare.Largest(FAt + ATailMs, mFeature, mMs) then
  begin
    Result := 'Outline ';
    if mFeature = TAtlasFeature.Problems then
    begin
      Result := 'Problems ';
    end;
    Result := Result + IntToStr(mMs);
  end;
end;

procedure TAtlasHangShareTests.HangOfTheIdeBlamesNobody;
begin
  Runs('', 40);
  Assert.AreEqual('', Blamed(20));
end;

procedure TAtlasHangShareTests.ShortFeatureDoesNotCarryTheIde;
begin
  Runs('', 19);
  Runs('Outline', 1);
  Runs('', 300);
  Assert.AreEqual('Outline 25', Blamed);
end;

procedure TAtlasHangShareTests.LateFeatureIsFound;
begin
  Runs('', 20);
  Runs('Problems', 200);
  Assert.AreEqual('Problems 5000', Blamed);
end;

procedure TAtlasHangShareTests.LongestFeatureWins;
begin
  Runs('Outline', 10);
  Runs('Problems', 30);
  Runs('Outline', 5);
  Assert.AreEqual('Problems 750', Blamed);
end;

procedure TAtlasHangShareTests.TimeOfAFeatureAddsUp;
begin
  Runs('Outline', 20);
  Runs('Problems', 30);
  Runs('', 10);
  Runs('Outline', 20);
  Assert.AreEqual('Outline 1000', Blamed);
end;

procedure TAtlasHangShareTests.TimeAfterTheLastLookCounts;
begin
  Runs('Outline', 4);
  Assert.AreEqual('Outline 110', Blamed(10));
end;

procedure TAtlasHangShareTests.MostOfTheTimeDecidesAboutTheCommand;
begin
  Runs('Outline', 10);
  Assert.IsFalse(FShare.MostlyCommand(TAtlasFeature.Outline), 'ohne Befehl');
  FCommand := True;
  Runs('Outline', 10);
  Assert.IsFalse(FShare.MostlyCommand(TAtlasFeature.Outline), 'genau die Hälfte');
  Assert.AreEqual('Outline 510', Blamed(10));
  Assert.IsTrue(FShare.MostlyCommand(TAtlasFeature.Outline), 'die Zeit nach dem letzten Blick zählt mit');
  Assert.IsFalse(FShare.MostlyCommand(TAtlasFeature.Problems));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHangShareTests);

end.
