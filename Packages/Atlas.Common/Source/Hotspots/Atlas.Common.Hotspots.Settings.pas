/// <summary>Einstellungen der Hotspots: Abschnitt hotspots von atlas.json (#1354).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Hotspots.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Abschnitt hotspots (#1354).</summary>
  THotspotSettings = record
    /// <summary>Hotspots (#1354): Hauptschalter (aus = kein Fenster, kein get_hotspots, --hotspots endet mit Exit-Code
    /// 3), ausgewerteter Zeitraum in Monaten (1..60) und Mindestzahl gemeinsamer Commits für die Änderungskopplung
    /// (2..1000).</summary>
    Enabled: Boolean;
    Months: Integer;
    CouplingMinCommits: Integer;
    /// <summary>Vorgaben des Abschnitts.</summary>
    class function Default: THotspotSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): THotspotSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'hotspots';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  THotspotSettingsText = (HotspotsMonthsMustBeA, HotspotsCouplingMinCommitsMustBe);

const
  cTexts: array[THotspotSettingsText] of TAtlasText = (
    (De: '"hotspots.months" muss eine ganze Zahl von 1 bis 60 sein';
     En: '"hotspots.months" must be a whole number from 1 to 60'),
    (De: '"hotspots.coupling.minCommits" muss eine ganze Zahl von 2 bis 1000 sein';
     En: '"hotspots.coupling.minCommits" must be a whole number from 2 to 1000'));

{$SCOPEDENUMS OFF}

{ THotspotSettings }

class function THotspotSettings.Default: THotspotSettings;
begin
  Result.Enabled := True;
  Result.Months := 12;
  Result.CouplingMinCommits := 5;
end;

class function THotspotSettings.From(const ASettings: TServerSettings): THotspotSettings;
begin
  Result := TConfigurationPart<THotspotSettings>.Get(ASettings, cSection, THotspotSettings.Default);
end;

procedure THotspotSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<THotspotSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Glied "months".</summary>
procedure ReadMonths(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: THotspotSettings);
begin
  AReader.ExpectInteger(AValue, 1, 60, cTexts[THotspotSettingsText.HotspotsMonthsMustBeA].Text,
    AValues.Months);
end;

/// <summary>Glied "minCommits".</summary>
procedure ReadMinCommits(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: THotspotSettings);
begin
  AReader.ExpectInteger(AValue, 2, 1000, cTexts[THotspotSettingsText.HotspotsCouplingMinCommitsMustBe].Text,
    AValues.CouplingMinCommits);
end;

const
  cCouplingMembers: array[0..0] of TConfigurationMember<THotspotSettings> = ((Key: 'minCommits'; Read: ReadMinCommits));

/// <summary>Glied "coupling".</summary>
procedure ReadCoupling(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: THotspotSettings);
begin
  TConfigurationPart<THotspotSettings>.Read(AReader, AValue, 'hotspots.coupling', [], [], cCouplingMembers, AValues);
end;

const
  cHotspotMembers: array[0..1] of TConfigurationMember<THotspotSettings> = ((Key: 'months'; Read: ReadMonths),
    (Key: 'coupling'; Read: ReadCoupling));

/// <summary>Leser des Abschnitts.</summary>
procedure ReadHotspots(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: THotspotSettings;
begin
  mValues := THotspotSettings.From(ASettings);
  TConfigurationPart<THotspotSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('enabled', mValues.Enabled)], [], cHotspotMembers, mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeHotspots(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  THotspotSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'hotspots'; Read: ReadHotspots; Take: TakeHotspots);

initialization
  TAtlasTextTables.Add('Atlas.Common.Hotspots.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
