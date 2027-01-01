/// <summary>Ereignisse der Editorfenster: Fenster gezeigt, Ansicht gewechselt, Text geändert.</summary>
/// <remarks>
/// TAtlasEditorViewEvents meldet einen Notifier an und ruft je Ereignis die Empfänger in ihrer Reihenfolge, jeden unter
/// der Sicherung seiner Funktion (#493): Ein Fehler des einen lässt die übrigen nicht aus. Mit der Freigabe ist der
/// Notifier abgemeldet; ruft die IDE ihn danach noch, erreicht er nichts mehr. Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Editor.ViewEvents;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard;

type
  /// <summary>Empfänger eines Ereignisses mit der Funktion, deren Sicherung ihn schützt.</summary>
  /// <remarks>Die Sicherung bekommt genau die Prozedur, die der Aufrufer erzeugt hat: An ihrer Codeadresse erkennt die
  /// Diagnose das Package (Hauptthread-Zeit je Modul, späte Aufrufe nach dem Entladen). Eine eigene Hülle hier würde
  /// alles Base zuschreiben.</remarks>
  TAtlasEditorViewHandler = record
    Feature: TAtlasFeature;
    /// <summary>Liefert zur Ansicht die Prozedur, die unter der Sicherung läuft.</summary>
    Bind: TFunc<IOTAEditView, TProc>;
    /// <summary>Empfänger, der die Ansicht braucht; ABind erzeugt seine Prozedur im Package des Aufrufers.</summary>
    class function ForView(AFeature: TAtlasFeature; const ABind: TFunc<IOTAEditView, TProc>): TAtlasEditorViewHandler;
      static;
    /// <summary>Empfänger, dem das Ereignis genügt.</summary>
    class function Plain(AFeature: TAtlasFeature; const ARun: TProc): TAtlasEditorViewHandler; static;
  end;

  /// <summary>Empfänger je Ereignis.</summary>
  TAtlasEditorViewHandlers = record
    /// <summary>Editorfenster gezeigt; die Ansicht ist nil.</summary>
    Shown: TArray<TAtlasEditorViewHandler>;
    /// <summary>Andere Ansicht oben.</summary>
    Activated: TArray<TAtlasEditorViewHandler>;
    /// <summary>Text der Ansicht geändert.</summary>
    Modified: TArray<TAtlasEditorViewHandler>;
  end;

  /// <summary>Angemeldeter Notifier der Editorfenster mit seinen Empfängern.</summary>
  TAtlasEditorViewEvents = class
  private
    FHandlers: TAtlasEditorViewHandlers;
    FNotifier: INTAEditServicesNotifier;
    FIndex: Integer;
    /// <summary>Ruft AHandler mit AView unter seiner Sicherung.</summary>
    class procedure RunOne(const AHandler: TAtlasEditorViewHandler; const AView: IOTAEditView); static;
    /// <summary>Ruft AHandlers der Reihe nach.</summary>
    class procedure RunAll(const AHandlers: TArray<TAtlasEditorViewHandler>; const AView: IOTAEditView); static;
  public
    /// <summary>Meldet den Notifier an; außerhalb der IDE bleibt es bei den Empfängern.</summary>
    constructor Create(const AHandlers: TAtlasEditorViewHandlers);
    /// <summary>Meldet den Notifier ab.</summary>
    destructor Destroy; override;
    /// <summary>Ein Editorfenster ist zu sehen.</summary>
    procedure WindowShown;
    /// <summary>AView ist jetzt oben.</summary>
    procedure ViewActivated(const AView: IOTAEditView);
    /// <summary>Der Text in AView hat sich geändert.</summary>
    procedure ViewModified(const AView: IOTAEditView);
  end;

implementation

uses
  System.Classes,
  DockForm;

