/// <summary>Vertrag des sauberen Neubaus: der Ablauf und die Dienste der Shell als Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag des sauberen Neubaus (#569): der Ablauf (IAtlasRebuild, erfüllt von
/// Atlas.IDE.Build.Rebuild.Providers.Service) und die Dienste, die ihm die Shell reicht. Der Ablauf kennt weder den
/// Server noch die Build-Pipeline noch die Open Tools API; alles, was die IDE betrifft, kommt über diese
/// Methodenreferenzen herein (Einstellung, Server, .dcu-Dateien, Löschen, Neubau, Rückfrage, Meldung, Einreihen).
/// </remarks>
unit Atlas.IDE.Build.Rebuild.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>build.autoRebuild: einmal fragen, ohne Rückfrage neu bauen, nie eingreifen.</summary>
  TAtlasRebuildMode = (Ask, Always, Never);
  /// <summary>Wie viel neu zu übersetzen ist.</summary>
  TAtlasRebuildScope = (None, Units, All);
{$SCOPEDENUMS OFF}

  /// <summary>Fragt den Server (Befehl atlas.server.buildFingerprint) mit den Argumenten als JSON; ADone läuft im
  /// Hauptthread mit der Antwort ('' bei einem Fehler). False = nicht gestartet (der Server läuft nicht).</summary>
  TAtlasRebuildServerRun = reference to function(const AArguments: string; const ADone: TProc<string>): Boolean;

  /// <summary>.dcu-Dateien (Pfade) in den Ordnern, in die der Compiler für AProject schreibt.</summary>
  TAtlasRebuildDcuLister = reference to function(const AProject: TAtlasCompileProject): TArray<string>;

  /// <summary>Löscht eine Datei; False, wenn sie bleibt.</summary>
  TAtlasRebuildDelete = reference to function(const AFile: string): Boolean;

  /// <summary>Startet einen Make von AProject; False mit Grund, wenn der Bau nicht startet.</summary>
  TAtlasRebuildStart = reference to function(const AProject: TAtlasCompileProject; out AReason: string): Boolean;

  TAtlasRebuildServices = record
    /// <summary>Einstellung build.autoRebuild.</summary>
    Mode: TFunc<TAtlasRebuildMode>;
    /// <summary>Version des Compilers, z. B. "37.0"; '' = unbekannt.</summary>
    Compiler: TFunc<string>;
    Run: TAtlasRebuildServerRun;
    ListDcus: TAtlasRebuildDcuLister;
    DeleteFile: TAtlasRebuildDelete;
    Start: TAtlasRebuildStart;
    /// <summary>Rückfrage mit Ja und Nein.</summary>
    Confirm: TFunc<string, Boolean>;
    /// <summary>Meldung in der Meldungsansicht der IDE.</summary>
    Message: TProc<string>;
    /// <summary>Führt die Aktion nach dem aktuellen Ereignis im Hauptthread aus (kein Dialog im Compile-Ereignis).
    /// </summary>
    Defer: TProc<TProc>;
  end;

  /// <summary>AProject mit Konfiguration und Plattform der IDE, wo das Ereignis sie nicht nennt.</summary>
  TAtlasRebuildResolve = reference to function(const AProject: TAtlasCompileProject): TAtlasCompileProject;

  /// <summary>Ablauf des sauberen Neubaus. Nur im Hauptthread.</summary>
  IAtlasRebuild = interface
    ['{43E1A4FA-5917-4400-8050-7A0463AB53F7}']
    /// <summary>Fragt den Server nach dem Stand von AProject (asynchron, höchstens eine Frage je Projekt).</summary>
    procedure Poll(const AProject: TAtlasCompileProject);
    /// <summary>Vor dem Compile: True bricht ihn ab (AReason im Meldungsfenster; die Rückfrage folgt in
    /// CompileCancelled).</summary>
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
    /// <summary>Der Compile wurde abgebrochen: stellt die vorgesehene Rückfrage.</summary>
    procedure CompileCancelled(const AProject: TAtlasCompileProject);
    /// <summary>Der Compile ist beendet: vergisst Befund und Ablehnung; nach Erfolg merkt der Server den Stand als neue
    /// Grundlage.</summary>
    procedure Finished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
  end;

implementation

end.
