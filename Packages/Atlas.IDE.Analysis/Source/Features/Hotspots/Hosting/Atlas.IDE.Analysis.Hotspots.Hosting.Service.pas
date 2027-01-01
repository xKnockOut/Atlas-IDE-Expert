/// <summary>Fenster „Atlas-Hotspots“ in der IDE: zeigen, beim Server rechnen lassen, Rückfragen bei
/// "pending".</summary>
/// <remarks>
/// Fenster „Atlas-Hotspots“ (#1354) in der IDE:
/// - ShowWindow zeigt das Fenster (Ansicht › Atlas › Hotspots, Befehlspalette
///   Atlas.Hotspots) und rechnet beim ersten Öffnen.
/// - Request fragt den Server mit atlas.hotspots für das aktive Projekt im
///   Hintergrund, immer auf Methodenebene (die Antwort enthält dann Units und
///   Methoden; die Ebene im Fenster schaltet nur die Anzeige um). Der Server
///   liest den Verlauf über vcs.provider und die Werkzeugpfade (#1285) in
///   einem eigenen Thread und behält das Ergebnis bis zum nächsten Commit;
///   solange er rechnet, antwortet er "pending" und der Dienst fragt nach
///   cPollMs wieder (Zeitgeber im Hauptthread). „Neu berechnen“ verlangt eine
///   neue Rechnung ("refresh"). Die Antwort liest IAtlasHotspotsProtocol, gezeigt
///   wird über TAtlasMainThread. Eine ältere Antwort, die nach einer neueren
///   Anfrage kommt, fällt weg.
/// - Ohne Versionsverwaltung zeigt das Fenster den Grund statt einer leeren
///   Liste.
/// - „Bericht speichern …“ geht an atlas.hotspots.saveReport; der Server
///   schreibt HTML, Markdown oder JSON nach der Endung, auf der Ebene des
///   Fensters.
/// - Doppelklick springt zur Methode bzw. Unit; „Auswirkungen anzeigen“ setzt
///   den Cursor auf den Namen der Methode und ruft AOnImpact
///   (#1120).
/// - hotspots.enabled aus schließt das Fenster.
/// Den Server erreicht der Dienst über ARun, damit er die
/// Zusammensetzung des Plugins nicht kennen muss. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Analysis.Hotspots.Hosting.Service;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.IDE.Analysis.Hotspots.Contract,
  Atlas.IDE.Analysis.Hotspots.Hosting.Frame,
  Atlas.IDE.Analysis.Hotspots.Hosting.Window;

type
  /// <summary>Befehl des Servers im Hintergrund (nebenläufig zu anderen Befehlen); ADone bekommt die Antwort
  /// ('' bei Fehler oder Zeitlimit), aus einem beliebigen Thread. False = nicht gestartet (kein Server).</summary>
  TAtlasHotspotsRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Dienst zum Fenster „Atlas-Hotspots“; gehört der Shell.</summary>
  TAtlasIdeHotspots = class
  private type
    /// <summary>Gelesene Antwort von atlas.hotspots.</summary>
    TAnswer = record
      Parsed: Boolean;
      Enabled: Boolean;
      HasVcs: Boolean;
      Message: string;
      Model: TAtlasHotspotModel;
    end;
  private
    FRun: TAtlasHotspotsRun;
    FProtocol: IAtlasHotspotsProtocol;
    FOnImpact: TProc;
    /// <summary>Andockfenster; lebt so lange wie dieses Objekt.</summary>
    FWindow: TAtlasIdeHotspotsWindow;
    /// <summary>Gilt, solange dieses Objekt lebt: Nachgereichtes und Antworten prüfen es.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Eine Anfrage läuft (Antwort steht aus).</summary>
    FPending: Boolean;
    /// <summary>Zeitraum und Mindestzahl, mit denen zuletzt gefragt wurde.</summary>
    FMonths: Integer;
    FMinCommits: Integer;
    /// <summary>Fragt nach, solange der Server rechnet; nur im Hauptthread.</summary>
    FPoll: TTimer;
    /// <summary>Verbindet einen neuen Frame mit diesem Dienst.</summary>
    procedure Wire(AFrame: TAtlasHotspotsFrame);
    /// <summary>Der Server rechnete noch: noch einmal fragen.</summary>
    procedure PollTimer(Sender: TObject);
    /// <summary>atlas.hotspots fragen; ARefresh verlangt eine neue Rechnung.</summary>
    procedure Request(ARefresh: Boolean);
    /// <summary>Empfänger der Antwort auf die Anfrage ARequest; liest sie im Thread der Antwort.</summary>
    function AnswerHandler(ARequest: Integer): TProc<string>;
    /// <summary>Antwort auf die Anfrage ARequest im Hauptthread zeigen.</summary>
    procedure ShowAnswer(ARequest: Integer; const AAnswer: TAnswer);
    /// <summary>True, wenn Zeitraum oder Kopplung anders eingestellt sind als bei der letzten Anfrage.</summary>
    function SettingsChanged: Boolean;
    /// <summary>Setzt den Cursor auf AMethod (bzw. die Unit) und ruft „Auswirkungen anzeigen“.</summary>
    procedure Impact(const AFileName: string; ALine: Integer; const AMethod: string);
    /// <summary>„Neu berechnen“.</summary>
    procedure Refresh;
    /// <summary>Rechnen, wenn das Fenster noch nichts zeigt und keine Anfrage läuft.</summary>
    procedure EnsureData;
    /// <summary>Bericht nach AFileName schreiben lassen.</summary>
    procedure Save(const AFileName: string);
  public
    /// <summary>AProtocol: Argumente und Antworten der Befehle (stellt die Shell bereit). AOnImpact: „Auswirkungen
    /// anzeigen“ für das Symbol am Cursor (#1120). Meldet das Fenster bei der IDE an.</summary>
    constructor Create(const ARun: TAtlasHotspotsRun; const AProtocol: IAtlasHotspotsProtocol;
      const AOnImpact: TProc);
    /// <summary>Gibt das Fenster frei; laufende Antworten fallen weg.</summary>
    destructor Destroy; override;
    /// <summary>Fenster zeigen; nichts, solange hotspots.enabled aus ist.</summary>
    procedure ShowWindow;
    /// <summary>Übernimmt geänderte Einstellungen; ist die Funktion aus, wird das Fenster versteckt.</summary>
    procedure ApplySettings;
    /// <summary>Wendet das IDE-Thema auf Fenster und Diagramm an.</summary>
    procedure ThemeChanged;
    /// <summary>True, wenn die Funktion in den Einstellungen an ist.</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Analysis.Hotspots.Hosting.Texts,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Files.Service;

