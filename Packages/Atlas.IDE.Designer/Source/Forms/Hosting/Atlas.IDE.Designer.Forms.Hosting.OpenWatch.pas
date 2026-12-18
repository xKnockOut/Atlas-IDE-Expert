/// <summary>Zählt offene Formular-Designer, damit Takte des Designer-Moduls nur laufen, solange es einen
/// gibt.</summary>
/// <remarks>
/// Zählt offene Formular-Designer (IDesignNotification), damit Takte des
/// Designer-Moduls nur laufen, solange es einen gibt: Designer-Leiste (200 ms)
/// und Desktop-Layout (100 ms) liefen vorher auch auf der Willkommensseite.
/// - Beim Anlegen zählt die Unit schon offene Formulare (Plugin nach dem
///   Projekt geladen), danach DesignerOpened/DesignerClosed.
/// - AOnChange kommt, wenn sich „mindestens einer offen“ ändert; der Besitzer
///   schaltet damit seinen Timer und räumt beim letzten Schließen ab.
/// - Revision zählt jede Meldung des Designers (Komponente eingefügt,
///   gelöscht, geändert, Designer geöffnet oder geschlossen). Takte, die das
///   ganze Formular lesen, arbeiten nur bei neuem Stand
///   (TAtlasDesignerChangePoll).
/// - SelectionRevision zählt Wechsel der Auswahl. Werkzeuge der
///   Designer-Leiste, die aus der Auswahl rechnen, lesen sie nur nach einer
///   Meldung neu (TAtlasDesignerChanges.Changed, #3504).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.OpenWatch;

interface

uses
  System.SysUtils,
  Atlas.IDE.Designer.Forms.Hosting.ChangePoll;

type
  TAtlasDesignerOpenWatch = class
  private
    FNotification: TObject;
    FNotificationRef: IInterface;
    FCount: Integer;
    FOnChange: TProc;
    FRevision: Cardinal;
    FSelectionRevision: Cardinal;
    /// <summary>Ein Designer wurde geöffnet; beim ersten meldet es OnChange.</summary>
    procedure Opened;
    /// <summary>Ein Designer wurde geschlossen; beim letzten meldet es OnChange.</summary>
    procedure Closed;
    /// <summary>Zählt die Änderungen im Designer hoch.</summary>
    procedure Changed;
    /// <summary>Auswahl im Designer geändert: an den Besitzer melden.</summary>
    procedure SelectionChanged;
  public
    /// <summary>AOnChange: Wechsel zwischen „kein Designer“ und „mindestens einer“.</summary>
    constructor Create(const AOnChange: TProc);
    destructor Destroy; override;
    /// <summary>Ist mindestens ein Formular-Designer offen?</summary>
    function Any: Boolean;
    /// <summary>Zählerstand der Meldungen des Designers; ändert sich bei jeder Änderung an einem Formular.</summary>
    property Revision: Cardinal read FRevision;
    /// <summary>Zählerstand der Wechsel der Auswahl in einem Designer.</summary>
    property SelectionRevision: Cardinal read FSelectionRevision;
  end;

  /// <summary>Takt, der das ganze Formular liest, nur nach einer Meldung des Designers (TAtlasDesignerChangePoll
  /// über Revision einer eigenen TAtlasDesignerOpenWatch).</summary>
  TAtlasDesignerChanges = class
  private
    FWatch: TAtlasDesignerOpenWatch;
    FPoll: TAtlasDesignerChangePoll;
  public
    /// <summary>Merkt den Stand der Änderungen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Fällig für das Formular AKey: neues Formular, Meldung des Designers seit dem letzten Mal oder
    /// AFullMs vergangen.</summary>
    function Due(const AKey: string; AFullMs: UInt64): Boolean;
    /// <summary>Für das Formular AKey seit dem letzten Mal: anderes Formular, Meldung des Designers oder andere
    /// Auswahl. Ohne Rückfall nach Zeit (TAtlasDesignerChangePoll.Changed).</summary>
    function Changed(const AKey: string): Boolean;
    /// <summary>Der nächste Aufruf von Due bzw. Changed ist fällig.</summary>
    procedure Reset;
  end;

implementation

uses
  System.Classes,
  ToolsAPI,
  DesignIntf;

type
  TNotification = class(TInterfacedObject, IDesignNotification)
  private
    FOwner: TAtlasDesignerOpenWatch;
    procedure Modified;
  public
    procedure ItemDeleted(const ADesigner: IDesigner; AItem: TPersistent);
    procedure ItemInserted(const ADesigner: IDesigner; AItem: TPersistent);
    procedure ItemsModified(const ADesigner: IDesigner);
    procedure SelectionChanged(const ADesigner: IDesigner; const ASelection: IDesignerSelections);
    procedure DesignerOpened(const ADesigner: IDesigner; AResurrecting: Boolean);
    procedure DesignerClosed(const ADesigner: IDesigner; AGoingDormant: Boolean);
  end;

/// <summary>Offene Module mit Formular-Editor (beim Start schon geladene Formulare).</summary>
function OpenFormCount: Integer;
var
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
  mFormEditor: IOTAFormEditor;
  mModuleIndex, mFileIndex: Integer;
