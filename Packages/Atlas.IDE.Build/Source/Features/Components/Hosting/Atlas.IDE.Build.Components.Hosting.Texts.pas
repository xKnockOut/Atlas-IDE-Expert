/// <summary>Oberflächentexte des Fensters „Atlas Components“ (#3618) auf Deutsch und Englisch (#1455).</summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Build.Components.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasComponentsTextId = (
    Caption, Command, Refresh, SaveSbom, Complete, OriginAll, OriginInstallation, OriginLibrary,
    OriginProjectGroup, OriginRuntime, OnlyMissing, SearchHint, ColName, ColVersion, ColLicense, ColSupplier,
    ColUsedBy, GroupHeader, Missing, NoName, StatusCounts, StatusShown, StatusTarget, StatusMap, StatusMapStale,
    StatusMapMissing, Keys, Empty, Loading, NoServer, NoAnswer, NoMatch, DetailsNone, DetailsLine1,
    DetailsLine2, DetailsUsedBy, DetailsFolder, DetailsNoVersion, DetailsNoLicense, SbomWritten, SbomFailed,
    DialogTitle, DialogFolder, DialogName, DialogVersion, DialogLicense, DialogSupplier, DialogPurl,
    DialogSaveIn, DialogProject, DialogGlobal, DialogSave, DialogCancel, DialogInvalidLicense, DialogInvalid,
    DialogSaved, DialogNoFile, DialogReadFailed, DialogWriteFailed, Reloaded, Failed, Timeout,
    ExportCsv, CsvOrigin, CsvPlace, CsvPurl,
    CsvMissing, CsvTitle, CsvFilter, CsvWritten, CsvWriteFailed);

  TAtlasComponentsStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasComponentsTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasComponentsTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasComponentsTextId] of string = (
    (
     'Atlas Components',
     'Atlas: Komponenten (Stückliste) …',
     'Aktualisieren',
     'Stückliste speichern …',
     'Angaben ergänzen …',
     'Alle Herkunftsarten',
     'Embarcadero',
     'Bibliotheken',
     'Projektgruppe',
     'Laufzeitdateien',
     'Nur fehlende Angaben',
     'Name, Version oder Lizenz suchen',
     'Name',
     'Version',
     'Lizenz',
     'Lieferant',
     'Genutzt von',
     '%s · %d',
     'fehlt',
     '(ohne Namen)',
     '%d Komponenten · %d Angaben fehlen',
     '%d von %d gezeigt',
     '%s (%s, %s)',
     'abgeglichen mit %s %s',
     '%s ist älter als die Quelltexte',
     'Map-Datei nicht gefunden',
     'Enter Ordner öffnen · F2 Angaben ergänzen · Strg+S Stückliste speichern · Strg+E CSV exportieren',
     'Kein Projekt geöffnet.',
     'Stückliste wird ermittelt …',
     'Der Atlas-Server läuft nicht.',
     'Keine Antwort vom Server (Projekt nicht lesbar?).',
     'Keine Komponente passt zum Filter.',
     'Keine Komponente gewählt.',
     '%s %s · %s',
     'Lieferant %s',
     'von %d Units genutzt',
     'Ordner: %s',
     'ohne Version',
     'ohne Lizenz',
     'Stückliste geschrieben: %s (%d Komponenten).',
     'Stückliste nicht geschrieben (kein Projekt oder keine Antwort).',
     'Angaben ergänzen',
     'Ordner',
     'Name',
     'Version',
     'Lizenz (SPDX)',
     'Lieferant',
     'Package-URL',
     'Speichern in',
     'Projekt',
     'Alle Projekte',
     'Speichern',
     'Abbrechen',
     '%s Meinten Sie %s?',
     '%s',
     'Angaben gespeichert in %s.',
     'Die Einstellungsdatei ist nicht bekannt.',
     '%s lässt sich gerade nicht lesen (gesperrt?); nichts gespeichert. Bitte noch einmal versuchen.',
     '%s lässt sich nicht schreiben.',
     'Angaben von %s gespeichert; die Liste wird neu gelesen.',
     'Der Server konnte die Stückliste nicht ermitteln (Projekt nicht geladen?).',
     'Zeitüberschreitung: Der Server hat die Stückliste nicht rechtzeitig geliefert. Später „Aktualisieren“.',
     'CSV exportieren …',
     'Herkunft',
     'Ordner bzw. Datei',
     'PURL',
     'Fehlende Angaben',
     'Komponenten als CSV exportieren',
     'CSV-Dateien (*.csv)|*.csv|Alle Dateien (*.*)|*.*',
     'CSV gespeichert: %s (%d Zeilen).',
     'CSV nicht gespeichert: %s lässt sich nicht schreiben (%s).'),
    (
     'Atlas Components',
     'Atlas: Components (bill of materials) …',
     'Refresh',
     'Save SBOM …',
     'Complete details …',
     'All origins',
     'Embarcadero',
     'Libraries',
     'Project group',
     'Runtime files',
     'Only missing details',
     'Search name, version or license',
     'Name',
     'Version',
     'License',
     'Supplier',
     'Used by',
     '%s · %d',
     'missing',
     '(no name)',
     '%d components · %d details missing',
     '%d of %d shown',
     '%s (%s, %s)',
     'checked with %s %s',
     '%s is older than the source',
     'map file not found',
     'Enter open folder · F2 complete details · Ctrl+S save SBOM · Ctrl+E export CSV',
     'No project is open.',
     'Determining the bill of materials …',
     'The Atlas server is not running.',
     'No answer from the server (project not readable?).',
     'No component matches the filter.',
     'No component selected.',
     '%s %s · %s',
     'Supplier %s',
     'used by %d units',
     'Folder: %s',
     'no version',
     'no license',
     'Bill of materials written: %s (%d components).',
     'Bill of materials not written (no project or no answer).',
     'Complete details',
     'Folder',
     'Name',
     'Version',
     'License (SPDX)',
     'Supplier',
     'Package URL',
     'Save in',
     'Project',
     'All projects',
     'Save',
     'Cancel',
     '%s Did you mean %s?',
     '%s',
     'Details saved in %s.',
     'The settings file is not known.',
     '%s cannot be read right now (locked?); nothing was saved. Please try again.',
     '%s cannot be written.',
     'Details of %s saved; reloading the list.',
     'The server could not determine the bill of materials (project not loaded?).',
     'Timeout: the server did not deliver the bill of materials in time. Try “Refresh” later.',
     'Export CSV …',
     'Origin',
     'Folder or file',
     'Package URL',
     'Missing details',
     'Export components as CSV',
     'CSV files (*.csv)|*.csv|All files (*.*)|*.*',
     'CSV saved: %s (%d rows).',
     'CSV not saved: %s cannot be written (%s).'));

class function TAtlasComponentsStrings.Text(AId: TAtlasComponentsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasComponentsStrings.Fmt(AId: TAtlasComponentsTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
