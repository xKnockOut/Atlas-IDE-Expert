/// <summary>Ereignis-Karte in der IDE: Knopf der Designer-Leiste und andockbares Fenster.</summary>
/// <remarks>
/// Ereignis-Karte (#612, designer.eventMap): Knopf der Designer-Leiste öffnet
/// bzw. schließt ein andockbares Fenster mit TAtlasEventFrame für das Formular
/// im aktiven Designer.
/// - Daten: Formulartext (TAtlasDesignerAccess.FormText) und aktueller Text der
///   Unit (Puffer), gerechnet von TAtlasEventMap. Der Takt (1 s) liest den
///   Text der Unit; den Formulartext schreibt er nur, wenn der Designer eine
///   Änderung gemeldet hat (TAtlasDesignerOpenWatch.Revision), das Formular
///   gewechselt hat oder seit dem letzten Mal 5 s vergangen sind: Bei großen
///   Formularen kostete das Schreiben in jedem Takt spürbar Zeit. Die Liste
///   wird nur bei geändertem Text neu gefüllt, damit Auswahl und Bildlauf
///   bleiben. Ohne aktiven Designer bleibt das letzte Formular stehen.
///   Ist das Fenster nicht zu sehen (Reiter im Hintergrund, eingeklappte
///   Leiste, Desktop-Wechsel, X), ruht der Takt; er wacht auf, sobald die
///   Liste wieder gezeichnet wird (OnPainted).
/// - Doppelklick springt zum Handler (TAtlasIdeNavigation), ein zweiter wählt
///   die Komponente im Designer aus.
/// - „Handler umbenennen“: IDesigner.RenameMethod (Deklaration, Rumpf und alle
///   Zuweisungen); Aufrufe im Code ändert die IDE dabei nicht.
/// - „Leeren Handler entfernen“ (leer oder ohne Zuweisung): Zuweisungen im
///   Designer auf nil, dann Deklaration und Rumpf als Atlas-Änderung
///   (TAtlasIdeWorkspaceEdit, ein Schritt im Änderungsprotokoll).
/// - Auch über Ansicht › Atlas › Designer und Atlas › Designer zu öffnen
///   (Present: öffnet oder holt nach vorn, schließt nie).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.EventMap;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.IDE.Base.Foundation.Throttle,
  Atlas.IDE.Designer.Forms.Contract.EventMap,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.OpenWatch,
  Atlas.IDE.Designer.Forms.Hosting.EventFrame;

