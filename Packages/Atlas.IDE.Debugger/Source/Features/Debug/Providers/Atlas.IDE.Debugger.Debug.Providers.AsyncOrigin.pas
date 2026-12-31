/// <summary>Logik der Herkunft asynchroner Aufrufe für das Hosting: setzt die Logik aus der Root und nimmt sie beim
/// Abmelden zurück.</summary>
/// <remarks>
/// Logik des Bereichs AsyncOrigin für das Hosting (#3093): füllt TAtlasDebugAsyncOriginLogic aus Root und legt sie in
/// TAtlasDebugAsyncOriginSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.AsyncOrigin;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.AsyncOrigin;

/// <summary>Logik aus Root.</summary>
function AsyncOriginLogic: TAtlasDebugAsyncOriginLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseAsyncOriginLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseAsyncOriginLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Internals.AsyncOriginFlow;

function AsyncOriginLogic: TAtlasDebugAsyncOriginLogic;
begin
  Result.NewOrigins :=
    function: IAtlasAsyncOrigins
    begin
      Result := TAtlasAsyncOriginStore.Create;
    end;
  Result.FindSites :=
    function(const AFileName, AText: string): TAtlasAsyncSiteList
    begin
      Result := TAtlasAsyncSites.Find(AFileName, AText);
    end;
  Result.SiteOnLine :=
    function(const ASites: TAtlasAsyncSiteList; const AFileName: string; ALine: Integer): Integer
    begin
      Result := TAtlasAsyncSites.SiteOnLine(ASites, AFileName, ALine);
    end;
  Result.KindName :=
    function(AKind: TAtlasAsyncKind): string
    begin
      Result := TAtlasAsyncSites.KindName(AKind);
    end;
  Result.OriginFrame :=
    function(const ASites: TAtlasAsyncSiteList; const AFrames: TAtlasDebugFrames; out ASite: Integer): Integer
    begin
      Result := TAtlasAsyncSites.OriginFrame(ASites, AFrames, ASite);
    end;
  Result.IsSource :=
    function(const AFileName: string): Boolean
    begin
      Result := TAtlasAsyncOriginFlow.IsSource(AFileName);
    end;
  Result.Reassigns :=
    function(AHas: Boolean; AShownThread: Cardinal; AShownSite: Integer; AThreadId: Cardinal; ASite: Integer): Boolean
    begin
      Result := TAtlasAsyncOriginFlow.Reassigns(AHas, AShownThread, AShownSite, AThreadId, ASite);
    end;
  Result.ReportOf :=
    function(AFound, ACallStackShown: Boolean): TAtlasOriginReport
    begin
      Result := TAtlasAsyncOriginFlow.ReportOf(AFound, ACallStackShown);
    end;
  Result.FrameOf :=
    function(AFound: Boolean; const AItemId: string; ACount: Integer): Integer
    begin
      Result := TAtlasAsyncOriginFlow.FrameOf(AFound, AItemId, ACount);
    end;
end;

procedure UseAsyncOriginLogic;
begin
  TAtlasDebugAsyncOriginSlot.Use(AsyncOriginLogic);
end;

procedure ReleaseAsyncOriginLogic;
begin
  TAtlasDebugAsyncOriginSlot.Release;
end;

end.
