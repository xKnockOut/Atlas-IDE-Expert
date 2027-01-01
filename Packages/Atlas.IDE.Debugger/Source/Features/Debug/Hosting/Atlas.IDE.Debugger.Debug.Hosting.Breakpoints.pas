/// <summary>Vorübergehende Haltepunkte und Zustand des Debuggers für Sprünge und „Beim nächsten Ereignis
/// anhalten“.</summary>
/// <remarks>
/// Vorübergehende Haltepunkte und Zustand des Debuggers für „Gezielt
/// hineinspringen“ (#836) und „Beim nächsten Ereignis anhalten“ (#856):
/// - Add legt einen Quelltext-Haltepunkt an, außer an einer Stelle, an der der
///   Benutzer schon einen hat (der bleibt, wie er ist, und hält ohnehin).
/// - Mit Gruppe stehen sie in der Haltepunktliste zusammen (Atlas.Ereignis).
/// - RemoveAll nimmt nur die eigenen wieder heraus.
/// - Position liest den Ausführungspunkt eines Threads (Zeile ab 0).
/// - Find und MoveTo für Haltepunkte des Benutzers (#577: auf die nächste
///   Codezeile verschieben): MoveTo legt den Haltepunkt an der neuen Zeile mit
///   allen Eigenschaften neu an und entfernt den alten; steht dort schon einer,
///   bleibt der und der alte fällt weg.
/// - Was an der Zeile eines Haltepunkts hängt (Regeln, Etiketten), erfährt über
///   SetMoveHandler von jedem Umzug (#4570): MoveTo meldet ihn selbst, NotifyMoved
///   den, den die IDE beim Bearbeiten ausgeführt hat.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Breakpoints;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointSets;

type
  /// <summary>Haltepunkt in AFileName von AFromLine nach AToLine gezogen (Zeilen ab 0).</summary>
  TAtlasBreakpointMoved = reference to procedure(const AFileName: string; AFromLine, AToLine: Integer);

  TAtlasIdeBreakpoints = class
  private type
    /// <summary>Angemeldeter Empfänger der Umzüge.</summary>
    TMoveHandler = record
      Name: string;
      OnMoved: TAtlasBreakpointMoved;
    end;
  private
    FMoveHandlers: TArray<TMoveHandler>;
    /// <summary>Ruft einen Empfänger geschützt auf.</summary>
    class procedure CallMoved(const AHandler: TAtlasBreakpointMoved; const AFileName: string; AFromLine,
      AToLine: Integer); static;
  public
    /// <summary>Ordner der Dateien zu Haltepunkten (Etiketten, Regeln, Anker), je Benutzer.</summary>
    class function UserFolder: string; static;
    /// <summary>Laufender oder angehaltener Prozess; nil ohne.</summary>
    class function CurrentProcess: IOTAProcess; static;
    /// <summary>Angehaltener Prozess (auch nach Fehler oder Exception); nil sonst.</summary>
    class function StoppedProcess: IOTAProcess; static;
    /// <summary>Steht der Prozess AProcess angehalten (Halt, Fehler oder Exception)?</summary>
    class function IsStopped(const AProcess: IOTAProcess): Boolean; static;
    /// <summary>Datei AFileName und Zeile ALine, an der AThread steht; False ohne Thread oder Position.</summary>
    class function Position(const AThread: IOTAThread; out AFileName: string; out ALine: Integer): Boolean; static;
    /// <summary>Hat der Benutzer an AFileName/ALine (ab 0) schon einen Haltepunkt?</summary>
    class function Exists(const AFileName: string; ALine: Integer): Boolean; static;
    /// <summary>Neuer Haltepunkt an AFileName/ALine (ab 0); nil, wenn dort schon einer steht oder es nicht geht.
    /// </summary>
    class function Add(const AFileName: string; ALine: Integer): IOTABreakpoint; overload; static;
    /// <summary>Wie Add, dazu in der Haltepunktgruppe AGroup (in der Haltepunktliste der IDE sichtbar).</summary>
    class function Add(const AFileName: string; ALine: Integer; const AGroup: string): IOTABreakpoint; overload;
      static;
    /// <summary>Quelltext-Haltepunkt an AFileName/ALine (ab 0); nil ohne.</summary>
    class function Find(const AFileName: string; ALine: Integer): IOTABreakpoint; static;
    /// <summary>Steht an AFileName/ALine (ab 0) ein aktiver Haltepunkt, der nicht zur Gruppe AGroup gehört (vom
    /// Benutzer oder einer anderen Funktion)?</summary>
    class function ForeignAt(const AFileName: string; ALine: Integer; const AGroup: string): Boolean; static;
    /// <summary>ABreakpoint auf ALine (ab 0) derselben Datei: neu anlegen mit Bedingung, Durchlaufzähler,
    /// Gruppe, Aktionen und Aktiv-Zustand, alten entfernen. Ergebnis: der Haltepunkt an der neuen Zeile (auch ein
    /// schon vorhandener); nil, wenn es nicht ging (der alte bleibt dann). Meldet den Umzug (NotifyMoved).</summary>
    function MoveTo(const ABreakpoint: IOTABreakpoint; ALine: Integer): IOTABreakpoint;
    /// <summary>Empfänger AName für Umzüge anmelden bzw. ersetzen; AHandler nil meldet ihn ab.</summary>
    procedure SetMoveHandler(const AName: string; const AHandler: TAtlasBreakpointMoved);
    /// <summary>Meldet den Umzug eines Haltepunkts in AFileName von AFromLine nach AToLine (ab 0) an alle Empfänger.
    /// </summary>
    procedure NotifyMoved(const AFileName: string; AFromLine, AToLine: Integer);
    /// <summary>Alle Eigenschaften von ABreakpoint außer Datei und Zeile.</summary>
    class function PropsOf(const ABreakpoint: IOTABreakpoint): TAtlasBreakpointProps; static;
    /// <summary>Setzt die Eigenschaften AProps an ABreakpoint, den Aktiv-Zustand zuletzt.</summary>
    class procedure ApplyProps(const ABreakpoint: IOTABreakpoint; const AProps: TAtlasBreakpointProps); static;
    /// <summary>Eigenschaften außer Datei und Zeile von ASource nach ATarget.</summary>
    class procedure CopyProperties(const ASource, ATarget: IOTABreakpoint); static;
    /// <summary>Entfernt die Haltepunkte in ABreakpoints und leert die Liste.</summary>
    class procedure RemoveAll(var ABreakpoints: TArray<IOTABreakpoint>); static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.Text.PathKeys,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIdeBreakpoints }

class function TAtlasIdeBreakpoints.UserFolder: string;
begin
  Result := TPath.Combine(TAppData.Local, 'Atlas');
end;

class function TAtlasIdeBreakpoints.CurrentProcess: IOTAProcess;
var
  mServices: IOTADebuggerServices;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if (mServices <> nil) and (mServices.ProcessCount > 0) then
  begin
    Result := mServices.CurrentProcess;
  end;
end;

class function TAtlasIdeBreakpoints.StoppedProcess: IOTAProcess;
begin
  Result := CurrentProcess;
  if not IsStopped(Result) then
  begin
    Result := nil;
  end;
end;

class function TAtlasIdeBreakpoints.IsStopped(const AProcess: IOTAProcess): Boolean;
begin
  Result := (AProcess <> nil) and (AProcess.ProcessState in [psStopped, psFault, psException]);
end;

class function TAtlasIdeBreakpoints.Position(const AThread: IOTAThread; out AFileName: string;
  out ALine: Integer): Boolean;
begin
  AFileName := '';
  ALine := -1;
  if AThread = nil then
  begin
    Exit(False);
  end;
  AFileName := AThread.CurrentFile;
  ALine := Integer(AThread.CurrentLine) - 1;
  Result := (AFileName <> '') and (ALine >= 0);
end;

class function TAtlasIdeBreakpoints.Exists(const AFileName: string; ALine: Integer): Boolean;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
  mExisting: IOTASourceBreakpoint;
begin
  Result := False;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mExisting := mServices.SourceBkpts[mIndex];
    if (mExisting <> nil) and TPathKeys.Same(mExisting.FileName, AFileName) and (mExisting.LineNumber = ALine + 1) then
    begin
      Exit(True);
    end;
  end;
