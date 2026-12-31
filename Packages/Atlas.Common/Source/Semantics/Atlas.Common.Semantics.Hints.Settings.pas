/// <summary>Einstellungen der Hinweise zu Symbolen: Abschnitt hints von atlas.json (#654).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Semantics.Hints.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Anzeige von XMLDoc in Hover und Detailpanel des Plugins (#654, #770). Der Server bereitet die Doku
  /// immer vollständig auf und gibt die Werte nur weiter.</summary>
  THintSettings = record
  public const
    cMaxXmlDocLines = 50;
    cMinRaisesDepth = 1;
    cMaxRaisesDepth = 5;
    cDefaultRaisesDepth = 3;
    cExpandCollapsed = 'collapsed';
    cExpandLast = 'last';
    cExpandExpanded = 'expanded';
    cUnitContentsOff = 'off';
    cUnitContentsTypes = 'types';
    cUnitContentsUsedFirst = 'usedFirst';
    cUnitContentsAll = 'all';
  public
    /// <summary>XMLDoc beim Öffnen (#770): cExpandCollapsed nur Summary mit „Mehr anzeigen“, cExpandLast wie
    /// zuletzt in der Sitzung, cExpandExpanded alle Abschnitte. Ersetzt xmlDocFull aus #654.</summary>
    XmlDocExpand: string;
    /// <summary>Doku-Zeilen, ab denen der Inhalt scrollt; 0 = unbegrenzt.</summary>
    XmlDocMaxLines: Integer;
    /// <summary>Hover über Komponentenklassen (#110): published-Properties und Ereignisse samt geerbter.</summary>
    PublishedMembers: Boolean;
    /// <summary>Hover über Unit-Namen (#1921): Inhalt der Unit; cUnitContentsOff nichts, cUnitContentsTypes die
    /// Typen, cUnitContentsUsedFirst die Typen mit den in der Datei benutzten zuerst, cUnitContentsAll dazu
    /// Routinen, Konstanten und Variablen.</summary>
    UnitContents: string;
    /// <summary>Begründungen (// WHY: …, #1123) im Hover und in get_declaration.</summary>
    Rationale: Boolean;
    /// <summary>XMLDoc einer Methode im Hover über dem Rumpf (#2426) zeigen, wenn die Deklaration keine hat.</summary>
    XmlDocAtBody: Boolean;
    /// <summary>Hover über Mitgliedern generischer Typen (#2566): Typargumente der Instanz einsetzen.</summary>
    GenericBindings: Boolean;
    /// <summary>Hover über Ereignis-Eigenschaften (#2592): verdrahtete Handler aus Formular und Code.</summary>
    EventBindings: Boolean;
    /// <summary>Hover über Records, Klassen und Interfaces (#3076): Mitglieder, die von der Stelle aus sichtbar sind.
    /// </summary>
    TypeMembers: Boolean;
    /// <summary>Hover über Routinen (#2598): Exceptions, die sie auslösen kann, über RaisesDepth Aufrufebenen.
    /// </summary>
    Raises: Boolean;
    RaisesDepth: Integer;
    /// <summary>Hover über Routinen (#3928): Zeile „Wirkungen: …“ (blockiert, VCL-Zugriff, Threads, Ausnahmen) mit
    /// der ersten Stelle.</summary>
    Effects: Boolean;
    /// <summary>Marken der Begründungen; nil = Vorgabe (TRationale.DefaultMarkers).</summary>
    RationaleMarkers: TArray<string>;
    /// <summary>Ordner der Architekturentscheidungen für ADR-Verweise, relativ zum Projekt; '' = Vorgabe
    /// (TRationale.cDefaultAdrFolder).</summary>
    AdrFolder: string;
    /// <summary>Vorgaben: XMLDoc aufgeklappt wie zuletzt in der Sitzung und ohne Zeilengrenze, Doku am Rumpf zählt,
    /// published-Mitglieder, Unit-Inhalt "usedFirst", Begründungen, Bindungen, Typmitglieder, Effekte und Ausnahmen bis
    /// Tiefe 3 an; keine eigenen Begründungsmarken, kein ADR-Ordner.</summary>
    class function Default: THintSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): THintSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'hints';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  THintSettingsText =
    (XmlDocExpandMustBeCollapsedLast, HintsXmlDocFullIsDeprecatedUse, XmlDocMaxLinesMustBeAWhole,
    RaisesDepthMustBeAWhole, UnitContentsMustBeOffTypes, RationaleMarkersMustBeAList,
    RationaleMarkersMustNotContainAn);

