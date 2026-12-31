/// <summary>Vertrag des Features Ausblenden: Einträge der Teamdatei .atlas und Befehle für Menü und Tasten.</summary>
/// <remarks>
/// Vertrag des Features Ausblenden (#628): Einträge der Teamdatei .atlas als Interface für das Hosting
/// (IAtlasHideTeamFile, Rechnung in Atlas.IDE.Editor.Hide.Internals.TeamFile) und die Befehle als Methodenreferenzen
/// für Menü, Tasten und den Vertrag IAtlasElementHiding (TAtlasHideActions).</remarks>
unit Atlas.IDE.Editor.Hide.Contract;

interface

uses
  System.SysUtils,
  System.Types;

type
{$SCOPEDENUMS ON}
  /// <summary>Warum ein Eintrag in die Teamdatei nicht ging: Teamdatei aus, kein Projekt, schon eingetragen,
  /// Schreiben gescheitert.</summary>
  TAtlasHideTeamFileFailure = (None, TeamFileOff, NoProject, AlreadyHidden, WriteFailed);
{$SCOPEDENUMS OFF}

  /// <summary>Einträge "hidden" der Teamdatei .atlas.</summary>
  IAtlasHideTeamFile = interface
    ['{797C628B-1188-4632-AB7A-CF641D22A446}']
    /// <summary>Ordner der .atlas des aktiven Projekts (vorhandene Datei, sonst neben der .dproj); AFileName ist
    /// der Pfad der Datei. Ohne Projekt beide leer.</summary>
    function Folder(out AFileName: string): string;
    /// <summary>Trägt die Stelle ein (Einstellung, Pfad relativ zur .atlas, Anker; '' = ganze Datei); AFileName
    /// ist die geschriebene Datei. False mit dem Grund in AFailure, bei WriteFailed mit der Meldung in AError.
    /// </summary>
    function Add(const ASetting, APlaceFile, AAnchor: string; out AFileName: string;
      out AFailure: TAtlasHideTeamFileFailure; out AError: string): Boolean;
    /// <summary>Nimmt die Stelle aus AFileName wieder heraus; False, wenn die Datei fehlt.</summary>
    function Remove(const AFileName, ASetting, APlaceFile, AAnchor: string): Boolean;
  end;

  /// <summary>Teamdatei des aktiven Projekts; setzt die Shell ein.</summary>
  TAtlasHideProjectFile = record
    /// <summary>Pfad der .atlas des aktiven Projekts (vorhandene Datei, sonst neben der .dproj); ohne Projekt leer.
    /// </summary>
    TargetFile: TFunc<string>;
    /// <summary>Ordner der geladenen .atlas, ohne geladene Datei leer.</summary>
    LoadedFolder: TFunc<string>;
    /// <summary>Teamdatei neu lesen.</summary>
    Refresh: TProc;
  end;

  /// <summary>Befehle des Features; leer (Default), solange das Feature nicht läuft.</summary>
  TAtlasHideActions = record
    /// <summary>Menü am Element unter der Schreibmarke; False ohne Element (die IDE behält die Taste).</summary>
    ShowForCaret: TFunc<Boolean>;
    /// <summary>Befehl „Ausblenden …“ aus Menü oder Palette.</summary>
    ShowForCommand: TProc;
    /// <summary>„Ausblenden …“ an einer Einstellung (Schlüssel, Bildschirmpunkt).</summary>
    HideSetting: TFunc<string, TPoint, Boolean>;
    /// <summary>ShowForCaret, wenn gesetzt; sonst False.</summary>
    function RunForCaret: Boolean;
    /// <summary>ShowForCommand, wenn gesetzt.</summary>
    procedure RunForCommand;
    /// <summary>HideSetting, wenn gesetzt; sonst False.</summary>
    function RunHideSetting(const AKey: string; const APoint: TPoint): Boolean;
  end;

implementation

{ TAtlasHideActions }

function TAtlasHideActions.RunForCaret: Boolean;
begin
  Result := Assigned(ShowForCaret) and ShowForCaret();
end;

procedure TAtlasHideActions.RunForCommand;
begin
  if Assigned(ShowForCommand) then
  begin
    ShowForCommand();
  end;
end;

function TAtlasHideActions.RunHideSetting(const AKey: string; const APoint: TPoint): Boolean;
begin
  Result := Assigned(HideSetting) and HideSetting(AKey, APoint);
end;

end.
