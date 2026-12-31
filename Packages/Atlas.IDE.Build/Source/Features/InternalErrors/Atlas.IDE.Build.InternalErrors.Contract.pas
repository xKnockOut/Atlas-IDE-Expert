/// <summary>Vertrag der Hilfe bei internen Compilerfehlern: die Dienste der Shell als Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag der Hilfe bei internen Compilerfehlern (#566): die Dienste, die die Shell dem Hosting reicht. Das Hosting
/// kennt weder den Server noch die Build-Pipeline noch die Open Tools API; alles, was die IDE betrifft, kommt über
/// diese Methodenreferenzen herein (abhängige Units, .dcu-Dateien, Löschen, Neubau, Neustart, Bericht, Gedächtnis,
/// Einstellung). Nur Werte und benannte Methodenreferenzen, keine Klassen.</remarks>
unit Atlas.IDE.Build.InternalErrors.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.InternalError;

const
  /// <summary>Auftraggeber in den Compile-Ereignissen, wenn Atlas selbst neu baut (Schritte der Hilfe).</summary>
  cAtlasInternalFixRequestedBy = 'internal-fix';

type
  /// <summary>Antwort auf die Frage nach den abhängigen Units; AKnown = False, wenn der Server sie nicht nennen konnte
  /// (ANames ist dann leer).</summary>
  TAtlasInternalDependentsDone = reference to procedure(AKnown: Boolean; const ANames: TArray<string>);

  /// <summary>Argumente und Antwort des Serverbefehls atlas.unitRelations.</summary>
  IAtlasInternalDependentsReader = interface
    ['{4E9A6D21-58C7-4B3F-A1D0-93F2C7B8E645}']
    /// <summary>[uri, {"depth": 0}] für atlas.unitRelations (alle Ebenen).</summary>
    function Arguments(const AUri: string): string;
    /// <summary>Namen der Units, die die Unit verwenden, alle Ebenen, je Name einmal in der Reihenfolge des Fundes;
    /// False bei leerer oder unlesbarer Antwort oder wenn der Server die Unit nicht kennt.</summary>
    function Read(const AJson: string; out ANames: TArray<string>): Boolean;
  end;

  /// <summary>Fragt die Namen der Units, die AUnitFile (über alle Ebenen) verwenden; ADone läuft im Hauptthread. False
  /// = nicht gestartet (der Server läuft nicht).</summary>
  TAtlasInternalDependents = reference to function(const AUnitFile: string;
    const ADone: TAtlasInternalDependentsDone): Boolean;

  /// <summary>.dcu-Dateien (Pfade) in den Ordnern, in die der Compiler für AProject schreibt, und neben AUnitFile.
  /// </summary>
  TAtlasInternalDcuLister = reference to function(const AProject: TAtlasCompileProject;
    const AUnitFile: string): TArray<string>;

  /// <summary>Löscht eine Datei; False, wenn sie bleibt.</summary>
  TAtlasInternalDelete = reference to function(const AFile: string): Boolean;

  /// <summary>Baut AProject neu (AClean: erst bereinigen); False mit Grund, wenn der Bau nicht startet.</summary>
  TAtlasInternalRebuild = reference to function(const AProject: TAtlasCompileProject; AClean: Boolean;
    out AReason: string): Boolean;

  /// <summary>Speichert ungespeicherte Dateien (nach Rückfrage) und startet die IDE mit AProject neu; False, wenn der
  /// Benutzer abbricht oder der Neustart nicht möglich ist.</summary>
  TAtlasInternalRestart = reference to function(const AProject: string): Boolean;

  /// <summary>Legt den Ordner AFolderName für den Fehlerbericht an (Text AReport, Projektdatei AProjectFile), öffnet
  /// ihn und gibt seinen Pfad zurück; '' bei einem Fehler.</summary>
  TAtlasInternalReportMaker = reference to function(const AFolderName, AReport, AProjectFile: string): string;

  /// <summary>Was der Benutzer im Dialog gewählt hat: einen Schritt (HasStep), den Fehlerbericht (Report) oder nichts.
  /// </summary>
  TAtlasInternalChoice = record
    HasStep: Boolean;
    Step: TAtlasFixStep;
    Report: Boolean;
  end;

  /// <summary>Ersatz für den modalen Dialog (Tests, Einbettung): bekommt den Fehler und die Schritte in der
  /// Reihenfolge, in der der Dialog sie anbietet (der zuletzt erfolgreiche zuerst), und liefert die Wahl.</summary>
  TAtlasInternalChooser = reference to function(const AError: TAtlasInternalError;
    const ASteps: TArray<TAtlasFixStep>): TAtlasInternalChoice;

  TAtlasInternalErrorServices = record
    Dependents: TAtlasInternalDependents;
    ListDcus: TAtlasInternalDcuLister;
    DeleteFile: TAtlasInternalDelete;
    Rebuild: TAtlasInternalRebuild;
    Restart: TAtlasInternalRestart;
    MakeReport: TAtlasInternalReportMaker;
    /// <summary>Compiler und IDE als Text für den Fehlerbericht.</summary>
    CompilerVersion: TFunc<string>;
    /// <summary>Einstellung build.internalErrorHelp.</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Gespeicherter Text des Gedächtnisses (Schritte je Projekt); '' ohne.</summary>
    LoadMemory: TFunc<string>;
    /// <summary>Gedächtnis speichern.</summary>
    SaveMemory: TProc<string>;
    /// <summary>Meldung in der Meldungsansicht der IDE.</summary>
    Message: TProc<string>;
    /// <summary>Nil = der eingebaute Dialog; sonst ersetzt dieser Dienst ihn.</summary>
    Choose: TAtlasInternalChooser;
  end;

implementation

end.
