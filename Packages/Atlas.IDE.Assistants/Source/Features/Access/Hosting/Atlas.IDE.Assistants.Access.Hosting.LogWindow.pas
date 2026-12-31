/// <summary>Andockbares Fenster „Atlas-KI-Protokoll“ und seine Verdrahtung mit dem Protokoll.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-KI-Protokoll“ (#2049): verankerbar über TAtlasFrameDock, Inhalt
/// TAtlasAssistantsLogFrame, IDE-Thema, Atlas-Symbol im Titel. TAtlasIdeAssistantsLogView verdrahtet den Frame mit
/// dem Zugang zum Protokoll (IAtlasAssistantsLogAccess), solange assistants.log an ist:
/// - nach jeder Änderung des Protokolls (Version, alle 500 ms geprüft) neu füllen,
/// - Doppelklick springt an die erste geänderte Zeile, „Unterschied“ zeigt alt und neu, „Alle dieser Sitzung“ den
///   Unterschied aller Änderungen,
/// - „Zurücknehmen“ ersetzt genau den geänderten Block wieder durch den alten Text, als ein Rückgängig-Schritt, nur
/// wenn
///   er dort noch unverändert steht (über den Zugang); sonst ist der Knopf gesperrt und sagt warum.
/// Das Fenster (NewDock) gehört der Shell und lebt länger als die Verdrahtung: Es meldet sich früh bei der IDE an
/// (Desktop speichert und stellt es wieder her) und geht beim Abmelden des Moduls. Danach erreicht nichts mehr das
/// Modul (Modulregel 3 in docs/Architektur.md).</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.LogWindow;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.IDE.Assistants.Access.Hosting.LogFrame;

type
  TAtlasIdeAssistantsLogView = class
  public const
    cTickMs = 500;
  private
    FLog: IAtlasAssistantsLogAccess;
    /// <summary>Fenster des Protokolls; gehört der Shell.</summary>
    FDock: TAtlasFrameDock;
    FTimer: TTimer;
    FShownVersion: Integer;
    /// <summary>Frame des Fensters; nil, solange es nicht angelegt ist.</summary>
    function Frame: TAtlasAssistantsLogFrame;
    /// <summary>Takt: nach einer Änderung des Protokolls den Inhalt neu füllen.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Ereignisse des Frames mit den Aktionen verbinden.</summary>
    procedure Wire(AFrame: TAtlasAssistantsLogFrame);
    /// <summary>Frame mit Einträgen, Zahlen und Beginn des Protokolls füllen.</summary>
    procedure Fill(AFrame: TAtlasAssistantsLogFrame);
    /// <summary>Eintrag öffnen: an die geänderte Zeile springen bzw. die Datei zeigen.</summary>
    procedure Open(const AEntry: TAtlasAssistantsLogEntry);
    /// <summary>Unterschied des Eintrags zeigen, wenn seine Änderung erhalten ist.</summary>
    procedure Diff(const AEntry: TAtlasAssistantsLogEntry);
    /// <summary>Eintrag gewählt: Stand für „Zurücknehmen“ nachführen.</summary>
    procedure Selected(const AEntry: TAtlasAssistantsLogEntry);
    /// <summary>Unterschied aller Änderungen dieser Sitzung zeigen.</summary>
    procedure SessionDiff;
    /// <summary>Protokoll leeren.</summary>
    procedure ClearLog;
  public
    /// <summary>ALog: Zugang zum Protokoll (lesen, Unterschiede, Zurücknehmen), ADock: Fenster aus NewDock, lebt länger
    /// als dieses Objekt.</summary>
    constructor Create(const ALog: IAtlasAssistantsLogAccess; ADock: TAtlasFrameDock);
    destructor Destroy; override;
    /// <summary>Fenster „Atlas-KI-Protokoll“ bei der IDE anmelden, noch ohne es anzulegen; AOnFrame: neuer Frame.
    /// </summary>
    class function NewDock(const AOnFrame: TProc<TCustomFrame>): TAtlasFrameDock; static;
    /// <summary>Neuer Frame AFrame des Fensters: verdrahten und füllen.</summary>
    procedure FrameArrived(AFrame: TCustomFrame);
    /// <summary>Fenster zeigen und füllen.</summary>
    procedure ShowWindow;
    /// <summary>„Zurücknehmen“ für AEntry; False, wenn es nicht ging (Grund steht dann im Fenster).</summary>
    function Revert(const AEntry: TAtlasAssistantsLogEntry): Boolean;
  end;

implementation

uses
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Vcl.Forms.DiffView,
  Atlas.IDE.Assistants.Access.Hosting.Texts;

{ TAtlasIdeAssistantsLogView }

constructor TAtlasIdeAssistantsLogView.Create(const ALog: IAtlasAssistantsLogAccess; ADock: TAtlasFrameDock);
begin
  inherited Create;
  FLog := ALog;
  FShownVersion := -1;
  FDock := ADock;
  // Vom Desktop wiederhergestellt: gleich verdrahten.
  if Frame <> nil then
  begin
    FrameArrived(Frame);
  end;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeAssistantsLogView.Destroy;
