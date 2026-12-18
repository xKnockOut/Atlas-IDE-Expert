/// <summary>Meldungen des Adapters zur IDE auf Deutsch und Englisch (Bereitschaft, Dateien, Befehle, Tasten,
/// Berichtsdialog).</summary>
/// <remarks>
/// Meldungen des Adapters zur IDE (#3638) auf Deutsch und Englisch (#1455): warum Atlas nicht bereit ist, warum eine
/// Datei, ein Befehl oder eine Taste nicht ausführbar ist, die Texte des Dialogs für den Bericht. Die Sprache bestimmt
/// Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Die Texte des Fensters stehen in
/// Atlas.IDE.SelfTest.Scenarios.Hosting.Texts, die des Moduls in Atlas.IDE.SelfTest.Shell.Texts. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Adapters.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSelfTestAdapterTextId = (
    ServerNotStarted, ServerStarting, ServerFailed, ServerStopped, ServerIndexing, ServerIndexingUnknown,
    ProjectNotOpened, FileNotOpened, NoEditor, CaretNotMoved, CommandUnknown, KeyNotForeground, KeyNoEditor,
    KeySendFailed, ReportDialogTitle, ReportDialogFilter);

  TAtlasSelfTestAdapterTexts = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche (bei jedem Aufruf neu gelesen).</summary>
    class function Text(AId: TAtlasSelfTestAdapterTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSelfTestAdapterTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSelfTestAdapterTextId] of string = (
    ('Der Atlas-Server ist nicht gestartet',
     'Der Atlas-Server startet',
     'Der Atlas-Server ist ausgefallen: %s',
     'Der Atlas-Server wurde beendet',
     'Der Server indexiert (%d %%)',
     'Der Server indexiert',
     'Die IDE konnte das Projekt "%s" nicht öffnen.',
     'Die IDE konnte die Datei "%s" nicht im Editor öffnen.',
     'Es ist kein Editor offen.',
     'Die Schreibmarke ließ sich nicht auf Zeile %d, Zeichen %d setzen.',
     'Der Atlas-Befehl "%s" ist unbekannt.',
     'Die IDE ist nicht das vorderste Fenster; Tasten kämen dort nicht an.',
     'Es gibt keinen Editor, der die Taste bekäme.',
     'Windows hat die Tasteneingabe nicht angenommen.',
     'Selbsttest-Bericht speichern',
     'Selbsttest-Bericht (*.json)|*.json|Alle Dateien (*.*)|*.*'),
    ('The Atlas server is not started',
     'The Atlas server is starting',
     'The Atlas server failed: %s',
     'The Atlas server was stopped',
     'The server is indexing (%d %%)',
     'The server is indexing',
     'The IDE could not open the project "%s".',
     'The IDE could not open the file "%s" in the editor.',
     'No editor is open.',
     'The caret could not be moved to line %d, character %d.',
     'The Atlas command "%s" is unknown.',
     'The IDE is not the foreground window; keys would not arrive there.',
     'There is no editor to receive the key.',
     'Windows did not accept the key input.',
     'Save self-test report',
     'Self-test report (*.json)|*.json|All files (*.*)|*.*'));

{ TAtlasSelfTestAdapterTexts }

class function TAtlasSelfTestAdapterTexts.Text(AId: TAtlasSelfTestAdapterTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSelfTestAdapterTexts.Fmt(AId: TAtlasSelfTestAdapterTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
