/// <summary>Einstellungen zu totem Code: Abschnitt deadCode von atlas.json (#64).</summary>
/// <remarks>
/// Rolle Internals: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Rules.Internals.DeadCode.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Abschnitt deadCode (#64).</summary>
  TDeadCodeSettings = record
    /// <summary>Toter Code (#64): Attribute (z. B. JsonName) und Namensmuster (z. B. *Handler), deren Elemente als
    /// verwendet gelten (deadCode.keepAttributes, deadCode.keepPatterns); für unused-private-member,
    /// unused-public-member und unused-declaration.</summary>
    KeepAttributes: TArray<string>;
    KeepPatterns: TArray<string>;
    /// <summary>Vorgaben des Abschnitts.</summary>
    class function Default: TDeadCodeSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TDeadCodeSettings; static;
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
  cSection = 'deadCode';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TDeadCodeSettingsText = (DeadCodeMustBeAList);

const
  cTexts: array[TDeadCodeSettingsText] of TAtlasText = (
    (De: '"deadCode.%s" muss eine Liste von Texten sein'; En: '"deadCode.%s" must be a list of texts'));

{$SCOPEDENUMS OFF}

{ TDeadCodeSettings }

class function TDeadCodeSettings.Default: TDeadCodeSettings;
begin
  Result.KeepAttributes := nil;
  Result.KeepPatterns := nil;
end;

class function TDeadCodeSettings.From(const ASettings: TServerSettings): TDeadCodeSettings;
begin
  Result := TConfigurationPart<TDeadCodeSettings>.Get(ASettings, cSection, TDeadCodeSettings.Default);
end;

procedure TDeadCodeSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TDeadCodeSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Glied "keepAttributes" und "keepPatterns".</summary>
procedure ReadKeepList(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TDeadCodeSettings);
var
  mItems: TArray<string>;
begin
  if not AReader.ExpectStrings(AValue, 'deadCode.' + AKey,
    cTexts[TDeadCodeSettingsText.DeadCodeMustBeAList].Fmt([AKey]), mItems) then
  begin
    Exit;
  end;
  if AKey = 'keepAttributes' then
  begin
    AValues.KeepAttributes := mItems;
  end
  else
  begin
    AValues.KeepPatterns := mItems;
  end;
end;

const
  cDeadCodeMembers: array[0..1] of TConfigurationMember<TDeadCodeSettings> =
    ((Key: 'keepAttributes'; Read: ReadKeepList),
    (Key: 'keepPatterns'; Read: ReadKeepList));

/// <summary>Leser des Abschnitts.</summary>
procedure ReadDeadCode(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TDeadCodeSettings;
begin
  mValues := TDeadCodeSettings.From(ASettings);
  TConfigurationPart<TDeadCodeSettings>.Read(AReader, ANode, cSection, [], [], cDeadCodeMembers, mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeDeadCode(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TDeadCodeSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'deadCode'; Read: ReadDeadCode; Take: TakeDeadCode);

initialization
  TAtlasTextTables.Add('Rules.Internals.DeadCode.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
