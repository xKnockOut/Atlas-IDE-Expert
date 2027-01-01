/// <summary>Vertrag des Features Testunit: Befehle für Menü, Tasten, Befehlspalette und andere Module.</summary>
/// <remarks>Wechsel zwischen Unit und Testunit (#189); die Code Lens legt die Composition des Features an.</remarks>
unit Atlas.IDE.Editor.TestUnitLens.Contract;

interface

uses
  System.SysUtils;

type
  /// <summary>Befehle des Features; leer (Default), solange es nicht läuft.</summary>
  TAtlasTestUnitActions = record
    /// <summary>Zur Testunit bzw. getesteten Unit der oberen Datei; legt eine fehlende Testunit an.</summary>
    Switch: TProc;
    /// <summary>Testunit zu einer Datei öffnen bzw. anlegen (#1821).</summary>
    OpenFor: TProc<string>;
    /// <summary>OpenFor, wenn gesetzt.</summary>
    procedure RunOpenFor(const AFileName: string);
  end;

implementation

{ TAtlasTestUnitActions }

procedure TAtlasTestUnitActions.RunOpenFor(const AFileName: string);
begin
  if Assigned(OpenFor) then
  begin
    OpenFor(AFileName);
  end;
end;

end.
