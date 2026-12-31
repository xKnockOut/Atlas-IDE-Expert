/// <summary>Start eines Teils mit dem Scope des Moduls.</summary>
/// <remarks>
/// Ein Teil der Feature-Tabelle startet ohne Parameter, viele Shell-Units des Moduls brauchen beim Start aber den Scope
/// des Moduls (Serverantworten, Hörer). Diese Unit bindet ihn an den Start, statt dass jede Teileliste ihn in einer
/// Unit-Variablen ablegt.</remarks>
unit Atlas.IDE.Build.Shell.ScopedStart;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Start einer Shell-Unit, der den Scope des Moduls braucht.</summary>
  TAtlasScopeStart = reference to procedure(const AScope: IAtlasModuleScope);

  /// <summary>Bindet den Scope des Moduls an den Start eines Teils.</summary>
  TAtlasScopedStart = class
  public
    /// <summary>Start ohne Parameter, der AStart mit AScope ruft.</summary>
    class function Bind(const AStart: TAtlasScopeStart; const AScope: IAtlasModuleScope): TProc; static;
  end;

implementation

{ TAtlasScopedStart }

class function TAtlasScopedStart.Bind(const AStart: TAtlasScopeStart; const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      AStart(AScope);
    end;
end;

end.
