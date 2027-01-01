/// <summary>Vertrag der Umbauten für die Shell: Client-Befehle der Code-Aktionen und Methodenreihenfolge.</summary>
/// <remarks>
/// Menü, Tasten, Palette, Code-Aktionen und Gliederung starten die Umbauten nur hierüber; Abläufe, Dialogmodelle und
/// Serverbefehle dahinter gehören dem Feature. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Contract.Commands;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Contract;

type
  /// <summary>Platzhalter-Modus in der aktiven Ansicht der Datei AFileName starten (nach „Überladung anlegen“):
  /// ABefore = Puffertext vor der Änderung, AOffset = 0, Offsets der Vorlage im ganzen Text.</summary>
  TAtlasRefactoringPlaceholdersProc = reference to procedure(const AFileName, ABefore: string; AOffset: Integer;
    const AExpansion: TAtlasSnippetExpansion);

  /// <summary>Umbauten, die ein Client-Befehl, die Gliederung oder eine Taste auslöst.</summary>
  IAtlasRefactoringCommands = interface
    ['{C1E7A95B-2D64-4B0F-8E37-90A5F6D31C28}']
    /// <summary>Client-Befehl ACommand einer Code-Aktion mit ihren Argumenten ausführen; False, wenn er zu keinem
    /// Umbau gehört.</summary>
    function TryRun(const ACommand, AArgumentsJson: string): Boolean;
    /// <summary>Umbau aus der Mehrfachauswahl der Gliederung (#2578, #2373): die Dialoge mit den Mitgliedern ANames
    /// angehakt. Andere Befehle tun nichts.</summary>
    procedure RunSelected(const ACommand, AArgumentsJson: string; const ANames: TArray<string>);
    /// <summary>„Sicher löschen“ (#716) für das Symbol in AFileName an ALine/ACharacter (0-basiert).</summary>
    procedure SafeDeleteAt(const AFileName: string; ALine, ACharacter: Integer);
    /// <summary>Teile einer Code-Aktion wählen (alle vorgewählt, #2054); False bei Abbrechen oder ohne Fenster.
    /// </summary>
    function ChooseActions(const ATitle, AHint: string; const ATitles: TArray<string>;
      out AChosen: TArray<Boolean>): Boolean;
  end;

  /// <summary>Befehle des Features für Menü, Tasten und Palette; leer (Default), solange es nicht läuft.</summary>
  TAtlasRefactoringActions = record
    /// <summary>„Sicher löschen“ für das Symbol am Cursor (#716, Alt+Entf).</summary>
    SafeDelete: TProc;
  end;

  /// <summary>Methodenrümpfe in Deklarationsreihenfolge (#660); lebt, solange das Feature läuft.</summary>
  IAtlasMethodPlacement = interface
    ['{48D2F6B0-5C19-4E7A-A3D8-6B0F27E9C154}']
    /// <summary>editor.methodPlacement nicht off und Atlas an?</summary>
    function Enabled: Boolean;
    /// <summary>„implementation wie Klasse ordnen“ (Befehl Atlas.MethodOrder); abgeschaltet nur eine Meldung.
    /// </summary>
    procedure Run;
    /// <summary>Ansicht gewechselt: neuer Ausgangsstand beim nächsten Takt.</summary>
    procedure Dismiss;
    /// <summary>Aus EditorViewModified: Zeitgeber neu starten.</summary>
    procedure EditorModified;
  end;

implementation

end.
