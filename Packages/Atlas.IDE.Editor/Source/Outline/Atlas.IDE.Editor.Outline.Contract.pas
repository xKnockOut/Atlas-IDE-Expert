unit Atlas.IDE.Editor.Outline.Contract;

// Vertrag des Features Gliederungsfenster (#537): Befehle als Methodenreferenzen für Menü und Befehle des Moduls.

interface

uses
  System.SysUtils;

type
  /// <summary>Befehle des Features; leer (Default), solange das Feature nicht läuft.</summary>
  TAtlasOutlineActions = record
    /// <summary>Gliederungsfenster zeigen.</summary>
    ShowWindow: TProc;
    /// <summary>ShowWindow, wenn gesetzt.</summary>
    procedure RunShowWindow;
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