const
  /// <summary>Die Antwort kommt sofort (der Server rechnet im Hintergrund); länger nur bei einem Server, der
  /// gerade den Index baut.</summary>
  cTimeoutMs = 60000;
  /// <summary>Abstand der Nachfragen, solange der Server rechnet.</summary>
  cPollMs = 2000;
  /// <summary>Das Fenster fragt immer beide Ebenen ab.</summary>
  cRequestLevel = 'method';

function Active: Boolean;
begin
  Result := TAtlasSettings.Current.HotspotsEnabled and not TAtlasGuard.Disabled(TAtlasFeature.Hotspots);
end;

{ TAtlasIdeHotspots }

constructor TAtlasIdeHotspots.Create(const ARun: TAtlasHotspotsRun; const AProtocol: IAtlasHotspotsProtocol;
  const AOnImpact: TProc);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FRun := ARun;
  FProtocol := AProtocol;
  FOnImpact := AOnImpact;
  FMonths := TAtlasSettings.Current.HotspotsMonths;
  FMinCommits := TAtlasSettings.Current.HotspotsCouplingMinCommits;
  FPoll := TTimer.Create(nil);
  FPoll.Enabled := False;
  FPoll.Interval := cPollMs;
  FPoll.OnTimer := PollTimer;
  // Früh anmelden, damit die IDE das Fenster im Desktop speichert und wiederherstellt (#879).
  FWindow := TAtlasIdeHotspotsWindow.Create(
    procedure(AFrame: TAtlasHotspotsFrame)
    begin
      Wire(AFrame);
    end);
  FWindow.Prepare;
  // Das Fenster gab es schon (Paket neu geladen): neu verdrahten.
  if FWindow.ExistingFrame <> nil then
  begin
    Wire(FWindow.ExistingFrame);
  end;
end;

destructor TAtlasIdeHotspots.Destroy;
var
  mFrame: TAtlasHotspotsFrame;
begin
  // Antworten, die noch unterwegs sind, fallen weg.
  FAlive.Kill;
  Inc(FRequest);
  FPoll.Free;
  mFrame := nil;
  if FWindow <> nil then
  begin
    mFrame := FWindow.ExistingFrame;
  end;
  if mFrame <> nil then
  begin
    mFrame.OnRefresh := nil;
    mFrame.OnSave := nil;
    mFrame.OnLevelChanged := nil;
    mFrame.OnOpen := nil;
    mFrame.OnImpact := nil;
  end;
  FreeAndNil(FWindow);
  inherited Destroy;
end;

procedure TAtlasIdeHotspots.Wire(AFrame: TAtlasHotspotsFrame);
var
  mAlive: IAtlasRequestAlive;
