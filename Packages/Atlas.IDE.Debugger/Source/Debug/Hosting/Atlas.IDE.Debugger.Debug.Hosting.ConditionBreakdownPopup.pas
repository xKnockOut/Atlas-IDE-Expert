/// <summary>Hält das Fenster mit der zerlegten Bedingung im Editor unter ihren Zeilen.</summary>
/// <remarks>
/// Lage des Fensters zur Bedingung am Halt (#3927) im Editor der IDE: Beim Zeichnen merkt sich Atlas, wo die Zeilen der
/// Bedingung stehen (TAtlasConditionLines); gezeichnet wird dabei nichts. Das Fenster folgt ihnen und verschwindet,
/// solange die letzte Zeile nicht zu sehen, eine andere Datei oder der Formular-Editor vorn, die IDE nicht aktiv oder
/// ein Dialog offen ist. Davon meldet das Zeichnen nichts, deshalb sieht zusätzlich ein Takt nach. Lautet eine Zeile im
/// Editor anders als beim Halt oder ist die Funktion „Debugger“ abgeschaltet, vergisst das Fenster den Halt und meldet
/// OnOutdated: Der Baum gehört dann nicht mehr zu ihr, oder vom Weiterlaufen des Programms käme nichts mehr an.
/// Zwischen Close und Follow ist das Fenster versteckt und der Takt aus. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownPopup;

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.ExtCtrls,
  ToolsAPI.Editor,
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownPlan,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownView;

type
  /// <summary>Fenster mit der zerlegten Bedingung samt seiner Lage im Editor; höchstens eines auf einmal.</summary>
  TAtlasConditionPopup = class
  private type
    /// <summary>Zeichenereignisse des Editors.</summary>
    TEvents = class(TNTACodeEditorNotifier)
    protected
      /// <inheritdoc/>
      function AllowedEvents: TCodeEditorEvents; override;
      /// <inheritdoc/>
      function AllowedLineStages: TPaintLineStages; override;
    end;
  private class var
    /// <summary>Für eingereihte Aufrufe: nil, sobald es das Fenster nicht mehr gibt.</summary>
    FCurrent: TAtlasConditionPopup;
  private
    FWindow: TAtlasConditionWindow;
    /// <summary>Takt, in dem das Fenster nach dem Editor sieht (Tick).</summary>
    FTimer: TTimer;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FPainted: TAtlasConditionLines;
    /// <summary>Datei der Bedingung; leer ohne Halt.</summary>
    FFileName: string;
    FCondition: TAtlasCondition;
    /// <summary>Zeilen der Datei beim Halt.</summary>
    FLines: TArray<string>;
    /// <summary>Zeilen der Bedingung auf dem Bildschirm, an denen das Fenster steht.</summary>
    FArea: TRect;
    /// <summary>Höhe einer Zeile im Editor.</summary>
    FRowHeight: Integer;
    FReady: Boolean;
    /// <summary>Wurde eine Zeile der Bedingung im Editor geändert?</summary>
    FEdited: Boolean;
    /// <summary>Ist Update schon eingereiht?</summary>
    FQueued: Boolean;
    FOnOutdated: TProc;
    /// <summary>Fläche der sichtbaren Zeilen der Bedingung auf dem Bildschirm; False, wenn das Fenster nicht zu sehen
    /// sein darf.</summary>
    function FindArea(out AArea: TRect): Boolean;
    /// <summary>Der Baum gilt nicht mehr: schließen und melden.</summary>
    procedure Outdate;
    /// <summary>Zeigt, verschiebt oder versteckt das Fenster nach dem Stand des Editors.</summary>
    procedure Update;
    /// <summary>Update nach dem laufenden Ereignis.</summary>
    procedure QueueUpdate;
    /// <summary>Gezeichnete Zeile ALine der Bedingung.</summary>
    function PaintedLine(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
      ALine: Integer): TAtlasConditionLine;
    /// <summary>Ist die Zeile von AContext eine der Bedingung, und ist sie zu sehen?</summary>
    function Shows(const ARect: TRect; const AContext: INTACodeEditorPaintContext): Boolean;
    /// <summary>Merkt sich die Zeilen der Bedingung.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
  public
    /// <summary>Verstecktes Fenster; ein Klick darin geht an AOnAction. Hört auf das Zeichnen des Editors.</summary>
    constructor Create(const AOnAction: TAtlasConditionActionEvent);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Neuer Halt an ACondition in AFileName; ALines sind die Zeilen der Datei. Zu sehen ist erst nach Show
    /// etwas.</summary>
    procedure Follow(const AFileName: string; const ACondition: TAtlasCondition; const ALines: TArray<string>);
    /// <summary>Zeigt ATree unter der Bedingung, eingeklappt nur die Kopfzeile. ACanOpen: Der Quelltext einer Zeile
    /// lässt sich anklicken.</summary>
    procedure Show(const ATree: TAtlasConditionTree; ACollapsed, ACanOpen: Boolean);
    /// <summary>Versteckt das Fenster und vergisst den Halt.</summary>
    procedure Close;
    /// <summary>Ein Takt: nach dem Editor sehen; mit abgeschalteter Funktion „Debugger“ den Baum verwerfen.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Hat Show seit dem letzten Close etwas gezeigt?</summary>
    property Ready: Boolean read FReady;
    /// <summary>Der Baum gilt nicht mehr, das Fenster ist schon geschlossen: Eine Zeile der Bedingung wurde im Editor
    /// geändert (kommt nach dem Zeichnen), oder die Funktion „Debugger“ ist abgeschaltet.</summary>
    property OnOutdated: TProc read FOnOutdated write FOnOutdated;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Vcl.Controls,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Text.Columns,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Debugger.Debug.Hosting.LineEnd;

