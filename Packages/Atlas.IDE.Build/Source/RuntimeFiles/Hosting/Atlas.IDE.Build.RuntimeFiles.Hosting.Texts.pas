/// <summary>Oberflächentexte des Fensters „Laufzeitdateien“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Laufzeitdateien“ (#573) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.RuntimeFiles.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRuntimeFilesTextId = (
    Title, ColumnFile, ColumnWhere, ColumnReason, CopyList, CopyNextToExe, Close, Summary, Hint, NotFound,
    Installation, ProgramFolder, SystemFolder, SearchPath, TableError, ConfirmCopy, Copied, CopyFailed, NothingToCopy,
    Reading, NoProject, NoServer, NoAnswer, AfterRelease, AfterReleaseOk);

  TAtlasRuntimeFilesStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasRuntimeFilesTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRuntimeFilesTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRuntimeFilesTextId] of string = (
    ('Laufzeitdateien: %s',
     'Datei',
     'Liegt in',
     'Wozu',
     'Liste kopieren',
     'Neben die exe kopieren',
     'Schließen',
     '%d Dateien für %s (%s, %s).',
     'Dateien, die nur in der Delphi-Installation liegen, fehlen auf einem anderen Rechner.',
     'nicht gefunden',
     'nur in der Installation',
     'beim Programm',
     'im System',
     'im Suchpfad',
     'Eigene Tabelle atlas-runtimefiles.json nicht lesbar: %s',
     '%d Dateien neben die exe kopieren (%s)? Vorhandene Dateien bleiben unberührt.',
     '%d Dateien kopiert.',
     'Nicht alle Dateien ließen sich kopieren (%d von %d).',
     'Es gibt nichts zu kopieren: Alles liegt schon beim Programm oder im System.',
     'Ermittle die Laufzeitdateien …',
     'Laufzeitdateien: Es ist kein Projekt geöffnet.',
     'Laufzeitdateien: Der Server läuft nicht.',
     'Laufzeitdateien: Keine Antwort vom Server (Projektdatei nicht lesbar?).',
     'Laufzeitdateien: %d nicht gefunden, %d nur in der Delphi-Installation (Befehl „Laufzeitdateien ermitteln“).',
     'Laufzeitdateien: Alles liegt beim Programm, im System oder im Suchpfad.'),
    ('Runtime files: %s',
     'File',
     'Found in',
     'Why',
     'Copy list',
     'Copy next to the exe',
     'Close',
     '%d files for %s (%s, %s).',
     'Files that exist only in the Delphi installation are missing on another machine.',
     'not found',
     'installation only',
     'next to the program',
     'in the system',
     'on the search path',
     'Own table atlas-runtimefiles.json not readable: %s',
     'Copy %d files next to the exe (%s)? Existing files stay untouched.',
     '%d files copied.',
     'Not every file could be copied (%d of %d).',
     'Nothing to copy: everything is already next to the program or in the system.',
     'Determining the runtime files…',
     'Runtime files: no project is open.',
     'Runtime files: the server is not running.',
     'Runtime files: no answer from the server (project file not readable?).',
     'Runtime files: %d not found, %d only in the Delphi installation (command "Determine runtime files").',
     'Runtime files: everything is next to the program, in the system or on the search path.'));

class function TAtlasRuntimeFilesStrings.Text(AId: TAtlasRuntimeFilesTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRuntimeFilesStrings.Fmt(AId: TAtlasRuntimeFilesTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
