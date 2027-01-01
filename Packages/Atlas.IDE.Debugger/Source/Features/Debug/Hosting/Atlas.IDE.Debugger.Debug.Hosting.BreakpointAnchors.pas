/// <summary>Mitwandernde Haltepunkte in der IDE: Anker je Quelltext-Haltepunkt merken und Haltepunkte nach Änderungen
/// nachziehen.</summary>
/// <remarks>
/// Haltepunkte wandern mit dem Code (#841) im Debugger der IDE:
/// - Ein Zeitgeber (2 s) sieht die Quelltext-Haltepunkte durch. Zu jedem merkt
///   sich Atlas einen Anker (IAtlasBreakpointAnchorStore, derselbe wie bei den
///   Haltepunkt-Sätzen #586); Texte offener Dateien kommen aus dem Editor.
/// - Ändert sich eine Datei, entscheidet die Ablage:
///   Von außen (in dieser Sitzung neu gesehen, auf der Platte geändert, also
///   neu geladen oder Branchwechsel, oder viele Zeilen auf einmal) zieht Atlas
///   die Haltepunkte nach (TAtlasIdeBreakpoints.MoveTo, mit allen
///   Eigenschaften); nicht zuordenbare bleiben stehen und kommen in die Liste
///   „Verwaiste Haltepunkte“. Sonst bearbeitet der Benutzer die Datei, die IDE
///   nimmt ihre Haltepunkte selbst mit, und Atlas merkt sich nur den neuen
///   Anker und meldet den Umzug (#4570).
/// - Eine Zeile in den Meldungen nennt das Ergebnis; „Haltepunkte zurück an
///   alte Zeilen“ nimmt das letzte Nachziehen zurück.
/// - Anker liegen in %LOCALAPPDATA%\Atlas\breakpoint-anchors.json, damit auch
///   ein git pull bei geschlossener IDE nachgezogen wird. Gespeicherte Anker
///   ohne Haltepunkt in dieser Sitzung bleiben, solange ihre Datei besteht.
/// - Regeln (#864) und Etiketten (#863) ziehen mit jeder Verschiebung mit
///   (TAtlasIdeBreakpoints.NotifyMoved).
/// Hier: Haltepunkte und Texte der IDE, Verschieben, Meldungen und Dialog.
/// Ein Teil der Feature-Tabelle; Release hält den Zeitgeber an und speichert.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointAnchors;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeBreakpointAnchors = class
  private
    FDebug: TAtlasDebugContext;
  private const
    cAtlasFolder = 'Atlas';
    cTickMs = 2000;
    cSaveMs = 10000;
  private
    FStarted: Boolean;
    FTimer: TObject;
    FMessage: TAtlasMessageSink;
    /// <summary>Anker der Haltepunkte; nil, solange der Teil nicht gestartet ist.</summary>
    FAnchors: IAtlasBreakpointAnchorStore;
    FUndo: TAtlasAnchorMoves;
    FOrphans: TAtlasAnchorOrphans;
    FLoaded: Boolean;
    FBusy: Boolean;
    FSavedAt: UInt64;
    /// <summary>Zeitgeber: lädt beim ersten Mal den gespeicherten Stand und sieht dann die Haltepunkte durch; nicht
    /// verschachtelt.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Sieht alle Quelltext-Haltepunkte je Datei durch und übernimmt den neuen Stand der Anker.</summary>
    procedure Process;
    /// <summary>Zieht die Haltepunkte ALines der Datei AFileName mit ihrem aktuellen Text nach.</summary>
    procedure ProcessFile(const AFileName: string; const ALines: TArray<Integer>);
    /// <summary>Verschiebt die Haltepunkte nach AMoves und meldet verwaiste.</summary>
    procedure Finish(const AMoves: TAtlasAnchorMoves; const AOrphans: TAtlasAnchorOrphans);
    /// <summary>Verschiebt die Haltepunkte nach AMoves; ARelocate legt dabei auch neue Anker an. Ergebnis: Anzahl
    /// verschobener.</summary>
    function ApplyMoves(const AMoves: TAtlasAnchorMoves; ARelocate: Boolean): Integer;
    /// <summary>Setzt den Anker des Haltepunkts in AFileName von Zeile AFromLine auf AToLine um.</summary>
    procedure Relocate(const AFileName: string; AFromLine, AToLine: Integer);
    /// <summary>Nimmt die neuen Verwaisten ANew auf und behält alte, deren Haltepunkt noch besteht.</summary>
    procedure MergeOrphans(const ANew: TAtlasAnchorOrphans);
    /// <summary>Löscht den verwaisten Haltepunkt AOrphan (ADelete) oder übernimmt den vorgeschlagenen Ort; True, wenn
    /// er nicht mehr besteht.</summary>
    function OrphanAction(const AOrphan: TAtlasAnchorOrphan; ADelete: Boolean): Boolean;
    /// <summary>Schreibt alle Anker; meldet, warum es nicht ging.</summary>
    procedure Save;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Teil starten: Zeitgeber. AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Hält den Zeitgeber an, speichert geänderte Anker und gibt alles frei.</summary>
    procedure Release;
    /// <summary>Ist das Nachziehen gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.breakpointAnchors an und Teil gestartet?</summary>
    function Enabled: Boolean;
    /// <summary>Sieht die Haltepunkte sofort durch statt erst beim nächsten Zeitgeber, etwa bevor eine Sitzung die
    /// Regeln an den Zeilen braucht.</summary>
    procedure FollowNow;
    /// <summary>Befehl „Haltepunkte zurück an alte Zeilen“: das letzte Nachziehen zurücknehmen.</summary>
    procedure Undo;
    /// <summary>Befehl „Verwaiste Haltepunkte …“: Liste mit Übernehmen und Löschen.</summary>
    procedure ShowOrphans;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Files.DataFile,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointAnchorsView,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.Text.AppData;

