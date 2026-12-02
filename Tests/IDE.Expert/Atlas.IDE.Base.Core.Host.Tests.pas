unit Atlas.IDE.Base.Core.Host.Tests;

// Tests zu TAtlasIdeHost (#1455, #3093): Meldungen und Registrierungsschlüssel über den Zugang zur IDE, den die
// Kompositionswurzel setzt; Dienste vor Install und nach Uninstall leer, Warnungen ohne Dienst in die Meldungsansicht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIdeHostTests = class
  private
    FLines: string;
    procedure UseRecordingIde;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutIdeMessagesAndKeyAreEmpty;
    [Test]
    procedure MessagesGoToTheIde;
    [Test]
    procedure WarningWithoutServicesIsAMessage;
    [Test]
    procedure InstalledServicesAreUsedUntilUninstall;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Host;

{ TIdeHostTests }

procedure TIdeHostTests.UseRecordingIde;
var
  mIde: TAtlasHostIde;
begin
  mIde := Default(TAtlasHostIde);
  mIde.Message :=
    procedure(AText: string)
    begin
      FLines := FLines + AText + '|';
    end;
  mIde.RegistryKey :=
    function: string
    begin
      Result := 'Software\Test\BDS';
    end;
  TAtlasHostIdeAccess.Use(mIde);
end;

procedure TIdeHostTests.TearDown;
begin
  TAtlasHostIdeAccess.Use(Default(TAtlasHostIde));
  TAtlasIdeHost.Uninstall;
  FLines := '';
end;

procedure TIdeHostTests.WithoutIdeMessagesAndKeyAreEmpty;
begin
  TAtlasIdeHost.Message('verloren');
  TAtlasIdeHost.Messages()('verloren');
  Assert.AreEqual('', TAtlasIdeHost.BaseRegistryKey);
  Assert.AreEqual('', FLines);
end;

procedure TIdeHostTests.MessagesGoToTheIde;
begin
  UseRecordingIde;
  TAtlasIdeHost.Message('eins');
  TAtlasIdeHost.Messages()('zwei');
  Assert.AreEqual('eins|zwei|', FLines);
  Assert.AreEqual('Software\Test\BDS', TAtlasIdeHost.BaseRegistryKey);
end;

procedure TIdeHostTests.WarningWithoutServicesIsAMessage;
begin
  UseRecordingIde;
  TAtlasIdeHost.Warning('achtung');
  Assert.AreEqual('achtung|', FLines);
  Assert.IsTrue(TAtlasIdeHost.RunningSession = nil, 'keine Sitzung');
  Assert.AreEqual(-1, TAtlasIdeHost.IndexedUnits);
end;

procedure TIdeHostTests.InstalledServicesAreUsedUntilUninstall;
var
  mServices: TAtlasHostServices;
begin
  UseRecordingIde;
  mServices := Default(TAtlasHostServices);
  mServices.Warning :=
    procedure(AText: string)
    begin
      FLines := FLines + 'W:' + AText + '|';
    end;
  mServices.IndexedUnits :=
    function: Integer
    begin
      Result := 42;
    end;
  TAtlasIdeHost.Install(mServices);
  TAtlasIdeHost.Warning('a');
  Assert.AreEqual(42, TAtlasIdeHost.IndexedUnits);
  TAtlasIdeHost.Uninstall;
  TAtlasIdeHost.Warning('b');
  Assert.AreEqual('W:a|b|', FLines);
  Assert.AreEqual(-1, TAtlasIdeHost.IndexedUnits);
end;

initialization
  TDUnitX.RegisterTestFixture(TIdeHostTests);

end.