const
  cTexts: array[THintSettingsText] of TAtlasText = (
    (De: '"xmlDocExpand" muss "collapsed", "last" oder "expanded" sein';
     En: '"xmlDocExpand" must be "collapsed", "last" or "expanded"'),
    (De: '"hints.xmlDocFull" ist veraltet, stattdessen "hints.xmlDocExpand" verwenden';
     En: '"hints.xmlDocFull" is deprecated, use "hints.xmlDocExpand" instead'),
    (De: '"xmlDocMaxLines" muss eine ganze Zahl von 0 bis %d sein';
     En: '"xmlDocMaxLines" must be a whole number from 0 to %d'),
    (De: '"raisesDepth" muss eine ganze Zahl von %d bis %d sein';
     En: '"raisesDepth" must be a whole number from %d to %d'),
    (De: '"unitContents" muss "off", "types", "usedFirst" oder "all" sein';
     En: '"unitContents" must be "off", "types", "usedFirst" or "all"'),
    (De: '"rationaleMarkers" muss eine Liste von Marken sein'; En: '"rationaleMarkers" must be a list of markers'),
    (De: '"rationaleMarkers" darf keine leere Marke enthalten';
     En: '"rationaleMarkers" must not contain an empty marker'));

{$SCOPEDENUMS OFF}

{ THintSettings }

class function THintSettings.Default: THintSettings;
begin
  Result.XmlDocExpand := cExpandLast;
  Result.XmlDocMaxLines := 0;
  Result.PublishedMembers := True;
  Result.UnitContents := cUnitContentsUsedFirst;
  Result.Rationale := True;
  Result.XmlDocAtBody := True;
  Result.GenericBindings := True;
  Result.EventBindings := True;
  Result.TypeMembers := True;
  Result.Raises := True;
  Result.RaisesDepth := cDefaultRaisesDepth;
  Result.Effects := True;
  Result.RationaleMarkers := nil;
  Result.AdrFolder := '';
end;

class function THintSettings.From(const ASettings: TServerSettings): THintSettings;
begin
  Result := TConfigurationPart<THintSettings>.Get(ASettings, cSection, THintSettings.Default);
end;

procedure THintSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<THintSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>xmlDocExpand; True, wenn der Wert gilt.</summary>
function ReadXmlDocExpand(AReader: TConfigurationReader; AValue: TJsonNode; var AHints: THintSettings): Boolean;
var
  mIndex: Integer;
begin
  Result := AReader.ExpectChoice(AValue, 'xmlDocExpand', [THintSettings.cExpandCollapsed, THintSettings.cExpandLast,
    THintSettings.cExpandExpanded], cTexts[THintSettingsText.XmlDocExpandMustBeCollapsedLast].Text, mIndex);
  if Result then
  begin
    AHints.XmlDocExpand := AValue.Value;
  end;
end;

/// <summary>Veraltet seit #770: true = expanded, false = collapsed, solange xmlDocExpand fehlt.</summary>
procedure ReadXmlDocFull(AReader: TConfigurationReader; ANode: TJsonNode; AIndex: Integer; AExpandSet: Boolean;
  var AHints: THintSettings);
var
  mFull: Boolean;
begin
  mFull := True;
  if not AReader.ExpectBoolean(ANode[AIndex], 'xmlDocFull', mFull) then
  begin
    Exit;
  end;
  AReader.Report(ANode.KeyStarts[AIndex], ANode.KeyStarts[AIndex] + Length(ANode.Keys[AIndex]) + 2,
    cTexts[THintSettingsText.HintsXmlDocFullIsDeprecatedUse].Text, False);
  if AExpandSet then
  begin
    Exit;
  end;
  if mFull then
  begin
    AHints.XmlDocExpand := THintSettings.cExpandExpanded;
  end
  else
  begin
    AHints.XmlDocExpand := THintSettings.cExpandCollapsed;
  end;
end;

/// <summary>Glied "xmlDocMaxLines".</summary>
procedure ReadXmlDocMaxLines(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: THintSettings);
begin
  AReader.ExpectInteger(AValue, 0, THintSettings.cMaxXmlDocLines,
    cTexts[THintSettingsText.XmlDocMaxLinesMustBeAWhole].Fmt([THintSettings.cMaxXmlDocLines]),
    AValues.XmlDocMaxLines);
end;

/// <summary>Verfolgte Aufrufebenen für „Kann auslösen“ (#2598).</summary>
procedure ReadRaisesDepth(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: THintSettings);
begin
  AReader.ExpectInteger(AValue, THintSettings.cMinRaisesDepth, THintSettings.cMaxRaisesDepth,
    cTexts[THintSettingsText.RaisesDepthMustBeAWhole].Fmt([THintSettings.cMinRaisesDepth,
    THintSettings.cMaxRaisesDepth]), AValues.RaisesDepth);
