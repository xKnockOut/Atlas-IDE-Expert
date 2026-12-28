/// <summary>Sprache der Texte, die der Server erzeugt (#1458): Tabelle statt resourcestring, Sprache je
/// Aufruf.</summary>
/// <remarks>
/// Sprache der Texte, die der Server erzeugt (#1458): Befunde, Code-Aktionen,
/// Hover, Vorschauen und Meldungen an den Benutzer. Wie Atlas.Plugin.Localization.Strings im
/// Plugin (#446) eine Tabelle statt resourcestring, ohne Ressourcen-DLL.
///
/// Jede umgestellte Unit hält ihre Texte in einer eigenen Tabelle neben dem
/// Code, der sie benutzt (Kohäsion), als typisierte Konstante
///   cTexts: array[TXyzText] of TAtlasText = ((De: '…'; En: '…'), …);
/// und meldet sie im initialization-Teil an (TAtlasTextTables.Add). Der Test
/// Atlas.Common.Localization.Texts.Tests prüft alle angemeldeten Tabellen: Ein
/// fehlender oder leerer Eintrag und abweichende Platzhalter (%s, %d, %0:s …)
/// zwischen Deutsch und Englisch sind Übersetzungsfehler. Ein fehlender
/// Tabelleneintrag scheitert schon beim Übersetzen (Größe des Arrays).
///
/// Die Sprache wählt der Host einmal beim Start bzw. bei initialize
/// (TAtlasLocale.Resolve: Einstellung language, sonst die Sprache des Clients,
/// sonst Englisch) und bei geänderter Einstellung neu. Sie gilt für den ganzen
/// Prozess: Ein Server bedient genau einen Client. Bis ein Host sie setzt,
/// gilt Deutsch, damit Bibliotheksnutzer (Tests) die bisherigen Texte sehen.
/// Bezeichner, Signaturen und XMLDoc-Inhalte werden nie übersetzt.</remarks>
unit Atlas.Common.Localization.Texts;

interface

uses
  Atlas.Text.Bilingual;

{$SCOPEDENUMS ON}

type
  /// <summary>Sprache der Servertexte. Eigener Name, weil das Testprojekt auch TAtlasLanguage aus
  /// Atlas.Plugin.Localization.Strings sieht.</summary>
  TTextLanguage = (German, English);

  /// <summary>Ein Text in beiden Sprachen; Eintrag einer Texttabelle.</summary>
  TAtlasText = TBilingualText;

  /// <summary>Zugriff auf einen Text in der aktuellen Sprache des Prozesses.</summary>
  TAtlasTextHelper = record helper for TBilingualText
    /// <summary>Text in der aktuellen Sprache (TAtlasLocale.Language).</summary>
    function Text: string;
    /// <summary>Text in ALanguage.</summary>
    function TextIn(ALanguage: TTextLanguage): string;
    /// <summary>Text der aktuellen Sprache mit Platzhaltern wie Format.</summary>
    function Fmt(const AArgs: array of const): string;
  end;

  /// <summary>Aktuelle Sprache und ihre Kennungen ("de", "en", "de-DE" …).</summary>
  TAtlasLocale = record
  private class var
    FLanguage: TTextLanguage;
  public
    /// <summary>Sprache, in der der Prozess gerade Texte liefert; gesetzt über Use.</summary>
    class function Language: TTextLanguage; static;
    /// <summary>Setzt die Sprache für alle folgenden Texte des Prozesses.</summary>
    class procedure Use(ALanguage: TTextLanguage); static;
    /// <summary>"de", "DE", "de-DE", "de_AT" → Deutsch; "en", "en-US" … → Englisch; sonst False.</summary>
    class function TryParse(const ACode: string; out ALanguage: TTextLanguage): Boolean; static;
    /// <summary>Kurzkennung "de" bzw. "en".</summary>
    class function Code(ALanguage: TTextLanguage): string; static;
    /// <summary>Einstellung language (ASetting, '' = nicht gesetzt), sonst die Sprache des Clients (AClient, z. B.
    /// initializationOptions.locale oder initialize.locale), sonst Englisch.</summary>
    class function Resolve(const ASetting, AClient: string): TTextLanguage; static;
  end;

  /// <summary>Eine angemeldete Texttabelle.</summary>
  TAtlasTextTable = record
    /// <summary>Name der Unit, die die Tabelle hält.</summary>
    Name: string;
    Texts: TArray<TAtlasText>;
  end;

  /// <summary>Verzeichnis aller Texttabellen für die Prüfung auf Übersetzungsfehler. Angemeldet wird nur im
  /// initialization-Teil (ein Thread), gelesen danach.</summary>
  TAtlasTextTables = record
  private class var
    FTables: TArray<TAtlasTextTable>;
  public
    /// <summary>Meldet die Texttabelle ATexts der Unit AName für die Prüfung auf Übersetzungsfehler an; nur im
    /// initialization-Teil rufen (nicht threadsicher).</summary>
    class procedure Add(const AName: string; const ATexts: array of TAtlasText); static;
    /// <summary>Alle angemeldeten Texttabellen in der Reihenfolge der Anmeldung.</summary>
    class function Tables: TArray<TAtlasTextTable>; static;
    /// <summary>Übersetzungsfehler in ATable: leere Einträge und abweichende Platzhalter, je einer als Text mit
    /// Tabelle und Position; leer ohne Fehler.</summary>
    class function Problems(const ATable: TAtlasTextTable): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasTextHelper }

