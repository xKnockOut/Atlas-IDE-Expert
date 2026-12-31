/// <summary>Vertrag der Hilfe bei internen Compilerfehlern: die Dienste der Shell als Methodenreferenzen und
/// Interfaces.</summary>
/// <remarks>
/// Vertrag der Hilfe bei internen Compilerfehlern (#566): die Dienste, die die Shell dem Hosting reicht. Das Hosting
/// kennt weder den Server noch die Build-Pipeline noch die Open Tools API; alles, was die IDE betrifft, kommt über
/// diesen Vertrag herein: abhängige Units, .dcu-Dateien, Löschen, Neubau, Neustart und Einstellung als
/// Methodenreferenzen, Bericht und Gedächtnis als IAtlasInternalFiles. Keine Klassen.</remarks>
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

  /// <summary>Geöffnete Dateien der IDE für den Neustart.</summary>
  TAtlasInternalOpenFiles = record
    /// <summary>Hat eine geöffnete Datei ungespeicherte Änderungen?</summary>
    AnyModified: TFunc<Boolean>;
    /// <summary>Speichert alle geöffneten Dateien.</summary>
    SaveAll: TProc;
    /// <summary>Datei der geöffneten Projektgruppe; '' ohne.</summary>
    GroupFile: TFunc<string>;
  end;

  /// <summary>Speichert ungespeicherte Dateien (nach Rückfrage) und startet die IDE mit AProject neu; False, wenn der
  /// Benutzer abbricht oder der Neustart nicht möglich ist.</summary>
  TAtlasInternalRestart = reference to function(const AProject: string): Boolean;

  /// <summary>Zeigt den Ordner AFolder dem Benutzer (in der IDE im Explorer).</summary>
  TAtlasInternalFolderOpener = reference to procedure(const AFolder: string);

  /// <summary>Dateien der Hilfe: Ordner für den Fehlerbericht und Gedächtnis der Schritte.</summary>
  IAtlasInternalFiles = interface
    ['{B71E4C58-2D96-4F0A-93C7-6A8E05D1F2B4}']
    /// <summary>Legt den Ordner AFolderName für den Fehlerbericht an (Text AReport, Projektdatei AProjectFile),
    /// öffnet ihn und gibt seinen Pfad zurück; '' bei einem Fehler.</summary>
    function MakeReport(const AFolderName, AReport, AProjectFile: string): string;
    /// <summary>Gespeicherter Text des Gedächtnisses (Schritte je Projekt); '' ohne.</summary>
    function LoadMemory: string;
    /// <summary>Speichert den Text des Gedächtnisses; ein Schreibfehler steht nur im Protokoll.</summary>
    procedure SaveMemory(const AText: string);
  end;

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
    /// <summary>Fehlerbericht und Gedächtnis; nil = beides entfällt.</summary>
    Files: IAtlasInternalFiles;
    /// <summary>Compiler und IDE als Text für den Fehlerbericht.</summary>
    CompilerVersion: TFunc<string>;
    /// <summary>Einstellung build.internalErrorHelp.</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Meldung in der Meldungsansicht der IDE.</summary>
    Message: TProc<string>;
    /// <summary>Nil = der eingebaute Dialog; sonst ersetzt dieser Dienst ihn.</summary>
    Choose: TAtlasInternalChooser;
  end;

implementation

end.
