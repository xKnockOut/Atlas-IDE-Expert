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
  Atlas.IDE.Debugger.Debug.Hosting.LogpointValuesFrame,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.EventLog,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointValuesWindow,
  Atlas.IDE.Debugger.Debug.Hosting.Logpoints;

type
  TAtlasIdeLogpointValues = class
  private
    FDebug: TAtlasDebugContext;
    FEventLog: TAtlasIdeDebugEventLog;
    FLogpointValuesWindow: TAtlasIdeLogpointValuesWindow;
    FLogpoints: TAtlasIdeLogpoints;
  public const
    /// <summary>Kürzester Abstand zwischen zwei Neuzeichnungen des Fensters.</summary>
    cRefreshMs = 500;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeLogpointValues;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeLogpointValues);
      procedure DebugStarted; override;
    end;
    /// <summary>Besitzer des Zeitgebers (OnTimer braucht eine Methode eines Objekts).</summary>
    TTicker = class
    private
      FOwner: TAtlasIdeLogpointValues;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeLogpointValues);
      /// <summary>Zeitgeber: aktualisiert das Fenster einmal.</summary>
      procedure Tick(Sender: TObject);
    end;
  private
    FListener: IAtlasDebugListener;
    FTicker: TTicker;
    FTimer: TTimer;
    FSet: IAtlasValueSeriesSet;
    FMessage: TProc<string>;
    /// <summary>Aktualisiert das Fenster, wenn es zu sehen ist.</summary>
    procedure RefreshWindow;
    /// <summary>Verdrahtet die Ereignisse des Frames AFrame.</summary>
    procedure WireFrame(AFrame: TAtlasDebugLogpointValuesFrame);
    /// <summary>Kopiert die Reihe am Ort APlace, auf Wunsch nur Thread AThread, als CSV.</summary>
    procedure CopyCsv(const APlace, AThread: string);
    /// <summary>Zeigt den Treffer APoint im Ereignisprotokoll.</summary>
    procedure JumpTo(const APoint: TAtlasValuePoint);
    /// <summary>Neue Sitzung: Reihen leeren.</summary>
    procedure SessionStarted;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AEventLog: TAtlasIdeDebugEventLog;
      ALogpointValuesWindow: TAtlasIdeLogpointValuesWindow; ALogpoints: TAtlasIdeLogpoints);
    /// <summary>AMessage: Zeile für die Meldungsansicht.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Meldet ab und gibt den Zeitgeber frei.</summary>
    procedure Release;
    /// <summary>Ist der Verlauf gestartet?</summary>
    function Started: Boolean;
    /// <summary>Wendet die Einstellungen an; ausgeschaltet wird das Fenster verborgen.</summary>
    procedure ApplySettings;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ThemeChanged;
    /// <summary>Eine Zeile des Ereignisprotokolls aufnehmen, wenn ihr Logpunkt aufzeichnet.</summary>
    procedure Collect(const AEntry: TAtlasEventEntry);
    /// <summary>Fenster „Atlas: Logpunkt-Verlauf“ zeigen.</summary>
    procedure ShowWindow;
    /// <summary>Reihen der Sitzung (für Tests und das Fenster); nil vor Start.</summary>
    function Series: IAtlasValueSeriesSet;
  end;

implementation

uses
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

{ TAtlasIdeLogpointValues.TListener }

constructor TAtlasIdeLogpointValues.TListener.Create(AOwner: TAtlasIdeLogpointValues);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeLogpointValues.TListener.DebugStarted;
begin
  FOwner.SessionStarted;
end;

{ TAtlasIdeLogpointValues.TTicker }

constructor TAtlasIdeLogpointValues.TTicker.Create(AOwner: TAtlasIdeLogpointValues);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeLogpointValues.TTicker.Tick(Sender: TObject);
begin
  FOwner.FTimer.Enabled := False;
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.RefreshWindow);
end;

{ TAtlasIdeLogpointValues }

constructor TAtlasIdeLogpointValues.Create(ADebug: TAtlasDebugContext; AEventLog: TAtlasIdeDebugEventLog;
  ALogpointValuesWindow: TAtlasIdeLogpointValuesWindow; ALogpoints: TAtlasIdeLogpoints);