end;

/// <summary>Inhalt der Unit im Hover über Unit-Namen (#1921).</summary>
procedure ReadUnitContents(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: THintSettings);
const
  cNames: array[0..3] of string = (THintSettings.cUnitContentsOff, THintSettings.cUnitContentsTypes,
    THintSettings.cUnitContentsUsedFirst, THintSettings.cUnitContentsAll);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, AKey, cNames, cTexts[THintSettingsText.UnitContentsMustBeOffTypes].Text,
    mIndex) then
  begin
    AValues.UnitContents := cNames[mIndex];
  end;
end;

/// <summary>Begründungen (#1123): eigene Marken ersetzen die Vorgabe.</summary>
procedure ReadRationaleMarkers(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: THintSettings);
var
  mItem: Integer;
  mText: string;
begin
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[THintSettingsText.RationaleMarkersMustBeAList].Text);
    Exit;
  end;
  AValues.RationaleMarkers := nil;
  for mItem := 0 to AValue.Count - 1 do
  begin
    if not AReader.ExpectString(AValue[mItem], 'rationaleMarkers', mText) then
    begin
      Continue;
    end;
    if Trim(mText) = '' then
    begin
      AReader.ReportNode(AValue[mItem], cTexts[THintSettingsText.RationaleMarkersMustNotContainAn].Text);
    end
    else
    begin
      AValues.RationaleMarkers := AValues.RationaleMarkers + [Trim(mText)];
    end;
  end;
end;

/// <summary>Glied "adrFolder".</summary>
procedure ReadAdrFolder(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: THintSettings);
var
  mText: string;
begin
  if AReader.ExpectString(AValue, AKey, mText) then
  begin
    AValues.AdrFolder := Trim(mText);
  end;
end;

/// <summary>Liest den Abschnitt ANode in AValues; Ungültiges meldet es und lässt es weg.</summary>
procedure ReadHintsValues(AReader: TConfigurationReader; ANode: TJsonNode; var AValues: THintSettings);
var
  mIndex: Integer;
  mExpandSet: Boolean;
  mFlags: TArray<TFlagOption>;
begin
  if not AReader.ExpectObject(ANode, cSection) then
  begin
    Exit;
  end;
  mFlags := [TFlagOption.Create('publishedMembers', AValues.PublishedMembers),
    TFlagOption.Create('rationale', AValues.Rationale),
    TFlagOption.Create('xmlDocAtBody', AValues.XmlDocAtBody),
    TFlagOption.Create('genericBindings', AValues.GenericBindings),
    TFlagOption.Create('eventBindings', AValues.EventBindings),
    TFlagOption.Create('typeMembers', AValues.TypeMembers),
    TFlagOption.Create('raises', AValues.Raises),
    TFlagOption.Create('effects', AValues.Effects)];
  mExpandSet := False;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    // xmlDocFull wirkt nur, wenn davor kein gültiges xmlDocExpand stand.
    if ANode.Keys[mIndex] = 'xmlDocExpand' then
    begin
      mExpandSet := ReadXmlDocExpand(AReader, ANode[mIndex], AValues) or mExpandSet;
    end
    else if ANode.Keys[mIndex] = 'xmlDocFull' then
    begin
      ReadXmlDocFull(AReader, ANode, mIndex, mExpandSet, AValues);
    end
    else if not AReader.ReadFlag(ANode, mIndex, mFlags) and
      not TConfigurationPart<THintSettings>.ReadMember(AReader, ANode, mIndex,
      [TConfigurationMember<THintSettings>.Create('xmlDocMaxLines', ReadXmlDocMaxLines),
      TConfigurationMember<THintSettings>.Create('rationaleMarkers', ReadRationaleMarkers),
      TConfigurationMember<THintSettings>.Create('adrFolder', ReadAdrFolder),
      TConfigurationMember<THintSettings>.Create('unitContents', ReadUnitContents),
      TConfigurationMember<THintSettings>.Create('raisesDepth', ReadRaisesDepth)], AValues) then
    begin
      AReader.ReportUnknown(ANode, mIndex, 'hints');
    end;
  end;
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadHints(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: THintSettings;
begin
  mValues := THintSettings.From(ASettings);
  ReadHintsValues(AReader, ANode, mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeHints(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  THintSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'hints'; Read: ReadHints; Take: TakeHints);

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.Hints.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
