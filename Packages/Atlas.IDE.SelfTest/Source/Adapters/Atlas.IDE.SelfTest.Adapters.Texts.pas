/// <summary>Meldungen des Adapters zur IDE auf Deutsch und Englisch (Bereitschaft, Dateien, Befehle, Tasten,
/// Berichtsdialog).</summary>
/// <remarks>
/// Meldungen des Adapters zur IDE (#3638) auf Deutsch und Englisch (#1455): warum Atlas nicht bereit ist, warum eine
/// Datei, ein Befehl oder eine Taste nicht ausführbar ist, warum sich ein Modul nicht ab- oder anmelden (#3926) oder
/// eine Störung nicht auslösen lässt (#4013), die Texte des Dialogs für den Bericht. Die Sprache bestimmt
/// Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Die Texte des Fensters stehen in
/// Atlas.IDE.SelfTest.Scenarios.Hosting.Texts, die des Moduls in Atlas.IDE.SelfTest.Shell.Texts. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Adapters.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSelfTestAdapterTextId = (
    ServerNotStarted, ServerStarting, ServerFailed, ServerStopped, ServerIndexing, ServerIndexingUnknown,
    ProjectNotOpened, FileNotOpened, NoEditor, CaretNotMoved, CommandUnknown, KeyNotForeground, KeyNoEditor,
    KeySendFailed, ReportDialogTitle, ReportDialogFilter, UnloadUnavailable, OwnModule, ModuleUnknown,
    ModuleNotRegistered, ModuleRegistered, ModuleFailed, PackageNotFound, PackageStillLoaded, PackageNotLoaded,
    FaultsUnavailable, FaultsNotEnded);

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
     'Selbsttest-Bericht (*.json)|*.json|Alle Dateien (*.*)|*.*',
     'Atlas bietet hier kein Abmelden von Modulen an.',
     'Der Selbsttest meldet das Modul "%s" nicht ab; damit endete der Lauf.',
     'Das Modul "%s" ist unbekannt.',
     'Das Modul "%s" ist nicht angemeldet.',
     'Das Modul "%s" ist schon angemeldet.',
     'Das Modul "%s" ließ sich nicht ab- oder anmelden; der Grund steht im Protokoll.',
     'Zum Modul "%s" gibt es kein geladenes Package.',
     'Das Package von "%s" ist noch geladen; etwas anderes hält es fest.',
     'Das Package von "%s" ließ sich nicht laden: %s',
     'Atlas bietet hier kein Auslösen von Störungen an.',
     'Die Störungen ließen sich nicht beenden: %s'),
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
     'Self-test report (*.json)|*.json|All files (*.*)|*.*',
     'Atlas offers no way to unregister modules here.',
     'The self-test does not unregister the module "%s"; that would end the run.',
     'The module "%s" is unknown.',
     'The module "%s" is not registered.',
     'The module "%s" is already registered.',
     'The module "%s" could not be unregistered or registered; the reason is in the log.',
     'There is no loaded package for the module "%s".',
     'The package of "%s" is still loaded; something else holds it.',
     'The package of "%s" could not be loaded: %s',
     'Atlas offers no way to trigger faults here.',
     'The faults could not be ended: %s'));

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
