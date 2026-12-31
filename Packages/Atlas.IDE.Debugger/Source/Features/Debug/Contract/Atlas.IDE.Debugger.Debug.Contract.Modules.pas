/// <summary>Geladene Module und das Modul eines Fehlers als Datentypen und Logik für das Hosting.</summary>
/// <remarks>
/// Geladene Module des Programms und das Modul eines Fehlers als Datentypen für Logik und Hosting (#3093). Was Atlas
/// daraus ableitet (Modul zur Adresse, Art des Moduls), rechnet Atlas.IDE.Debugger.Debug.Internals.Modules; das Hosting
/// erreicht diese Logik über IAtlasDebugModulesLogic (Atlas.IDE.Debugger.Debug.Hosting.StopsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Modules;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

{$SCOPEDENUMS ON}

type
  /// <summary>Einstufung eines Moduls: unbekannt, das Programm selbst, RTL/VCL, Windows, Fremdmodul.</summary>
  TAtlasDebugModuleKind = (Unknown, ProgramFile, Runtime, OperatingSystem, Foreign);

  TAtlasDebugLoadedModule = record
    /// <summary>Dateiname ohne Pfad (vcl290.bpl).</summary>
    Name: string;
    /// <summary>Vollständiger Pfad; '' = nur der Name ist bekannt.</summary>
    FileName: string;
    Base: UInt64;
    /// <summary>Größe im Speicher; 0 = Bereich unbekannt.</summary>
    Size: UInt64;
    /// <summary>Modul AFileName ab Basisadresse ABase mit ASize Bytes.</summary>
    class function Create(const AFileName: string; ABase, ASize: UInt64): TAtlasDebugLoadedModule; static;
    /// <summary>Liegt AAddress im Adressbereich des Moduls?</summary>
    function Contains(AAddress: UInt64): Boolean;
  end;

  TAtlasDebugModuleList = TArray<TAtlasDebugLoadedModule>;

  /// <summary>Wo das Programm und die Installationen liegen (für die Einstufung).</summary>
  TAtlasDebugModuleEnvironment = record
    /// <summary>Hauptmodul des Prozesses (vollständiger Pfad oder Name).</summary>
    ProgramFile: string;
    /// <summary>Ordner der Delphi-Installation ($(BDS)); '' = unbekannt.</summary>
    BdsDir: string;
    /// <summary>Windows-Ordner; '' = unbekannt.</summary>
    WindowsDir: string;
  end;

  /// <summary>Was die Meldung einer Zugriffsverletzung über den Ort des Fehlers sagt.</summary>
  TAtlasDebugFault = record
    CodeAddressKnown: Boolean;
    /// <summary>Adresse des Codes, der zugegriffen hat.</summary>
    CodeAddress: UInt64;
    /// <summary>Modul laut Meldung der RTL; '' ohne.</summary>
    ModuleName: string;
  end;

  TAtlasDebugFaultModule = record
    Known: Boolean;
    Name: string;
    FileName: string;
    Kind: TAtlasDebugModuleKind;
    /// <summary>Fremdmodul, und am Fehler steht kein Quelltext.</summary>
    NoDebugInfo: Boolean;
    /// <summary>Index des letzten durchlaufenen eigenen Rahmens mit Quelltext (von oben der erste); -1 ohne.
    /// </summary>
    OwnFrame: Integer;
  end;

  /// <summary>Logik der geladenen Module für das Hosting.</summary>
  IAtlasDebugModulesLogic = interface
    ['{AF9AEB06-1127-415C-B427-9D84E9C96E2D}']
    /// <summary>Modul der Fehleradresse aus Meldung, Aufrufstapel (eigene Rahmen gesetzt) und Modulliste.
    /// </summary>
    function ResolveModule(const AMessage: string; const AFrames: TAtlasDebugFrames;
      const AModules: TAtlasDebugModuleList; const AEnvironment: TAtlasDebugModuleEnvironment): TAtlasDebugFaultModule;
    /// <summary>Geladene Module des Prozesses AProcessId, das Programm selbst zuerst; leer, wenn er sich nicht lesen
    /// lässt.</summary>
    function LoadedModules(AProcessId: Cardinal): TAtlasDebugModuleList;
  end;

implementation

class function TAtlasDebugLoadedModule.Create(const AFileName: string; ABase, ASize: UInt64): TAtlasDebugLoadedModule;
begin
  Result.FileName := AFileName;
  Result.Name := ExtractFileName(StringReplace(AFileName, '/', '\', [rfReplaceAll]));
  Result.Base := ABase;
  Result.Size := ASize;
end;

function TAtlasDebugLoadedModule.Contains(AAddress: UInt64): Boolean;
begin
  Result := (Size > 0) and (AAddress >= Base) and (AAddress - Base < Size);
end;

end.
