/// <summary>Einstellungen für das Ordnen der Klassenmitglieder: Abschnitt memberOrder von atlas.json.</summary>
/// <remarks>
/// Rolle Internals: Leser und Schichtung des Abschnitts; Typ und Vorgaben stehen im Vertrag. Die Unit meldet ihn bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Editing.Internals.MemberOrder.Settings;

interface

uses
  Atlas.Common.Configuration.Contract,
  Editing.Contract.CodeActions;

type
  /// <summary>Abschnitt memberOrder in den Einstellungen.</summary>
  TMemberOrderSection = class
  public
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TMemberOrderSettings; static;
    /// <summary>Legt AValues in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    class procedure StoreIn(var ASettings: TServerSettings; const AValues: TMemberOrderSettings); static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'memberOrder';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TMemberOrderSettingsText = (MemberOrderMustBeAList, UnknownEntryInMemberOrder);

const
  cTexts: array[TMemberOrderSettingsText] of TAtlasText = (
    (De: '"memberOrder.%s" muss eine Liste sein'; En: '"memberOrder.%s" must be a list'),
    (De: 'Unbekannter Eintrag "%s" in "memberOrder.%s"'; En: 'Unknown entry "%s" in "memberOrder.%s"'));

{$SCOPEDENUMS OFF}

{ TMemberOrderSection }

class function TMemberOrderSection.From(const ASettings: TServerSettings): TMemberOrderSettings;
begin
  Result := TConfigurationPart<TMemberOrderSettings>.Get(ASettings, cSection, TMemberOrderSettings.Default);
end;

class procedure TMemberOrderSection.StoreIn(var ASettings: TServerSettings; const AValues: TMemberOrderSettings);
begin
  TConfigurationPart<TMemberOrderSettings>.Put(ASettings, cSection, AValues);
end;

/// <summary>Liste von Namen aus AAllowed (Groß-/Kleinschreibung egal), klein geschrieben; andere meldet sie.
/// False, wenn AValue keine Liste ist.</summary>
function ReadOrderNames(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  const AAllowed: array of string; out ANames: TArray<string>): Boolean;
var
  mItem: Integer;
  mText: string;
begin
  ANames := nil;
  Result := AValue.Kind = TJsonKind.Array_;
  if not Result then
  begin
    AReader.ReportNode(AValue, cTexts[TMemberOrderSettingsText.MemberOrderMustBeAList].Fmt([AKey]));
    Exit;
  end;
  for mItem := 0 to AValue.Count - 1 do
  begin
    if not AReader.ExpectString(AValue[mItem], AKey, mText) then
    begin
      Continue;
    end;
    if MatchText(mText, AAllowed) then
    begin
      ANames := ANames + [LowerCase(mText)];
    end
    else
    begin
      AReader.ReportNode(AValue[mItem], cTexts[TMemberOrderSettingsText.UnknownEntryInMemberOrder].Fmt([mText, AKey]));
    end;
  end;
end;

/// <summary>Glied "sections".</summary>
procedure ReadOrderSections(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TMemberOrderSettings);
var
  mNames: TArray<string>;
begin
  if ReadOrderNames(AReader, AValue, AKey, ['strict private', 'private', 'strict protected', 'protected', 'public',
    'published'], mNames) then
  begin
    AValues.Sections := mNames;
  end;
end;

/// <summary>Glied "members".</summary>
procedure ReadOrderMembers(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TMemberOrderSettings);
var
  mNames: TArray<string>;
begin
  if ReadOrderNames(AReader, AValue, AKey, ['field', 'constructor', 'destructor', 'method', 'property'],
    mNames) then
  begin
    AValues.Members := mNames;
  end;
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadMemberOrder(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TMemberOrderSettings;
begin
  mValues := TMemberOrderSection.From(ASettings);
  TConfigurationPart<TMemberOrderSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('sortFields', mValues.SortFields),
    TFlagOption.Create('sortPublished', mValues.SortPublished)],
    [], [TConfigurationMember<TMemberOrderSettings>.Create('sections', ReadOrderSections),
    TConfigurationMember<TMemberOrderSettings>.Create('members', ReadOrderMembers)], mValues);
  TMemberOrderSection.StoreIn(ASettings, mValues);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeMemberOrder(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TMemberOrderSection.StoreIn(ATarget, TMemberOrderSection.From(ASource));
end;

const
  cRegistration: TConfigurationSection = (Section: 'memberOrder'; Read: ReadMemberOrder; Take: TakeMemberOrder);

initialization
  TAtlasTextTables.Add('Editing.Internals.MemberOrder.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