type
  TAtlasIdeEventMap = class
  public const
    cId = 'eventMap';
  private
    FOnMessage: TProc<string>;
    FTimer: TTimer;
    /// <summary>Takt des Zeitgebers, nach Hängern länger (#4009).</summary>
    FThrottle: IAtlasThrottle;
    /// <summary>Fenster offen (Form sichtbar, auch als Reiter im Hintergrund).</summary>
    FShown: Boolean;
    FFormFile: string;
    FFormClass: string;
    FRootName: string;
    /// <summary>Formulartext und Unit-Text beim letzten Füllen.</summary>
    FDfm: string;
    FUnit: string;
    /// <summary>Meldungen des Designers: Formulartext nur bei neuem Stand schreiben.</summary>
    FChanges: TAtlasDesignerChanges;
    FRows: TArray<TAtlasEventRow>;
    /// <summary>Takt: liest das Formular neu, solange das Fenster sichtbar ist.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Ein Durchgang des Takts, geschützt aufgerufen.</summary>
    procedure Follow;
    /// <summary>Die Liste wird gezeichnet: ruhenden Takt wecken.</summary>
    procedure Painted;
    /// <summary>Neuer Frame, auch vom Desktop beim Start angelegt: verdrahten und dem Formular folgen.</summary>
    procedure FrameArrived;
    /// <summary>Liest Zuweisungen und Handler des aktuellen Formulars neu; AForce auch ohne Änderung. Geschützt, unter
    /// dem Namen der Ereignis-Karte (#4009).</summary>
    procedure Reload(AForce: Boolean);
    /// <summary>Wie Reload, ohne Schutz.</summary>
    procedure ReadForm(AForce: Boolean);
    /// <summary>Füllt die Liste im Fenster.</summary>
    procedure FillList;
    function ClearAssignments(ARoot: TComponent; const AHandler: string): Integer;
    /// <summary>Verbindet die Ereignisse des Frames AFrame.</summary>
    procedure Wire(AFrame: TAtlasEventFrame);
    /// <summary>Springt zum Handler der Zeile ARow im Code.</summary>
    procedure Jump(const ARow: TAtlasEventRow);
    /// <summary>Zeigt die Komponente der Zeile ARow im Designer.</summary>
    procedure ShowComponent(const ARow: TAtlasEventRow);
    /// <summary>Benennt den Handler der Zeile ARow um.</summary>
    procedure Rename(const ARow: TAtlasEventRow);
    /// <summary>Entfernt die Zuweisungen des Handlers der Zeile ARow.</summary>
    procedure Remove(const ARow: TAtlasEventRow);
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht; AThrottle: Takt des Fensters.</summary>
    constructor Create(const AOnMessage: TProc<string>; const AThrottle: IAtlasThrottle);
    destructor Destroy; override;
    /// <summary>Knopf der Designer-Leiste; leer, wenn abgeschaltet.</summary>
    function Button(const ASettings: TAtlasPluginSettings): TAtlasDesignerButton;
    /// <summary>Klick: Fenster öffnen bzw. schließen.</summary>
    procedure Toggle;
    /// <summary>Menü Ansicht › Atlas: Fenster öffnen bzw. nach vorn holen, nie schließen.</summary>
    procedure Present;
    /// <summary>Wirklich zu sehen (Aktivitätsleiste, #3055).</summary>
    class function IsShown: Boolean; static;
    /// <summary>Fenster schließen, wenn es zu sehen ist.</summary>
    procedure HideWindow;
    /// <summary>Auf der Seite ASide einer Aktivitätsleiste andocken; nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Übernimmt das IDE-Thema in das Fenster.</summary>
    procedure ApplyTheme;
    /// <summary>Text des Befunds für die Liste.</summary>
    class function FindingText(const ARow: TAtlasEventRow): string; static;
  end;

implementation

uses
  System.TypInfo,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.Menus,
  Vcl.Dialogs,
  ToolsAPI,
  DesignIntf,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.EventDock,
  Atlas.IDE.Designer.Forms.Hosting.Services,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Designer.Forms.Hosting.ModelLogic;

const
  /// <summary>Formulartext spätestens nach dieser Zeit neu schreiben, auch ohne Meldung des Designers; gebremst später.
  /// </summary>
  cFullMs = 5000;

var
  // Fenster der Karte; im Desktop angemeldet, damit es angedockt seinen Platz behält. Öffnen tut es der Knopf
  // oder der Desktop beim Laden.
  Host: TAtlasIdeDockWindow;
  // Meldet der Karte jeden neuen Frame; nil ohne Karte.
  OnHostFrame: TProc;

/// <summary>Neuer Frame im Fenster der Karte (auch vom Desktop beim Start angelegt).</summary>
procedure HostFrameCreated(AFrame: TCustomFrame);
begin
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  if Assigned(OnHostFrame) then
  begin
    OnHostFrame();
  end;
end;

{ Hilfen }

/// <summary>Komponente AName im Formular ARoot, auch das Formular selbst.</summary>
function ComponentOf(ARoot: TComponent; const AName: string): TComponent;
begin
  Result := nil;
  if AName = '' then
  begin
    Exit;
  end;
  if SameText(ARoot.Name, AName) then
  begin
    Result := ARoot;
  end
  else
  begin
    Result := ARoot.FindComponent(AName);
  end;
end;

/// <summary>Zeilen [AFirst, ALast] als Löschung (bis zum Anfang der Zeile danach).</summary>
function DeleteLines(AFirst, ALast: Integer): TLspTextEdit;
begin
  Result := Default(TLspTextEdit);
  Result.StartPos := TLspTextPosition.Create(AFirst, 0);
  Result.EndPos := TLspTextPosition.Create(ALast + 1, 0);
  Result.NewText := '';
end;

/// <summary>Inhalt des Fensters; nil, solange es nicht angelegt ist.</summary>
function HostFrame: TAtlasEventFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasEventFrame) then
  begin
    Result := TAtlasEventFrame(Host.Frame);
  end;
end;

{ TAtlasIdeEventMap }