begin
  AFrame.OnRefresh :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Hotspots,
        procedure
        begin
          Refresh;
        end);
    end;
  AFrame.OnSave :=
    procedure(AFileName: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.Hotspots,
        procedure
        begin
          Save(AFileName);
        end);
    end;
  AFrame.OnOpen :=
    procedure(AFileName: string; ALine: Integer)
    begin
      TAtlasIdeNavigation.GoToLocation(AFileName, ALine - 1, 0);
    end;
  AFrame.OnImpact :=
    procedure(AFileName: string; ALine: Integer; AMethod: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.Hotspots,
        procedure
        begin
          Impact(AFileName, ALine, AMethod);
        end);
    end;
  mAlive := FAlive;
  // Vom Desktop wiederhergestellt: rechnen, sobald der Aufbau durch ist (dann ist meist auch das Projekt da).
  TAtlasMainThread.Queue(TAtlasFeature.Hotspots,
    procedure
    begin
      if mAlive.Alive and Active and FWindow.Visible then
      begin
        EnsureData;
      end;
    end);
end;

procedure TAtlasIdeHotspots.PollTimer(Sender: TObject);
begin
  FPoll.Enabled := False;
  TAtlasGuard.Run(TAtlasFeature.Hotspots,
    procedure
    begin
      if Active and (FWindow.ExistingFrame <> nil) then
      begin
        Request(False);
      end;
    end);
end;

procedure TAtlasIdeHotspots.Request(ARefresh: Boolean);
var
  mFrame: TAtlasHotspotsFrame;
  mUri: string;
  mRequest: Integer;
begin
  FPoll.Enabled := False;
  mFrame := FWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if not TAtlasIdeFiles.ActiveProjectUri(mUri) then
  begin
    mFrame.SetMessage(TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsNoProject), False);
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  FPending := True;
  FMonths := TAtlasSettings.Current.HotspotsMonths;
  FMinCommits := TAtlasSettings.Current.HotspotsCouplingMinCommits;
  mFrame.SetMessage(TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsLoading), True);
  if not FRun(cAtlasHotspotsCommand, FProtocol.Arguments(mUri, cRequestLevel, ARefresh),
    cTimeoutMs, AnswerHandler(mRequest)) then
  begin
    FPending := False;
    // Nichts gerechnet: beim nächsten Zeigen noch einmal versuchen.
    FMonths := -1;
    mFrame.SetMessage(TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsNoServer), True);
  end;
end;

function TAtlasIdeHotspots.AnswerHandler(ARequest: Integer): TProc<string>;
var
  mProtocol: IAtlasHotspotsProtocol;
  mAlive: IAtlasRequestAlive;
begin
  // Die Antwort kann nach dem Abmelden kommen: Protokoll und Lebenszeichen festhalten.
  mAlive := FAlive;
  mProtocol := FProtocol;
  Result :=
    procedure(AAnswer: string)
    var
      mAnswer: TAnswer;
    begin
      mAnswer := Default(TAnswer);
      mAnswer.Parsed := mProtocol.Parse(AAnswer, mAnswer.Model, mAnswer.Enabled, mAnswer.HasVcs,
        mAnswer.Message);
      TAtlasMainThread.Queue(TAtlasFeature.Hotspots,
        procedure
        begin
          if mAlive.Alive then
          begin
            ShowAnswer(ARequest, mAnswer);
          end;
        end);
    end;
end;

procedure TAtlasIdeHotspots.ShowAnswer(ARequest: Integer; const AAnswer: TAnswer);
var
  mCurrent: TAtlasHotspotsFrame;
begin
  if ARequest <> FRequest then
  begin
    Exit;
  end;
  FPending := False;
  mCurrent := FWindow.ExistingFrame;
  if mCurrent = nil then
  begin
    Exit;
  end;
  if not AAnswer.Parsed then
  begin
    mCurrent.SetMessage(TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsFailed), False);
  end
  else if not AAnswer.Enabled then
  begin
    mCurrent.SetMessage(TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsDisabled), False);
  end
  else if not AAnswer.HasVcs then
  begin
    mCurrent.SetMessage(TAtlasHotspotsStrings.Fmt(TAtlasHotspotsTextId.HotspotsNoVcs, [AAnswer.Message]), False);
  end
  else if AAnswer.Model.Pending then
  begin
    // Der Server rechnet noch: bisherige Daten stehen lassen und später nachfragen.
    mCurrent.SetMessage(TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsLoading), True);
    FPoll.Enabled := True;
  end
  else
  begin
    mCurrent.SetModel(AAnswer.Model);
  end;
end;

procedure TAtlasIdeHotspots.Impact(const AFileName: string; ALine: Integer; const AMethod: string);
var
  mEditors: IOTAEditorServices;
  mView: IOTAEditView;
  mLine, mColumn: Integer;
