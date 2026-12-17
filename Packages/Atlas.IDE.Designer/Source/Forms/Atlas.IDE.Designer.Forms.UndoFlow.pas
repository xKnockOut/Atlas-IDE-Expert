/// <summary>Ablauf von Rückgängig im Formular-Designer, ohne VCL und Open Tools API: Erfassen, Verlauf,
/// Zurückladen.</summary>
/// <remarks>
/// Ablauf von Rückgängig im Formular-Designer (#1887), ohne VCL und Open
/// Tools API: Erfassen, Verlauf je Formular, Zurückladen. Die IDE-Schicht
/// (TAtlasIdeDesignerUndo) reicht die Benachrichtigungen des Designers als
/// TAtlasDesignSurfaceListener herein und reiht das Erfassen ein.
/// - Eingefügt, gelöscht, geändert, geöffnet: Erfassen nach dem laufenden
///   Ereignis (OnQueue; dann stehen Lage, Größe und Werte fest). Mehrere
///   Ereignisse vor dem Erfassen ergeben einen Schritt; es gilt der zuletzt
///   gemeldete Designer.
/// - Auswahl: nur vor der ersten Änderung, damit der Ausgangsstand bekannt
///   ist.
/// - Geschlossen: Verlauf des Formulars weg, ein noch ausstehendes Erfassen
///   für dieses Formular entfällt.
/// - Zurückladen (Restore): Plan aus aktuellem und gewünschtem Stand, dann
///   TAtlasDesignerUndoApply; eigene Änderungen dabei erfasst Atlas nicht.
///   Der tatsächlich erreichte Stand gilt, auch wenn nicht alles herstellbar
///   war.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.UndoFlow;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Atlas.IDE.Designer.Forms.Undo,
  Atlas.IDE.Designer.Forms.Contract.Undo,
  Atlas.IDE.Designer.Forms.Contract.UndoApply,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.IDE.Designer.Forms.Surface,
  Atlas.IDE.Designer.Forms.Contract.UndoFlow,
  Atlas.IDE.Designer.Forms.Instances;

