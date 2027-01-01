/// <summary>Tests des Dienstes „Atlas-Hotspots“ (TAtlasIdeHotspots) ohne IDE: Ein Fenster legt hier niemand an.</summary>
unit Atlas.IDE.Analysis.Hotspots.Hosting.Service.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Analysis.Hotspots.Hosting.Service;

type
  /// <summary>Der Dienst gehört seinem Besitzer und fragt ohne Fenster nicht.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasIdeHotspotsTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Gesendete Befehle.</summary>
    FSent: Integer;
    /// <summary>Prüfling.</summary>
    FService: TAtlasIdeHotspots;
    /// <summary>Zählt die Befehle.</summary>
    function Run(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
    /// <summary>Neuer Dienst mit den Diensten des Tests.</summary>
    function NewService: TAtlasIdeHotspots;
  public
    /// <summary>Vorgaben der Einstellungen und Prüfling.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Freigeben und Einstellungen zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Einstellungen und Thema fragen den Server ohne Fenster nicht.</summary>
    [Test]
    procedure WithoutWindowNothingIsAsked;
    /// <summary>Ein zweiter Dienst lässt sich unabhängig vom ersten anlegen und freigeben.</summary>
    [Test]
    procedure ServicesAreIndependent;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Analysis.Hotspots.Contract,
  Atlas.IDE.Analysis.Hotspots.Providers.Protocol;

procedure TAtlasIdeHotspotsTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FSent := 0;
  FService := NewService;
end;

procedure TAtlasIdeHotspotsTests.TearDown;
begin
  FreeAndNil(FService);
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

function TAtlasIdeHotspotsTests.Run(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Inc(FSent);
  Result := True;
end;

function TAtlasIdeHotspotsTests.NewService: TAtlasIdeHotspots;
var
  mProtocol: IAtlasHotspotsProtocol;
begin
  mProtocol := TAtlasHotspotsProtocol.Create;
  Result := TAtlasIdeHotspots.Create(Run, mProtocol, nil);
end;

procedure TAtlasIdeHotspotsTests.WithoutWindowNothingIsAsked;
begin
  FService.ApplySettings;
  FService.ThemeChanged;
  Assert.AreEqual(0, FSent, 'gesendet');
end;

procedure TAtlasIdeHotspotsTests.ServicesAreIndependent;
var
  mOther: TAtlasIdeHotspots;
begin
  mOther := NewService;
  mOther.Free;
  FService.ApplySettings;
  Assert.AreEqual(0, FSent, 'gesendet');
end;

end.
