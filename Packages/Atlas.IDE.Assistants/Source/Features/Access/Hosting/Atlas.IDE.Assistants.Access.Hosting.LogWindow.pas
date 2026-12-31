/// <summary>Andockbares Fenster „Atlas-KI-Protokoll“ und seine Verdrahtung mit dem Protokoll.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-KI-Protokoll“ (#2049): verankerbar über TAtlasIdeDockWindow, Inhalt
/// TAtlasAssistantsLogFrame, IDE-Thema, Atlas-Symbol im Titel. TAtlasIdeAssistantsLogView verdrahtet den Frame mit
/// dem Zugang zum Protokoll (IAtlasAssistantsLogAccess), solange assistants.log an ist:
/// - nach jeder Änderung des Protokolls (Version, alle 500 ms geprüft) neu füllen,
/// - Doppelklick springt an die erste geänderte Zeile, „Unterschied“ zeigt alt und neu, „Alle dieser Sitzung“ den
///   Unterschied aller Änderungen,
/// - „Zurücknehmen“ ersetzt genau den geänderten Block wieder durch den alten Text, als ein Rückgängig-Schritt, nur
/// wenn
///   er dort noch unverändert steht (über den Zugang); sonst ist der Knopf gesperrt und sagt warum.
/// Prepare meldet das Fenster früh bei der IDE an (Desktop speichert und stellt es wieder her), Release beim Abmelden
/// des Moduls: Danach erreicht nichts mehr das Modul (Modulregel 3 in docs/Architektur.md).</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.LogWindow;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.IDE.Assistants.Access.Hosting.LogFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeAssistantsLogWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeAssistantsLogView.</summary>
    OnFrame: TProc<TAtlasAssistantsLogFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasAssistantsLogFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasAssistantsLogFrame; static;
    /// <summary>Ist das Fenster gezeigt?</summary>
    class function Visible: Boolean; static;
    /// <summary>Fenster verbergen, falls es eines gibt.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>IDE-Thema an Inhalt und Symbol des Fensters geben.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt.
    /// </summary>
    class procedure Prepare; static;
    /// <summary>Fenster abmelden und freigeben.</summary>
    class procedure Release; static;
  end;

  TAtlasIdeAssistantsLogView = class
  public const
    cTickMs = 500;
  private
    FLog: IAtlasAssistantsLogAccess;
    FTimer: TTimer;
    FShownVersion: Integer;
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
    /// <summary>ALog: Zugang zum Protokoll (lesen, Unterschiede, Zurücknehmen).</summary>
    constructor Create(const ALog: IAtlasAssistantsLogAccess);
    destructor Destroy; override;
    /// <summary>Fenster zeigen und füllen.</summary>
    procedure ShowWindow;
    /// <summary>„Zurücknehmen“ für AEntry; False, wenn es nicht ging (Grund steht dann im Fenster).</summary>
    function Revert(const AEntry: TAtlasAssistantsLogEntry): Boolean;
  end;

implementation

uses
  System.Classes,
  System.IniFiles,
  Vcl.Forms,
  Vcl.ActnList,
  Vcl.ImgList,
  Vcl.Menus,
  Vcl.ComCtrls,
  DesignIntf,
  ToolsAPI,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Vcl.Forms.DiffView,
  Atlas.IDE.Assistants.Access.Hosting.Texts;

type
  TLogDock = class(TInterfacedObject, INTACustomDockableForm)
  public
    function GetCaption: string;
    function GetIdentifier: string;
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    function GetMenuActionList: TCustomActionList;
    function GetMenuImageList: TCustomImageList;
    procedure CustomizePopupMenu(PopupMenu: TPopupMenu);
    function GetToolbarActionList: TCustomActionList;
    function GetToolbarImageList: TCustomImageList;
    procedure CustomizeToolBar(ToolBar: TToolBar);
    procedure SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
    procedure LoadWindowState(Desktop: TCustomIniFile; const Section: string);
    function GetEditState: TEditState;
    function EditAction(Action: TEditAction): Boolean;
  end;

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE.
  Host: TAtlasIdeDockWindow;

{ TLogDock }

function TLogDock.GetCaption: string;
begin
  Result := TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LogCaption);
end;

function TLogDock.GetIdentifier: string;
begin
  Result := 'AtlasAssistantsLog';
end;

function TLogDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasAssistantsLogFrame;
end;

procedure TLogDock.FrameCreated(AFrame: TCustomFrame);
begin
  if not (AFrame is TAtlasAssistantsLogFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
  if Assigned(TAtlasIdeAssistantsLogWindow.OnFrame) then
  begin
    TAtlasIdeAssistantsLogWindow.OnFrame(TAtlasAssistantsLogFrame(AFrame));
  end;
end;

function TLogDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TLogDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TLogDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TLogDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TLogDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TLogDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TLogDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TLogDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TLogDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TLogDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TLogDock.Create, True);
  end;
end;

{ TAtlasIdeAssistantsLogWindow }

class function TAtlasIdeAssistantsLogWindow.Show: TAtlasAssistantsLogFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeAssistantsLogWindow.ExistingFrame: TAtlasAssistantsLogFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasAssistantsLogFrame) then
  begin
    Result := TAtlasAssistantsLogFrame(Host.Frame);
  end;
end;

class function TAtlasIdeAssistantsLogWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeAssistantsLogWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeAssistantsLogWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeDockWindow.DockToSide(Host, ASide);
end;

class procedure TAtlasIdeAssistantsLogWindow.ApplyTheme;
var
  mFrame: TAtlasAssistantsLogFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    TAtlasIdeDockWindow.ApplyIdeTheme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeAssistantsLogWindow.Prepare;
begin
  EnsureHost;
end;

class procedure TAtlasIdeAssistantsLogWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
end;

{ TAtlasIdeAssistantsLogView }

constructor TAtlasIdeAssistantsLogView.Create(const ALog: IAtlasAssistantsLogAccess);
var
  mFrame: TAtlasAssistantsLogFrame;
begin
  inherited Create;
  FLog := ALog;
  FShownVersion := -1;
  TAtlasIdeAssistantsLogWindow.OnFrame :=
    procedure(AFrame: TAtlasAssistantsLogFrame)
    begin
      Wire(AFrame);
      Fill(AFrame);
    end;
  // Vom Desktop wiederhergestellt: gleich verdrahten.
  mFrame := TAtlasIdeAssistantsLogWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    Wire(mFrame);
    Fill(mFrame);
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
  TAtlasIdeAssistantsLogWindow.OnFrame := nil;
  // Regel 3: Der Frame hält Rückrufe in dieses Objekt; sie gehen mit ihm, das Fenster schließt.
  mFrame := TAtlasIdeAssistantsLogWindow.ExistingFrame;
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
  TAtlasIdeAssistantsLogWindow.Hide;
  FLog := nil;
  inherited Destroy;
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
  mFrame := TAtlasIdeAssistantsLogWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    Fill(mFrame);
  end;
end;

procedure TAtlasIdeAssistantsLogView.ShowWindow;
var
  mFrame: TAtlasAssistantsLogFrame;
begin
  mFrame := TAtlasIdeAssistantsLogWindow.Show;
  if mFrame <> nil then
  begin
    Wire(mFrame);
    Fill(mFrame);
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
  mFrame := TAtlasIdeAssistantsLogWindow.ExistingFrame;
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
  mFrame := TAtlasIdeAssistantsLogWindow.ExistingFrame;
  if (not Result) and (mBlock <> TAtlasLogRevertBlock.None) and (mFrame <> nil) then
  begin
    mFrame.SetRevertState(mBlock);
  end;
end;

end.