type
  TAtlasDesignerUndoFlow = class(TAtlasDesignSurfaceListener)
  private
    /// <summary>Verlauf je Formular (Wurzelkomponente im Designer).</summary>
    FHistories: TObjectDictionary<TComponent, TAtlasFormUndoHistory>;
    /// <summary>Designer, dessen Stand nach dem laufenden Ereignis zu erfassen ist.</summary>
    FPending: IAtlasDesignSurface;
    FQueued: Boolean;
    /// <summary>Atlas lädt gerade zurück: eigene Änderungen nicht erfassen.</summary>
    FBusy: Boolean;
    FEnabled: Boolean;
    FMaxSteps: Integer;
    FWords: TAtlasUndoWords;
    FReasons: TAtlasUndoReasons;
    FOnQueue: TProc;
    /// <summary>Merkt ASurface zum Erfassen nach dem laufenden Ereignis vor.</summary>
    procedure Queue(const ASurface: IAtlasDesignSurface);
    /// <summary>Verlauf des Formulars ARoot; legt ihn bei Bedarf an.</summary>
    function HistoryOf(ARoot: TComponent): TAtlasFormUndoHistory;
    /// <summary>Schreibzugriff auf Enabled; aus vergisst alle Verläufe.</summary>
    procedure SetEnabled(AValue: Boolean);
  public
    /// <summary>AWords: Texte der Schritte, AReasons: Gründe beim Zurückladen.</summary>
    constructor Create(const AWords: TAtlasUndoWords; const AReasons: TAtlasUndoReasons);
    destructor Destroy; override;
    procedure ItemsChanged(const ASurface: IAtlasDesignSurface); override;
    procedure SelectionChanged(const ASurface: IAtlasDesignSurface); override;
    procedure Opened(const ASurface: IAtlasDesignSurface); override;
    procedure Closed(const ASurface: IAtlasDesignSurface); override;
    /// <summary>Erfasst den Stand des zuletzt gemeldeten Designers; die IDE ruft es nach OnQueue.</summary>
    procedure Capture;
    /// <summary>Verlauf des Formulars in ASurface; False ohne Designer, ohne Formular oder ohne Verlauf.</summary>
    function Active(const ASurface: IAtlasDesignSurface; out AHistory: TAtlasFormUndoHistory): Boolean;
    /// <summary>Gibt es einen Stand vor dem aktuellen?</summary>
    function CanUndo(const ASurface: IAtlasDesignSurface): Boolean;
    /// <summary>Gibt es einen Stand nach dem aktuellen?</summary>
    function CanRedo(const ASurface: IAtlasDesignSurface): Boolean;
    /// <summary>Lädt den Stand AIndex des Verlaufs in den Designer; False, wenn es ihn nicht gibt.</summary>
    function Restore(const ASurface: IAtlasDesignSurface; AIndex: Integer; out AOutcome: TAtlasUndoOutcome): Boolean;
    /// <summary>Der aktuelle Stand wird neuer Ausgangsstand.</summary>
    procedure Reset(const ASurface: IAtlasDesignSurface);
    /// <summary>Anzahl der Formulare mit Verlauf.</summary>
    function FormCount: Integer;
    /// <summary>Aus: Verläufe weg, nichts wird erfasst.</summary>
    property Enabled: Boolean read FEnabled write SetEnabled;
    /// <summary>Höchstzahl der Schritte je Formular (designer.undoSteps).</summary>
    property MaxSteps: Integer read FMaxSteps write FMaxSteps;
    /// <summary>Ein Erfassen ist einzureihen: nach dem laufenden Ereignis Capture rufen.</summary>
    property OnQueue: TProc read FOnQueue write FOnQueue;
  end;

  /// <summary>TAtlasDesignerUndoFlow als IAtlasDesignerUndoFlow für das Hosting.</summary>
  TAtlasDesignerUndoFlowInstance = class(TAtlasHeldInstance<TAtlasDesignerUndoFlow>, IAtlasDesignerUndoFlow)
  public
    /// <inheritdoc/>
    procedure ItemsChanged(const ASurface: IAtlasDesignSurface);
    /// <inheritdoc/>
    procedure SelectionChanged(const ASurface: IAtlasDesignSurface);
    /// <inheritdoc/>
    procedure Opened(const ASurface: IAtlasDesignSurface);
    /// <inheritdoc/>
    procedure Closed(const ASurface: IAtlasDesignSurface);
    /// <inheritdoc/>
    procedure Capture;
    /// <inheritdoc/>
    function Active(const ASurface: IAtlasDesignSurface; out AHistory: IAtlasFormUndoHistory): Boolean;
    /// <inheritdoc/>
    function CanUndo(const ASurface: IAtlasDesignSurface): Boolean;
    /// <inheritdoc/>
    function CanRedo(const ASurface: IAtlasDesignSurface): Boolean;
    /// <inheritdoc/>
    function Restore(const ASurface: IAtlasDesignSurface; AIndex: Integer; out AOutcome: TAtlasUndoOutcome): Boolean;
    /// <inheritdoc/>
    procedure Reset(const ASurface: IAtlasDesignSurface);
    /// <inheritdoc/>
    function FormCount: Integer;
    /// <inheritdoc/>
    function GetEnabled: Boolean;
    /// <inheritdoc/>
    procedure SetEnabled(const AValue: Boolean);
    /// <inheritdoc/>
    function GetMaxSteps: Integer;
    /// <inheritdoc/>
    procedure SetMaxSteps(const AValue: Integer);
    /// <inheritdoc/>
    function GetOnQueue: TProc;
    /// <inheritdoc/>
    procedure SetOnQueue(const AValue: TProc);
  end;

  /// <summary>IAtlasUndoFlows über die Klassen dieser Unit.</summary>
  TAtlasUndoFlowsService = class(TInterfacedObject, IAtlasUndoFlows)
  public
    /// <inheritdoc/>
    function New(const AWords: TAtlasUndoWords; const AReasons: TAtlasUndoReasons): IAtlasDesignerUndoFlow;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.UndoApply;

const
  cDefaultSteps = 50;

{ TAtlasDesignerUndoFlow }

constructor TAtlasDesignerUndoFlow.Create(const AWords: TAtlasUndoWords; const AReasons: TAtlasUndoReasons);
begin
  inherited Create;
  FHistories := TObjectDictionary<TComponent, TAtlasFormUndoHistory>.Create([doOwnsValues]);
  FWords := AWords;
  FReasons := AReasons;
  FEnabled := True;
  FMaxSteps := cDefaultSteps;
end;

destructor TAtlasDesignerUndoFlow.Destroy;
begin
  FPending := nil;
  FOnQueue := nil;
  FHistories.Free;
  inherited Destroy;
end;

procedure TAtlasDesignerUndoFlow.SetEnabled(AValue: Boolean);
begin
  FEnabled := AValue;
  if not AValue then
  begin
    FHistories.Clear;
    FPending := nil;
  end;
end;

procedure TAtlasDesignerUndoFlow.ItemsChanged(const ASurface: IAtlasDesignSurface);
begin
  Queue(ASurface);
