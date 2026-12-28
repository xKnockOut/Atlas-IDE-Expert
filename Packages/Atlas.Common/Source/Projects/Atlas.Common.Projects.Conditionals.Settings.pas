/// <summary>Einstellungen zu bedingten Symbolen: Abschnitt conditionals von atlas.json (#572).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Projects.Conditionals.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Abschnitt conditionals (#572).</summary>
  TConditionalSettings = record
    /// <summary>Bedingte Symbole, die der Build von außen setzt (Kommandozeile, Build-Server, #572,
    /// conditionals.external); undefined-conditional meldet sie nicht.</summary>
    External: TArray<string>;
    /// <summary>Vorgaben des Abschnitts.</summary>
    class function Default: TConditionalSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TConditionalSettings; static;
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
  cSection = 'conditionals';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TConditionalSettingsText = (ConditionalsMustBeAList);

const
  cTexts: array[TConditionalSettingsText] of TAtlasText = (
    (De: '"conditionals.external" muss eine Liste von Symbolen sein';
     En: '"conditionals.external" must be a list of symbols'));

{$SCOPEDENUMS OFF}

{ TConditionalSettings }

class function TConditionalSettings.Default: TConditionalSettings;
begin
  Result.External := nil;
end;

class function TConditionalSettings.From(const ASettings: TServerSettings): TConditionalSettings;
begin
  Result := TConfigurationPart<TConditionalSettings>.Get(ASettings, cSection, TConditionalSettings.Default);
end;

procedure TConditionalSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TConditionalSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Glied "external".</summary>
procedure ReadExternalConditionals(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TConditionalSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ExpectStrings(AValue, 'conditionals.' + AKey,
    cTexts[TConditionalSettingsText.ConditionalsMustBeAList].Text,
    mItems) then
  begin
    AValues.External := mItems;
  end;
end;

const
  cConditionalsMembers: array[0..0] of TConfigurationMember<TConditionalSettings> =
    ((Key: 'external'; Read: ReadExternalConditionals));

/// <summary>Leser des Abschnitts.</summary>
procedure ReadConditionals(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TConditionalSettings;
begin
  mValues := TConditionalSettings.From(ASettings);
  TConfigurationPart<TConditionalSettings>.Read(AReader, ANode, cSection, [], [], cConditionalsMembers, mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeConditionals(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TConditionalSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'conditionals'; Read: ReadConditionals; Take: TakeConditionals);

initialization
  TAtlasTextTables.Add('Atlas.Common.Projects.Conditionals.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
