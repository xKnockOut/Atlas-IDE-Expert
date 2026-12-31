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
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Breakpoints;

interface

uses
  System.SysUtils,
  ToolsAPI;

type
  TAtlasIdeBreakpoints = class
  public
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
    /// schon vorhandener); nil, wenn es nicht ging (der alte bleibt dann).</summary>
    class function MoveTo(const ABreakpoint: IOTABreakpoint; ALine: Integer): IOTABreakpoint; static;
    /// <summary>Eigenschaften außer Datei und Zeile von ASource nach ATarget.</summary>
    class procedure CopyProperties(const ASource, ATarget: IOTABreakpoint); static;
    /// <summary>Entfernt die Haltepunkte in ABreakpoints und leert die Liste.</summary>
    class procedure RemoveAll(var ABreakpoints: TArray<IOTABreakpoint>); static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIdeBreakpoints }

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

class function TAtlasIdeBreakpoints.MoveTo(const ABreakpoint: IOTABreakpoint; ALine: Integer): IOTABreakpoint;
var
  mServices: IOTADebuggerServices;
  mFileName: string;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if (mServices = nil) or (ABreakpoint = nil) or (ALine < 0) then
  begin
    Exit;
  end;
  mFileName := ABreakpoint.FileName;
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
  end;
end;

class procedure TAtlasIdeBreakpoints.CopyProperties(const ASource, ATarget: IOTABreakpoint);
begin
  ATarget.Expression := ASource.Expression;
  ATarget.PassCount := ASource.PassCount;
  ATarget.GroupName := ASource.GroupName;
  ATarget.DoBreak := ASource.DoBreak;
  ATarget.LogMessage := ASource.LogMessage;
  ATarget.EvalExpression := ASource.EvalExpression;
  ATarget.LogResult := ASource.LogResult;
  ATarget.EnableGroup := ASource.EnableGroup;
  ATarget.DisableGroup := ASource.DisableGroup;
  ATarget.DoHandleExceptions := ASource.DoHandleExceptions;
  ATarget.DoIgnoreExceptions := ASource.DoIgnoreExceptions;
  ATarget.StackFramesToLog := ASource.StackFramesToLog;
  ATarget.ThreadCondition := ASource.ThreadCondition;
  ATarget.Enabled := ASource.Enabled;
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