end;

procedure TAtlasDesignerUndoFlow.SelectionChanged(const ASurface: IAtlasDesignSurface);
begin
  // Vor der ersten Änderung den Ausgangsstand kennen.
  if (ASurface <> nil) and (ASurface.Root <> nil) and not FHistories.ContainsKey(ASurface.Root) then
  begin
    Queue(ASurface);
  end;
end;

procedure TAtlasDesignerUndoFlow.Opened(const ASurface: IAtlasDesignSurface);
begin
  Queue(ASurface);
end;

procedure TAtlasDesignerUndoFlow.Closed(const ASurface: IAtlasDesignSurface);
begin
  if (ASurface = nil) or (ASurface.Root = nil) then
  begin
    Exit;
  end;
  if (FPending <> nil) and (FPending.Root = ASurface.Root) then
  begin
    FPending := nil;
  end;
  FHistories.Remove(ASurface.Root);
end;

procedure TAtlasDesignerUndoFlow.Queue(const ASurface: IAtlasDesignSurface);
begin
  if FBusy or (ASurface = nil) or not FEnabled then
  begin
    Exit;
  end;
  FPending := ASurface;
  if FQueued then
  begin
    Exit;
  end;
  FQueued := True;
  if Assigned(FOnQueue) then
  begin
    FOnQueue();
  end;
end;

procedure TAtlasDesignerUndoFlow.Capture;
var
  mSurface: IAtlasDesignSurface;
  mRoot: TComponent;
  mHistory: TAtlasFormUndoHistory;
  mText: string;
begin
  FQueued := False;
  mSurface := FPending;
  FPending := nil;
  if (mSurface = nil) or FBusy or not FEnabled then
  begin
    Exit;
  end;
  mRoot := mSurface.Root;
  if mRoot = nil then
  begin
    Exit;
  end;
  mText := TAtlasDesignSurfaces.FormText(mSurface);
  mHistory := HistoryOf(mRoot);
  mHistory.MaxSteps := FMaxSteps;
  if mHistory.Count = 0 then
  begin
    mHistory.Add(mText, '');
  end
  else
  begin
    mHistory.Add(mText, TAtlasFormUndo.Describe(mHistory.State(mHistory.Index).Text, mText, FWords));
  end;
end;

function TAtlasDesignerUndoFlow.HistoryOf(ARoot: TComponent): TAtlasFormUndoHistory;
begin
  if not FHistories.TryGetValue(ARoot, Result) then
  begin
    Result := TAtlasFormUndoHistory.Create(FMaxSteps);
    FHistories.Add(ARoot, Result);
  end;
end;

function TAtlasDesignerUndoFlow.Active(const ASurface: IAtlasDesignSurface;
  out AHistory: TAtlasFormUndoHistory): Boolean;
var
  mHistory: TAtlasFormUndoHistory;
begin
  AHistory := nil;
  Result := FEnabled and (ASurface <> nil) and (ASurface.Root <> nil) and
    FHistories.TryGetValue(ASurface.Root, mHistory);
  if Result then
  begin
    AHistory := mHistory;
  end;
end;

function TAtlasDesignerUndoFlow.CanUndo(const ASurface: IAtlasDesignSurface): Boolean;
var
  mHistory: TAtlasFormUndoHistory;
begin
  Result := Active(ASurface, mHistory) and mHistory.CanUndo;
end;

function TAtlasDesignerUndoFlow.CanRedo(const ASurface: IAtlasDesignSurface): Boolean;
var
  mHistory: TAtlasFormUndoHistory;
begin
  Result := Active(ASurface, mHistory) and mHistory.CanRedo;
end;

function TAtlasDesignerUndoFlow.Restore(const ASurface: IAtlasDesignSurface; AIndex: Integer;
  out AOutcome: TAtlasUndoOutcome): Boolean;
var
  mHistory: TAtlasFormUndoHistory;
  mTarget: string;
  mApply: TAtlasDesignerUndoApply;
begin
  AOutcome := Default(TAtlasUndoOutcome);
  Result := Active(ASurface, mHistory) and (AIndex >= 0) and (AIndex < mHistory.Count);
  if not Result then
  begin
    Exit;
  end;
  mTarget := mHistory.State(AIndex).Text;
  mApply := TAtlasDesignerUndoApply.Create(ASurface, FReasons);
  FBusy := True;
  try
    try
      mApply.Run(TAtlasFormUndo.Plan(TAtlasDesignSurfaces.FormText(ASurface), mTarget), mTarget);
    finally
      try
        ASurface.Modified;
      finally
        // Der tatsächliche Stand gilt; was nicht herstellbar war, bleibt so auch beim nächsten Schritt.
        mHistory.MoveTo(AIndex, TAtlasDesignSurfaces.FormText(ASurface));
      end;
    end;
    AOutcome.Failures := mApply.Failures;
    AOutcome.MissingMethods := mApply.MissingMethods;
  finally
    // Auch wenn das Aufräumen selbst wirft: Bliebe FBusy stehen, erfassten Queue und Capture nichts mehr.
    FBusy := False;
    mApply.Free;
  end;
