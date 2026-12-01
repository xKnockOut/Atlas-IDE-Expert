unit Atlas.IDE.Debugger.Debug.ExceptionBanner;

// Exception-Leiste beim Debuggen (#783), ohne VCL und Open Tools API:
//   - Mode: Ersetzt die Leiste den Exception-Dialog der IDE (Atlas schließt
//     ihn über „Anhalten“ und zeigt die Leiste), oder bleibt der Dialog und
//     die Leiste kommt danach dazu (Rückfall)? Ersetzt wird nur in einer
//     bekannten IDE-Version (KnownIdeVersion: Delphi 12 und 13), wenn der
//     Dialog mit beiden Knöpfen erkannt ist und der Benutzer den IDE-Dialog
//     für diese Sitzung nicht ausdrücklich verlangt hat.
//   - AutoContinue: still fortsetzen, weil die Klasse (#517) oder Klasse +
//     Datei + Zeile im Projekt („Nur an dieser Stelle ignorieren“) auf der
//     Ignorier-Liste steht. Orte zählen nur mit
//     debug.exceptionBanner.ignoreAtLocation. Eine passende Exception-Regel
//     (#2549, WithRule) geht beiden vor: „anhalten“ hält auch bei
//     ignorierter Klasse, „protokollieren“ setzt fort und zählt grau,
//     „weiterlaufen“ setzt ohne Eintrag fort.
//   - Info: Inhalt der Leiste. Der Aufrufstapel ist auf die erste eigene
//     Zeile gekürzt (#578); die Rahmen darüber (RTL, VCL) zählen als
//     „n Ebenen ausgeblendet“.
//   - Known: bekannte Fehler aus dem Tracker zum Halt (#2460), über den
//     Vertrag IAtlasKnownErrors; ohne Tracker-Modul leer.

interface

uses
  Atlas.Plugin.KnownErrors.Contract,
  Atlas.IDE.Debugger.Debug.Exceptions,
  Atlas.IDE.Debugger.Debug.ExceptionDialog,
  Atlas.IDE.Debugger.Debug.ExceptionRules;

