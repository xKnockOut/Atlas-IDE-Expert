/// <summary>Vertrag des Features Formatieren: Protokollzeilen für das Hosting, Befehl für Menü, Tasten und
/// Befehlspalette.</summary>
/// <remarks>
/// Zu #43. Die Texte fürs Protokoll stehen in Atlas.IDE.Editor.Formatting.Internals.Log; die Composition
/// des Features reicht sie dem Hosting.</remarks>
unit Atlas.IDE.Editor.Formatting.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract;

type
  /// <summary>Protokollzeilen beim Formatieren; anonym, nur Zahlen.</summary>
  IAtlasFormatLog = interface
    ['{5B2C7E14-9D03-4A6F-8E51-C4A7B0D2F936}']
    /// <summary>Zeile vor der Anfrage: Zustand des Blocks der IDE und gesendeter Bereich (leer = ganze Datei).
    /// </summary>
    function Request(ABlockValid: Boolean; ABlockSize: Integer; const ASelection: TLspRange): string;
    /// <summary>Zeile nach der Antwort: Zahl der Änderungen, betroffene Zeilen und wie viele davon außerhalb des
    /// Bereichs liegen.</summary>
    function Answer(const AEdits: TArray<TLspTextEdit>; const ASelection: TLspRange): string;
  end;

  /// <summary>Befehl des Features; leer (Default), solange es nicht läuft.</summary>
  TAtlasFormattingActions = record
    /// <summary>Obere Datei formatieren, mit Auswahl nur deren Zeilen.</summary>
    FormatCode: TProc;
  end;

implementation

end.