var
  mFrame: TAtlasAssistantsLogFrame;
begin
  FTimer.Free;
  // Regel 3: Der Frame hält Rückrufe in dieses Objekt; sie gehen mit ihm, das Fenster schließt.
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.OnOpen := nil;
    mFrame.OnDiff := nil;
    mFrame.OnRevert := nil;
    mFrame.OnSelect := nil;
    mFrame.OnSession := nil;
    mFrame.OnClear := nil;
    mFrame.SetEntries(nil, Default(TAtlasAssistantsLogCounts), 0);
  end;
  FDock.Hide;
  FLog := nil;
  inherited Destroy;
end;

class function TAtlasIdeAssistantsLogView.NewDock(const AOnFrame: TProc<TCustomFrame>): TAtlasFrameDock;
begin
  Result := TAtlasFrameDock.Create('AtlasAssistantsLog',
    function: string
    begin
      Result := TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogCaption);
    end, TAtlasAssistantsLogFrame, AOnFrame);
end;

function TAtlasIdeAssistantsLogView.Frame: TAtlasAssistantsLogFrame;
begin
  Result := nil;
  if FDock.Frame is TAtlasAssistantsLogFrame then
  begin
    Result := TAtlasAssistantsLogFrame(FDock.Frame);
  end;
end;

procedure TAtlasIdeAssistantsLogView.FrameArrived(AFrame: TCustomFrame);
begin
  Wire(TAtlasAssistantsLogFrame(AFrame));
  Fill(TAtlasAssistantsLogFrame(AFrame));
end;

procedure TAtlasIdeAssistantsLogView.Wire(AFrame: TAtlasAssistantsLogFrame);
begin
  AFrame.OnOpen := Open;
  AFrame.OnDiff := Diff;
  AFrame.OnSelect := Selected;
  AFrame.OnRevert :=
    procedure(const AEntry: TAtlasAssistantsLogEntry)
    begin
      Revert(AEntry);
    end;
  AFrame.OnSession := SessionDiff;
  AFrame.OnClear := ClearLog;
end;

procedure TAtlasIdeAssistantsLogView.Fill(AFrame: TAtlasAssistantsLogFrame);
begin
  FShownVersion := FLog.Version;
  AFrame.SetEntries(FLog.Entries, FLog.Counts, FLog.Since);
end;

procedure TAtlasIdeAssistantsLogView.Tick(Sender: TObject);
var
  mFrame: TAtlasAssistantsLogFrame;
begin
  if FLog.Version = FShownVersion then
  begin
    Exit;
  end;
  mFrame := Frame;
  if mFrame <> nil then
  begin
    Fill(mFrame);
  end;
end;

procedure TAtlasIdeAssistantsLogView.ShowWindow;
begin
  FDock.Show;
  if Frame <> nil then
  begin
    FrameArrived(Frame);
  end;
end;

procedure TAtlasIdeAssistantsLogView.Open(const AEntry: TAtlasAssistantsLogEntry);
begin
  if AEntry.FileName = '' then
  begin
    Exit;
  end;
  if AEntry.HasChange then
  begin
    TAtlasIdeNavigation.GoToLocation(AEntry.FileName, AEntry.Change.FirstLine - 1, 0);
  end
  else
  begin
    TAtlasIdeNavigation.ShowFile(AEntry.FileName);
  end;
end;

procedure TAtlasIdeAssistantsLogView.Diff(const AEntry: TAtlasAssistantsLogEntry);
begin
  if AEntry.HasChange and AEntry.Change.Kept then
  begin
    TAtlasUndoDiffView.Execute(TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LogDiffTitle,
      [ExtractFileName(AEntry.FileName)]), FLog.EntryDiffLines(AEntry));
  end;
end;

procedure TAtlasIdeAssistantsLogView.SessionDiff;
begin
  TAtlasUndoDiffView.Execute(TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogSessionTitle),
    FLog.SessionDiffLines);
end;

procedure TAtlasIdeAssistantsLogView.ClearLog;
begin
  FLog.Clear;
end;

procedure TAtlasIdeAssistantsLogView.Selected(const AEntry: TAtlasAssistantsLogEntry);
var
  mFrame: TAtlasAssistantsLogFrame;
begin
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.SetRevertState(FLog.RevertBlock(AEntry));
  end;
end;

function TAtlasIdeAssistantsLogView.Revert(const AEntry: TAtlasAssistantsLogEntry): Boolean;
var
  mBlock: TAtlasLogRevertBlock;
  mFrame: TAtlasAssistantsLogFrame;
begin
  Result := FLog.Revert(AEntry, mBlock);
  mFrame := Frame;
  if (not Result) and (mBlock <> TAtlasLogRevertBlock.None) and (mFrame <> nil) then
  begin
    mFrame.SetRevertState(mBlock);
  end;
end;

end.
