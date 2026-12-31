/// <summary>Logik von „Erneut anhängen“ für das Hosting, umgesetzt mit den Internals des Features (#2171,
/// #3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Reattach;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Reattach;

type
  /// <summary>Setzt IAtlasDebugReattachLogic um.</summary>
  TAtlasDebugReattachLogic = class(TInterfacedObject, IAtlasDebugReattachLogic)
  public
    /// <inheritdoc/>
    function NameOf(const APath: string): string;
    /// <inheritdoc/>
    function Decide(const ATarget: string; const AProcesses: TAtlasReattachProcesses;
      out ACandidates: TAtlasReattachProcesses): TAtlasReattachDecision;
    /// <inheritdoc/>
    function Pids(const AProcesses: TAtlasReattachProcesses): TArray<Cardinal>;
    /// <inheritdoc/>
    function Arrival(const ATarget: string; const AProcesses: TAtlasReattachProcesses; const AKnown: TArray<Cardinal>;
      out AProcess: TAtlasReattachProcess): Boolean;
    /// <inheritdoc/>
    function Cells(const AProcess: TAtlasReattachProcess; const AFormat: TFormatSettings): TArray<string>;
    /// <inheritdoc/>
    function Launched(ALaunchedAt, ANow: UInt64): Boolean;
    /// <inheritdoc/>
    function OffersWait(const APath: string; AWaiting: Boolean): Boolean;
    /// <inheritdoc/>
    function Counts(AGeneration, ACurrent: Integer; AWaiting: Boolean): Boolean;
    /// <inheritdoc/>
    function GroupLeft(AWaiting: Boolean; const AGroup, AWaitGroup: string): Boolean;
    /// <inheritdoc/>
    function MenuStale(const AGroup, AMenuGroup: string): Boolean;
    /// <inheritdoc/>
    function LastOf(const AItems: TArray<string>): string;
    /// <inheritdoc/>
    function DefaultExe(const ALast, AProjectTarget: string): string;
    /// <inheritdoc/>
    function Named(const AName: string; ADetails: Boolean): TAtlasReattachProcesses;
    /// <inheritdoc/>
    function PathOf(APid: Cardinal): string;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Atlas.IDE.Debugger.Debug.Internals.Processes,
{$ENDIF}
  Atlas.Text.Uris,
  Atlas.IDE.Debugger.Debug.Internals.Reattach,
  Atlas.IDE.Debugger.Debug.Internals.ReattachFlow;

{ TAtlasDebugReattachLogic }

function TAtlasDebugReattachLogic.NameOf(const APath: string): string;
begin
  Result := TTextUris.FileNameOf(APath);
end;

function TAtlasDebugReattachLogic.Decide(const ATarget: string; const AProcesses: TAtlasReattachProcesses;
  out ACandidates: TAtlasReattachProcesses): TAtlasReattachDecision;
begin
  Result := TAtlasReattach.Decide(ATarget, AProcesses, ACandidates);
end;

function TAtlasDebugReattachLogic.Pids(const AProcesses: TAtlasReattachProcesses): TArray<Cardinal>;
begin
  Result := TAtlasReattach.Pids(AProcesses);
end;

function TAtlasDebugReattachLogic.Arrival(const ATarget: string; const AProcesses: TAtlasReattachProcesses;
  const AKnown: TArray<Cardinal>; out AProcess: TAtlasReattachProcess): Boolean;
begin
  Result := TAtlasReattach.Arrival(ATarget, AProcesses, AKnown, AProcess);
end;

function TAtlasDebugReattachLogic.Cells(const AProcess: TAtlasReattachProcess;
  const AFormat: TFormatSettings): TArray<string>;
begin
  Result := TAtlasReattach.Cells(AProcess, AFormat);
end;

function TAtlasDebugReattachLogic.Launched(ALaunchedAt, ANow: UInt64): Boolean;
begin
  Result := TAtlasReattachFlow.Launched(ALaunchedAt, ANow);
end;

function TAtlasDebugReattachLogic.OffersWait(const APath: string; AWaiting: Boolean): Boolean;
begin
  Result := TAtlasReattachFlow.OffersWait(APath, AWaiting);
end;

function TAtlasDebugReattachLogic.Counts(AGeneration, ACurrent: Integer; AWaiting: Boolean): Boolean;
begin
  Result := TAtlasReattachFlow.Counts(AGeneration, ACurrent, AWaiting);
end;

function TAtlasDebugReattachLogic.GroupLeft(AWaiting: Boolean; const AGroup, AWaitGroup: string): Boolean;
begin
  Result := TAtlasReattachFlow.GroupLeft(AWaiting, AGroup, AWaitGroup);
end;

function TAtlasDebugReattachLogic.MenuStale(const AGroup, AMenuGroup: string): Boolean;
begin
  Result := TAtlasReattachFlow.MenuStale(AGroup, AMenuGroup);
end;

function TAtlasDebugReattachLogic.LastOf(const AItems: TArray<string>): string;
begin
  Result := TAtlasReattachFlow.LastOf(AItems);
end;

function TAtlasDebugReattachLogic.DefaultExe(const ALast, AProjectTarget: string): string;
begin
  Result := TAtlasReattachFlow.DefaultExe(ALast, AProjectTarget);
end;

function TAtlasDebugReattachLogic.Named(const AName: string; ADetails: Boolean): TAtlasReattachProcesses;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasDebugProcesses.Named(AName, ADetails);
{$ELSE}
  Result := nil;
{$ENDIF}
end;

function TAtlasDebugReattachLogic.PathOf(APid: Cardinal): string;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasDebugProcesses.PathOf(APid);
{$ELSE}
  Result := '';
{$ENDIF}
end;

end.
