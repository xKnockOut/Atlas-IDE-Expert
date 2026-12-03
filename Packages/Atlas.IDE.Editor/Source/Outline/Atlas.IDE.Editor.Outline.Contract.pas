unit Atlas.IDE.Editor.Outline.Contract;

// Vertrag des Features Gliederungsfenster (#537): Befehle als Methodenreferenzen für Menü und Befehle des Moduls,
// und die Dienste, die die Shell des Moduls beim Start hineinreicht (#2577): Änderungen am Code und Meldungszeilen.
// Die Sitzung des Servers (Klasse aus Atlas.Plugin) reicht die Composition getrennt weiter.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeEdits;

type
  /// <summary>Befehle des Features; leer (Default), solange das Feature nicht läuft.</summary>
  TAtlasOutlineActions = record
    /// <summary>Gliederungsfenster zeigen.</summary>
    ShowWindow: TProc;
    /// <summary>ShowWindow, wenn gesetzt.</summary>
    procedure RunShowWindow;
  end;

  /// <summary>Was das Feature von außen braucht; leere Teile schalten das Zugehörige ab (Default: nur Anzeige).
  /// </summary>
  TAtlasOutlineServices = record
    /// <summary>Änderungen am Code (ein Rückgängig-Schritt je Datei); nil ohne.</summary>
    CodeEdits: IAtlasCodeEdits;
    /// <summary>Zeile für die Meldungsansicht; nil ohne.</summary>
    Message: TProc<string>;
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
