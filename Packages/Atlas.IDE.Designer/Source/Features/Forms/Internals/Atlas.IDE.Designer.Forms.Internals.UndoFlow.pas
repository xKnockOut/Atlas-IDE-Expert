/// <summary>Ablauf von Rückgängig im Formular-Designer, ohne VCL und Open Tools API: Erfassen, Verlauf, Zurückladen
/// (#1887).</summary>
/// <remarks>
/// Die IDE-Schicht (TAtlasIdeDesignerUndo) reicht die Benachrichtigungen des Designers als TAtlasDesignSurfaceListener
/// herein und reiht das Erfassen ein.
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
unit Atlas.IDE.Designer.Forms.Internals.UndoFlow;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Atlas.Text.TestSeam,
  Atlas.IDE.Designer.Forms.Contract.Undo,
  Atlas.IDE.Designer.Forms.Contract.UndoApply,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.IDE.Designer.Forms.Internals.Surface,
  Atlas.IDE.Designer.Forms.Contract.UndoFlow;

type
  TAtlasDesignerUndoFlow = class(TAtlasDesignSurfaceListener, IAtlasDesignerUndoFlow)
  private
    /// <summary>Verlauf je Formular (Wurzelkomponente im Designer).</summary>
    FHistories: TDictionary<TComponent, IAtlasFormUndoHistory>;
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
    function HistoryOf(ARoot: TComponent): IAtlasFormUndoHistory;
    /// <inheritdoc/>
    procedure SetEnabled(const AValue: Boolean);
    /// <inheritdoc/>
    function GetEnabled: Boolean;
    /// <inheritdoc/>
    function GetMaxSteps: Integer;
    /// <inheritdoc/>
    procedure SetMaxSteps(const AValue: Integer);
    /// <inheritdoc/>
    function GetOnQueue: TProc;
    /// <inheritdoc/>
    procedure SetOnQueue(const AValue: TProc);
  public
    /// <summary>AWords: Texte der Schritte, AReasons: Gründe beim Zurückladen.</summary>
    constructor Create(const AWords: TAtlasUndoWords; const AReasons: TAtlasUndoReasons);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure ItemsChanged(const ASurface: IAtlasDesignSurface); override;
    /// <inheritdoc/>
    procedure SelectionChanged(const ASurface: IAtlasDesignSurface); override;
    /// <inheritdoc/>
    procedure Opened(const ASurface: IAtlasDesignSurface); override;
    /// <inheritdoc/>
    procedure Closed(const ASurface: IAtlasDesignSurface); override;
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
    /// <summary>Anzahl der Formulare mit Verlauf (für Tests).</summary>
    [TestSeam]
    function FormCount: Integer;
    /// <inheritdoc/>
    property Enabled: Boolean read GetEnabled write SetEnabled;
    /// <inheritdoc/>
    property MaxSteps: Integer read GetMaxSteps write SetMaxSteps;
    /// <inheritdoc/>
    property OnQueue: TProc read GetOnQueue write SetOnQueue;
  end;

  /// <summary>IAtlasUndoFlows über die Klassen dieser Unit.</summary>
  TAtlasUndoFlows = class(TInterfacedObject, IAtlasUndoFlows)
  public
    /// <inheritdoc/>
    function New(const AWords: TAtlasUndoWords; const AReasons: TAtlasUndoReasons): IAtlasDesignerUndoFlow;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Internals.Undo,
  Atlas.IDE.Designer.Forms.Internals.UndoApply;

const
  cDefaultSteps = 50;

{ TAtlasDesignerUndoFlow }

constructor TAtlasDesignerUndoFlow.Create(const AWords: TAtlasUndoWords; const AReasons: TAtlasUndoReasons);
begin
  inherited Create;
  FHistories := TDictionary<TComponent, IAtlasFormUndoHistory>.Create;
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

procedure TAtlasDesignerUndoFlow.SetEnabled(const AValue: Boolean);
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
  mHistory: IAtlasFormUndoHistory;
  mText, mCaption: string;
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
    Exit;
  end;
  mCaption := TAtlasFormUndo.Describe(mHistory.State(mHistory.Index).Text, mText, FWords);
  if mCaption <> '' then
  begin
    mHistory.Add(mText, mCaption);
  end
  else
  begin
    // Nur Reihenfolge oder Hilfswerte anders: kein Schritt, aber der nächste vergleicht mit dem heutigen Stand.
    mHistory.MoveTo(mHistory.Index, mText);
  end;
end;

function TAtlasDesignerUndoFlow.HistoryOf(ARoot: TComponent): IAtlasFormUndoHistory;
begin
  if not FHistories.TryGetValue(ARoot, Result) then
  begin
    Result := TAtlasFormUndoHistory.Create(FMaxSteps);
    FHistories.Add(ARoot, Result);
  end;
end;

function TAtlasDesignerUndoFlow.Active(const ASurface: IAtlasDesignSurface;
  out AHistory: IAtlasFormUndoHistory): Boolean;
var
  mHistory: IAtlasFormUndoHistory;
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
  mHistory: IAtlasFormUndoHistory;
begin
  Result := Active(ASurface, mHistory) and mHistory.CanUndo;
end;

function TAtlasDesignerUndoFlow.CanRedo(const ASurface: IAtlasDesignSurface): Boolean;
var
  mHistory: IAtlasFormUndoHistory;
begin
  Result := Active(ASurface, mHistory) and mHistory.CanRedo;
end;

function TAtlasDesignerUndoFlow.Restore(const ASurface: IAtlasDesignSurface; AIndex: Integer;
  out AOutcome: TAtlasUndoOutcome): Boolean;
var
  mHistory: IAtlasFormUndoHistory;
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
  mHistory: IAtlasFormUndoHistory;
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

function TAtlasDesignerUndoFlow.GetEnabled: Boolean;
begin
  Result := FEnabled;
end;

function TAtlasDesignerUndoFlow.GetMaxSteps: Integer;
begin
  Result := FMaxSteps;
end;

procedure TAtlasDesignerUndoFlow.SetMaxSteps(const AValue: Integer);
begin
  FMaxSteps := AValue;
end;

function TAtlasDesignerUndoFlow.GetOnQueue: TProc;
begin
  Result := FOnQueue;
end;

procedure TAtlasDesignerUndoFlow.SetOnQueue(const AValue: TProc);
begin
  FOnQueue := AValue;
end;

{ TAtlasUndoFlows }

function TAtlasUndoFlows.New(const AWords: TAtlasUndoWords;
  const AReasons: TAtlasUndoReasons): IAtlasDesignerUndoFlow;
begin
  Result := TAtlasDesignerUndoFlow.Create(AWords, AReasons);
end;

end.
