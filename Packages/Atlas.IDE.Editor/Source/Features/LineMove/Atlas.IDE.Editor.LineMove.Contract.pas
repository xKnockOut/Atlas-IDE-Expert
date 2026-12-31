/// <summary>Vertrag von „Zeilen verschieben und duplizieren“: die Befehle für Tasten und Befehlspalette.</summary>
/// <remarks>Für #634; die Composition des Features füllt TAtlasLineMoveActions aus dem Hosting.</remarks>
unit Atlas.IDE.Editor.LineMove.Contract;

interface

uses
  System.SysUtils;

type
  /// <summary>Befehle des Features für Tasten, Menü und Editor-Ereignisse; leer (Default), solange das Feature nicht
  /// läuft. Die Composition des Features füllt sie aus dem Hosting.</summary>
  TAtlasLineMoveActions = record
    MoveUp: TProc;
    MoveDown: TProc;
    DuplicateUp: TProc;
    DuplicateDown: TProc;
  end;

implementation

end.
