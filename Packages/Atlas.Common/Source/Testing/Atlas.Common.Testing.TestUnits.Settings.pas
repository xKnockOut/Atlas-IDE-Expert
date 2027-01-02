/// <summary>Einstellungen der Testunits: Abschnitt testUnits von atlas.json (#274, #189).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Testing.TestUnits.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Testunits (#274, #189): Namensmuster, Ordner neuer Testunits und Testprojekt.</summary>
  TTestUnitSettings = record
    /// <summary>Name der Testunit; {unit} steht für den Namen der getesteten Unit.</summary>
    Pattern: string;
    /// <summary>Ordner neuer Testunits relativ zur Wurzel; leer = Ordner des Testprojekts. {path} = Ordner der Unit
    /// unter SourceRoot, {namespace} = Namensraum der Unit als Ordner (#2800).</summary>
    Folder: string;
    /// <summary>Quellordner, von denen aus {path} gerechnet wird, relativ zur Wurzel, mit ; getrennt;
    /// leer = die Wurzel (#2800).</summary>
    SourceRoot: string;
    /// <summary>Testprojekt (.dproj oder .dpr) relativ zur Wurzel; leer = automatisch erkennen.</summary>
    Project: string;
    /// <summary>Vorgaben: Muster "{unit}.Tests", Ordner, Quellwurzel und Testprojekt leer (werden gesucht).</summary>
    class function Default: TTestUnitSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TTestUnitSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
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
  cSection = 'testUnits';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TTestUnitSettingsText = (UnknownPlaceholderInTestUnitsFolder, TestUnitsProjectMustBeA,
    TestUnitsPatternNeedsUnit);

const
  cTexts: array[TTestUnitSettingsText] of TAtlasText = (
    (De: '"testUnits.folder" kennt nur die Platzhalter {path} und {namespace}';
     En: '"testUnits.folder" only knows the placeholders {path} and {namespace}'),
    (De: '"testUnits.project" muss eine .dproj oder .dpr sein'; En: '"testUnits.project" must be a .dproj or .dpr'),
    (De: '"testUnits.pattern" muss {unit} enthalten'; En: '"testUnits.pattern" must contain {unit}'));

{$SCOPEDENUMS OFF}

{ TTestUnitSettings }

class function TTestUnitSettings.Default: TTestUnitSettings;
begin
  Result.Pattern := '{unit}.Tests';
  Result.Folder := '';
  Result.SourceRoot := '';
  Result.Project := '';
end;

class function TTestUnitSettings.From(const ASettings: TServerSettings): TTestUnitSettings;
begin
  Result := TConfigurationPart<TTestUnitSettings>.Get(ASettings, cSection, TTestUnitSettings.Default);
end;

procedure TTestUnitSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TTestUnitSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Glied "pattern".</summary>
procedure ReadTestPattern(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TTestUnitSettings);
var
  mText: string;
begin
  if not AReader.ExpectString(AValue, AKey, mText) then
  begin
    Exit;
  end;
  // Ohne {unit} hätten alle Units dieselbe Testunit.
  if Pos('{unit}', mText) = 0 then
  begin
    AReader.ReportNode(AValue, cTexts[TTestUnitSettingsText.TestUnitsPatternNeedsUnit].Text);
  end
  else
  begin
    AValues.Pattern := mText;
  end;
end;

/// <summary>Glied "folder".</summary>
procedure ReadTestFolder(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TTestUnitSettings);
var
  mText: string;
begin
  if not AReader.ExpectString(AValue, AKey, mText) then
  begin
    Exit;
  end;
  // Tippfehler wie {pfad} sonst unbemerkt als Ordnername.
  if Pos('{', StringReplace(StringReplace(mText, '{path}', '', [rfReplaceAll, rfIgnoreCase]), '{namespace}', '',
    [rfReplaceAll, rfIgnoreCase])) > 0 then
  begin
    AReader.ReportNode(AValue, cTexts[TTestUnitSettingsText.UnknownPlaceholderInTestUnitsFolder].Text);
  end
  else
  begin
    AValues.Folder := mText;
  end;
end;

/// <summary>Glied "sourceRoot".</summary>
procedure ReadTestSourceRoot(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TTestUnitSettings);
var
  mText: string;
begin
  if AReader.ExpectString(AValue, AKey, mText) then
  begin
    AValues.SourceRoot := mText;
  end;
end;

/// <summary>Glied "project".</summary>
procedure ReadTestProject(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TTestUnitSettings);
var
  mText: string;
begin
  if not AReader.ExpectString(AValue, AKey, mText) then
  begin
    Exit;
  end;
  if (mText <> '') and not MatchText(ExtractFileExt(mText), ['.dproj', '.dpr']) then
  begin
    AReader.ReportNode(AValue, cTexts[TTestUnitSettingsText.TestUnitsProjectMustBeA].Text);
  end
  else
  begin
    AValues.Project := mText;
  end;
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadTestUnits(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TTestUnitSettings;
begin
  mValues := TTestUnitSettings.From(ASettings);
  TConfigurationPart<TTestUnitSettings>.Read(AReader, ANode, cSection, [], [],
    [TConfigurationMember<TTestUnitSettings>.Create('pattern', ReadTestPattern),
    TConfigurationMember<TTestUnitSettings>.Create('folder', ReadTestFolder),
    TConfigurationMember<TTestUnitSettings>.Create('sourceRoot', ReadTestSourceRoot),
    TConfigurationMember<TTestUnitSettings>.Create('project', ReadTestProject)], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeTestUnits(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TTestUnitSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'testUnits'; Read: ReadTestUnits; Take: TakeTestUnits);

initialization
  TAtlasTextTables.Add('Atlas.Common.Testing.TestUnits.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