const
  /// <summary>Takt, in dem das Fenster nach dem Editor sieht.</summary>
  cPaceMs = 100;

{ TAtlasConditionPopup.TEvents }

function TAtlasConditionPopup.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents];
end;

function TAtlasConditionPopup.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasConditionPopup }

constructor TAtlasConditionPopup.Create(const AOnAction: TAtlasConditionActionEvent);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FIndex := -1;
  FPainted := TAtlasConditionLines.Create;
  FWindow := TAtlasConditionWindow.Create(nil);
  FWindow.OnAction := AOnAction;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cPaceMs;
  FTimer.OnTimer := Tick;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  FCurrent := Self;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
end;

destructor TAtlasConditionPopup.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  if FCurrent = Self then
  begin
    FCurrent := nil;
  end;
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  if FEvents <> nil then
  begin
    FEvents.OnEditorPaintLine := nil;
  end;
  FEventsRef := nil;
  FreeAndNil(FTimer);
  if FWindow <> nil then
  begin
    FWindow.OnAction := nil;
  end;
  FreeAndNil(FWindow);
  FreeAndNil(FPainted);
  inherited Destroy;
end;

procedure TAtlasConditionPopup.Follow(const AFileName: string; const ACondition: TAtlasCondition;
  const ALines: TArray<string>);
begin
  Close;
  FFileName := AFileName;
  FCondition := ACondition;
  FLines := ALines;
  FTimer.Enabled := True;
end;

procedure TAtlasConditionPopup.Show(const ATree: TAtlasConditionTree; ACollapsed, ACanOpen: Boolean);
begin
  FWindow.CanOpen := ACanOpen;
  FWindow.Load(ATree, ACollapsed);
  FReady := True;
  // Andere Zeilen, andere Größe: neu aufstellen, auch an derselben Stelle.
  FArea := Default(TRect);
  Update;
end;

procedure TAtlasConditionPopup.Close;
begin
  FTimer.Enabled := False;
  FWindow.Clear;
  FPainted.Clear;
  FFileName := '';
  FCondition := Default(TAtlasCondition);
  FLines := nil;
  FArea := Default(TRect);
  FReady := False;
  FEdited := False;
end;

function TAtlasConditionPopup.FindArea(out AArea: TRect): Boolean;
var
  mView: IOTAEditView;
  mEditor: TWinControl;
  mClient: TRect;
begin
  AArea := Default(TRect);
  Result := False;
  // Nicht über anderen Programmen und Dialogen.
  if not Application.Active or (Application.ModalLevel > 0) then
  begin
    Exit;
  end;
  // ActiveView: auch, wenn der Fokus in einem Fenster des Debuggers liegt.
  mView := TAtlasEditorBuffer.ActiveView;
  mEditor := TAtlasIdeEditorWindows.TopEditor;
  if (mView = nil) or (mView.Buffer = nil) or not TPathKeys.Same(mView.Buffer.FileName, FFileName) or (mEditor = nil) or
    not mEditor.HandleAllocated then
  begin
    Exit;
  end;
  // Vor dem Code steht vielleicht der Formular-Editor.
  Result := IsWindowVisible(mEditor.Handle) and GetClientRect(mEditor.Handle, mClient) and
    FPainted.Area(mEditor.Handle, mView.TopRow, FCondition.EndLine, mClient.Bottom, AArea);
  if Result then
  begin
    AArea.Left := Min(AArea.Left, mClient.Right - 1);
    AArea.Right := mClient.Right;
    MapWindowPoints(mEditor.Handle, 0, AArea, 2);
  end;
