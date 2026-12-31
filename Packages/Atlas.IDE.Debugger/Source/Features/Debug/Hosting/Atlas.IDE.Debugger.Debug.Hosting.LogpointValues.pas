/// <summary>Werteverlauf aus Logpunkten in der IDE: Treffer aufzeichnen und im Fenster „Logpunkt-Verlauf“
/// zeigen.</summary>
/// <remarks>
/// Werteverlauf aus Logpunkten (#2552) in der IDE:
///   - Das Ereignisprotokoll (TAtlasIdeDebugEventLog.OnLogpoint) meldet jede
///     zusammengeführte Logpunkt-Zeile. Atlas trennt Präfix und Ort ab, sucht
///     zum Ort den Logpunkt mit „Zahl aufzeichnen“
///     (TAtlasIdeLogpoints.RecordedInput) und nimmt den Wert des einzigen
///     Platzhalters als Treffer auf (Text-Werte als Lücke).
///   - Eine Reihe je Logpunkt, höchstens debug.logpoints.recordLimit Treffer
///     (die ältesten fallen heraus); der Start einer Sitzung leert alle Reihen,
///     nach dem Ende bleiben sie bis zur nächsten Sitzung stehen.
///   - Fenster „Atlas: Logpunkt-Verlauf“ (Befehl Atlas.DebugLogpointValues):
///     neu gezeichnet höchstens alle cRefreshMs, damit schnelle Logpunkte die
///     IDE nicht ausbremsen. Klick auf einen Treffer springt zur Zeile im
///     Ereignisprotokoll; „CSV kopieren“ legt die Reihe in die Zwischenablage.
/// Ohne debug.logpoints.recordValues meldet sich Atlas nicht an. Gesichert über
/// TAtlasFeature.Debugger. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LogpointValues;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.IDE.Debugger.Debug.Contract.ValueSeries,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointValuesFrame,
  Atlas.IDE.Debugger.Debug.Contract.EventLog;

type
  TAtlasIdeLogpointValues = class
  public const
    /// <summary>Kürzester Abstand zwischen zwei Neuzeichnungen des Fensters.</summary>
    cRefreshMs = 500;
  private type
    TListener = class(TAtlasDebugListener)
    public
      procedure DebugStarted; override;
    end;
    /// <summary>Besitzer des Zeitgebers (OnTimer braucht eine Methode eines Objekts).</summary>
    TTicker = class
    public
      /// <summary>Zeitgeber: aktualisiert das Fenster einmal.</summary>
      procedure Tick(Sender: TObject);
    end;
  private class var
    FListener: IAtlasDebugListener;
    FTicker: TTicker;
    FTimer: TTimer;
    FSet: IAtlasValueSeriesSet;
    FMessage: TProc<string>;
    /// <summary>Aktualisiert das Fenster, wenn es zu sehen ist.</summary>
    class procedure RefreshWindow; static;
    /// <summary>Verdrahtet die Ereignisse des Frames AFrame.</summary>
    class procedure WireFrame(AFrame: TAtlasDebugLogpointValuesFrame); static;
    /// <summary>Kopiert die Reihe am Ort APlace, auf Wunsch nur Thread AThread, als CSV.</summary>
    class procedure CopyCsv(const APlace, AThread: string); static;
    /// <summary>Zeigt den Treffer APoint im Ereignisprotokoll.</summary>
    class procedure JumpTo(const APoint: TAtlasValuePoint); static;
    /// <summary>Neue Sitzung: Reihen leeren.</summary>
    class procedure SessionStarted; static;
  public
    /// <summary>AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Start(const AMessage: TProc<string>); static;
    /// <summary>Meldet ab und gibt den Zeitgeber frei.</summary>
    class procedure Release; static;
    /// <summary>Ist der Verlauf gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Wendet die Einstellungen an; ausgeschaltet wird das Fenster verborgen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Eine Zeile des Ereignisprotokolls aufnehmen, wenn ihr Logpunkt aufzeichnet.</summary>
    class procedure Collect(const AEntry: TAtlasEventEntry); static;
    /// <summary>Fenster „Atlas: Logpunkt-Verlauf“ zeigen.</summary>
    class procedure ShowWindow; static;
    /// <summary>Reihen der Sitzung (für Tests und das Fenster); nil vor Start.</summary>
    class function Series: IAtlasValueSeriesSet; static;
  end;

implementation

uses
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Debugger.Debug.Hosting.EventLog,
  Atlas.IDE.Debugger.Debug.Hosting.Logpoints,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointValuesWindow,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointDialog,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic;

{ TAtlasIdeLogpointValues.TListener }

procedure TAtlasIdeLogpointValues.TListener.DebugStarted;
begin
  TAtlasIdeLogpointValues.SessionStarted;
end;

{ TAtlasIdeLogpointValues.TTicker }

procedure TAtlasIdeLogpointValues.TTicker.Tick(Sender: TObject);
begin
  TAtlasIdeLogpointValues.FTimer.Enabled := False;
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeLogpointValues.RefreshWindow);
end;

{ TAtlasIdeLogpointValues }

class procedure TAtlasIdeLogpointValues.Collect(const AEntry: TAtlasEventEntry);
var
  mMessage, mPlace: string;
  mInput: TAtlasLogpointInput;
  mPoint: TAtlasValuePoint;
  mName: string;
