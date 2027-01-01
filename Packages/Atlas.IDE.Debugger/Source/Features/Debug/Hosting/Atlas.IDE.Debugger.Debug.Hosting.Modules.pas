/// <summary>Modul der Fehleradresse in der IDE: geladene Module des debuggten Prozesses und Ordner für die
/// Einstufung.</summary>
/// <remarks>
/// Modul der Fehleradresse (#1820) in der IDE: holt beim Halt die geladenen Module des debuggten Prozesses
/// (IAtlasDebugModulesLogic.LoadedModules) und die Ordner für die Einstufung (Delphi-Installation, Windows) und lässt
/// das Modul bestimmen (ResolveModule). Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Modules;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Modules,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Was die Erklärung einer Zugriffsverletzung über das Modul der Fehleradresse sagt (#1820).</summary>
  TAtlasDebugModuleNote = record
    Known: Boolean;
    Module: TAtlasDebugFaultModule;
    Frames: TAtlasDebugFrames;
    /// <summary>Ort für Kopf und Meldungen: die letzte eigene Stelle, sonst der Modulname.</summary>
    FileName: string;
    /// <summary>0-basiert; -1 = nur der Modulname.</summary>
    Line: Integer;
    /// <summary>„Adresse liegt in …“; '' ohne bekanntes Modul.</summary>
    function Text: string;
    /// <summary>Erklärung nur aus dem Modul (Halt nicht in eigenem Code); AHeader für den kopierten Text.</summary>
    function Explanation(ADebug: TAtlasDebugContext; const AHeader: string): TAtlasDebugBannerExplanation;
  end;

  /// <summary>Modul der Fehleradresse des aktuellen Halts.</summary>
  TAtlasIdeDebugModules = class
  public
    /// <summary>Programm (erstes Modul der Liste), Delphi-Installation und Windows-Ordner.</summary>
    class function Environment(const AModules: TAtlasDebugModuleList): TAtlasDebugModuleEnvironment; static;
    /// <summary>Modul der Fehleradresse des aktuellen Halts aus Meldung und Aufrufstapel (eigene Rahmen gesetzt).
    /// </summary>
    class function Note(ADebug: TAtlasDebugContext; const AMessage: string;
      const AFrames: TAtlasDebugFrames): TAtlasDebugModuleNote; static;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.AccessViolationView;

{ TAtlasIdeDebugModules }

class function TAtlasIdeDebugModules.Environment(const AModules: TAtlasDebugModuleList): TAtlasDebugModuleEnvironment;
var
  mServices: IOTAServices;
  mWindows: array[0..MAX_PATH] of Char;
begin
  Result := Default(TAtlasDebugModuleEnvironment);
  // Das erste Modul der Liste ist das Programm selbst.
  if Length(AModules) > 0 then
  begin
    Result.ProgramFile := AModules[0].FileName;
  end;
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Result.BdsDir := ExcludeTrailingPathDelimiter(mServices.GetRootDirectory);
  end;
  if GetWindowsDirectory(mWindows, Length(mWindows)) > 0 then
  begin
    Result.WindowsDir := mWindows;
  end;
end;

class function TAtlasIdeDebugModules.Note(ADebug: TAtlasDebugContext; const AMessage: string;
  const AFrames: TAtlasDebugFrames): TAtlasDebugModuleNote;
var
  mProcess: IOTAProcess;
  mModules: TAtlasDebugModuleList;
begin
  mModules := nil;
  mProcess := TAtlasIdeDebugSession.Process;
  if mProcess <> nil then
  begin
    mModules := ADebug.StopLogic.Modules.LoadedModules(mProcess.ProcessId);
  end;
  Result := Default(TAtlasDebugModuleNote);
  Result.Module := ADebug.StopLogic.Modules.ResolveModule(AMessage, AFrames, mModules, Environment(mModules));
  Result.Known := Result.Module.Known;
  Result.Frames := AFrames;
  if Result.Module.OwnFrame >= 0 then
  begin
    Result.FileName := AFrames[Result.Module.OwnFrame].FileName;
    Result.Line := AFrames[Result.Module.OwnFrame].Line - 1;
  end
  else
  begin
    Result.FileName := Result.Module.Name;
    Result.Line := -1;
  end;
end;

{ TAtlasDebugModuleNote }

function TAtlasDebugModuleNote.Text: string;
begin
  Result := TAtlasAvTexts.ModuleText(Module);
end;

function TAtlasDebugModuleNote.Explanation(ADebug: TAtlasDebugContext;
  const AHeader: string): TAtlasDebugBannerExplanation;
begin
  Result := TAtlasAvTexts.ModuleOnly(ADebug, Module, Frames, AHeader);
end;

end.
