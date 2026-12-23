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
    /// <summary>Auch eine Ableitung, die sich anlegen lässt, kennt keine Pfade und keine Variablen.</summary>
    [Test]
    procedure KnowsNoPaths;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  System.SysUtils,
  Atlas.Common.Projects.Contract,
  Atlas.Linux.Projects.Adapters.DelphiInstallation;

type
  /// <summary>Installation, die ohne Prüfung der Version entsteht.</summary>
  TUncheckedInstallation = class(TDelphiInstallation)
  public
    /// <summary>Ohne Version; der geerbte Konstruktor endet unter Linux immer mit EProjectError.</summary>
    constructor Create;
  end;

{ TUncheckedInstallation }

constructor TUncheckedInstallation.Create;
begin
  // Kein inherited: Es gibt keine Version, die der geerbte Konstruktor annähme.
end;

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

procedure TLinuxDelphiInstallationTests.KnowsNoPaths;
var
  mInstallation: TUncheckedInstallation;
begin
  mInstallation := TUncheckedInstallation.Create;
  try
    Assert.AreEqual('', mInstallation.Version);
    Assert.AreEqual(0, Integer(Length(mInstallation.LibraryPaths('Win32'))));
    Assert.AreEqual(0, Integer(Length(mInstallation.BrowsingPaths('Win64'))));
    Assert.AreEqual(0, Integer(Length(mInstallation.Variables)));
  finally
    mInstallation.Free;
  end;
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxDelphiInstallationTests);
{$ENDIF}

end.