function TAtlasTextHelper.Text: string;
begin
  Result := TextIn(TAtlasLocale.Language);
end;

function TAtlasTextHelper.TextIn(ALanguage: TTextLanguage): string;
begin
  Result := Pick(ALanguage = TTextLanguage.English);
end;

function TAtlasTextHelper.Fmt(const AArgs: array of const): string;
begin
  Result := PickFmt(TAtlasLocale.Language = TTextLanguage.English, AArgs);
end;

{ TAtlasLocale }

class function TAtlasLocale.Language: TTextLanguage;
begin
  Result := FLanguage;
end;

class procedure TAtlasLocale.Use(ALanguage: TTextLanguage);
begin
  FLanguage := ALanguage;
end;

class function TAtlasLocale.TryParse(const ACode: string; out ALanguage: TTextLanguage): Boolean;
var
  mPrimary: string;
  mEnd: Integer;
begin
  mPrimary := LowerCase(Trim(ACode));
  mEnd := Pos('-', mPrimary);
  if mEnd = 0 then
  begin
    mEnd := Pos('_', mPrimary);
  end;
  if mEnd > 0 then
  begin
    mPrimary := Copy(mPrimary, 1, mEnd - 1);
  end;
  Result := True;
  ALanguage := TTextLanguage.English;
  if mPrimary = 'de' then
  begin
    ALanguage := TTextLanguage.German;
  end
  else if mPrimary <> 'en' then
  begin
    Result := False;
  end;
end;

class function TAtlasLocale.Code(ALanguage: TTextLanguage): string;
begin
  if ALanguage = TTextLanguage.German then
  begin
    Result := 'de';
  end
  else
  begin
    Result := 'en';
  end;
end;

class function TAtlasLocale.Resolve(const ASetting, AClient: string): TTextLanguage;
begin
  if TryParse(ASetting, Result) then
  begin
    Exit;
  end;
  if TryParse(AClient, Result) then
  begin
    Exit;
  end;
  Result := TTextLanguage.English;
end;

{ TAtlasTextTables }

class procedure TAtlasTextTables.Add(const AName: string; const ATexts: array of TAtlasText);
var
  mTable: TAtlasTextTable;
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

class function TAtlasTextTables.Tables: TArray<TAtlasTextTable>;
begin
  Result := FTables;
end;

class function TAtlasTextTables.Problems(const ATable: TAtlasTextTable): TArray<string>;
var
  mIndex: Integer;
  mText: TAtlasText;
begin
  Result := nil;
  for mIndex := 0 to High(ATable.Texts) do
  begin
    mText := ATable.Texts[mIndex];
    if not mText.IsComplete then
    begin
      // Für Entwickler im Test, nicht für Benutzer.
      Result := Result + [Format(
        '%s, Eintrag %d: Text fehlt oder Platzhalter weichen ab (De "%s", En "%s")', // german-ok
        [ATable.Name, mIndex, mText.De, mText.En])];
    end;
  end;
end;

end.
