/// <summary>Oberflächentexte der Suche über alle Projektoptionen auf Deutsch und Englisch, dazu Texte zu einem
/// Treffer.</summary>
/// <remarks>
/// Oberflächentexte der Suche über alle Projektoptionen (#792) auf Deutsch und Englisch und die Texte, die aus einem
/// Treffer entstehen (Wert in der Liste, Hinweiszeile, Text für die Zwischenablage). Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.ProjectOptionSearch.Hosting.Texts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectOptionSearch.Contract;

{$SCOPEDENUMS ON}

type
  TAtlasOptionSearchTextId = (
    Command, Title, SearchLabel, SearchHint, ColumnOption, ColumnPage, ColumnValue, DetailColumn, DetailValue,
    DetailOrigin, OpenPage, Copy, Close, Footer, Reading, Summary, SummaryAll, NoHits, NotSet, NoPage, NoProject,
    NoServer, NoAnswer, PageNotSelected, PageNotOpened, Copied, CopyPage, CopySwitch, SettingsWindow, PaletteTitle,
    PaletteStatus, PaletteEmpty, PaletteNoHits);

  TAtlasOptionSearchStrings = class
  public const
    /// <summary>Trenner der Teile einer Zeile und der Werte in der Liste.</summary>
    cPartSeparator = ' · ';
    cValueSeparator = ' | ';
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasOptionSearchTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasOptionSearchTextId; const AArgs: array of const): string; static;
    /// <summary>Wert der Option für die Liste: die verschiedenen Werte, getrennt durch „ | “; ohne Wert „nicht
    /// gesetzt“.</summary>
    class function ValueSummary(const AHit: TAtlasOptionSearchHit): string; static;
    /// <summary>Wert einer Zelle für die Liste der Spalten; ohne Wert „nicht gesetzt“.</summary>
    class function CellText(const ACell: TAtlasOptionSearchCell): string; static;
    /// <summary>Hinweiszeile zum Treffer: Eigenschaft, Schalter, Seite; ohne Seite der Hinweis darauf.</summary>
    class function HitNote(const AHit: TAtlasOptionSearchHit): string; static;
    /// <summary>Text für die Zwischenablage: Anzeigename, Eigenschaft, Seite, Schalter und der Wert je Spalte.
    /// </summary>
    class function CopyText(const AHit: TAtlasOptionSearchHit; const AColumns: TArray<string>): string; static;
    /// <summary>Hinweis, wenn die Seite nicht gewählt werden konnte: nennt Option und Seite.</summary>
    class function PageHint(const AHit: TAtlasOptionSearchHit): string; static;
    /// <summary>Zeile der Statuszeile: „n Optionen“ bzw. „n von m Optionen“.</summary>
    class function CountText(AShown, ATotal: Integer): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasOptionSearchTextId] of string = (
    ('Optionen suchen …',
     'Projektoptionen durchsuchen: %s',
     'Suchen',
     'Name, Schalter ($R) oder Wert',
     'Option',
     'Seite',
     'Wert',
     'Konfiguration, Plattform',
     'Wert',
     'Herkunft',
     'Seite öffnen',
     'Kopieren',
     'Schließen',
     'Enter: Seite öffnen · Strg+C: Name und Werte kopieren · Esc: schließen',
     'Suche …',
     '%d von %d Optionen.',
     '%d Optionen.',
     'Keine Option gefunden.',
     'nicht gesetzt (Vorgabe des Compilers)',
     'Atlas kennt die Seite dieser Option nicht; die Projektoptionen öffnen auf der zuletzt benutzten Seite.',
     'Optionen suchen: Es ist kein Projekt geöffnet.',
     'Optionen suchen: Der Server läuft nicht.',
     'Optionen suchen: Keine Antwort vom Server (Projektdatei nicht lesbar?).',
     'Projektoptionen: Atlas konnte die Seite nicht wählen. Die Option %s steht unter %s.',
     'Projektoptionen: Die Projektoptionen ließen sich nicht öffnen.',
     'Kopiert: %s',
     'Seite: %s',
     'Schalter: %s',
     'Fenster „Optionen suchen“',
     'Projektoptionen',
     'Enter: Seite öffnen · Strg+C: kopieren',
     'Nach „option:“ Name, Schalter ($R) oder Wert eingeben.',
     'Keine Option gefunden.'),
    ('Search options…',
     'Search project options: %s',
     'Search',
     'Name, switch ($R) or value',
     'Option',
     'Page',
     'Value',
     'Configuration, platform',
     'Value',
     'Origin',
     'Open page',
     'Copy',
     'Close',
     'Enter: open page · Ctrl+C: copy name and values · Esc: close',
     'Searching…',
     '%d of %d options.',
     '%d options.',
     'No option found.',
     'not set (compiler default)',
     'Atlas does not know the page of this option; the project options open on the page used last.',
     'Search options: no project is open.',
     'Search options: the server is not running.',
     'Search options: no answer from the server (project file not readable?).',
     'Project options: Atlas could not select the page. The option %s is on %s.',
     'Project options: the project options could not be opened.',
     'Copied: %s',
     'Page: %s',
     'Switch: %s',
     'Option search window',
     'Project options',
     'Enter: open page · Ctrl+C: copy',
     'Type a name, switch ($R) or value after "option:".',
     'No option found.'));