end;

procedure TAtlasConditionPopup.Outdate;
begin
  Close;
  if Assigned(FOnOutdated) then
  begin
    FOnOutdated();
  end;
end;

procedure TAtlasConditionPopup.Tick(Sender: TObject);
begin
  if not TAtlasGuard.Disabled(TAtlasFeature.Debugger) then
  begin
    TAtlasGuard.Run(TAtlasFeature.Debugger, Update);
    Exit;
  end;
  try
    // Fortsetzen und neuer Halt kommen jetzt nicht mehr an: Der Baum bliebe über dem laufenden Programm stehen.
    Outdate;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

procedure TAtlasConditionPopup.Update;
var
  mArea, mRow: TRect;
begin
  FQueued := False;
  if FEdited then
  begin
    // Die Zeilen im Editor sind nicht mehr die des laufenden Programms.
    Outdate;
    Exit;
  end;
  if not FReady then
  begin
    Exit;
  end;
  if not FindArea(mArea) then
  begin
    FArea := Default(TRect);
    FWindow.HidePopup;
  end
  else if (mArea <> FArea) or not FWindow.IsShown then
  begin
    FArea := mArea;
    // Monitor und Zoom liest der Stil aus einem Rechteck, das so hoch ist wie eine Zeile.
    mRow := mArea;
    mRow.Top := mRow.Bottom - FRowHeight;
    TAtlasIdeStyle.Apply(FWindow, mRow);
    FWindow.ShowBelow(mArea);
  end;
end;

procedure TAtlasConditionPopup.QueueUpdate;
begin
  if FQueued then
  begin
    Exit;
  end;
  FQueued := True;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Debugger,
    procedure
    begin
      if FCurrent <> nil then
      begin
        FCurrent.Update;
      end;
    end);
end;

function TAtlasConditionPopup.PaintedLine(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  ALine: Integer): TAtlasConditionLine;
var
  mColumn: Integer;
begin
  Result.Wnd := AContext.EditControl.Handle;
  Result.EditorLine := AContext.EditorLineNum;
  Result.Line := ALine;
  Result.TopRow := AContext.EditView.TopRow;
  mColumn := TTextColumns.DisplayColumn(FLines[FCondition.Line], FCondition.Character,
    TAtlasDebugLineEnd.TabWidth(AContext));
  // Nach waagrechtem Bildlauf nicht links von der Codefläche.
  Result.Left := Max(AContext.EditorState.GetCharacterPosPx(mColumn, AContext.EditorLineNum).Left,
    AContext.LineState.CodeRect.Left);
  Result.Top := ARect.Top;
  Result.Bottom := ARect.Bottom;
end;

function TAtlasConditionPopup.Shows(const ARect: TRect; const AContext: INTACodeEditorPaintContext): Boolean;
var
  mLine: Integer;
begin
  mLine := AContext.LogicalLineNum - 1;
  // Unter dem mitlaufenden Kopf ist die Zeile nicht zu sehen.
  Result := (mLine >= FCondition.Line) and (mLine <= FCondition.EndLine) and
    TPathKeys.Same(AContext.FileName, FFileName) and not TAtlasDebugLineEnd.Covered(ARect, AContext);
end;

procedure TAtlasConditionPopup.PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
  var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mLine: Integer;
  mMoved: Boolean;
begin
  if (FFileName = '') or BeforeEvent or (Stage <> plsEndPaint) or (Context = nil) or
    TAtlasGuard.Disabled(TAtlasFeature.Debugger) then
  begin
    Exit;
  end;
  try
    mLine := Context.LogicalLineNum - 1;
    if not Shows(Rect, Context) then
    begin
      mMoved := FPainted.Remove(Context.EditControl.Handle, Context.EditorLineNum);
    end
    else if TAtlasDebugLineEnd.Matches(Context, FLines[mLine]) then
    begin
      FRowHeight := Rect.Height;
      mMoved := FPainted.Put(PaintedLine(Rect, Context, mLine));
    end
    else
    begin
      FEdited := True;
      mMoved := True;
    end;
    if mMoved then
    begin
      QueueUpdate;
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
  end;
end;

end.