begin
  if (FSet = nil) or not TAtlasDebugValueSeriesSlot.Get.Split(AEntry.Text,
    TAtlasDebuggerSettings.Current.DebugLogpointPrefix, mMessage, mPlace) then
  begin
    Exit;
  end;
  if not TAtlasIdeLogpoints.RecordedInput(mPlace, mInput) then
  begin
    Exit;
  end;
  if not TAtlasDebugValueSeriesSlot.Get.PointOf(mInput.Text, mMessage, AEntry.ElapsedMs,
    AEntry.Thread, AEntry.Text, mPoint) then
  begin
    Exit;
  end;
  mName := mInput.SeriesName;
  if mName = '' then
  begin
    mName := mInput.Text;
  end;
  FSet.Ensure(mPlace, mName, TAtlasDebuggerSettings.Current.DebugLogpointsRecordLimit).Add(mPoint);
  // Neu zeichnen gebündelt: Der Zeitgeber läuft nur, solange etwas aussteht.
  if (FTimer <> nil) and not FTimer.Enabled then
  begin
    FTimer.Enabled := True;
  end;
end;

class procedure TAtlasIdeLogpointValues.RefreshWindow;
var
  mFrame: TAtlasDebugLogpointValuesFrame;
begin
  mFrame := TAtlasIdeLogpointValuesWindow.ExistingFrame;
  if (mFrame <> nil) and TAtlasIdeLogpointValuesWindow.Visible then
  begin
    mFrame.Refresh;
  end;
end;

class procedure TAtlasIdeLogpointValues.WireFrame(AFrame: TAtlasDebugLogpointValuesFrame);
begin
  if AFrame = nil then
  begin
    Exit;
  end;
  AFrame.OnCopyCsv :=
    procedure(const APlace, AThread: string)
    begin
      CopyCsv(APlace, AThread);
    end;
  AFrame.OnPoint :=
    procedure(const APoint: TAtlasValuePoint)
    begin
      JumpTo(APoint);
    end;
  AFrame.SetSeries(FSet);
end;

class procedure TAtlasIdeLogpointValues.CopyCsv(const APlace, AThread: string);
var
  mSeries: IAtlasValueSeries;
begin
  if FSet = nil then
  begin
    Exit;
  end;
  mSeries := FSet.Find(APlace);
  if (mSeries = nil) or (mSeries.Count = 0) then
  begin
    Exit;
  end;
  Clipboard.AsText := mSeries.ToCsv(AThread);
  if Assigned(FMessage) then
  begin
    FMessage(TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.ValuesCopied));
  end;
end;

class procedure TAtlasIdeLogpointValues.JumpTo(const APoint: TAtlasValuePoint);
begin
  TAtlasIdeDebugEventLog.ShowEntry(APoint.AtMs, APoint.Line);
end;

class procedure TAtlasIdeLogpointValues.SessionStarted;
begin
  if FSet <> nil then
  begin
    FSet.Clear;
  end;
  RefreshWindow;
end;

class procedure TAtlasIdeLogpointValues.Start(const AMessage: TProc<string>);
begin
  FMessage := AMessage;
  if FSet = nil then
  begin
    FSet := TAtlasDebugValueSeriesSlot.Get.NewSeriesSet();
  end;
  if FTimer = nil then
  begin
    FTicker := TTicker.Create;
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.Interval := cRefreshMs;
    FTimer.OnTimer := FTicker.Tick;
  end;
  TAtlasIdeLogpointValuesWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugLogpointValuesFrame)
    begin
      WireFrame(AFrame);
    end;
  TAtlasIdeLogpointValuesWindow.Prepare;
  TAtlasIdeDebugEventLog.OnLogpoint :=
    procedure(AEntry: TAtlasEventEntry)
    begin
      // Läuft im Zeitgeber des Ereignisprotokolls, der schon über TAtlasGuard gesichert ist.
      Collect(AEntry);
    end;
  if FListener = nil then
  begin
    FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FListener);
  end;
end;

class procedure TAtlasIdeLogpointValues.Release;
var
  mFrame: TAtlasDebugLogpointValuesFrame;
begin
  TAtlasIdeDebugEventLog.OnLogpoint := nil;
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
  end;
  FListener := nil;
  // Zuerst der Zeitgeber: Nach dem Abmelden darf nichts mehr neu zeichnen.
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  // Der Frame kann das Abmelden überleben (angedocktes Fenster): Ereignisse und Reihen lösen.
  mFrame := TAtlasIdeLogpointValuesWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.OnCopyCsv := nil;
    mFrame.OnPoint := nil;
    mFrame.SetSeries(nil);
  end;
  TAtlasIdeLogpointValuesWindow.OnFrame := nil;
  TAtlasIdeLogpointValuesWindow.Release;
  FSet := nil;
  FMessage := nil;
end;

class function TAtlasIdeLogpointValues.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class procedure TAtlasIdeLogpointValues.ApplySettings;
var
  mIndex: Integer;
begin
  if not TAtlasDebuggerSettings.Current.DebugLogpointsRecordValues then
  begin
    TAtlasIdeLogpointValuesWindow.Hide;
  end;
  if FSet = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to FSet.Count - 1 do
  begin
    FSet[mIndex].SetLimit(TAtlasDebuggerSettings.Current.DebugLogpointsRecordLimit);
  end;
  RefreshWindow;
end;

class procedure TAtlasIdeLogpointValues.ThemeChanged;
begin
  TAtlasIdeLogpointValuesWindow.ApplyTheme;
end;

class procedure TAtlasIdeLogpointValues.ShowWindow;
begin
  if not Started then
  begin
    Exit;
  end;
  WireFrame(TAtlasIdeLogpointValuesWindow.Show);
end;

class function TAtlasIdeLogpointValues.Series: IAtlasValueSeriesSet;
begin
  Result := FSet;
end;

end.