class function TAtlasOptionSearchStrings.Text(AId: TAtlasOptionSearchTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasOptionSearchStrings.Fmt(AId: TAtlasOptionSearchTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasOptionSearchStrings.ValueSummary(const AHit: TAtlasOptionSearchHit): string;
begin
  Result := string.Join(cValueSeparator, AHit.DistinctValues);
  if not AHit.IsSet then
  begin
    Result := Text(TAtlasOptionSearchTextId.NotSet);
  end;
end;

class function TAtlasOptionSearchStrings.CellText(const ACell: TAtlasOptionSearchCell): string;
begin
  Result := ACell.Value;
  if not ACell.Present then
  begin
    Result := Text(TAtlasOptionSearchTextId.NotSet);
  end;
end;

class function TAtlasOptionSearchStrings.HitNote(const AHit: TAtlasOptionSearchHit): string;
var
  mParts: TArray<string>;
  mPart: string;
begin
  mParts := nil;
  for mPart in [AHit.Name, AHit.Switch, AHit.LongSwitch, AHit.Page] do
  begin
    if mPart <> '' then
    begin
      mParts := mParts + [mPart];
    end;
  end;
  if not AHit.HasPage then
  begin
    mParts := mParts + [Text(TAtlasOptionSearchTextId.NoPage)];
  end;
  Result := string.Join(cPartSeparator, mParts);
end;

class function TAtlasOptionSearchStrings.CopyText(const AHit: TAtlasOptionSearchHit;
  const AColumns: TArray<string>): string;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := TArray<string>.Create(AHit.Display + ' (' + AHit.Name + ')');
  if AHit.Page <> '' then
  begin
    mLines := mLines + [Fmt(TAtlasOptionSearchTextId.CopyPage, [AHit.Page])];
  end;
  if AHit.Switch <> '' then
  begin
    mLines := mLines + [Fmt(TAtlasOptionSearchTextId.CopySwitch, [AHit.Switch])];
  end;
  for mIndex := 0 to High(AHit.Cells) do
  begin
    if mIndex <= High(AColumns) then
    begin
      mLines := mLines + [AColumns[mIndex] + ': ' + CellText(AHit.Cells[mIndex])];
    end;
  end;
  Result := string.Join(#13#10, mLines);
end;

class function TAtlasOptionSearchStrings.PageHint(const AHit: TAtlasOptionSearchHit): string;
begin
  Result := Fmt(TAtlasOptionSearchTextId.PageNotSelected, [AHit.Display, AHit.Page]);
end;

class function TAtlasOptionSearchStrings.CountText(AShown, ATotal: Integer): string;
begin
  if ATotal > AShown then
  begin
    Result := Fmt(TAtlasOptionSearchTextId.Summary, [AShown, ATotal]);
  end
  else
  begin
    Result := Fmt(TAtlasOptionSearchTextId.SummaryAll, [AShown]);
  end;
end;

end.
