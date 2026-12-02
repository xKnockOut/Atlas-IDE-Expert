unit Atlas.IDE.Editor.LineMove.Contract;

// Vertrag des Features Zeilen verschieben und duplizieren (#634): die Befehle als Methodenreferenzen für Tasten und
// Befehlspalette (TAtlasLineMoveActions). Die Composition des Features füllt sie aus dem Hosting.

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
    /// <summary>Ruft AAction, wenn gesetzt.</summary>
    class procedure Run(const AAction: TProc); static;
  end;

implementation

{ TAtlasLineMoveActions }

class procedure TAtlasLineMoveActions.Run(const AAction: TProc);
begin
  if Assigned(AAction) then
  begin
    AAction();
  end;
end;

end.