constructor TAtlasIdeEventMap.Create(const AOnMessage: TProc<string>; const AThrottle: IAtlasThrottle);
begin
  inherited Create;
  FThrottle := AThrottle;
  FOnMessage := AOnMessage;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := FThrottle.TickMs;
  FTimer.OnTimer := Tick;
  FChanges := TAtlasDesignerChanges.Create;
  OnHostFrame :=
    procedure
    begin
      FrameArrived;
    end;
  // Vor dem Laden des Desktops anmelden, sonst verliert das angedockte Fenster seinen Platz.
  if Host = nil then
  begin
    Host := TAtlasEventDock.NewHost(HostFrameCreated);
  end;
end;

destructor TAtlasIdeEventMap.Destroy;
begin
  OnHostFrame := nil;
  // Nach dem Abmelden darf das Zeichnen der Liste nichts mehr wecken.
  if HostFrame <> nil then
  begin
    HostFrame.OnPainted := nil;
  end;
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  FreeAndNil(Host);
  FTimer.Free;
  FChanges.Free;
  inherited Destroy;
end;

procedure TAtlasIdeEventMap.Tick(Sender: TObject);
begin
  FTimer.Interval := FThrottle.TickMs;
  TAtlasGuard.Run(TAtlasFeature.EventMap, Follow);
end;

procedure TAtlasIdeEventMap.Follow;
begin
  if (Host = nil) or not Host.Shown then
  begin
    // Nicht zu sehen: ruhen, bis die Liste wieder gezeichnet wird. Nur eine versteckte Form ist geschlossen (X,
    // Desktop-Wechsel); ein Reiter im Hintergrund oder eine eingeklappte Leiste bleibt offen.
    FTimer.Enabled := False;
    FShown := (Host <> nil) and (Host.Form <> nil) and Host.Form.Visible;
    Exit;
  end;
  FShown := True;
  ReadForm(False);
end;

procedure TAtlasIdeEventMap.Painted;
begin
  FTimer.Enabled := True;
end;

procedure TAtlasIdeEventMap.FrameArrived;
begin
  if HostFrame = nil then
  begin
    Exit;
  end;
  Wire(HostFrame);
  ApplyTheme;
  FShown := True;
  FDfm := '';
  FUnit := '';
  FChanges.Reset;
  // Vom Desktop verdeckt angelegt (Reiter im Hintergrund): Der erste Takt legt sich schlafen, OnPainted weckt.
  FTimer.Enabled := True;
end;

procedure TAtlasIdeEventMap.Reload(AForce: Boolean);
begin
  TAtlasGuard.Run(TAtlasFeature.EventMap,
    procedure
    begin
      ReadForm(AForce);
    end);
end;

procedure TAtlasIdeEventMap.ReadForm(AForce: Boolean);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mDfm, mUnit, mFile: string;
  mSameForm: Boolean;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) then
  begin
    Exit;
  end;
  mFile := ChangeFileExt(mEditor.FileName, '.pas');
  mUnit := TAtlasFormsServices.CurrentText(mFile);
  mSameForm := SameText(mFile, FFormFile);
  // Formulartext schreiben (TWriter über alle Komponenten) nur bei Bedarf.
  if FChanges.Due(mFile.ToLower, FThrottle.Stretched(cFullMs)) or AForce then
  begin
    mDfm := TAtlasDesignerAccess.FormText(mRoot, TAtlasDesignerAccess.DesignerOf(mEditor));
  end
  else if mSameForm and (mUnit = FUnit) then
  begin
    Exit;
  end
  else
  begin
    mDfm := FDfm;
  end;
  if not AForce and mSameForm and (mDfm = FDfm) and (mUnit = FUnit) then
  begin
    Exit;
  end;
  FFormFile := mFile;
  // Im Designer trägt das Formular den Namen seiner Klasse (TfrmKunden).
  FFormClass := mRoot.ClassName;
  FRootName := mRoot.Name;
  FDfm := mDfm;
  FUnit := mUnit;
  FRows := TAtlasModelLogic.EventMap.Rows(TAtlasModelLogic.FormModel.Parse(mDfm),
    TAtlasModelLogic.EventMap.Handlers(mUnit, FFormClass));
  FillList;
end;

procedure TAtlasIdeEventMap.FillList;
var
  mFrame: TAtlasEventFrame;
