/// <summary>Exception-Leiste beim Debuggen ohne VCL und Open Tools API: Modus, Inhalt und stilles Fortsetzen.</summary>
/// <remarks>
/// Exception-Leiste beim Debuggen (#783), ohne VCL und Open Tools API:
///   - Mode: Ersetzt die Leiste den Exception-Dialog der IDE (Atlas schließt
///     ihn über „Anhalten“ und zeigt die Leiste), oder bleibt der Dialog und
///     die Leiste kommt danach dazu (Rückfall)? Ersetzt wird nur in einer
///     bekannten IDE-Version (KnownIdeVersion: Delphi 12 und 13), wenn der
///     Dialog mit beiden Knöpfen erkannt ist und der Benutzer den IDE-Dialog
///     für diese Sitzung nicht ausdrücklich verlangt hat.
///   - AutoContinue: still fortsetzen, weil die Klasse (#517) oder Klasse +
///     Datei + Zeile im Projekt („Nur an dieser Stelle ignorieren“) auf der
///     Ignorier-Liste steht. Orte zählen nur mit
///     debug.exceptionBanner.ignoreAtLocation. Eine passende Exception-Regel
///     (#2549, WithRule) geht beiden vor: „anhalten“ hält auch bei
///     ignorierter Klasse, „protokollieren“ setzt fort und zählt grau,
///     „weiterlaufen“ setzt ohne Eintrag fort.
///   - Info: Inhalt der Leiste. Der Aufrufstapel ist auf die erste eigene
///     Zeile gekürzt (#578); die Rahmen darüber (RTL, VCL) zählen als
///     „n Ebenen ausgeblendet“.
///   - Known: bekannte Fehler aus dem Tracker zum Halt (#2460), über den
///     Vertrag IAtlasKnownErrors; ohne Tracker-Modul leer.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ExceptionBanner;

interface

uses
  Atlas.Plugin.KnownErrors.Contract,
  Atlas.IDE.Debugger.Debug.Internals.Exceptions,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

type
  TAtlasDebugBannerMode = Atlas.IDE.Debugger.Debug.Contract.Exceptions.TAtlasDebugBannerMode;
  TAtlasDebugAutoContinue = Atlas.IDE.Debugger.Debug.Contract.Exceptions.TAtlasDebugAutoContinue;

  TAtlasDebugBannerMark = Atlas.IDE.Debugger.Debug.Contract.Exceptions.TAtlasDebugBannerMark;
  TAtlasDebugBarAction = Atlas.IDE.Debugger.Debug.Contract.Exceptions.TAtlasDebugBarAction;

  TAtlasDebugBannerLine = Atlas.IDE.Debugger.Debug.Contract.Exceptions.TAtlasDebugBannerLine;

  TAtlasDebugBannerExplanation = Atlas.IDE.Debugger.Debug.Contract.Exceptions.TAtlasDebugBannerExplanation;

  TAtlasDebugBannerKnown = Atlas.IDE.Debugger.Debug.Contract.Exceptions.TAtlasDebugBannerKnown;

  /// <summary>Logik zu TAtlasDebugBannerKnown (der Record steht im Vertrag).</summary>
  TAtlasDebugBannerKnownHelper = record helper for TAtlasDebugBannerKnown
    /// <summary>Aus der Antwort des Trackers; Off und Busy ergeben eine leere Leiste.</summary>
    class function FromResult(const AResult: TAtlasKnownErrorsResult): TAtlasDebugBannerKnown; static;
  end;

  TAtlasDebugBannerInfo = Atlas.IDE.Debugger.Debug.Contract.Exceptions.TAtlasDebugBannerInfo;

  TAtlasDebugBannerRules = record
  public const
    /// <summary>CompilerVersion von Delphi 12 und 13; nur dort greift Atlas in den Dialog ein.</summary>
    cDelphi12 = 36;
    cDelphi13 = 37;
  public
    /// <summary>Kennt Atlas den Exception-Dialog dieser IDE-Version (Delphi 12 und 13)?</summary>
    class function KnownIdeVersion(ACompilerVersion: Double): Boolean; static;
    /// <summary>AEnabled: debug.exceptionBanner. AIdeDialog: Benutzer will in dieser Sitzung den IDE-Dialog.
    /// </summary>
    class function Mode(AEnabled, AKnownVersion, AIdeDialog: Boolean;
      const ADialog: TAtlasDebugDialogScan): TAtlasDebugBannerMode; static;
    /// <summary>Wie still fortgesetzt wird: wegen ignorierter Klasse, wegen ignorierter Stelle (nur mit
    /// AIgnoreAtLocation) oder gar nicht.</summary>
    class function AutoContinue(AClassIgnored, ALocationIgnored,
      AIgnoreAtLocation: Boolean): TAtlasDebugAutoContinue; static;
    /// <summary>AAuto aus AutoContinue, überstimmt von einer passenden Regel (AMatched) mit AAction.</summary>
    class function WithRule(AAuto: TAtlasDebugAutoContinue; AMatched: Boolean;
      AAction: TAtlasExceptionAction): TAtlasDebugAutoContinue; static;
    /// <summary>Inhalt der Leiste aus dem Eintrag des Verlaufs (Rahmen, Ort und Zähler gesetzt). AMainLabel:
    /// Text für den Hauptthread ohne Namen.</summary>
    class function Info(const AException: TAtlasDebugException; AJustMyCode: Boolean; const AProject,
      AMainLabel: string; AIgnoreAtLocation: Boolean): TAtlasDebugBannerInfo; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.IDE.Debugger.Debug.Internals.OwnCode,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.CallStack;