end;

procedure TAtlasDesignerUndoFlow.Reset(const ASurface: IAtlasDesignSurface);
var
  mHistory: TAtlasFormUndoHistory;
begin
  if Active(ASurface, mHistory) then
  begin
    mHistory.Clear;
    mHistory.Add(TAtlasDesignSurfaces.FormText(ASurface), '');
  end;
end;

function TAtlasDesignerUndoFlow.FormCount: Integer;
begin
  Result := FHistories.Count;
end;

{ TAtlasDesignerUndoFlowInstance }

procedure TAtlasDesignerUndoFlowInstance.ItemsChanged(const ASurface: IAtlasDesignSurface);
begin
  FImpl.ItemsChanged(ASurface);
end;

procedure TAtlasDesignerUndoFlowInstance.SelectionChanged(const ASurface: IAtlasDesignSurface);
begin
  FImpl.SelectionChanged(ASurface);
end;

procedure TAtlasDesignerUndoFlowInstance.Opened(const ASurface: IAtlasDesignSurface);
begin
  FImpl.Opened(ASurface);
end;

procedure TAtlasDesignerUndoFlowInstance.Closed(const ASurface: IAtlasDesignSurface);
begin
  FImpl.Closed(ASurface);
end;

procedure TAtlasDesignerUndoFlowInstance.Capture;
begin
  FImpl.Capture;
end;

function TAtlasDesignerUndoFlowInstance.Active(const ASurface: IAtlasDesignSurface;
  out AHistory: IAtlasFormUndoHistory): Boolean;
var
  mHistory: TAtlasFormUndoHistory;
begin
  Result := FImpl.Active(ASurface, mHistory);
  AHistory := nil;
  if Result then
  begin
    AHistory := TAtlasFormUndoHistoryInstance.Create(mHistory, False);
  end;
end;

function TAtlasDesignerUndoFlowInstance.CanUndo(const ASurface: IAtlasDesignSurface): Boolean;
begin
  Result := FImpl.CanUndo(ASurface);
end;

function TAtlasDesignerUndoFlowInstance.CanRedo(const ASurface: IAtlasDesignSurface): Boolean;
begin
  Result := FImpl.CanRedo(ASurface);
end;

function TAtlasDesignerUndoFlowInstance.Restore(const ASurface: IAtlasDesignSurface; AIndex: Integer;
  out AOutcome: TAtlasUndoOutcome): Boolean;
begin
  Result := FImpl.Restore(ASurface, AIndex, AOutcome);
end;

procedure TAtlasDesignerUndoFlowInstance.Reset(const ASurface: IAtlasDesignSurface);
begin
  FImpl.Reset(ASurface);
end;

function TAtlasDesignerUndoFlowInstance.FormCount: Integer;
begin
  Result := FImpl.FormCount;
end;

function TAtlasDesignerUndoFlowInstance.GetEnabled: Boolean;
begin
  Result := FImpl.Enabled;
end;

procedure TAtlasDesignerUndoFlowInstance.SetEnabled(const AValue: Boolean);
begin
  FImpl.Enabled := AValue;
end;

function TAtlasDesignerUndoFlowInstance.GetMaxSteps: Integer;
begin
  Result := FImpl.MaxSteps;
end;

procedure TAtlasDesignerUndoFlowInstance.SetMaxSteps(const AValue: Integer);
begin
  FImpl.MaxSteps := AValue;
end;

function TAtlasDesignerUndoFlowInstance.GetOnQueue: TProc;
begin
  Result := FImpl.OnQueue;
end;

procedure TAtlasDesignerUndoFlowInstance.SetOnQueue(const AValue: TProc);
begin
  FImpl.OnQueue := AValue;
end;

{ TAtlasUndoFlowsService }

function TAtlasUndoFlowsService.New(const AWords: TAtlasUndoWords;
  const AReasons: TAtlasUndoReasons): IAtlasDesignerUndoFlow;
begin
  Result := TAtlasDesignerUndoFlowInstance.Create(TAtlasDesignerUndoFlow.Create(AWords, AReasons), True);
end;

end.
