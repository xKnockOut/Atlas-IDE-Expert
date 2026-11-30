unit Atlas.IDE.Hover.DebugSource;

// Quelle der Debugwerte (IAtlasDebugValueSource, Atlas.IDE.Base.Foundation.DebugValues) und Ergänzungen des
// Debuggers zum Wert (IAtlasDebugValueDetails, #2929) aus der Registry: Hover und
// Tooltip fragen sie bei jedem Aufruf und halten keinen Verweis, damit nach dem Abmelden des Moduls nichts mehr
// in ihm landet (Modulregel 3). Nur im Hauptthread.

interface

uses
  Atlas.IDE.Base.Foundation.DebugValues;

type
  TAtlasHoverDebugSource = class
  public
    /// <summary>Angemeldete Quelle; nil ohne Modul.</summary>
    class function Current: IAtlasDebugValueSource; static;
    /// <summary>Ist mit einer Quelle ein Prozess angehalten?</summary>
    class function Stopped: Boolean; static;
    /// <summary>Ergänzungen des Debuggers zum Wert im Hover; False ohne Modul.</summary>
    class function Details(out ADetails: IAtlasDebugValueDetails): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions;

{ TAtlasHoverDebugSource }

class function TAtlasHoverDebugSource.Current: IAtlasDebugValueSource;
var
  mFound: IInterface;
begin
  Result := nil;
  for mFound in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasDebugValueSource) do
  begin
    if Supports(mFound, IAtlasDebugValueSource, Result) then
    begin
      Exit;
    end;
  end;
end;

class function TAtlasHoverDebugSource.Stopped: Boolean;
var
  mSource: IAtlasDebugValueSource;
begin
  mSource := Current;
  Result := (mSource <> nil) and mSource.Stopped;
end;

class function TAtlasHoverDebugSource.Details(out ADetails: IAtlasDebugValueDetails): Boolean;
begin
  Result := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasDebugValueDetails, ADetails);
end;

end.
