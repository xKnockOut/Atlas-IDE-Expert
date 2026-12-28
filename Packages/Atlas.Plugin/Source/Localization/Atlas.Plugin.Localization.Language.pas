/// <summary>Sprache der Plugin-Texte für alle Schichten und Verzeichnis der Texttabellen (#446, #1458).</summary>
/// <remarks>
/// Die IDE-Schicht setzt sie beim Laden nach der Sprache der IDE (TAtlasStrings.Language ist nur ein anderer Zugang
/// dazu). Core darf Atlas.Plugin.Localization.Strings nicht verwenden (Architektur, #406); seine Units halten ihre
/// Benutzertexte deshalb neben dem Code in eigenen Tabellen
///   cTexts: array[TXyzText] of TAtlasUiText = ((De: '…'; En: '…'), …);
/// und lesen sie mit cTexts[Id].Text bzw. .Fmt([…]). Jede Tabelle meldet sich im initialization-Teil an
/// (TAtlasTextLanguage.AddTable); der Test prüft alle: kein leerer Text, gleiche Platzhalter in beiden Sprachen.
/// Bezeichner, Signaturen, XMLDoc-Inhalte und Protokollzeilen werden nie übersetzt.</remarks>
unit Atlas.Plugin.Localization.Language;

interface

uses
  Atlas.Text.Bilingual;

{$SCOPEDENUMS ON}

uses
  Atlas.Text.TestSeam;

type
  TAtlasLanguage = (German, English);

  /// <summary>Ein Text der Oberfläche in beiden Sprachen; Eintrag einer Texttabelle.</summary>
  TAtlasUiText = TBilingualText;

  /// <summary>Zugriff auf einen Text in der Sprache der Oberfläche.</summary>
  TAtlasUiTextHelper = record helper for TBilingualText
    /// <summary>Text in der aktuellen Sprache (TAtlasTextLanguage.Current).</summary>
    function Text: string;
    /// <summary>Text der aktuellen Sprache mit Platzhaltern wie Format.</summary>
    function Fmt(const AArgs: array of const): string;
  end;

  /// <summary>Eine angemeldete Texttabelle.</summary>
  TAtlasTextTableEntry = record
    /// <summary>Name der Unit, die die Tabelle hält.</summary>
    Name: string;
    Texts: TArray<TAtlasUiText>;
  end;

  /// <summary>Aktuelle Sprache der Plugin-Texte und Verzeichnis der Texttabellen. Gesetzt wird nur im
  /// Hauptthread beim Laden, gelesen von überall.</summary>
  TAtlasTextLanguage = class
  private class var
    FCurrent: TAtlasLanguage;
    FTables: TArray<TAtlasTextTableEntry>;
  public
    /// <summary>Aktuelle Sprache der Plugin-Texte.</summary>
    class property Current: TAtlasLanguage read FCurrent write FCurrent;
    /// <summary>True bei englischer Oberfläche.</summary>
    class function IsEnglish: Boolean; static;
    /// <summary>Meldet eine Tabelle an (nur im initialization-Teil).</summary>
    class procedure AddTable(const AName: string; const ATexts: array of TAtlasUiText); static;
    /// <summary>Angemeldete Texttabellen (für Übersetzungsprüfung und RestoreTables).</summary>
    class function Tables: TArray<TAtlasTextTableEntry>; static;
    /// <summary>Setzt das Verzeichnis auf einen vorher mit Tables gemerkten Stand zurück. Nur für Tests: Eine
    /// probeweise angemeldete Tabelle bliebe sonst bis Programmende stehen (Leckmonitor, Übersetzungsprüfung).
    /// </summary>
    [TestSeam]
    class procedure RestoreTables(const ATables: TArray<TAtlasTextTableEntry>); static;
    /// <summary>Kennung der aktuellen Sprache für den Server (#1458): "de" oder "en" (initialize.locale,
    /// --locale).</summary>
    class function Code: string; static;
    /// <summary>Text aus einer Datei mit beiden Sprachen (tips.json, whatsnew.json): mit AEnglish AEnglishText,
    /// wenn es ihn gibt, sonst AGermanText.</summary>
    class function Pick(const AGermanText, AEnglishText: string; AEnglish: Boolean): string; static;
  end;

  /// <summary>Woher die Sprache der IDE stammt (#446, Protokollzeile beim Laden).</summary>
  TAtlasIdeLanguageSource = (Resources, Registry, Windows, Fallback);

  /// <summary>Erkannte Sprache der IDE samt Quelle und gelesenem Wert.</summary>
  TAtlasIdeLanguage = record
    Language: TAtlasLanguage;
    Source: TAtlasIdeLanguageSource;
    /// <summary>Gelesener Wert der Quelle (Endung der Ressourcen, Eintrag der Registry); sonst ''.</summary>
    Value: string;
    /// <summary>Sprache aus dem, was die IDE zeigt (#446): Endung der geladenen Ressourcen-DLLs der IDE
    /// (coreide370.de), sonst Eintrag für bds.exe unter Software\Embarcadero\Locales (BDSSetLang, Installer),
    /// sonst die Anzeigesprache von Windows (AWindowsGerman), sonst Englisch. Eine erkannte Sprache außer
    /// Deutsch gilt als Englisch und entscheidet ebenso; leere Angaben überspringt die Wahl.</summary>
    class function Decide(const AResourceCodes: TArray<string>; const ARegistered: string;
      AWindowsGerman: Boolean): TAtlasIdeLanguage; static;
    /// <summary>Kurzbeschreibung für atlas.log, etwa „de (Ressourcen: DE)“.</summary>
    function Describe: string;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasUiTextHelper }

