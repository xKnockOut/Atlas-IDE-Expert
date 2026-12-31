/// <summary>Logik der Herkunft asynchroner Aufrufe für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.AsyncOrigin;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  /// <summary>Setzt IAtlasDebugAsyncOriginLogic um.</summary>
  TAtlasDebugAsyncOriginLogic = class(TInterfacedObject, IAtlasDebugAsyncOriginLogic)
  public
    /// <inheritdoc/>
    function NewOrigins: IAtlasAsyncOrigins;
    /// <inheritdoc/>
    function FindSites(const AFileName, AText: string): TAtlasAsyncSiteList;
    /// <inheritdoc/>
    function SiteOnLine(const ASites: TAtlasAsyncSiteList; const AFileName: string; ALine: Integer): Integer;
    /// <inheritdoc/>
    function KindName(AKind: TAtlasAsyncKind): string;
    /// <inheritdoc/>
    function OriginFrame(const ASites: TAtlasAsyncSiteList; const AFrames: TAtlasDebugFrames;
      out ASite: Integer): Integer;
    /// <inheritdoc/>
    function IsSource(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Reassigns(AHas: Boolean; AShownThread: Cardinal; AShownSite: Integer; AThreadId: Cardinal;
      ASite: Integer): Boolean;
    /// <inheritdoc/>
    function ResumesAtSite(AOwn, AForeign, AAfterStep, ARunTarget: Boolean): Boolean;
    /// <inheritdoc/>
    function ReportOf(AFound, ACallStackShown: Boolean): TAtlasOriginReport;
    /// <inheritdoc/>
    function FrameOf(AFound: Boolean; const AItemId: string; ACount: Integer): Integer;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Internals.AsyncOriginFlow;

{ TAtlasDebugAsyncOriginLogic }

function TAtlasDebugAsyncOriginLogic.NewOrigins: IAtlasAsyncOrigins;
begin
  Result := TAtlasAsyncOriginStore.Create;
end;

function TAtlasDebugAsyncOriginLogic.FindSites(const AFileName, AText: string): TAtlasAsyncSiteList;
begin
  Result := TAtlasAsyncSites.Find(AFileName, AText);
end;

function TAtlasDebugAsyncOriginLogic.SiteOnLine(const ASites: TAtlasAsyncSiteList; const AFileName: string;
  ALine: Integer): Integer;
begin
  Result := TAtlasAsyncSites.SiteOnLine(ASites, AFileName, ALine);
end;

function TAtlasDebugAsyncOriginLogic.KindName(AKind: TAtlasAsyncKind): string;
begin
  Result := TAtlasAsyncSites.KindName(AKind);
end;

function TAtlasDebugAsyncOriginLogic.OriginFrame(const ASites: TAtlasAsyncSiteList; const AFrames: TAtlasDebugFrames;
  out ASite: Integer): Integer;
begin
  Result := TAtlasAsyncSites.OriginFrame(ASites, AFrames, ASite);
end;

function TAtlasDebugAsyncOriginLogic.IsSource(const AFileName: string): Boolean;
begin
  Result := TAtlasAsyncOriginFlow.IsSource(AFileName);
end;

function TAtlasDebugAsyncOriginLogic.Reassigns(AHas: Boolean; AShownThread: Cardinal; AShownSite: Integer;
  AThreadId: Cardinal; ASite: Integer): Boolean;
begin
  Result := TAtlasAsyncOriginFlow.Reassigns(AHas, AShownThread, AShownSite, AThreadId, ASite);
end;

function TAtlasDebugAsyncOriginLogic.ResumesAtSite(AOwn, AForeign, AAfterStep, ARunTarget: Boolean): Boolean;
begin
  Result := TAtlasAsyncOriginFlow.ResumesAtSite(AOwn, AForeign, AAfterStep, ARunTarget);
end;

function TAtlasDebugAsyncOriginLogic.ReportOf(AFound, ACallStackShown: Boolean): TAtlasOriginReport;
begin
  Result := TAtlasAsyncOriginFlow.ReportOf(AFound, ACallStackShown);
end;

function TAtlasDebugAsyncOriginLogic.FrameOf(AFound: Boolean; const AItemId: string; ACount: Integer): Integer;
begin
  Result := TAtlasAsyncOriginFlow.FrameOf(AFound, AItemId, ACount);
end;

end.