begin
  inherited Create;
  FDebug := ADebug;
  FEventLog := AEventLog;
  FLogpointValuesWindow := ALogpointValuesWindow;
  FLogpoints := ALogpoints;
end;

procedure TAtlasIdeLogpointValues.Collect(const AEntry: TAtlasEventEntry);
var
  mMessage, mPlace: string;
  mInput: TAtlasLogpointInput;
  mPoint: TAtlasValuePoint;
  mName: string;
begin
  if (FSet = nil) or not FDebug.ValueLogic.ValueSeries.Split(AEntry.Text,
    TAtlasDebuggerSettings.Current.DebugLogpointPrefix, mMessage, mPlace) then
  begin
    Exit;
  end;
  if not FLogpoints.RecordedInput(mPlace, mInput) then
  begin
    Exit;
  end;
  if not FDebug.ValueLogic.ValueSeries.PointOf(mInput.Text, mMessage, AEntry.ElapsedMs,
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

procedure TAtlasIdeLogpointValues.RefreshWindow;
var
  mFrame: TAtlasDebugLogpointValuesFrame;
begin
  mFrame := FLogpointValuesWindow.ExistingFrame;
  if (mFrame <> nil) and FLogpointValuesWindow.Visible then
  begin
    mFrame.Refresh;
  end;
end;

procedure TAtlasIdeLogpointValues.WireFrame(AFrame: TAtlasDebugLogpointValuesFrame);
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

procedure TAtlasIdeLogpointValues.CopyCsv(const APlace, AThread: string);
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

procedure TAtlasIdeLogpointValues.JumpTo(const APoint: TAtlasValuePoint);
begin
  FEventLog.ShowEntry(APoint.AtMs, APoint.Line);
end;

procedure TAtlasIdeLogpointValues.SessionStarted;
begin
  if FSet <> nil then
  begin
    FSet.Clear;
  end;
  RefreshWindow;
end;

procedure TAtlasIdeLogpointValues.Start(const AMessage: TProc<string>);
begin
  FMessage := AMessage;
  if FSet = nil then
  begin
    FSet := FDebug.ValueLogic.ValueSeries.NewSeriesSet();
  end;
  if FTimer = nil then
  begin
    FTicker := TTicker.Create(Self);
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.Interval := cRefreshMs;
    FTimer.OnTimer := FTicker.Tick;
  end;
  FLogpointValuesWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugLogpointValuesFrame)
    begin
      WireFrame(AFrame);
    end;
  FLogpointValuesWindow.Prepare;
  FEventLog.OnLogpoint :=
    procedure(AEntry: TAtlasEventEntry)
    begin
      // Läuft im Zeitgeber des Ereignisprotokolls, der schon über TAtlasGuard gesichert ist.
      Collect(AEntry);
    end;
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
end;

procedure TAtlasIdeLogpointValues.Release;
var
  mFrame: TAtlasDebugLogpointValuesFrame;
begin
  FEventLog.OnLogpoint := nil;
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  // Zuerst der Zeitgeber: Nach dem Abmelden darf nichts mehr neu zeichnen.
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  // Der Frame kann das Abmelden überleben (angedocktes Fenster): Ereignisse und Reihen lösen.
  mFrame := FLogpointValuesWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.OnCopyCsv := nil;
    mFrame.OnPoint := nil;
    mFrame.SetSeries(nil);
  end;
  FLogpointValuesWindow.OnFrame := nil;
  FLogpointValuesWindow.Release;
  FSet := nil;
  FMessage := nil;
end;

function TAtlasIdeLogpointValues.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeLogpointValues.ApplySettings;
var
  mIndex: Integer;
begin
  if not TAtlasDebuggerSettings.Current.DebugLogpointsRecordValues then
  begin
    FLogpointValuesWindow.Hide;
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

procedure TAtlasIdeLogpointValues.ThemeChanged;
begin
  FLogpointValuesWindow.ApplyTheme;
end;

procedure TAtlasIdeLogpointValues.ShowWindow;
begin
  if not Started then
  begin
    Exit;
  end;
  WireFrame(FLogpointValuesWindow.Show);
end;

function TAtlasIdeLogpointValues.Series: IAtlasValueSeriesSet;
begin
  Result := FSet;
end;

end.
