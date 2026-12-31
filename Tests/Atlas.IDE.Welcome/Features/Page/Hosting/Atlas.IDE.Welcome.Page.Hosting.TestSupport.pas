unit Atlas.IDE.Welcome.Page.Hosting.TestSupport;

// Gemeinsame Hilfen der Willkommens-Tests; setzt die Regeln der Ansichten wie die Shell (TAtlasWelcomeRules).

interface

uses
  System.Classes,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Welcome.Page.Contract;

type
  /// <summary>Bereich ohne Inhalt, der seine Aktualisierungen zählt.</summary>
  TTestSection = class(TAtlasWelcomeSectionFrame)
  public
    Updates: Integer;
    procedure UpdateContent; override;
  end;

/// <summary>Verzeichnis mit einem TTestSection-Bereich je Kennung.</summary>
function TestViews(const AIds: array of string): IAtlasWelcomeViews;

/// <summary>Bereich mit Titel „Titel &lt;Kennung&gt;“ an Reihenfolge und Spalte.</summary>
function Section(const AId: string; AOrder: Integer; AColumn: TAtlasWelcomeColumn): TAtlasWelcomeSection;

/// <summary>Meldet den Abschnitt der Willkommensseite an, wie es das Modul tut; ohne ihn fehlen dessen Zeilen auf
/// der Einstellungsseite. Der Aufrufer ruft Revoke.</summary>
function ProvideWelcomeSettings: IAtlasRegistration;

implementation

uses
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Welcome.Shell.SettingsSection,
  Atlas.IDE.Welcome.Adapters.SettingsSection,
  Atlas.IDE.Welcome.Page.Providers.Rules,
  Atlas.IDE.Welcome.Page.Hosting.Rules;

type
  TWelcomeSettingsProvider = class(TInterfacedObject, IAtlasSettingsSectionProvider)
  public
    function CreateSection: IAtlasSettingsSection;
  end;

{ TWelcomeSettingsProvider }

function TWelcomeSettingsProvider.CreateSection: IAtlasSettingsSection;
var
  mSection: TAtlasWelcomeSettingsSection;
  mIssues, mSprint, mVersions: TAtlasWelcomeTileSwitch;
begin
  mSection := TAtlasWelcomeSettingsSection.Create;
  Result := TAtlasIdeWelcomeSettingsSection.Create(mSection);
  // Kacheln des Trackers wie aus dem Kachel-Vertrag (#1903).
  mIssues.Key := 'welcomePage.issues';
  mIssues.Setting := 'WelcomePageIssues';
  mIssues.SettingsKey := 'issues.tracker';
  mSprint.Key := 'welcomePage.sprint';
  mSprint.Setting := 'WelcomePageSprint';
  mSprint.SettingsKey := '';
  mVersions.Key := 'welcomePage.versions';
  mVersions.Setting := 'WelcomePageVersions';
  mVersions.SettingsKey := '';
  mSection.Hooks.TileSwitches := [mIssues, mSprint, mVersions];
end;

function ProvideWelcomeSettings: IAtlasRegistration;
begin
  Result := AtlasModuleRegistry.Provide(IAtlasSettingsSectionProvider,
    TWelcomeSettingsProvider.Create as IAtlasSettingsSectionProvider);
end;

{ TTestSection }

procedure TTestSection.UpdateContent;
begin
  Inc(Updates);
  inherited;
end;

function TestViews(const AIds: array of string): IAtlasWelcomeViews;
var
  mId: string;
begin
  Result := TAtlasWelcomeViews.Create;
  for mId in AIds do
  begin
    Result.Register(mId,
      function(AOwner: TComponent): TAtlasWelcomeSectionFrame
      begin
        Result := TTestSection.Create(AOwner);
      end);
  end;
end;

function Section(const AId: string; AOrder: Integer; AColumn: TAtlasWelcomeColumn): TAtlasWelcomeSection;
begin
  Result := TAtlasWelcomeSection.Create(AId, 'Titel ' + AId, AOrder, AColumn, nil);
end;

initialization
  // Wie die Shell beim Anmelden des Moduls: Die Ansichten fragen ihre Regeln über TAtlasWelcomeRules.
  TAtlasWelcomeRules.Use(TAtlasWelcomeRuleProviders.All);

end.