/// <summary>Quelltext-Haltepunkte der IDE je Datei (Schlüssel: Dateiname wie in der IDE), Zeilen ab 0.</summary>
function BreakpointsByFile: TDictionary<string, TArray<Integer>>;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
  mBreakpoint: IOTASourceBreakpoint;
  mLines: TArray<Integer>;
begin
  Result := TDictionary<string, TArray<Integer>>.Create;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mBreakpoint := mServices.SourceBkpts[mIndex];
    if (mBreakpoint = nil) or (mBreakpoint.FileName = '') or (mBreakpoint.LineNumber <= 0) then
    begin
      Continue;
    end;
    if not Result.TryGetValue(mBreakpoint.FileName, mLines) then
    begin
      mLines := nil;
    end;
    Result.AddOrSetValue(mBreakpoint.FileName, mLines + [mBreakpoint.LineNumber - 1]);
  end;
end;

{ TAtlasIdeBreakpointAnchors }

constructor TAtlasIdeBreakpointAnchors.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

procedure TAtlasIdeBreakpointAnchors.Tick(Sender: TObject);
begin
  if FBusy or not Enabled then
  begin
    Exit;
  end;
  FBusy := True;
  try
    if not FLoaded then
    begin
      FLoaded := True;
      FAnchors.Load;
    end;
    Process;
    if FDebug.BreakpointLogic.BreakpointAnchors.SaveDue(FAnchors.Dirty, TThread.GetTickCount64, FSavedAt, cSaveMs) then
    begin
      Save;
    end;
  finally
    FBusy := False;
  end;
end;

procedure TAtlasIdeBreakpointAnchors.Process;
var
  mFiles: TDictionary<string, TArray<Integer>>;
  mPair: TPair<string, TArray<Integer>>;
  mMoves: TAtlasAnchorMoves;
  mOrphans: TAtlasAnchorOrphans;
  mMove: TAtlasAnchorMove;
