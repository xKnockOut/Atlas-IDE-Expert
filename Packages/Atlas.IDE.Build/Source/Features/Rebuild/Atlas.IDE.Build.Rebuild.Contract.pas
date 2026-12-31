/// <summary>Vertrag des sauberen Neubaus: die Dienste der Shell als Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag des sauberen Neubaus (#569): die Dienste, die die Shell dem Hosting reicht. Das Hosting kennt weder den
/// Server noch die Build-Pipeline noch die Open Tools API; alles, was die IDE betrifft, kommt über diese
/// Methodenreferenzen herein (Einstellung, Server, .dcu-Dateien, Löschen, Neubau, Rückfrage, Meldung, Einreihen).
/// Nur Werte und benannte Methodenreferenzen, keine Klassen.</remarks>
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

implementation

end.
