/// <summary>Vertrag des Fensters „Veraltete Aufrufe“ zwischen Kern und IDE-Seite: Gruppen, Verwendungen, Logik und
/// Dienste.</summary>
/// <remarks>
/// Fenster „Veraltete Aufrufe“ (#568): Vertrag zwischen dem Kern (Atlas.IDE.Build.DeprecatedUsages.Providers.View:
/// Antwort lesen, Argumente bauen; …Providers.BuildMemory: Meldungen des letzten Builds) und der IDE-Seite (Hosting).
/// Gruppen, Zahl der Verwendungen, Ersatz und die Änderung zum Ersetzen kommen fertig vom Server
/// (atlas.server.deprecatedUsages); das Plugin wertet weder den Quelltext noch den deprecated-Text selbst
/// aus.</remarks>
unit Atlas.IDE.Build.DeprecatedUsages.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Ausgang von „Alle ersetzen“: Applied = Dateien geändert, Cancelled = Vorschau abgelehnt, Failed =
  /// nichts geändert (Grund in der Meldungsansicht).</summary>
  TAtlasDeprecatedOutcome = (Applied, Cancelled, Failed);
  {$SCOPEDENUMS OFF}

  /// <summary>Eine Stelle, an der ein veraltetes Symbol benutzt wird; Zeile und Spalte ab 1.</summary>
  TAtlasDeprecatedUsage = record
    FileName: string;
    Line: Integer;
    Column: Integer;
    /// <summary>Nur aus der Compilermeldung des letzten Builds bekannt (der Index sieht die Stelle nicht).</summary>
    FromBuild: Boolean;
  end;

  /// <summary>Alle Verwendungen eines veralteten Symbols.</summary>
  TAtlasDeprecatedGroup = record
    Symbol: string;
    /// <summary>Compilernummer: W1000, W1001 oder W1006 (Unit).</summary>
    Code: string;
    /// <summary>Meldung der Regel mit dem Grund aus dem deprecated-Text.</summary>
    Message: string;
    /// <summary>Ersatz aus dem deprecated-Text; '' ohne.</summary>
    Replacement: string;
    /// <summary>„Alle ersetzen“ ist erlaubt: eindeutiger Ersatz, jede Stelle bekannt.</summary>
    Replaceable: Boolean;
    Usages: TArray<TAtlasDeprecatedUsage>;
    /// <summary>WorkspaceEdit als JSON-Text; '' ohne Ersatz.</summary>
    EditJson: string;
  end;

  TAtlasDeprecatedAnswer = record
    Groups: TArray<TAtlasDeprecatedGroup>;
    Summary: string;
    /// <summary>Geprüfte und nicht lesbare Dateien.</summary>
    Files: Integer;
    Skipped: Integer;
  end;

  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone läuft im Hauptthread. False = nicht gestartet.
  /// </summary>
  TAtlasDeprecatedRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Quelltexte des aktiven Projekts (.pas, .dpr, .dpk); leer ohne Projekt.</summary>
  TAtlasDeprecatedFiles = reference to function: TArray<string>;

  /// <summary>Compilermeldungen des letzten Builds.</summary>
  TAtlasDeprecatedBuildMessages = reference to function: TArray<TAtlasCompilerMessage>;

  /// <summary>Vorschau zeigen und die Änderung der Gruppe anwenden: ein Rückgängig-Schritt je Datei (Hauptthread).
  /// </summary>
  TAtlasDeprecatedReplace = reference to function(const AGroup: TAtlasDeprecatedGroup): TAtlasDeprecatedOutcome;

  /// <summary>Zur Stelle springen; Zeile und Spalte ab 1.</summary>
  TAtlasDeprecatedJump = reference to procedure(const AFileName: string; ALine, AColumn: Integer);

  /// <summary>Merkt die Meldungen eines bewerteten Builds (Hörer auf Builds, Hauptthread).</summary>
  TAtlasDeprecatedRemember = reference to procedure(const AMessages: TArray<TAtlasCompilerMessage>;
    const AProject: TAtlasCompileProject);

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  IAtlasDeprecatedLogic = interface
    ['{29195A9C-9FDE-4611-A5B0-AA8BB9057DD0}']
    /// <summary>Antwort des Servers lesen; False bei leerer oder unlesbarer Antwort.</summary>
    function Read(const AText: string; out AAnswer: TAtlasDeprecatedAnswer): Boolean;
    /// <summary>Argumente des Befehls als JSON-Array; von den Meldungen zählen nur die Nummern „veraltet“.</summary>
    function Arguments(const AFiles: TArray<string>; const AMessages: TArray<TAtlasCompilerMessage>): string;
    /// <summary>Ist ACode eine Meldung zu veralteten Symbolen oder Units (W1000, W1001, W1006)?</summary>
    function IsDeprecatedCode(const ACode: string): Boolean;
  end;

  /// <summary>Gedächtnis der Builds: die Meldungen zu veralteten Symbolen des letzten Builds je Projekt.</summary>
  IAtlasDeprecatedBuildMemory = interface
    ['{D0B7A3F6-5E12-4C89-A64D-3F81E9C2570B}']
    /// <summary>Merkt die Meldungen zu veralteten Symbolen aus AMessages; ein neuer Build ersetzt die des Projekts,
    /// eine Hintergrundprüfung zählt nicht.</summary>
    procedure Remember(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject);
    /// <summary>Gemerkte Meldungen des Projekts AProjectFile (Schreibweise des Pfads zählt nicht); leer ohne.</summary>
    function MessagesOf(const AProjectFile: string): TArray<TAtlasCompilerMessage>;
  end;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasDeprecatedServices = record
    Logic: IAtlasDeprecatedLogic;
    Run: TAtlasDeprecatedRun;
    /// <summary>Vor dem Befehl: den Text der offenen Dateien an den Server schicken, damit er den Stand der Puffer
    /// prüft (nil ohne).</summary>
    Prepare: TProc;
    Files: TAtlasDeprecatedFiles;
    Messages: TAtlasDeprecatedBuildMessages;
    /// <summary>Name des aktiven Projekts für den Titel des Dialogs (ohne Ordner und Endung).</summary>
    ProjectName: TFunc<string>;
    Replace: TAtlasDeprecatedReplace;
    Jump: TAtlasDeprecatedJump;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

end.