begin
  mFiles := BreakpointsByFile;
  try
    FAnchors.BeginPass;
    for mPair in mFiles do
    begin
      ProcessFile(mPair.Key, mPair.Value);
    end;
    FAnchors.FinishPass(mMoves, mOrphans);
    // Von der IDE beim Bearbeiten mitgenommen: Regeln und Etiketten hängen noch an der alten Zeile.
    for mMove in FAnchors.Carried do
    begin
      FDebug.Breakpoints.NotifyMoved(mMove.FileName, mMove.FromLine, mMove.ToLine);
    end;
    Finish(mMoves, mOrphans);
  finally
    mFiles.Free;
  end;
end;

procedure TAtlasIdeBreakpointAnchors.ProcessFile(const AFileName: string; const ALines: TArray<Integer>);
var
  mSource: string;
begin
  // Unlesbar (Datei weg): Anker unverändert behalten.
  if not TAtlasIdeFiles.SourceText(AFileName, mSource) then
  begin
    FAnchors.KeepFile(AFileName, ALines);
    Exit;
  end;
  FAnchors.FollowFile(AFileName, ALines, mSource, TAtlasDataFile.ChangedOn(AFileName));
end;

procedure TAtlasIdeBreakpointAnchors.Finish(const AMoves: TAtlasAnchorMoves;
  const AOrphans: TAtlasAnchorOrphans);
var
  mMoved: Integer;
  mMove: TAtlasAnchorMove;
begin
  if (AMoves = nil) and (AOrphans = nil) then
  begin
    Exit;
  end;
  mMoved := ApplyMoves(AMoves, False);
  if AMoves <> nil then
  begin
    FUndo := AMoves;
  end;
  MergeOrphans(AOrphans);
  for mMove in AMoves do
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointAnchorsMovedLine,
      [ExtractFileName(mMove.FileName), mMove.FromLine + 1, mMove.ToLine + 1]));
  end;
  FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointAnchorsSummary, [mMoved,
    Length(AOrphans)]));
end;

function TAtlasIdeBreakpointAnchors.ApplyMoves(const AMoves: TAtlasAnchorMoves; ARelocate: Boolean): Integer;
var
  mMove: TAtlasAnchorMove;
  mBreakpoint: IOTABreakpoint;
begin
  Result := 0;
  for mMove in FDebug.BreakpointLogic.BreakpointAnchors.Ordered(AMoves) do
  begin
    mBreakpoint := TAtlasIdeBreakpoints.Find(mMove.FileName, mMove.FromLine);
    if (mBreakpoint = nil) or (FDebug.Breakpoints.MoveTo(mBreakpoint, mMove.ToLine) = nil) then
    begin
      Continue;
    end;
    Inc(Result);
    if ARelocate then
    begin
      Relocate(mMove.FileName, mMove.FromLine, mMove.ToLine);
    end;
  end;
end;

procedure TAtlasIdeBreakpointAnchors.Relocate(const AFileName: string; AFromLine, AToLine: Integer);
var
  mSource: string;
begin
  FAnchors.Forget(AFileName, AFromLine);
  if TAtlasIdeFiles.SourceText(AFileName, mSource) then
  begin
    FAnchors.Anchor(AFileName, AToLine, mSource);
  end;
end;

procedure TAtlasIdeBreakpointAnchors.MergeOrphans(const ANew: TAtlasAnchorOrphans);
begin
  FOrphans := FDebug.BreakpointLogic.BreakpointAnchors.MergeOrphans(FOrphans, ANew,
    function(const AOrphan: TAtlasAnchorOrphan): Boolean
    begin
      Result := TAtlasIdeBreakpoints.Find(AOrphan.Item.FileName, AOrphan.Item.Line) <> nil;
    end);
end;

