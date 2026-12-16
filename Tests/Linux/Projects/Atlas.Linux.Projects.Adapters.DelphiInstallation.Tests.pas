unit Atlas.Linux.Projects.Adapters.DelphiInstallation.Tests;

// Tests für TDelphiInstallation unter Linux (#3990): Ohne RAD Studio gibt es keine Version, keine neueste
// Installation, und eine bestimmte Version anzufordern ist ein EProjectError mit ihrem Namen. Die Tests laufen im
// FPC-Lauf (Tools/Linux/FpcTests.txt); unter Windows ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinuxDelphiInstallationTests = class
  public
    [Test]
    procedure NoVersionsAndNoLatest;
    /// <summary>Die Meldung nennt die angeforderte Version.</summary>
    [Test]
    procedure CreateRaisesProjectError;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  System.SysUtils,
  Atlas.Common.Projects.Contract,
  Atlas.Linux.Projects.Adapters.DelphiInstallation;

{ TLinuxDelphiInstallationTests }

procedure TLinuxDelphiInstallationTests.NoVersionsAndNoLatest;
begin
  Assert.AreEqual(0, Integer(Length(TDelphiInstallation.Versions)));
  Assert.IsTrue(TDelphiInstallation.Latest = nil);
end;

procedure TLinuxDelphiInstallationTests.CreateRaisesProjectError;
var
  mMessage: string;
begin
  mMessage := '';
  try
    TDelphiInstallation.Create('23.0').Free;
  except
    on E: EProjectError do
      mMessage := E.Message;
  end;
  Assert.IsTrue(mMessage.Contains('23.0'), mMessage);
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxDelphiInstallationTests);
{$ENDIF}

end.
