/// <summary>Logik des Stopps ohne Quelltext für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.NoSource;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.NoSource,
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  /// <summary>Setzt IAtlasDebugNoSourceLogic um.</summary>
  TAtlasDebugNoSourceLogic = class(TInterfacedObject, IAtlasDebugNoSourceLogic)
  public
    /// <inheritdoc/>
    function ParsePlace(const AHeader: string): TAtlasNoSourcePlace;
    /// <inheritdoc/>
    function Decide(const AFacts: TAtlasNoSourceFacts): TAtlasNoSourceReason;
    /// <inheritdoc/>
    function WaysFor(AReason: TAtlasNoSourceReason; AHasOwnFrame, ADebugConfiguration: Boolean): TAtlasNoSourceWays;
    /// <inheritdoc/>
    function IsSystemModule(const AModule: string): Boolean;
    /// <inheritdoc/>
    function SourceDebugInfoOff(const AFileName: string): Boolean;
    /// <inheritdoc/>
    procedure Locate(const APlace: TAtlasNoSourcePlace; const AFolders: TArray<string>;
      const AExists: TFunc<string, Boolean>; var AFacts: TAtlasNoSourceFacts);
    /// <inheritdoc/>
    function IsUnder(const AFileName: string; const AFolders: TArray<string>): Boolean;
    /// <inheritdoc/>
    function AddIgnored(const AList, AUnit: string): string;
    /// <inheritdoc/>
    function Watches(AEnabled, AReturning, APaused, AJustMyCode: Boolean): Boolean;
    /// <inheritdoc/>
    function HasOwnFrame(const AFrames: TAtlasDebugFrames): Boolean;
    /// <inheritdoc/>
    function KeepsReturning(const AFrames: TAtlasDebugFrames; AReturns, AMax: Integer): Boolean;
    /// <inheritdoc/>
    function Ignored(const AFacts: TAtlasNoSourceFacts; const AIgnored: string): Boolean;
    /// <inheritdoc/>
    function IgnoreName(const AFacts: TAtlasNoSourceFacts): string;
    /// <inheritdoc/>
    function SourceName(const AFacts: TAtlasNoSourceFacts): string;
    /// <inheritdoc/>
    function OrUnknown(const AValue, AUnknown: string): string;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.NoSource,
  Atlas.IDE.Debugger.Debug.Internals.NoSourceFiles,
  Atlas.IDE.Debugger.Debug.Internals.NoSourceFlow;

{ TAtlasDebugNoSourceLogic }

function TAtlasDebugNoSourceLogic.ParsePlace(const AHeader: string): TAtlasNoSourcePlace;
begin
  Result := TAtlasNoSourcePlace.Parse(AHeader);
end;

function TAtlasDebugNoSourceLogic.Decide(const AFacts: TAtlasNoSourceFacts): TAtlasNoSourceReason;
begin
  Result := TAtlasNoSource.Decide(AFacts);
end;

function TAtlasDebugNoSourceLogic.WaysFor(AReason: TAtlasNoSourceReason;
  AHasOwnFrame, ADebugConfiguration: Boolean): TAtlasNoSourceWays;
begin
  Result := TAtlasNoSource.Ways(AReason, AHasOwnFrame, ADebugConfiguration);
end;

function TAtlasDebugNoSourceLogic.IsSystemModule(const AModule: string): Boolean;
begin
  Result := TAtlasNoSourceFiles.IsSystemModule(AModule, GetEnvironmentVariable('SystemRoot'));
end;

function TAtlasDebugNoSourceLogic.SourceDebugInfoOff(const AFileName: string): Boolean;
begin
  Result := TAtlasNoSourceFiles.SourceDebugInfoOff(AFileName);
end;

procedure TAtlasDebugNoSourceLogic.Locate(const APlace: TAtlasNoSourcePlace; const AFolders: TArray<string>;
  const AExists: TFunc<string, Boolean>; var AFacts: TAtlasNoSourceFacts);
begin
  TAtlasNoSource.Locate(APlace, AFolders, AExists, AFacts);
end;

function TAtlasDebugNoSourceLogic.IsUnder(const AFileName: string; const AFolders: TArray<string>): Boolean;
begin
  Result := TAtlasNoSource.IsUnder(AFileName, AFolders);
end;

function TAtlasDebugNoSourceLogic.AddIgnored(const AList, AUnit: string): string;
begin
  Result := TAtlasNoSource.AddIgnored(AList, AUnit);
end;

function TAtlasDebugNoSourceLogic.Watches(AEnabled, AReturning, APaused, AJustMyCode: Boolean): Boolean;
begin
  Result := TAtlasNoSourceFlow.Watches(AEnabled, AReturning, APaused, AJustMyCode);
end;

function TAtlasDebugNoSourceLogic.HasOwnFrame(const AFrames: TAtlasDebugFrames): Boolean;
begin
  Result := TAtlasNoSourceFlow.HasOwnFrame(AFrames);
end;

function TAtlasDebugNoSourceLogic.KeepsReturning(const AFrames: TAtlasDebugFrames; AReturns, AMax: Integer): Boolean;
begin
  Result := TAtlasNoSourceFlow.KeepsReturning(AFrames, AReturns, AMax);
end;

function TAtlasDebugNoSourceLogic.Ignored(const AFacts: TAtlasNoSourceFacts; const AIgnored: string): Boolean;
begin
  Result := TAtlasNoSourceFlow.Ignored(AFacts, AIgnored);
end;

function TAtlasDebugNoSourceLogic.IgnoreName(const AFacts: TAtlasNoSourceFacts): string;
begin
  Result := TAtlasNoSourceFlow.IgnoreName(AFacts);
end;

function TAtlasDebugNoSourceLogic.SourceName(const AFacts: TAtlasNoSourceFacts): string;
begin
  Result := TAtlasNoSourceFlow.SourceName(AFacts);
end;

function TAtlasDebugNoSourceLogic.OrUnknown(const AValue, AUnknown: string): string;
begin
  Result := TAtlasNoSourceFlow.OrUnknown(AValue, AUnknown);
end;

end.