begin
  mFrame := HostFrame;
  if (mFrame = nil) or not FShown then
  begin
    Exit;
  end;
  mFrame.ShowRows(TAtlasModelLogic.EventMap.Sorted(TAtlasModelLogic.EventMap.Filter(FRows, mFrame.FilterText,
    mFrame.EventFilter,
    mFrame.OnlyFindings), mFrame.Group), TAtlasModelLogic.EventMap.Events(FRows),
    function(ARow: TAtlasEventRow): string
    begin
      Result := FindingText(ARow);
    end);
end;

/// <summary>Zuweisungen des Handlers AHandler im Formular ARoot leeren; Anzahl.</summary>
function TAtlasIdeEventMap.ClearAssignments(ARoot: TComponent; const AHandler: string): Integer;
var
  mRow: TAtlasEventRow;
  mComponent: TComponent;
begin
  Result := 0;
  for mRow in FRows do
  begin
    mComponent := ComponentOf(ARoot, mRow.Component);
    if (mComponent <> nil) and SameText(mRow.Handler, AHandler) and (GetPropInfo(mComponent, mRow.Event) <> nil) then
    begin
      SetMethodProp(mComponent, mRow.Event, Default(TMethod));
      Inc(Result);
    end;
  end;
end;

procedure TAtlasIdeEventMap.Wire(AFrame: TAtlasEventFrame);
begin
  AFrame.OnJump :=
    procedure(ARow: TAtlasEventRow)
    begin
      Jump(ARow);
    end;
  AFrame.OnShow :=
    procedure(ARow: TAtlasEventRow)
    begin
      ShowComponent(ARow);
    end;
  AFrame.OnRename :=
    procedure(ARow: TAtlasEventRow)
    begin
      Rename(ARow);
    end;
  AFrame.OnRemove :=
    procedure(ARow: TAtlasEventRow)
    begin
      Remove(ARow);
    end;
  AFrame.OnOptions :=
    procedure
    begin
      FillList;
    end;
  AFrame.OnPainted :=
    procedure
    begin
      Painted;
    end;
end;

procedure TAtlasIdeEventMap.Jump(const ARow: TAtlasEventRow);
begin
  if ARow.Line < 0 then
  begin
    FOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EmNoBody, [ARow.Handler]));
    Exit;
  end;
  TAtlasIdeNavigation.GoToLocation(FFormFile, ARow.Line, 0);
end;

procedure TAtlasIdeEventMap.ShowComponent(const ARow: TAtlasEventRow);
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
begin
  if Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    mModule := mServices.FindModule(FFormFile);
    if mModule <> nil then
    begin
      mModule.ShowFilename(ChangeFileExt(FFormFile, '.dfm'));
    end;
  end;
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) or not SameText(mRoot.Name, FRootName) then
  begin
    Exit;
  end;
  mComponent := ComponentOf(mRoot, ARow.Component);
  if (mComponent <> nil) and (TAtlasDesignerAccess.DesignerOf(mEditor) <> nil) then
  begin
    TAtlasDesignerAccess.Select(TAtlasDesignerAccess.DesignerOf(mEditor), mRoot, [mComponent]);
  end;
end;

procedure TAtlasIdeEventMap.Rename(const ARow: TAtlasEventRow);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mDesigner: IDesigner;
  mName: string;
begin
  mName := ARow.Handler;
  if not InputQuery(TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmRenameTitle),
    TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EmRenamePrompt, [ARow.Handler]), mName) or
    SameText(Trim(mName), ARow.Handler) then
  begin
    Exit;
  end;
  mName := Trim(mName);
  // Designer erst nach dem Dialog holen: Währenddessen kann das Formular neu geladen worden sein.
  mDesigner := nil;
  if TAtlasDesignerAccess.Current(mEditor, mRoot) and SameText(mRoot.Name, FRootName) then
  begin
    mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  end;
  if mDesigner = nil then
  begin
    FOnMessage(TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.ToolNoForm));
    Exit;
  end;
  if not IsValidIdent(mName) or mDesigner.MethodExists(mName) or not mDesigner.MethodExists(ARow.Handler) then
  begin
    FOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EmRenameFailed, [ARow.Handler, mName]));
    Exit;
  end;
  mDesigner.RenameMethod(ARow.Handler, mName);
  mDesigner.Modified;
  Reload(True);
end;

