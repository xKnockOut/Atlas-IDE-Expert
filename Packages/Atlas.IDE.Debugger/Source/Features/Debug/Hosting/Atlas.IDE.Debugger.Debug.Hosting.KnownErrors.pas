/// <summary>Bekannte Fehler beim Exception-Halt: Tracker fragen und Treffer in der Exception-Leiste zeigen.</summary>
/// <remarks>
/// Bekannte Fehler beim Exception-Halt (#2460), Seite des Debuggers in der IDE:
///   - Bei jedem aufgenommenen Halt fragt Atlas den Vertrag IAtlasKnownErrors
///     (Tracker-Modul) mit Klasse, Meldung und eigenen Rahmen. Die Antwort
///     kommt aus dem Zwischenspeicher des Trackers oder später: Der Tracker
///     sucht im Hintergrund und meldet das Ende über IAtlasKnownErrorsView
///     (Atlas.IDE.Debugger.Debug.Hosting.KnownErrorsViewAdapter, über den Scope des Debuggers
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
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

type
  TAtlasIdeDebugKnownErrors = class
  private class var
    FHandler: Integer;
    FStop: Integer;
    FReport: TAtlasDebugExceptionReport;
    FKnown: TAtlasDebugBannerKnown;
    /// <summary>Neuer Exception-Halt AStop: merkt ihn und fragt den Tracker.</summary>
    class procedure ExceptionTaken(const AStop: TAtlasDebugExceptionStop); static;
    /// <summary>Tracker für den gemerkten Halt fragen und das Ergebnis an die Leiste geben.</summary>
    class procedure Ask; static;
    /// <summary>Führt den Knopf AAction der bekannten Fehler über den Tracker aus.</summary>
    class procedure RunAction(AAction: TAtlasDebugBarAction); static;
  public
    /// <summary>Meldet sich beim Exception-Verlauf und bei der Leiste an.</summary>
    class procedure Start; static;
    /// <summary>Meldet sich ab.</summary>
    class procedure Release; static;
    /// <summary>Ist die Funktion gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Der Tracker hat eine Suche beendet: für den gezeigten Halt erneut fragen.</summary>
    class procedure Changed; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  System.SysUtils,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionBar,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

/// <summary>Erster Anbieter von IAtlasKnownErrors (Tracker-Modul); nil ohne.</summary>
function KnownErrorsProvider: IAtlasKnownErrors;
begin
  Result := TAtlasDebugHostSlot.Get.KnownErrors();
end;

{ TAtlasIdeDebugKnownErrors }

class procedure TAtlasIdeDebugKnownErrors.ExceptionTaken(const AStop: TAtlasDebugExceptionStop);
begin
  if AStop.Continued then
  begin
    Exit;
  end;
  FStop := AStop.Stop;
  FReport := TAtlasDebugExceptionBarSlot.Get.KnownReportOf(AStop.Exception, TAtlasIdeDebugSession.LaunchProject);
  Ask;
end;

class procedure TAtlasIdeDebugKnownErrors.Ask;
var
  mProvider: IAtlasKnownErrors;
begin
  FKnown := Default(TAtlasDebugBannerKnown);
  mProvider := KnownErrorsProvider;
  if mProvider <> nil then
  begin
    FKnown := TAtlasDebugExceptionBarSlot.Get.KnownFromResult(mProvider.Lookup(FReport));
  end;
  TAtlasIdeDebugExceptionBar.Known(FStop, FKnown);
end;

class procedure TAtlasIdeDebugKnownErrors.RunAction(AAction: TAtlasDebugBarAction);
var
  mAction: TAtlasKnownErrorAction;
  mProvider: IAtlasKnownErrors;
begin
  mProvider := KnownErrorsProvider;
  if (mProvider <> nil) and TAtlasDebugExceptionBarSlot.Get.KnownActionOf(AAction, mAction) then
  begin
    mProvider.Run(mAction, FReport, TAtlasDebugExceptionBarSlot.Get.KnownKeyOf(AAction, FKnown));
  end;
end;

class procedure TAtlasIdeDebugKnownErrors.Start;
begin
  if FHandler <> 0 then
  begin
    Exit;
  end;
  FHandler := TAtlasIdeDebugExceptions.AddExceptionHandler(ExceptionTaken);
  TAtlasIdeDebugExceptionBar.SetKnownHandler(
    procedure(AAction: TAtlasDebugBarAction)
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger,
        procedure
        begin
          RunAction(AAction);
        end);
    end);
end;

class procedure TAtlasIdeDebugKnownErrors.Release;
begin
  if FHandler = 0 then
  begin
    Exit;
  end;
  TAtlasIdeDebugExceptions.RemoveExceptionHandler(FHandler);
  FHandler := 0;
  TAtlasIdeDebugExceptionBar.SetKnownHandler(nil);
  TAtlasIdeDebugExceptionBar.Known(FStop, Default(TAtlasDebugBannerKnown));
  FStop := 0;
  FReport := Default(TAtlasDebugExceptionReport);
  FKnown := Default(TAtlasDebugBannerKnown);
end;

class function TAtlasIdeDebugKnownErrors.Started: Boolean;
begin
  Result := FHandler <> 0;
end;

class procedure TAtlasIdeDebugKnownErrors.Changed;
begin
  if Started and (FStop <> 0) and TAtlasIdeDebugExceptionBar.Covers(FStop) then
  begin
    Ask;
  end;
end;

end.
