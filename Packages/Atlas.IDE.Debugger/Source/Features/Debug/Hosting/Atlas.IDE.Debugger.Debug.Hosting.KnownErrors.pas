/// <summary>Bekannte Fehler beim Exception-Halt: Tracker fragen und Treffer in der Exception-Leiste zeigen.</summary>
/// <remarks>
/// Bekannte Fehler beim Exception-Halt (#2460), Seite des Debuggers in der IDE:
///   - Bei jedem aufgenommenen Halt fragt Atlas den Vertrag IAtlasKnownErrors
///     (Tracker-Modul) mit Klasse, Meldung und eigenen Rahmen. Die Antwort
///     kommt aus dem Zwischenspeicher des Trackers oder später: Der Tracker
///     sucht im Hintergrund und meldet das Ende über IAtlasKnownErrorsView
///     (Atlas.IDE.Debugger.Debug.Adapters.KnownErrorsView, über den Scope des Debuggers
///     bereitgestellt); dann fragt Atlas für den gezeigten Halt erneut (Changed).
///   - Die Treffer gehen über TAtlasIdeDebugExceptionBar.Known in die
///     Exception-Leiste, ihre Knöpfe kommen über SetKnownHandler zurück und
///     gehen an IAtlasKnownErrors.Run.
///   - Ohne Tracker-Modul (kein Anbieter) bleibt die Leiste, wie sie ist.
/// Läuft mit der Exception-Leiste. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.KnownErrors;

interface

uses
  Atlas.Plugin.KnownErrors.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Exceptions,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionBar;

type
  TAtlasIdeDebugKnownErrors = class(TAtlasIdeDebugExceptionBarPart)
  private
    FHandler: Integer;
    FStop: Integer;
    FReport: TAtlasDebugExceptionReport;
    FKnown: TAtlasDebugBannerKnown;
    /// <summary>Neuer Exception-Halt AStop: merkt ihn und fragt den Tracker.</summary>
    procedure ExceptionTaken(const AStop: TAtlasDebugExceptionStop);
    /// <summary>Tracker für den gemerkten Halt fragen und das Ergebnis an die Leiste geben.</summary>
    procedure Ask;
    /// <summary>Führt den Knopf AAction der bekannten Fehler über den Tracker aus.</summary>
    procedure RunAction(AAction: TAtlasDebugBarAction);
  public
    /// <summary>Meldet sich beim Exception-Verlauf und bei der Leiste an.</summary>
    procedure Start;
    /// <summary>Meldet sich ab.</summary>
    procedure Release;
    /// <summary>Ist die Funktion gestartet?</summary>
    function Started: Boolean;
    /// <summary>Der Tracker hat eine Suche beendet: für den gezeigten Halt erneut fragen.</summary>
    procedure Changed;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  System.SysUtils,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.Plugin.Diagnostics.Guard;

/// <summary>Erster Anbieter von IAtlasKnownErrors (Tracker-Modul); nil ohne.</summary>
function KnownErrorsProvider(ADebug: TAtlasDebugContext): IAtlasKnownErrors;
begin
  Result := ADebug.Host.KnownErrors();
end;

{ TAtlasIdeDebugKnownErrors }

procedure TAtlasIdeDebugKnownErrors.ExceptionTaken(const AStop: TAtlasDebugExceptionStop);
begin
  if AStop.Continued then
  begin
    Exit;
  end;
  FStop := AStop.Stop;
  FReport := FDebug.StopLogic.ExceptionBar.KnownReportOf(AStop.Exception, FDebug.Session.Launch.Project);
  Ask;
end;

procedure TAtlasIdeDebugKnownErrors.Ask;
var
  mProvider: IAtlasKnownErrors;
begin
  FKnown := Default(TAtlasDebugBannerKnown);
  mProvider := KnownErrorsProvider(FDebug);
  if mProvider <> nil then
  begin
    FKnown := FDebug.StopLogic.ExceptionBar.KnownFromResult(mProvider.Lookup(FReport));
  end;
  FExceptionBar.Known(FStop, FKnown);
end;

procedure TAtlasIdeDebugKnownErrors.RunAction(AAction: TAtlasDebugBarAction);
var
  mAction: TAtlasKnownErrorAction;
  mProvider: IAtlasKnownErrors;
begin
  mProvider := KnownErrorsProvider(FDebug);
  if (mProvider <> nil) and FDebug.StopLogic.ExceptionBar.KnownActionOf(AAction, mAction) then
  begin
    mProvider.Run(mAction, FReport, FDebug.StopLogic.ExceptionBar.KnownKeyOf(AAction, FKnown));
  end;
end;

procedure TAtlasIdeDebugKnownErrors.Start;
begin
  if FHandler <> 0 then
  begin
    Exit;
  end;
  FHandler := FExceptions.AddExceptionHandler(ExceptionTaken);
  FExceptionBar.SetKnownHandler(
    procedure(AAction: TAtlasDebugBarAction)
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger,
        procedure
        begin
          RunAction(AAction);
        end);
    end);
end;

procedure TAtlasIdeDebugKnownErrors.Release;
begin
  if FHandler = 0 then
  begin
    Exit;
  end;
  FExceptions.RemoveExceptionHandler(FHandler);
  FHandler := 0;
  FExceptionBar.SetKnownHandler(nil);
  FExceptionBar.Known(FStop, Default(TAtlasDebugBannerKnown));
  FStop := 0;
  FReport := Default(TAtlasDebugExceptionReport);
  FKnown := Default(TAtlasDebugBannerKnown);
end;

function TAtlasIdeDebugKnownErrors.Started: Boolean;
begin
  Result := FHandler <> 0;
end;

procedure TAtlasIdeDebugKnownErrors.Changed;
begin
  if Started and (FStop <> 0) and FExceptionBar.Covers(FStop) then
  begin
    Ask;
  end;
end;

end.