procedure TAtlasIdeEventMap.Remove(const ARow: TAtlasEventRow);
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mDesigner: IDesigner;
  mCleared, mDecl, mFirst, mLast: Integer;
  mFile: TLspFileEdits;
  mWorkspace: TLspWorkspaceEdit;
  mResult: TAtlasWorkspaceEditResult;
  mText: string;
begin
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) or not SameText(mRoot.Name, FRootName) then
  begin
    FOnMessage(TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.ToolNoForm));
    Exit;
  end;
  mDesigner := TAtlasDesignerAccess.DesignerOf(mEditor);
  mText := TAtlasFormsServices.CurrentText(FFormFile);
  if (mDesigner = nil) or not TAtlasModelLogic.EventMap.HandlerRange(mText, FFormClass, ARow.Handler, mDecl, mFirst,
    mLast) then
  begin
    FOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EmNoBody, [ARow.Handler]));
    Exit;
  end;
  // Erst die Zuweisungen, sonst fragt die IDE beim Speichern nach der fehlenden Methode.
  mCleared := ClearAssignments(mRoot, ARow.Handler);
  if mCleared > 0 then
  begin
    mDesigner.Modified;
  end;
  mFile := Default(TLspFileEdits);
  mFile.FileName := FFormFile;
  mFile.Edits := [DeleteLines(mFirst, mLast), DeleteLines(mDecl, mDecl)];
  mWorkspace := Default(TLspWorkspaceEdit);
  mWorkspace.Files := [mFile];
  mResult := TAtlasFormsServices.Apply(mWorkspace, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmAction));
  if mResult.Error <> '' then
  begin
    FOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EmRemoveFailed, [ARow.Handler, mResult.Error]));
    Exit;
  end;
  FOnMessage(TAtlasDesignerViewStrings.Fmt(TAtlasDesignerViewTextId.EmRemoved, [ARow.Handler, mCleared]));
  Reload(True);
end;

function TAtlasIdeEventMap.Button(const ASettings: TAtlasPluginSettings): TAtlasDesignerButton;
begin
  if not ASettings.DesignerEventMap then
  begin
    Exit(Default(TAtlasDesignerButton));
  end;
  Result := TAtlasDesignerButton.Create(cId, TAtlasToolbarIcon.EventMap,
    TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmHint));
  Result.Pressed := FShown;
end;

procedure TAtlasIdeEventMap.Toggle;
var
  mCreated: Boolean;
begin
  if FShown and TAtlasIdeDockWindow.IsShown(Host) then
  begin
    Host.Hide;
    FShown := False;
    FTimer.Enabled := False;
    Exit;
  end;
  if Host = nil then
  begin
    Host := TAtlasEventDock.NewHost(HostFrameCreated);
  end;
  FShown := Host.Show(mCreated) and (HostFrame <> nil);
  if FShown then
  begin
    Wire(HostFrame);
    ApplyTheme;
    Reload(True);
  end;
  FTimer.Enabled := FShown;
end;

procedure TAtlasIdeEventMap.Present;
begin
  if FShown and TAtlasIdeDockWindow.IsShown(Host) then
  begin
    Host.Present;
  end
  else
  begin
    Toggle;
  end;
end;

class function TAtlasIdeEventMap.IsShown: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

procedure TAtlasIdeEventMap.HideWindow;
begin
  if IsShown then
  begin
    Host.Hide;
    FShown := False;
    FTimer.Enabled := False;
  end;
end;

class procedure TAtlasIdeEventMap.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeDockWindow.DockToSide(Host, ASide);
end;

procedure TAtlasIdeEventMap.ApplyTheme;
var
  mFrame: TAtlasEventFrame;
begin
  mFrame := HostFrame;
  if mFrame <> nil then
  begin
    TAtlasIdeDockWindow.ApplyIdeTheme(mFrame);
    mFrame.ErrorColor := TColor(TAtlasIdeStyle.Colors.Error);
  end;
end;

class function TAtlasIdeEventMap.FindingText(const ARow: TAtlasEventRow): string;
begin
  case ARow.Finding of
    TAtlasEventFinding.Empty:
      Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmEmpty);
    TAtlasEventFinding.Unassigned:
      Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmUnassigned);
    TAtlasEventFinding.Missing:
      Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmMissing);
  else
    Result := '';
  end;
end;

end.
