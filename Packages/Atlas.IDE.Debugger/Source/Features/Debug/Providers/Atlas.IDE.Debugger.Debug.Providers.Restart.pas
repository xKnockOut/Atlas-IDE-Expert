/// <summary>Logik des Neustarts für das Hosting, umgesetzt mit den Internals des Features (#872, #3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Restart;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Restart;

type
  /// <summary>Setzt IAtlasDebugRestartLogic um.</summary>
  TAtlasDebugRestartLogic = class(TInterfacedObject, IAtlasDebugRestartLogic)
  public
    /// <inheritdoc/>
    function NewRun(ARunning, AChanged: Boolean): IAtlasRestartRun;
    /// <inheritdoc/>
    function KeyOf(const AFileName: string; ALine: Integer): string;
    /// <inheritdoc/>
    function ToReenable(ARunning: Boolean; const AEnabledAtStart, ANowDisabled: TArray<string>): TArray<string>;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.Restart;

{ TAtlasDebugRestartLogic }

function TAtlasDebugRestartLogic.NewRun(ARunning, AChanged: Boolean): IAtlasRestartRun;
begin
  Result := TAtlasRestartRun.Create(ARunning, AChanged, FormatSettings);
end;

function TAtlasDebugRestartLogic.KeyOf(const AFileName: string; ALine: Integer): string;
begin
  Result := TAtlasRestartBreakpoints.KeyOf(AFileName, ALine);
end;

function TAtlasDebugRestartLogic.ToReenable(ARunning: Boolean; const AEnabledAtStart,
  ANowDisabled: TArray<string>): TArray<string>;
begin
  Result := TAtlasRestartBreakpoints.ToReenable(ARunning, AEnabledAtStart, ANowDisabled);
end;

end.