function TAtlasIdeBreakpointAnchors.OrphanAction(const AOrphan: TAtlasAnchorOrphan; ADelete: Boolean): Boolean;
var
  mBreakpoints: TArray<IOTABreakpoint>;
  mBreakpoint: IOTABreakpoint;
begin
  mBreakpoint := TAtlasIdeBreakpoints.Find(AOrphan.Item.FileName, AOrphan.Item.Line);
  // Schon vom Benutzer gelöscht oder verschoben: nichts mehr zu tun.
  Result := mBreakpoint = nil;
  if Result then
  begin
    Exit;
  end;
  if ADelete then
  begin
    mBreakpoints := [mBreakpoint];
    TAtlasIdeBreakpoints.RemoveAll(mBreakpoints);
    FAnchors.Forget(AOrphan.Item.FileName, AOrphan.Item.Line);
    Exit(True);
  end;
  Result := FDebug.Breakpoints.MoveTo(mBreakpoint, AOrphan.Suggestion) <> nil;
  if Result then
  begin
    Relocate(AOrphan.Item.FileName, AOrphan.Item.Line, AOrphan.Suggestion);
  end;
end;

procedure TAtlasIdeBreakpointAnchors.Save;
var
  mError: string;
begin
  FSavedAt := TThread.GetTickCount64;
  if not FAnchors.Save(mError) then
  begin
    FMessage.Say(mError);
  end;
end;

procedure TAtlasIdeBreakpointAnchors.Start(const AMessage: TProc<string>);
var
  mTimer: TTimer;
begin
  FMessage := TAtlasMessageSink.Create(AMessage);
  FAnchors := FDebug.BreakpointLogic.BreakpointAnchors.NewStore(TPath.Combine(TAppData.Local, cAtlasFolder));
  FLoaded := False;
  FStarted := True;
  mTimer := TTimer.Create(nil);
  mTimer.Interval := cTickMs;
  mTimer.OnTimer := Tick;
  FTimer := mTimer;
end;

procedure TAtlasIdeBreakpointAnchors.Release;
begin
  FreeAndNil(FTimer);
  if FStarted and FAnchors.Dirty then
  begin
    Save;
  end;
  FStarted := False;
  FAnchors := nil;
  FUndo := nil;
  FOrphans := nil;
  FMessage.Clear;
  FBusy := False;
end;

function TAtlasIdeBreakpointAnchors.Started: Boolean;
begin
  Result := FStarted;
end;

function TAtlasIdeBreakpointAnchors.Enabled: Boolean;
begin
  Result := Started and TAtlasSettings.Current.Enabled and TAtlasDebuggerSettings.Current.DebugBreakpointAnchors;
end;

procedure TAtlasIdeBreakpointAnchors.FollowNow;
begin
  Tick(nil);
end;

procedure TAtlasIdeBreakpointAnchors.Undo;
var
  mMoved: Integer;
begin
  if FUndo = nil then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointAnchorsNothingToUndo));
    Exit;
  end;
  mMoved := ApplyMoves(FDebug.BreakpointLogic.BreakpointAnchors.Reversed(FUndo), True);
  FUndo := nil;
  FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointAnchorsUndone, [mMoved]));
end;

procedure TAtlasIdeBreakpointAnchors.ShowOrphans;
var
  mOrphans: TAtlasAnchorOrphans;
  mOrphan: TAtlasAnchorOrphan;
begin
  mOrphans := nil;
  for mOrphan in FOrphans do
  begin
    if TAtlasIdeBreakpoints.Find(mOrphan.Item.FileName, mOrphan.Item.Line) <> nil then
    begin
      mOrphans := mOrphans + [mOrphan];
    end;
  end;
  FOrphans := mOrphans;
  if FOrphans = nil then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointAnchorsNoOrphans));
    Exit;
  end;
  FOrphans := TAtlasBreakpointOrphanDialog.Execute(FOrphans, OrphanAction);
end;

end.