type
  {$SCOPEDENUMS ON}
  TAtlasDebugBannerMode = (Off, Replace, Additional);
  TAtlasDebugAutoContinue = (None, ByClass, ByLocation, ByRule, Silent);
  {$SCOPEDENUMS OFF}

  {$SCOPEDENUMS ON}
  TAtlasDebugBannerMark = (Neutral, Ok, Bad);
  /// <summary>Knöpfe der Exception-Leiste und ihre anklickbare Ortszeile (Open); Known*: bekannte Fehler (#2460).
  /// </summary>
  TAtlasDebugBarAction = (None, BreakHere, Continue, IgnoreClass, IgnoreLocation, Copy, Open, WhereAssigned, Evaluate,
    CopyExplanation, CreateTest, MessageRule, KnownOpen, KnownComment, KnownReopen, KnownNew);
  {$SCOPEDENUMS OFF}

  TAtlasDebugBannerLine = record
    Mark: TAtlasDebugBannerMark;
    Text: string;
    class function Create(AMark: TAtlasDebugBannerMark; const AText: string): TAtlasDebugBannerLine; static;
    /// <summary>✓, ✗ bzw. –.</summary>
    class function MarkText(AMark: TAtlasDebugBannerMark): string; static;
  end;

  /// <summary>Erklärung unter der Meldung (#865); Active = False: keine.</summary>
  TAtlasDebugBannerExplanation = record
    Active: Boolean;
    /// <summary>Atlas prüft noch: nur die Ergebniszeile, keine Knöpfe.</summary>
    Busy: Boolean;
    HeadlineMark: TAtlasDebugBannerMark;
    Headline: string;
    /// <summary>Hinter der Ergebniszeile, gedämpft (Feld und Versatz, Füllmuster).</summary>
    Detail: string;
    Lines: TArray<TAtlasDebugBannerLine>;
    /// <summary>Name für „Wo wird X zugewiesen?“; '' = kein Knopf.</summary>
    WhereName: string;
    /// <summary>Ausdruck für „Ausdruck auswerten“; '' = kein Knopf.</summary>
    EvaluateExpression: string;
    /// <summary>Text für „Erklärung kopieren“; '' = kein Knopf.</summary>
    CopyText: string;
  end;

  /// <summary>Bekannte Fehler zum Halt (#2460); ohne Treffer keine Zeilen.</summary>
  TAtlasDebugBannerKnown = record
    /// <summary>Beste zuerst, höchstens vier; die Knöpfe gelten dem ersten.</summary>
    Errors: TArray<TAtlasKnownError>;
    CanComment: Boolean;
    /// <summary>Knopf „Neues Issue …“ in der letzten Zeile.</summary>
    CanCreate: Boolean;
    /// <summary>Aus der Antwort des Trackers; Off und Busy ergeben eine leere Leiste.</summary>
    class function FromResult(const AResult: TAtlasKnownErrorsResult): TAtlasDebugBannerKnown; static;
    function HasErrors: Boolean;
    /// <summary>Ist der beste Treffer erledigt („wieder aufgetreten?“)?</summary>
    function FirstResolved: Boolean;
  end;

  TAtlasDebugBannerInfo = record
    ExceptionClass: string;
    Message: string;
    ThreadText: string;
    /// <summary>Wie oft diese Klasse an dieser Stelle in der Sitzung kam (mit diesem Mal).</summary>
    Count: Integer;
    /// <summary>Index des gezeigten Rahmens im Stapel; -1 ohne.</summary>
    FrameIndex: Integer;
    /// <summary>Rahmen über dem gezeigten (RTL, VCL, ohne Quelltext).</summary>
    Hidden: Integer;
    Routine: string;
    FileName: string;
    /// <summary>1-basiert; 0 = unbekannt.</summary>
    Line: Integer;
    /// <summary>Knopf „Nur an dieser Stelle ignorieren“: Einstellung an, Projekt, Datei und Zeile bekannt.
    /// </summary>
    CanIgnoreLocation: Boolean;
    /// <summary>Knopf „Test daraus anlegen …“ (#1873): Ein Modul bietet den Befehl an.</summary>
    CanCreateTest: Boolean;
    /// <summary>Knopf „Meldung …“ (#2549): Einstellung an und eine Meldung da.</summary>
    CanMessageRule: Boolean;
    function HasLocation: Boolean;
    /// <summary>„Unit1.pas:42“; '' ohne Datei.</summary>
    function LocationText: string;
  end;

  TAtlasDebugBannerRules = record
  public const
    /// <summary>CompilerVersion von Delphi 12 und 13; nur dort greift Atlas in den Dialog ein.</summary>
    cDelphi12 = 36;
    cDelphi13 = 37;
  public
    class function KnownIdeVersion(ACompilerVersion: Double): Boolean; static;
    /// <summary>AEnabled: debug.exceptionBanner. AIdeDialog: Benutzer will in dieser Sitzung den IDE-Dialog.
    /// </summary>
    class function Mode(AEnabled, AKnownVersion, AIdeDialog: Boolean;
      const ADialog: TAtlasDebugDialogScan): TAtlasDebugBannerMode; static;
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
  Atlas.IDE.Debugger.Debug.OwnCode,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.CallStack;

{ TAtlasDebugBannerLine }

class function TAtlasDebugBannerLine.Create(AMark: TAtlasDebugBannerMark; const AText: string): TAtlasDebugBannerLine;
begin
  Result.Mark := AMark;
  Result.Text := AText;
end;

class function TAtlasDebugBannerLine.MarkText(AMark: TAtlasDebugBannerMark): string;
begin
  case AMark of
    TAtlasDebugBannerMark.Ok:
      Result := #$2713;
    TAtlasDebugBannerMark.Bad:
      Result := #$2717;
  else
    Result := #$2013;
  end;
end;

{ TAtlasDebugBannerKnown }

class function TAtlasDebugBannerKnown.FromResult(const AResult: TAtlasKnownErrorsResult): TAtlasDebugBannerKnown;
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

function TAtlasDebugBannerKnown.HasErrors: Boolean;
begin
  Result := Length(Errors) > 0;
end;

function TAtlasDebugBannerKnown.FirstResolved: Boolean;
begin
  Result := HasErrors and Errors[0].Resolved;
end;

{ TAtlasDebugBannerInfo }

function TAtlasDebugBannerInfo.HasLocation: Boolean;
begin
  Result := (FileName <> '') and (Line > 0);
end;

function TAtlasDebugBannerInfo.LocationText: string;
begin
  Result := '';
  if FileName = '' then
  begin
    Exit;
  end;
  Result := ExtractFileName(FileName);
  if Line > 0 then
  begin
    Result := Result + ':' + IntToStr(Line);
  end;
end;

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

end.