type
  /// <summary>Reicht die Ereignisse der IDE an FEvents, bis Detach ihn löst.</summary>
  TViewNotifier = class(TNotifierObject, INTAEditServicesNotifier)
  private
    FEvents: TAtlasEditorViewEvents;
  public
    constructor Create(AEvents: TAtlasEditorViewEvents);
    procedure Detach;
    procedure WindowShow(const EditWindow: INTAEditWindow; Show, LoadedFromDesktop: Boolean);
    procedure WindowNotification(const EditWindow: INTAEditWindow; Operation: TOperation);
    procedure WindowActivated(const EditWindow: INTAEditWindow);
    procedure WindowCommand(const EditWindow: INTAEditWindow; Command, Param: Integer; var Handled: Boolean);
    procedure EditorViewActivated(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
    procedure EditorViewModified(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
    procedure DockFormVisibleChanged(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
    procedure DockFormUpdated(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
    procedure DockFormRefresh(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
  end;

{ TViewNotifier }

constructor TViewNotifier.Create(AEvents: TAtlasEditorViewEvents);
begin
  inherited Create;
  FEvents := AEvents;
end;

procedure TViewNotifier.Detach;
begin
  FEvents := nil;
end;

procedure TViewNotifier.WindowShow(const EditWindow: INTAEditWindow; Show, LoadedFromDesktop: Boolean);
begin
  if Show and (FEvents <> nil) then
  begin
    try
      FEvents.WindowShown;
    except
      on E: Exception do
      begin
        TAtlasGuard.Log('WindowShow: ' + TAtlasGuard.ErrorText(E));
      end;
    end;
  end;
end;

procedure TViewNotifier.WindowNotification(const EditWindow: INTAEditWindow; Operation: TOperation);
begin
end;

procedure TViewNotifier.WindowActivated(const EditWindow: INTAEditWindow);
begin
end;

procedure TViewNotifier.WindowCommand(const EditWindow: INTAEditWindow; Command, Param: Integer;
  var Handled: Boolean);
begin
end;

procedure TViewNotifier.EditorViewActivated(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
begin
  if FEvents <> nil then
  begin
    try
      FEvents.ViewActivated(EditView);
    except
      on E: Exception do
      begin
        TAtlasGuard.Log('EditorViewActivated: ' + TAtlasGuard.ErrorText(E));
      end;
    end;
  end;
end;

procedure TViewNotifier.EditorViewModified(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
begin
  if FEvents <> nil then
  begin
    try
      FEvents.ViewModified(EditView);
    except
      on E: Exception do
      begin
        TAtlasGuard.Log('EditorViewModified: ' + TAtlasGuard.ErrorText(E));
      end;
    end;
  end;
end;

procedure TViewNotifier.DockFormVisibleChanged(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

procedure TViewNotifier.DockFormUpdated(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

procedure TViewNotifier.DockFormRefresh(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

{ TAtlasEditorViewHandler }

class function TAtlasEditorViewHandler.ForView(AFeature: TAtlasFeature;
  const ABind: TFunc<IOTAEditView, TProc>): TAtlasEditorViewHandler;
begin
  Result.Feature := AFeature;
  Result.Bind := ABind;
end;

class function TAtlasEditorViewHandler.Plain(AFeature: TAtlasFeature; const ARun: TProc): TAtlasEditorViewHandler;
var
  mRun: TProc;
begin
  mRun := ARun;
  Result.Feature := AFeature;
  Result.Bind :=
    function(AView: IOTAEditView): TProc
    begin
      Result := mRun;
    end;
end;

{ TAtlasEditorViewEvents }

constructor TAtlasEditorViewEvents.Create(const AHandlers: TAtlasEditorViewHandlers);
var
  mEditors: IOTAEditorServices;
  mNotifier: TViewNotifier;
begin
  inherited Create;
  FHandlers := AHandlers;
  FIndex := -1;
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    mNotifier := TViewNotifier.Create(Self);
    FNotifier := mNotifier;
    FIndex := mEditors.AddNotifier(FNotifier);
  end;
end;

destructor TAtlasEditorViewEvents.Destroy;
var
  mEditors: IOTAEditorServices;
begin
  if (FIndex >= 0) and Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    mEditors.RemoveNotifier(FIndex);
  end;
  if FNotifier <> nil then
  begin
    (FNotifier as TViewNotifier).Detach;
  end;
  inherited Destroy;
end;

class procedure TAtlasEditorViewEvents.RunOne(const AHandler: TAtlasEditorViewHandler; const AView: IOTAEditView);
var
  mRun: TProc;
begin
  mRun := AHandler.Bind(AView);
  TAtlasGuard.Run(AHandler.Feature, mRun);
end;

class procedure TAtlasEditorViewEvents.RunAll(const AHandlers: TArray<TAtlasEditorViewHandler>;
  const AView: IOTAEditView);
var
  mHandlers: TArray<TAtlasEditorViewHandler>;
  mHandler: TAtlasEditorViewHandler;
begin
  // Eigene Referenz: Gibt ein Empfänger das Objekt frei, bleibt die Liste bis zum Ende da.
  mHandlers := AHandlers;
  for mHandler in mHandlers do
  begin
    RunOne(mHandler, AView);
  end;
end;

procedure TAtlasEditorViewEvents.WindowShown;
begin
  RunAll(FHandlers.Shown, nil);
end;

procedure TAtlasEditorViewEvents.ViewActivated(const AView: IOTAEditView);
begin
  RunAll(FHandlers.Activated, AView);
end;

procedure TAtlasEditorViewEvents.ViewModified(const AView: IOTAEditView);
begin
  RunAll(FHandlers.Modified, AView);
end;

end.
