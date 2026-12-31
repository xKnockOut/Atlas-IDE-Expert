/// <summary>Logik der Exception-Leiste für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Bereichs ExceptionBar für das Hosting (#3093): füllt TAtlasDebugExceptionBarLogic aus Root und legt sie in
/// TAtlasDebugExceptionBarSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.ExceptionBar;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

/// <summary>Logik aus Root.</summary>
function ExceptionBarLogic: TAtlasDebugExceptionBarLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseExceptionBarLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseExceptionBarLogic;

implementation

uses
  Atlas.Plugin.KnownErrors.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionBanner,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionBarFlow,
  Atlas.IDE.Debugger.Debug.Internals.KnownErrors;

procedure FillExceptionBarLogicPart1(var ALogic: TAtlasDebugExceptionBarLogic);
begin
  ALogic.KnownFromResult :=
    function(const AResult: TAtlasKnownErrorsResult): TAtlasDebugBannerKnown
    begin
      Result := TAtlasDebugBannerKnown.FromResult(AResult);
    end;
  ALogic.KnownIdeVersion :=
    function(ACompilerVersion: Double): Boolean
    begin
      Result := TAtlasDebugBannerRules.KnownIdeVersion(ACompilerVersion);
    end;
  ALogic.BannerMode :=
    function(AEnabled, AKnownVersion, AIdeDialog: Boolean; const ADialog: TAtlasDebugDialogScan): TAtlasDebugBannerMode
    begin
      Result := TAtlasDebugBannerRules.Mode(AEnabled, AKnownVersion, AIdeDialog, ADialog);
    end;
  ALogic.AutoContinue :=
    function(AClassIgnored, ALocationIgnored, AIgnoreAtLocation: Boolean): TAtlasDebugAutoContinue
    begin
      Result := TAtlasDebugBannerRules.AutoContinue(AClassIgnored, ALocationIgnored, AIgnoreAtLocation);
    end;
  ALogic.WithRule :=
    function(AAuto: TAtlasDebugAutoContinue; AMatched: Boolean; AAction: TAtlasExceptionAction): TAtlasDebugAutoContinue
    begin
      Result := TAtlasDebugBannerRules.WithRule(AAuto, AMatched, AAction);
    end;
  ALogic.BannerInfo :=
    function(const AException: TAtlasDebugException; AJustMyCode: Boolean; const AProject, AMainLabel: string;
      AIgnoreAtLocation: Boolean): TAtlasDebugBannerInfo
    begin
      Result := TAtlasDebugBannerRules.Info(AException, AJustMyCode, AProject, AMainLabel, AIgnoreAtLocation);
    end;
  ALogic.WaitStep :=
    function(AStillStopped: Boolean; AElapsedMs, ALimitMs: UInt64; AModal: Boolean; var AQuiet: Integer): TAtlasBarWait
    begin
      Result := TAtlasExceptionBarFlow.WaitStep(AStillStopped, AElapsedMs, ALimitMs, AModal, AQuiet);
    end;
  ALogic.BarKeyOf :=
    function(AKey: Word): TAtlasBarKey
    begin
      Result := TAtlasExceptionBarFlow.KeyOf(AKey);
    end;
end;

procedure FillExceptionBarLogicPart2(var ALogic: TAtlasDebugExceptionBarLogic);
begin
  ALogic.Covers :=
    function(AVisible: Boolean; AShownStop: Integer; APending: Boolean; APendingStop, AStop: Integer): Boolean
    begin
      Result := TAtlasExceptionBarFlow.Covers(AVisible, AShownStop, APending, APendingStop, AStop);
    end;
  ALogic.BarCanIgnoreLocation :=
    function(AEnabled: Boolean; const AProject: string; AHasLocation: Boolean): Boolean
    begin
      Result := TAtlasExceptionBarFlow.CanIgnoreLocation(AEnabled, AProject, AHasLocation);
    end;
  ALogic.KnownReportOf :=
    function(const AException: TAtlasDebugException; const AProject: string): TAtlasDebugExceptionReport
    begin
      Result := TAtlasDebugKnownErrors.ReportOf(AException, AProject);
    end;
  ALogic.KnownActionOf :=
    function(AAction: TAtlasDebugBarAction; out AKnownAction: TAtlasKnownErrorAction): Boolean
    begin
      Result := TAtlasDebugKnownErrors.ActionOf(AAction, AKnownAction);
    end;
  ALogic.KnownKeyOf :=
    function(AAction: TAtlasDebugBarAction; const AKnown: TAtlasDebugBannerKnown): string
    begin
      Result := TAtlasDebugKnownErrors.KeyOf(AAction, AKnown);
    end;
end;

function ExceptionBarLogic: TAtlasDebugExceptionBarLogic;
begin
  Result := Default(TAtlasDebugExceptionBarLogic);
  FillExceptionBarLogicPart1(Result);
  FillExceptionBarLogicPart2(Result);
end;

procedure UseExceptionBarLogic;
begin
  TAtlasDebugExceptionBarSlot.Use(ExceptionBarLogic);
end;

procedure ReleaseExceptionBarLogic;
begin
  TAtlasDebugExceptionBarSlot.Release;
end;

end.
