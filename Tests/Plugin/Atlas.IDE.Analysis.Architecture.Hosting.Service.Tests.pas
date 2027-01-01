/// <summary>Tests des Dienstes „Atlas-Architektur“ (TAtlasIdeArchitecture) ohne IDE: Ein Fenster legt hier niemand an.</summary>
unit Atlas.IDE.Analysis.Architecture.Hosting.Service.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Analysis.Architecture.Hosting.Service;

type
  /// <summary>Der Dienst gehört seinem Besitzer und fragt ohne Fenster nicht.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasIdeArchitectureTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Gesendete Befehle.</summary>
    FSent: Integer;
    /// <summary>Prüfling.</summary>
    FService: TAtlasIdeArchitecture;
    /// <summary>Zählt die Befehle.</summary>
    function Run(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
    /// <summary>Neuer Dienst mit den Diensten des Tests.</summary>
    function NewService: TAtlasIdeArchitecture;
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
  Atlas.IDE.Analysis.Architecture.Providers.Protocol;

procedure TAtlasIdeArchitectureTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FSent := 0;
  FService := NewService;
end;

procedure TAtlasIdeArchitectureTests.TearDown;
begin
  FreeAndNil(FService);
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

function TAtlasIdeArchitectureTests.Run(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Inc(FSent);
  Result := True;
end;

function TAtlasIdeArchitectureTests.NewService: TAtlasIdeArchitecture;
var
  mServices: TAtlasArchitectureServices;
begin
  mServices := Default(TAtlasArchitectureServices);
  mServices.Run := Run;
  mServices.Protocol := TAtlasArchitectureProtocol.Create;
  mServices.ReadGrouping :=
    procedure(out AResolution: Double; out AShowSlider: Boolean)
    begin
      AResolution := 1;
      AShowSlider := False;
    end;
  Result := TAtlasIdeArchitecture.Create(mServices);
end;

procedure TAtlasIdeArchitectureTests.WithoutWindowNothingIsAsked;
begin
  FService.ApplySettings;
  FService.ThemeChanged;
  Assert.AreEqual(0, FSent, 'gesendet');
end;

procedure TAtlasIdeArchitectureTests.ServicesAreIndependent;
var
  mOther: TAtlasIdeArchitecture;
begin
  mOther := NewService;
  mOther.Free;
  FService.ApplySettings;
  Assert.AreEqual(0, FSent, 'gesendet');
end;

end.
