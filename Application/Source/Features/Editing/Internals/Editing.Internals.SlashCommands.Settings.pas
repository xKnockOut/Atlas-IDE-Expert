/// <summary>Einstellungen der Slash-Befehle: Abschnitt slashCommands von atlas.json.</summary>
/// <remarks>
/// Rolle Internals: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Editing.Internals.SlashCommands.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Abschnitt slashCommands.</summary>
  TSlashCommandSettings = record
    /// <summary>Abgeschaltete Schnellbefehle ohne "/", z. B. uses.</summary>
    Disabled: TArray<string>;
    /// <summary>Schnellbefehle mit "/" überhaupt auswerten (#293).</summary>
    Enabled: Boolean;
    /// <summary>Vorlage für /header mit {unit}, {jahr}, {autor} (#306); '' = Vorlage der Regel file-header.</summary>
    HeaderTemplate: string;
    /// <summary>Protokollaufruf für /log, /except und /measure (#304): Routinenname oder Vorlage mit {text};
    /// '' = OutputDebugString.</summary>
    LogCall: string;
    /// <summary>Palettenseite für /component (#299).</summary>
    ComponentPalette: string;
    /// <summary>Name hinter -o für /todo (#297); '' = git config user.name.</summary>
    TodoOwner: string;
    /// <summary>Kategorie hinter -c für /todo (#297); '' = keine.</summary>
    TodoCategory: string;
    /// <summary>/sortuses streicht ungenutzte Units (#297, #284).</summary>
    SortUsesRemoveUnused: Boolean;
    /// <summary>Reihenfolge von /sortuses (#2794): origin, alphabetic oder namespace.</summary>
    SortUsesOrder: string;
    /// <summary>/helper für Aufzählungen mit cNames, ToString und FromString (#875).</summary>
    EnumHelper: Boolean;
    /// <summary>/helper für Mengen mit Contains, ToText, Toggle und All (#875).</summary>
    SetHelper: Boolean;
    /// <summary>Vorgaben des Abschnitts.</summary>
    class function Default: TSlashCommandSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TSlashCommandSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'slashCommands';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TSlashCommandSettingsText = (SlashCommandsDisabledMustBeA, AllowedAreOriginAlphabetic);

const
  cTexts: array[TSlashCommandSettingsText] of TAtlasText = (
    (De: '"slashCommands.disabled" muss eine Liste von Befehlsnamen sein';
     En: '"slashCommands.disabled" must be a list of command names'),
    (De: 'Erlaubt sind "origin", "alphabetic" und "namespace"';
     En: 'Allowed are "origin", "alphabetic" and "namespace"'));

{$SCOPEDENUMS OFF}

{ TSlashCommandSettings }

class function TSlashCommandSettings.Default: TSlashCommandSettings;
begin
  Result.Disabled := nil;
  Result.Enabled := True;
  Result.HeaderTemplate := '';
  Result.LogCall := '';
  Result.ComponentPalette := 'Eigene';
  Result.TodoOwner := '';
  Result.TodoCategory := '';
  Result.SortUsesRemoveUnused := True;
  Result.SortUsesOrder := 'origin';
  Result.EnumHelper := True;
  Result.SetHelper := True;
end;

class function TSlashCommandSettings.From(const ASettings: TServerSettings): TSlashCommandSettings;
begin
  Result := TConfigurationPart<TSlashCommandSettings>.Get(ASettings, cSection, TSlashCommandSettings.Default);
end;

procedure TSlashCommandSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TSlashCommandSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Glied "disabled".</summary>
procedure ReadSlashDisabled(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TSlashCommandSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ExpectStrings(AValue, AKey, cTexts[TSlashCommandSettingsText.SlashCommandsDisabledMustBeA].Text,
    mItems) then
  begin
    AValues.Disabled := mItems;
  end;
end;

/// <summary>Glied "headerTemplate" und "logCall" und "componentPalette" und "todoOwner" und "todoCategory".</summary>
procedure ReadSlashText(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TSlashCommandSettings);
var
  mText: string;
begin
  if not AReader.ExpectString(AValue, AKey, mText) then
  begin
    mText := '';
  end;
  if AKey = 'headerTemplate' then
  begin
    AValues.HeaderTemplate := mText;
  end
  else if AKey = 'logCall' then
  begin
    AValues.LogCall := mText;
  end
  else if AKey = 'componentPalette' then
  begin
    AValues.ComponentPalette := mText;
  end
  else if AKey = 'todoOwner' then
  begin
    AValues.TodoOwner := mText;
  end
  else
  begin
    AValues.TodoCategory := mText;
  end;
end;

/// <summary>Glied "sortUsesOrder".</summary>
procedure ReadSlashSortUsesOrder(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TSlashCommandSettings);
var
  mText: string;
begin
  if not AReader.ExpectString(AValue, AKey, mText) then
  begin
    Exit;
  end;
  if MatchStr(mText, ['origin', 'alphabetic', 'namespace']) then
  begin
    AValues.SortUsesOrder := mText;
  end
  else
  begin
    AReader.ReportNode(AValue, cTexts[TSlashCommandSettingsText.AllowedAreOriginAlphabetic].Text);
  end;
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadSlashCommands(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TSlashCommandSettings;
begin
  mValues := TSlashCommandSettings.From(ASettings);
  TConfigurationPart<TSlashCommandSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('enabled', mValues.Enabled),
    TFlagOption.Create('sortUsesRemoveUnused', mValues.SortUsesRemoveUnused),
    TFlagOption.Create('enumHelper', mValues.EnumHelper), TFlagOption.Create('setHelper', mValues.SetHelper)], [],
    [TConfigurationMember<TSlashCommandSettings>.Create('disabled', ReadSlashDisabled),
    TConfigurationMember<TSlashCommandSettings>.Create('headerTemplate', ReadSlashText),
    TConfigurationMember<TSlashCommandSettings>.Create('logCall', ReadSlashText),
    TConfigurationMember<TSlashCommandSettings>.Create('componentPalette', ReadSlashText),
    TConfigurationMember<TSlashCommandSettings>.Create('todoOwner', ReadSlashText),
    TConfigurationMember<TSlashCommandSettings>.Create('todoCategory', ReadSlashText),
    TConfigurationMember<TSlashCommandSettings>.Create('sortUsesOrder', ReadSlashSortUsesOrder)], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeSlashCommands(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TSlashCommandSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'slashCommands'; Read: ReadSlashCommands; Take: TakeSlashCommands);

initialization
  TAtlasTextTables.Add('Editing.Internals.SlashCommands.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