{ TAtlasDebugBannerRules }

class function TAtlasDebugBannerRules.KnownIdeVersion(ACompilerVersion: Double): Boolean;
begin
  Result := SameValue(ACompilerVersion, cDelphi12) or SameValue(ACompilerVersion, cDelphi13);
end;

class function TAtlasDebugBannerRules.Mode(AEnabled, AKnownVersion, AIdeDialog: Boolean;
  const ADialog: TAtlasDebugDialogScan): TAtlasDebugBannerMode;
begin
  if not AEnabled then
  begin
    Result := TAtlasDebugBannerMode.Off;
  end
  else if AKnownVersion and not AIdeDialog and ADialog.CanContinue then
  begin
    Result := TAtlasDebugBannerMode.Replace;
  end
  else
  begin
    Result := TAtlasDebugBannerMode.Additional;
  end;
end;

class function TAtlasDebugBannerRules.WithRule(AAuto: TAtlasDebugAutoContinue; AMatched: Boolean;
  AAction: TAtlasExceptionAction): TAtlasDebugAutoContinue;
begin
  if not AMatched then
  begin
    Exit(AAuto);
  end;
  case AAction of
    TAtlasExceptionAction.Log:
      Result := TAtlasDebugAutoContinue.ByRule;
    TAtlasExceptionAction.Continue:
      Result := TAtlasDebugAutoContinue.Silent;
  else
    Result := TAtlasDebugAutoContinue.None;
  end;
end;

class function TAtlasDebugBannerRules.AutoContinue(AClassIgnored, ALocationIgnored,
  AIgnoreAtLocation: Boolean): TAtlasDebugAutoContinue;
begin
  if AClassIgnored then
  begin
    Result := TAtlasDebugAutoContinue.ByClass;
  end
  else if ALocationIgnored and AIgnoreAtLocation then
  begin
    Result := TAtlasDebugAutoContinue.ByLocation;
  end
  else
  begin
    Result := TAtlasDebugAutoContinue.None;
  end;
end;

class function TAtlasDebugBannerRules.Info(const AException: TAtlasDebugException; AJustMyCode: Boolean;
  const AProject, AMainLabel: string; AIgnoreAtLocation: Boolean): TAtlasDebugBannerInfo;
var
  mFrames: TAtlasDebugFrames;
begin
  Result := Default(TAtlasDebugBannerInfo);
  Result.ExceptionClass := AException.ExceptionClass;
  Result.Message := AException.Message;
  Result.ThreadText := AException.ThreadText(AMainLabel);
  Result.Count := Max(1, AException.Count);
  Result.Routine := AException.Routine;
  Result.FileName := AException.FileName;
  Result.Line := AException.Line;
  mFrames := AException.Frames;
  Result.FrameIndex := TAtlasDebugOwnCode.LocationIndex(mFrames, AJustMyCode);
  if Result.FrameIndex >= 0 then
  begin
    Result.Hidden := Result.FrameIndex;
    Result.Routine := TAtlasDebugCallStack.RoutineOf(mFrames[Result.FrameIndex].Header);
    Result.FileName := mFrames[Result.FrameIndex].FileName;
    Result.Line := mFrames[Result.FrameIndex].Line;
  end
  else if (Result.Routine = '') and (mFrames <> nil) then
  begin
    Result.Routine := TAtlasDebugCallStack.RoutineOf(mFrames[0].Header);
  end;
  Result.CanIgnoreLocation := AIgnoreAtLocation and (AProject <> '') and Result.HasLocation;
end;

{ TAtlasDebugBannerKnownHelper }

class function TAtlasDebugBannerKnownHelper.FromResult(const AResult: TAtlasKnownErrorsResult): TAtlasDebugBannerKnown;
begin
  Result := Default(TAtlasDebugBannerKnown);
  if AResult.State <> TAtlasKnownErrorsState.Done then
  begin
    Exit;
  end;
  Result.Errors := Copy(AResult.Errors);
  Result.CanComment := AResult.CanComment;
  Result.CanCreate := AResult.CanCreate;
end;

end.