begin
  Result := 0;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  for mModuleIndex := 0 to mServices.ModuleCount - 1 do
  begin
    mModule := mServices.Modules[mModuleIndex];
    for mFileIndex := 0 to mModule.ModuleFileCount - 1 do
    begin
      if Supports(mModule.ModuleFileEditors[mFileIndex], IOTAFormEditor, mFormEditor) then
      begin
        Inc(Result);
      end;
    end;
  end;
end;

{ TNotification }

procedure TNotification.Modified;
begin
  // Nach dem Abmelden (FOwner nil) erreicht keine Meldung mehr den Besitzer.
  if Assigned(FOwner) then
  begin
    FOwner.Changed;
  end;
end;

procedure TNotification.ItemDeleted(const ADesigner: IDesigner; AItem: TPersistent);
begin
  Modified;
end;

procedure TNotification.ItemInserted(const ADesigner: IDesigner; AItem: TPersistent);
begin
  Modified;
end;

procedure TNotification.ItemsModified(const ADesigner: IDesigner);
begin
  Modified;
end;

procedure TNotification.SelectionChanged(const ADesigner: IDesigner; const ASelection: IDesignerSelections);
begin
  if Assigned(FOwner) then
  begin
    FOwner.SelectionChanged;
  end;
end;

procedure TNotification.DesignerOpened(const ADesigner: IDesigner; AResurrecting: Boolean);
begin
  if FOwner <> nil then
  begin
    FOwner.Opened;
  end;
end;

procedure TNotification.DesignerClosed(const ADesigner: IDesigner; AGoingDormant: Boolean);
begin
  if FOwner <> nil then
  begin
    FOwner.Closed;
  end;
end;

{ TAtlasDesignerOpenWatch }

constructor TAtlasDesignerOpenWatch.Create(const AOnChange: TProc);
var
  mNotification: TNotification;
begin
  inherited Create;
  FOnChange := AOnChange;
  FCount := OpenFormCount;
  mNotification := TNotification.Create;
  mNotification.FOwner := Self;
  FNotification := mNotification;
  FNotificationRef := mNotification as IDesignNotification;
  RegisterDesignNotification(FNotificationRef as IDesignNotification);
end;

destructor TAtlasDesignerOpenWatch.Destroy;
begin
  TNotification(FNotification).FOwner := nil;
  UnregisterDesignNotification(FNotificationRef as IDesignNotification);
  FNotificationRef := nil;
  FOnChange := nil;
  inherited Destroy;
end;

function TAtlasDesignerOpenWatch.Any: Boolean;
begin
  Result := FCount > 0;
end;

procedure TAtlasDesignerOpenWatch.Changed;
begin
  // Überlauf gewollt: Nur der Vergleich mit dem vorigen Stand zählt.
{$IFOPT Q+}
{$DEFINE ATLAS_OPENWATCH_Q}
{$Q-}
{$ENDIF}
  Inc(FRevision);
{$IFDEF ATLAS_OPENWATCH_Q}
{$Q+}
{$UNDEF ATLAS_OPENWATCH_Q}
{$ENDIF}
end;

procedure TAtlasDesignerOpenWatch.SelectionChanged;
begin
  // Überlauf gewollt wie bei Changed.
{$IFOPT Q+}
{$DEFINE ATLAS_OPENWATCH_Q}
{$Q-}
{$ENDIF}
  Inc(FSelectionRevision);
{$IFDEF ATLAS_OPENWATCH_Q}
{$Q+}
{$UNDEF ATLAS_OPENWATCH_Q}
{$ENDIF}
end;

procedure TAtlasDesignerOpenWatch.Opened;
begin
  Changed;
  Inc(FCount);
  if (FCount = 1) and Assigned(FOnChange) then
  begin
    FOnChange();
  end;
end;

procedure TAtlasDesignerOpenWatch.Closed;
begin
  Changed;
  if FCount = 0 then
  begin
    Exit;
  end;
  Dec(FCount);
  if (FCount = 0) and Assigned(FOnChange) then
  begin
    FOnChange();
  end;
end;

{ TAtlasDesignerChanges }

constructor TAtlasDesignerChanges.Create;
begin
  inherited Create;
  FWatch := TAtlasDesignerOpenWatch.Create(nil);
end;

destructor TAtlasDesignerChanges.Destroy;
begin
  FWatch.Free;
  inherited Destroy;
end;

function TAtlasDesignerChanges.Due(const AKey: string; AFullMs: UInt64): Boolean;
begin
  Result := FPoll.Due(AKey, FWatch.Revision, TThread.GetTickCount64, AFullMs);
end;

function TAtlasDesignerChanges.Changed(const AKey: string): Boolean;
begin
  // Wechsel der Auswahl über den Schlüssel: Beide Zähler bleiben so getrennt, ohne Rechnen an der Überlaufgrenze.
  Result := FPoll.Changed(AKey + #1 + UIntToStr(FWatch.SelectionRevision), FWatch.Revision);
end;

procedure TAtlasDesignerChanges.Reset;
begin
  FPoll.Reset;
end;

end.
