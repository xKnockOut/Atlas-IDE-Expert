/// <summary>Vertrag des Features Gliederungsfenster: Befehle und die Dienste, die die Shell beim Start
/// hineinreicht.</summary>
/// <remarks>
/// Vertrag des Features Gliederungsfenster (#537): Befehle als Methodenreferenzen für Menü und Befehle des Moduls,
/// und die Dienste, die die Shell des Moduls beim Start hineinreicht (#2577): Änderungen am Code, Meldungszeilen und
/// die Änderungen gegenüber der Vergleichsbasis (#2576).
/// Die Sitzung des Servers (Klasse aus Atlas.Plugin) reicht die Shell der Composition getrennt.</remarks>
unit Atlas.IDE.Editor.Outline.Contract;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.LineChanges;

type
  /// <summary>Befehle des Features; leer (Default), solange das Feature nicht läuft.</summary>
  TAtlasOutlineActions = record
    /// <summary>Gliederungsfenster zeigen.</summary>
    ShowWindow: TProc;
    /// <summary>ShowWindow, wenn gesetzt.</summary>
    procedure RunShowWindow;
  end;

  /// <summary>Serverbefehl ACommand mit Argumenten (JSON-Array) im Hintergrund; ADone im Hauptthread mit der
  /// Antwort als JSON-Text, '' bei Fehler, Zeitlimit oder ohne Server. Nach dem Abmelden des Moduls nie.</summary>
  TAtlasOutlineRunCommand = reference to procedure(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>);

  /// <summary>Client-Befehl eines Umbaus (atlas.moveMember, atlas.extractInterface, atlas.extractSuperclass,
  /// atlas.safeDelete) mit seinen Argumenten (JSON-Array); der Dialog hakt genau die Mitglieder ANames an (#2578).
  /// Im Hauptthread, kehrt nach dem Umbau zurück.</summary>
  TAtlasOutlineRunRefactoring = reference to procedure(const ACommand, AArgumentsJson: string;
    const ANames: TArray<string>);

  /// <summary>Was das Feature von außen braucht; leere Teile schalten das Zugehörige ab (Default: nur Anzeige).
  /// </summary>
  TAtlasOutlineServices = record
    /// <summary>Änderungen am Code (ein Rückgängig-Schritt je Datei); nil ohne.</summary>
    CodeEdits: IAtlasCodeEdits;
    /// <summary>Zeile für die Meldungsansicht; nil ohne.</summary>
    Message: TProc<string>;
    /// <summary>Serverbefehle im Hintergrund (Ordnung „Aufrufe“, #2580); nil ohne.</summary>
    RunCommand: TAtlasOutlineRunCommand;
    /// <summary>Umbauten für die gewählten Mitglieder (#2578); nil ohne, dann fehlen die Einträge.</summary>
    RunRefactoring: TAtlasOutlineRunRefactoring;
    /// <summary>Änderungsmarken der Versionsverwaltung (#2576); nil ohne, dann fehlen die Punkte.</summary>
    LineChanges: IAtlasLineChangesLookup;
  end;

implementation

{ TAtlasOutlineActions }

procedure TAtlasOutlineActions.RunShowWindow;
begin
  if Assigned(ShowWindow) then
  begin
    ShowWindow();
  end;
end;

end.