begin
  if not Assigned(FOnImpact) then
  begin
    Exit;
  end;
  TAtlasIdeNavigation.GoToLocation(AFileName, ALine - 1, 0);
  // Der Befehl wirkt auf das Symbol am Cursor: auf den Namen der Methode (bzw. der Unit) setzen.
  mView := nil;
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    mView := mEditors.TopView;
  end;
  if (mView = nil) or (mView.Buffer = nil) or not TPathKeys.Same(mView.Buffer.FileName, AFileName) then
  begin
    Exit;
  end;
  if not FProtocol.SymbolPlace(TAtlasEditorBuffer.Text(mView.Buffer).Split([#13#10, #10]), ALine - 1, AMethod, mLine,
    mColumn) then
  begin
    Exit;
  end;
  TAtlasIdeNavigation.GoToPosition(mLine, mColumn);
  FOnImpact();
end;

procedure TAtlasIdeHotspots.Refresh;
begin
  Request(True);
end;

procedure TAtlasIdeHotspots.EnsureData;
var
  mFrame: TAtlasHotspotsFrame;
begin
  mFrame := FWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  // Bei verstecktem Fenster geänderte Einstellungen: Die Anfrage holt ApplySettings nicht nach.
  if SettingsChanged or (not mFrame.HasModel and not FPending and not FPoll.Enabled) then
  begin
    Request(False);
  end;
end;

procedure TAtlasIdeHotspots.Save(const AFileName: string);
var
  mFrame: TAtlasHotspotsFrame;
  mUri: string;
  mProtocol: IAtlasHotspotsProtocol;
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  mProtocol := FProtocol;
  mFrame := FWindow.ExistingFrame;
  if (mFrame = nil) or (AFileName = '') then
  begin
    Exit;
  end;
  if not TAtlasIdeFiles.ActiveProjectUri(mUri) then
  begin
    mFrame.SetMessage(TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsNoProject), True);
    Exit;
  end;
  if not FRun(cAtlasHotspotsSaveCommand,
    FProtocol.SaveArguments(mUri, AFileName, mFrame.LevelValue), cTimeoutMs,
    procedure(AAnswer: string)
    var
      mSaved: string;
      mPendingSave: Boolean;
    begin
      mSaved := mProtocol.SavedFile(AAnswer);
      mPendingSave := mProtocol.IsPending(AAnswer);
      TAtlasMainThread.Queue(TAtlasFeature.Hotspots,
        procedure
        var
          mCurrent: TAtlasHotspotsFrame;
        begin
          if not mAlive.Alive then
          begin
            Exit;
          end;
          mCurrent := FWindow.ExistingFrame;
          if mCurrent = nil then
          begin
            Exit;
          end;
          if mSaved <> '' then
          begin
            mCurrent.SetMessage(TAtlasHotspotsStrings.Fmt(TAtlasHotspotsTextId.HotspotsSaved, [mSaved]), True);
          end
          else if mPendingSave then
          begin
            mCurrent.SetMessage(TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsLoading), True);
          end
          else
          begin
            mCurrent.SetMessage(TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsFailed), True);
          end;
        end);
    end) then
  begin
    mFrame.SetMessage(TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsNoServer), True);
  end;
end;

function TAtlasIdeHotspots.SettingsChanged: Boolean;
begin
  Result := (FMonths <> TAtlasSettings.Current.HotspotsMonths) or
    (FMinCommits <> TAtlasSettings.Current.HotspotsCouplingMinCommits);
end;

procedure TAtlasIdeHotspots.ShowWindow;
var
  mFrame: TAtlasHotspotsFrame;
begin
  if not Active then
  begin
    Exit;
  end;
  mFrame := FWindow.Show;
  if mFrame = nil then
  begin
    Exit;
  end;
  // Beim ersten Öffnen rechnen; danach nur auf „Neu berechnen“ oder geänderte Einstellungen.
  EnsureData;
  if mFrame.Filter.CanFocus and mFrame.Filter.Showing then
  begin
    mFrame.Filter.SetFocus;
  end;
end;

procedure TAtlasIdeHotspots.ApplySettings;
begin
  if not Active then
  begin
    FWindow.Hide;
    Exit;
  end;
  // Zeitraum oder Kopplung auf der Optionsseite geändert: neu rechnen, solange das Fenster offen ist; sonst beim
  // nächsten Zeigen (EnsureData).
  if SettingsChanged and FWindow.Visible then
  begin
    Request(False);
  end;
end;

procedure TAtlasIdeHotspots.ThemeChanged;
var
  mFrame: TAtlasHotspotsFrame;
begin
  FWindow.ApplyTheme;
  mFrame := FWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.Chart.Invalidate;
  end;
end;

class function TAtlasIdeHotspots.Enabled: Boolean;
begin
  Result := Active;
end;

end.
