/// <summary>Logik der Exception-Leiste für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.ExceptionBar;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.Plugin.KnownErrors.Contract;

type
  /// <summary>Setzt IAtlasDebugExceptionBarLogic um.</summary>
  TAtlasDebugExceptionBarLogic = class(TInterfacedObject, IAtlasDebugExceptionBarLogic)
  public
    /// <inheritdoc/>
    function KnownFromResult(const AResult: TAtlasKnownErrorsResult): TAtlasDebugBannerKnown;
    /// <inheritdoc/>
    function KnownIdeVersion(ACompilerVersion: Double): Boolean;
    /// <inheritdoc/>
    function BannerMode(AEnabled, AKnownVersion, AIdeDialog: Boolean;
      const ADialog: TAtlasDebugDialogScan): TAtlasDebugBannerMode;
    /// <inheritdoc/>
    function AutoContinue(AClassIgnored, ALocationIgnored, AIgnoreAtLocation: Boolean): TAtlasDebugAutoContinue;
    /// <inheritdoc/>
    function WithRule(AAuto: TAtlasDebugAutoContinue; AMatched: Boolean;
      AAction: TAtlasExceptionAction): TAtlasDebugAutoContinue;
    /// <inheritdoc/>
    function BannerInfo(const AException: TAtlasDebugException; AJustMyCode: Boolean;
      const AProject, AMainLabel: string; AIgnoreAtLocation: Boolean): TAtlasDebugBannerInfo;
    /// <inheritdoc/>
    function WaitStep(AStillStopped: Boolean; AElapsedMs, ALimitMs: UInt64; AModal: Boolean;
      var AQuiet: Integer): TAtlasBarWait;
    /// <inheritdoc/>
    function BarKeyOf(AKey: Word): TAtlasBarKey;
    /// <inheritdoc/>
    function Covers(AVisible: Boolean; AShownStop: Integer; APending: Boolean; APendingStop, AStop: Integer): Boolean;
    /// <inheritdoc/>
    function BarCanIgnoreLocation(AEnabled: Boolean; const AProject: string; AHasLocation: Boolean): Boolean;
    /// <inheritdoc/>
    function KnownReportOf(const AException: TAtlasDebugException; const AProject: string): TAtlasDebugExceptionReport;
    /// <inheritdoc/>
    function KnownActionOf(AAction: TAtlasDebugBarAction; out AKnownAction: TAtlasKnownErrorAction): Boolean;
    /// <inheritdoc/>
    function KnownKeyOf(AAction: TAtlasDebugBarAction; const AKnown: TAtlasDebugBannerKnown): string;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.ExceptionBanner,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionBarFlow,
  Atlas.IDE.Debugger.Debug.Internals.KnownErrors;

{ TAtlasDebugExceptionBarLogic }

function TAtlasDebugExceptionBarLogic.KnownFromResult(const AResult: TAtlasKnownErrorsResult): TAtlasDebugBannerKnown;
begin
  Result := TAtlasDebugBannerKnown.FromResult(AResult);
end;

function TAtlasDebugExceptionBarLogic.KnownIdeVersion(ACompilerVersion: Double): Boolean;
begin
  Result := TAtlasDebugBannerRules.KnownIdeVersion(ACompilerVersion);
end;

function TAtlasDebugExceptionBarLogic.BannerMode(AEnabled, AKnownVersion, AIdeDialog: Boolean;
  const ADialog: TAtlasDebugDialogScan): TAtlasDebugBannerMode;
begin
  Result := TAtlasDebugBannerRules.Mode(AEnabled, AKnownVersion, AIdeDialog, ADialog);
end;

function TAtlasDebugExceptionBarLogic.AutoContinue(AClassIgnored, ALocationIgnored,
  AIgnoreAtLocation: Boolean): TAtlasDebugAutoContinue;
begin
  Result := TAtlasDebugBannerRules.AutoContinue(AClassIgnored, ALocationIgnored, AIgnoreAtLocation);
end;

function TAtlasDebugExceptionBarLogic.WithRule(AAuto: TAtlasDebugAutoContinue; AMatched: Boolean;
  AAction: TAtlasExceptionAction): TAtlasDebugAutoContinue;
begin
  Result := TAtlasDebugBannerRules.WithRule(AAuto, AMatched, AAction);
end;

function TAtlasDebugExceptionBarLogic.BannerInfo(const AException: TAtlasDebugException; AJustMyCode: Boolean;
  const AProject, AMainLabel: string; AIgnoreAtLocation: Boolean): TAtlasDebugBannerInfo;
begin
  Result := TAtlasDebugBannerRules.Info(AException, AJustMyCode, AProject, AMainLabel, AIgnoreAtLocation);
end;

function TAtlasDebugExceptionBarLogic.WaitStep(AStillStopped: Boolean; AElapsedMs, ALimitMs: UInt64; AModal: Boolean;
  var AQuiet: Integer): TAtlasBarWait;
begin
  Result := TAtlasExceptionBarFlow.WaitStep(AStillStopped, AElapsedMs, ALimitMs, AModal, AQuiet);
end;

function TAtlasDebugExceptionBarLogic.BarKeyOf(AKey: Word): TAtlasBarKey;
begin
  Result := TAtlasExceptionBarFlow.KeyOf(AKey);
end;

function TAtlasDebugExceptionBarLogic.Covers(AVisible: Boolean; AShownStop: Integer; APending: Boolean;
  APendingStop, AStop: Integer): Boolean;
begin
  Result := TAtlasExceptionBarFlow.Covers(AVisible, AShownStop, APending, APendingStop, AStop);
end;

function TAtlasDebugExceptionBarLogic.BarCanIgnoreLocation(AEnabled: Boolean; const AProject: string;
  AHasLocation: Boolean): Boolean;
begin
  Result := TAtlasExceptionBarFlow.CanIgnoreLocation(AEnabled, AProject, AHasLocation);
end;

function TAtlasDebugExceptionBarLogic.KnownReportOf(const AException: TAtlasDebugException;
  const AProject: string): TAtlasDebugExceptionReport;
begin
  Result := TAtlasDebugKnownErrors.ReportOf(AException, AProject);
end;

function TAtlasDebugExceptionBarLogic.KnownActionOf(AAction: TAtlasDebugBarAction;
  out AKnownAction: TAtlasKnownErrorAction): Boolean;
begin
  Result := TAtlasDebugKnownErrors.ActionOf(AAction, AKnownAction);
end;

function TAtlasDebugExceptionBarLogic.KnownKeyOf(AAction: TAtlasDebugBarAction;
  const AKnown: TAtlasDebugBannerKnown): string;
begin
  Result := TAtlasDebugKnownErrors.KeyOf(AAction, AKnown);
end;

end.