end;

class function TAtlasIdeBreakpoints.Add(const AFileName: string; ALine: Integer): IOTABreakpoint;
var
  mServices: IOTADebuggerServices;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if (mServices = nil) or (AFileName = '') or (ALine < 0) or Exists(AFileName, ALine) then
  begin
    Exit;
  end;
  try
    Result := mServices.NewSourceBreakpoint(AFileName, ALine + 1, nil);
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Debugger: Haltepunkt nicht gesetzt: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      Result := nil;
    end;
  end;
end;

class function TAtlasIdeBreakpoints.Add(const AFileName: string; ALine: Integer;
  const AGroup: string): IOTABreakpoint;
begin
  Result := Add(AFileName, ALine);
  if Result = nil then
  begin
    Exit;
  end;
  try
    Result.GroupName := AGroup;
  except
    // Ohne Gruppe hält der Haltepunkt genauso.
    on E: Exception do
    begin
      TAtlasGuard.Log('Debugger: Haltepunktgruppe nicht gesetzt: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
    end;
  end;
end;

class function TAtlasIdeBreakpoints.Find(const AFileName: string; ALine: Integer): IOTABreakpoint;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
  mExisting: IOTASourceBreakpoint;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mExisting := mServices.SourceBkpts[mIndex];
    if (mExisting <> nil) and TPathKeys.Same(mExisting.FileName, AFileName) and (mExisting.LineNumber = ALine + 1) then
    begin
      Exit(mExisting);
    end;
  end;
end;

class function TAtlasIdeBreakpoints.ForeignAt(const AFileName: string; ALine: Integer;
  const AGroup: string): Boolean;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
  mExisting: IOTASourceBreakpoint;
begin
  Result := False;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mExisting := mServices.SourceBkpts[mIndex];
    if (mExisting <> nil) and mExisting.Enabled and (mExisting.LineNumber = ALine + 1) and
      TPathKeys.Same(mExisting.FileName, AFileName) and not SameText(mExisting.GroupName, AGroup) then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasIdeBreakpoints.MoveTo(const ABreakpoint: IOTABreakpoint; ALine: Integer): IOTABreakpoint;
var
  mServices: IOTADebuggerServices;
  mFileName: string;
  mFromLine: Integer;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if (mServices = nil) or (ABreakpoint = nil) or (ALine < 0) then
  begin
    Exit;
  end;
  mFileName := ABreakpoint.FileName;
  mFromLine := ABreakpoint.LineNumber - 1;
  if ABreakpoint.LineNumber = ALine + 1 then
  begin
    Exit(ABreakpoint);
  end;
  Result := Find(mFileName, ALine);
  if Result = nil then
  begin
    try
      Result := mServices.NewSourceBreakpoint(mFileName, ALine + 1, nil);
      if Result <> nil then
      begin
        CopyProperties(ABreakpoint, Result);
      end;
    except
      on E: Exception do
      begin
        TAtlasGuard.Log('Debugger: Haltepunkt nicht verschoben: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
        Result := nil;
      end;
    end;
  end;
  if Result <> nil then
  begin
    try
      mServices.RemoveBreakpoint(ABreakpoint);
    except
      // Schon vom Benutzer gelöscht: nichts mehr zu tun.
      on E: Exception do
      begin
        TAtlasGuard.Log('Debugger: Haltepunkt nicht entfernt: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      end;
    end;
    NotifyMoved(mFileName, mFromLine, ALine);
  end;
end;

procedure TAtlasIdeBreakpoints.SetMoveHandler(const AName: string; const AHandler: TAtlasBreakpointMoved);
var
  mKept: TArray<TMoveHandler>;
  mHandler, mNew: TMoveHandler;
begin
  mKept := nil;
  for mHandler in FMoveHandlers do
  begin
    if mHandler.Name <> AName then
    begin
      mKept := mKept + [mHandler];
    end;
  end;
  if Assigned(AHandler) then
  begin
    mNew.Name := AName;
    mNew.OnMoved := AHandler;
    mKept := mKept + [mNew];
  end;
  FMoveHandlers := mKept;
end;

class procedure TAtlasIdeBreakpoints.CallMoved(const AHandler: TAtlasBreakpointMoved; const AFileName: string;
  AFromLine, AToLine: Integer);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger,
    procedure
    begin
      AHandler(AFileName, AFromLine, AToLine);
    end);
end;

procedure TAtlasIdeBreakpoints.NotifyMoved(const AFileName: string; AFromLine, AToLine: Integer);
var
  mHandler: TMoveHandler;
begin
  for mHandler in FMoveHandlers do
  begin
    CallMoved(mHandler.OnMoved, AFileName, AFromLine, AToLine);
  end;
end;

class function TAtlasIdeBreakpoints.PropsOf(const ABreakpoint: IOTABreakpoint): TAtlasBreakpointProps;
begin
  Result := TAtlasBreakpointProps.Default;
  Result.Enabled := ABreakpoint.Enabled;
  Result.Condition := ABreakpoint.Expression;
  Result.PassCount := ABreakpoint.PassCount;
  Result.Group := ABreakpoint.GroupName;
  Result.DoBreak := ABreakpoint.DoBreak;
  Result.LogMessage := ABreakpoint.LogMessage;
  Result.EvalExpression := ABreakpoint.EvalExpression;
  Result.LogResult := ABreakpoint.LogResult;
  Result.EnableGroup := ABreakpoint.EnableGroup;
  Result.DisableGroup := ABreakpoint.DisableGroup;
  Result.HandleExceptions := ABreakpoint.DoHandleExceptions;
  Result.IgnoreExceptions := ABreakpoint.DoIgnoreExceptions;
  Result.StackFrames := ABreakpoint.StackFramesToLog;
  Result.ThreadCondition := ABreakpoint.ThreadCondition;
end;

class procedure TAtlasIdeBreakpoints.ApplyProps(const ABreakpoint: IOTABreakpoint; const AProps: TAtlasBreakpointProps);
begin
  ABreakpoint.Expression := AProps.Condition;
  ABreakpoint.PassCount := AProps.PassCount;
  ABreakpoint.GroupName := AProps.Group;
  ABreakpoint.DoBreak := AProps.DoBreak;
  ABreakpoint.LogMessage := AProps.LogMessage;
  ABreakpoint.EvalExpression := AProps.EvalExpression;
  ABreakpoint.LogResult := AProps.LogResult;
  ABreakpoint.EnableGroup := AProps.EnableGroup;
  ABreakpoint.DisableGroup := AProps.DisableGroup;
  ABreakpoint.DoHandleExceptions := AProps.HandleExceptions;
  ABreakpoint.DoIgnoreExceptions := AProps.IgnoreExceptions;
  ABreakpoint.StackFramesToLog := AProps.StackFrames;
  ABreakpoint.ThreadCondition := AProps.ThreadCondition;
  ABreakpoint.Enabled := AProps.Enabled;
end;

class procedure TAtlasIdeBreakpoints.CopyProperties(const ASource, ATarget: IOTABreakpoint);
begin
  ApplyProps(ATarget, PropsOf(ASource));
end;

/// <summary>ABreakpoint entfernen; schon vom Benutzer gelöscht ist kein Fehler.</summary>
procedure RemoveQuietly(const AServices: IOTADebuggerServices; const ABreakpoint: IOTABreakpoint);
begin
  if ABreakpoint = nil then
  begin
    Exit;
  end;
  try
    AServices.RemoveBreakpoint(ABreakpoint);
  except
    // Schon vom Benutzer gelöscht: nichts mehr zu tun.
    on E: Exception do
    begin
      TAtlasGuard.Log('Debugger: Haltepunkt nicht entfernt: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
    end;
  end;
end;

{ TAtlasIdeBreakpoints }

class procedure TAtlasIdeBreakpoints.RemoveAll(var ABreakpoints: TArray<IOTABreakpoint>);
var
  mServices: IOTADebuggerServices;
  mBreakpoint: IOTABreakpoint;
begin
  mServices := TAtlasIdeDebugger.Services;
  try
    if mServices <> nil then
    begin
      for mBreakpoint in ABreakpoints do
      begin
        RemoveQuietly(mServices, mBreakpoint);
      end;
    end;
  finally
    ABreakpoints := nil;
  end;
end;

end.
