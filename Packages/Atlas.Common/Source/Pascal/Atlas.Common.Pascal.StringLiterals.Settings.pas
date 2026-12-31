/// <summary>Einstellungen für Klartext als String-Literal: Abschnitt stringLiteral von atlas.json (#312).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage; der Typ steht im Vertrag. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Pascal.StringLiterals.Settings;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract;

type
  /// <summary>Abschnitt "stringLiteral": liest und legt TStringLiteralSettings ab.</summary>
  TStringLiteralSection = record
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TStringLiteralSettings; static;
    /// <summary>Legt AValues in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    class procedure StoreIn(var ASettings: TServerSettings; const AValues: TStringLiteralSettings); static;
  end;

implementation

uses
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'stringLiteral';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TStringLiteralSettingsText = (AllowedAreAutoMultilineAnd, AllowedAreSLineBreak1310, MaxLineLengthMustBeAWhole);

const
  cTexts: array[TStringLiteralSettingsText] of TAtlasText = (
    (De: 'Erlaubt sind "auto", "multiline" und "concat"'; En: 'Allowed are "auto", "multiline" and "concat"'),
    (De: 'Erlaubt sind "sLineBreak", "#13#10", "#10", "space" und "none"';
     En: 'Allowed are "sLineBreak", "#13#10", "#10", "space" and "none"'),
    (De: '"maxLineLength" muss eine ganze Zahl ab 0 sein'; En: '"maxLineLength" must be a whole number from 0'));

{$SCOPEDENUMS OFF}

{ TStringLiteralSection }

class function TStringLiteralSection.From(const ASettings: TServerSettings): TStringLiteralSettings;
begin
  Result := TConfigurationPart<TStringLiteralSettings>.Get(ASettings, cSection, TStringLiteralSettings.Default);
end;

class procedure TStringLiteralSection.StoreIn(var ASettings: TServerSettings; const AValues: TStringLiteralSettings);
begin
  TConfigurationPart<TStringLiteralSettings>.Put(ASettings, cSection, AValues);
end;

/// <summary>Glied "style".</summary>
procedure ReadLiteralStyle(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TStringLiteralSettings);
const
  cNames: array[0..2] of string = ('auto', 'multiline', 'concat');
  cStyles: array[0..2] of TStringLiteralStyle = (TStringLiteralStyle.Auto, TStringLiteralStyle.Multiline,
    TStringLiteralStyle.Concat);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, AKey, cNames, cTexts[TStringLiteralSettingsText.AllowedAreAutoMultilineAnd].Text,
    mIndex) then
  begin
    AValues.Style := cStyles[mIndex];
  end;
end;

/// <summary>Glied "lineBreak".</summary>
procedure ReadLiteralBreak(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TStringLiteralSettings);
const
  cNames: array[0..4] of string = ('sLineBreak', '#13#10', '#10', 'space', 'none');
  cBreaks: array[0..4] of TStringLiteralBreak = (TStringLiteralBreak.SLineBreak, TStringLiteralBreak.CrLf,
    TStringLiteralBreak.Lf, TStringLiteralBreak.Space, TStringLiteralBreak.None);
var
  mIndex: Integer;
begin
  if AReader.ExpectChoice(AValue, AKey, cNames, cTexts[TStringLiteralSettingsText.AllowedAreSLineBreak1310].Text,
    mIndex) then
  begin
    AValues.LineBreak := cBreaks[mIndex];
  end;
end;

/// <summary>Glied "maxLineLength".</summary>
procedure ReadMaxLineLength(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TStringLiteralSettings);
begin
  AReader.ExpectInteger(AValue, 0, MaxInt, cTexts[TStringLiteralSettingsText.MaxLineLengthMustBeAWhole].Text,
    AValues.MaxLineLength);
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadStringLiteral(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TStringLiteralSettings;
begin
  mValues := TStringLiteralSection.From(ASettings);
  TConfigurationPart<TStringLiteralSettings>.Read(AReader, ANode, cSection, [], [],
    [TConfigurationMember<TStringLiteralSettings>.Create('style', ReadLiteralStyle),
    TConfigurationMember<TStringLiteralSettings>.Create('lineBreak', ReadLiteralBreak),
    TConfigurationMember<TStringLiteralSettings>.Create('maxLineLength', ReadMaxLineLength)], mValues);
  TStringLiteralSection.StoreIn(ASettings, mValues);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeStringLiteral(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TStringLiteralSection.StoreIn(ATarget, TStringLiteralSection.From(ASource));
end;

const
  cRegistration: TConfigurationSection = (Section: 'stringLiteral'; Read: ReadStringLiteral; Take: TakeStringLiteral);

initialization
  TAtlasTextTables.Add('Atlas.Common.Pascal.StringLiterals.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