function TAtlasUiTextHelper.Text: string;
begin
  Result := Pick(TAtlasTextLanguage.IsEnglish);
end;

function TAtlasUiTextHelper.Fmt(const AArgs: array of const): string;
begin
  Result := PickFmt(TAtlasTextLanguage.IsEnglish, AArgs);
end;

{ TAtlasTextLanguage }

class function TAtlasTextLanguage.IsEnglish: Boolean;
begin
  Result := FCurrent = TAtlasLanguage.English;
end;

class procedure TAtlasTextLanguage.AddTable(const AName: string; const ATexts: array of TAtlasUiText);
var
  mTable: TAtlasTextTableEntry;
  mIndex: Integer;
begin
  mTable.Name := AName;
  SetLength(mTable.Texts, Length(ATexts));
  for mIndex := 0 to High(ATexts) do
  begin
    mTable.Texts[mIndex] := ATexts[mIndex];
  end;
  FTables := FTables + [mTable];
end;

class function TAtlasTextLanguage.Tables: TArray<TAtlasTextTableEntry>;
begin
  Result := FTables;
end;

class procedure TAtlasTextLanguage.RestoreTables(const ATables: TArray<TAtlasTextTableEntry>);
begin
  FTables := ATables;
end;

class function TAtlasTextLanguage.Code: string;
begin
  if FCurrent = TAtlasLanguage.English then
  begin
    Result := 'en';
  end
  else
  begin
    Result := 'de';
  end;
end;

class function TAtlasTextLanguage.Pick(const AGermanText, AEnglishText: string; AEnglish: Boolean): string;
begin
  Result := AGermanText;
  if AEnglish and (AEnglishText <> '') then
  begin
    Result := AEnglishText;
  end;
end;

/// <summary>Sprachteil einer Kennung in Großbuchstaben: „de-DE“ → „DE“, „DEU“ bleibt „DEU“.</summary>
function PrimaryCode(const ACode: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to Length(ACode) do
  begin
    if not CharInSet(ACode[mIndex], ['A'..'Z', 'a'..'z']) then
    begin
      Break;
    end;
    Result := Result + UpCase(ACode[mIndex]);
  end;
end;

/// <summary>Sprache zu ACode; False bei leerer Kennung.</summary>
function TryLanguageOf(const ACode: string; out ALanguage: TAtlasLanguage): Boolean;
var
  mPrimary: string;
begin
  mPrimary := PrimaryCode(Trim(ACode));
  Result := mPrimary <> '';
  ALanguage := TAtlasLanguage.English;
  if (mPrimary = 'DE') or (mPrimary = 'DEU') then
  begin
    ALanguage := TAtlasLanguage.German;
  end;
end;

{ TAtlasIdeLanguage }

class function TAtlasIdeLanguage.Decide(const AResourceCodes: TArray<string>; const ARegistered: string;
  AWindowsGerman: Boolean): TAtlasIdeLanguage;
var
  mCode: string;
begin
  Result := Default(TAtlasIdeLanguage);
  for mCode in AResourceCodes do
  begin
    if TryLanguageOf(mCode, Result.Language) then
    begin
      Result.Source := TAtlasIdeLanguageSource.Resources;
      Result.Value := Trim(mCode);
      Exit;
    end;
  end;
  if TryLanguageOf(ARegistered, Result.Language) then
  begin
    Result.Source := TAtlasIdeLanguageSource.Registry;
    Result.Value := Trim(ARegistered);
    Exit;
  end;
  Result.Source := TAtlasIdeLanguageSource.Fallback;
  Result.Language := TAtlasLanguage.English;
  if AWindowsGerman then
  begin
    Result.Source := TAtlasIdeLanguageSource.Windows;
    Result.Language := TAtlasLanguage.German;
  end;
end;

function TAtlasIdeLanguage.Describe: string;
const
  cLanguages: array[TAtlasLanguage] of string = ('de', 'en');
  cSources: array[TAtlasIdeLanguageSource] of string = ('Ressourcen', 'Registry Locales', 'Windows',
    'Vorgabe');
begin
  Result := cLanguages[Language] + ' (' + cSources[Source];
  if Value <> '' then
  begin
    Result := Result + ': ' + Value;
  end;
  Result := Result + ')';
end;

initialization
  // Wie Atlas.Plugin.Localization.Strings: Deutsch, bis die IDE-Schicht die Sprache der IDE setzt (Tests sehen die
  // bisherigen Texte).
  TAtlasTextLanguage.Current := TAtlasLanguage.German;

end.
