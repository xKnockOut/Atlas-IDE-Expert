unit Atlas.IDE.Editor.Adapters.EditorFeatures;

// Die Editor-Features, die die Sitzung des CodeInsight-Managers nutzen (#2935): Vervollständigung (#410),
// Parameter-Hint (#436), eigener Hover-Tooltip (#442), Inlay-Hints (#401) und Code Lens zur Testunit (#189).
// Composition.Sources legt sie an und meldet sie über die Verträge aus Atlas.IDE.Base.Foundation.CodeInsight an;
// die Editor-Anbindungen des Managers kennen nur die Anmeldungen. Hover, Parameter-Hint und Inlay-Hints legt die
// Komposition über Fabriken an (TAtlasEditorFeatureFactories); hier bleiben nur ihre Handgriffe. Vervollständigung und
// Parameter-Hint entstehen erst beim ersten Gebrauch. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Completion.Editor,
  Atlas.IDE.CodeInsight.Manager.Editors;

type
  /// <summary>Legt die Code Lens zur Testunit an (#189); ASession liefert die laufende Sitzung, ARun schickt
  /// Befehle an den Server. Der Aufrufer gibt das Objekt frei.</summary>
  TAtlasTestUnitLensFactory = reference to function(const ASession: TFunc<TLspSession>;
    const ARun: TAtlasLensCommandProc): TObject;

  /// <summary>Ein Editor-Feature, das die Komposition angelegt hat (Hover, Parameter-Hint, Inlay-Hints): nur seine
  /// Handgriffe, nicht die Klasse. Release = nil heißt: nicht angelegt.</summary>
  TAtlasEditorFeaturePart = record
    /// <summary>Am Editor öffnen (Parameter-Hint); nil, wenn das Feature nichts öffnet.</summary>
    Open: TFunc<Boolean>;
    /// <summary>Laufende Anfragen beenden, bevor die Sitzung wegfällt; nil, wenn nichts zu tun ist.</summary>
    Shutdown: TProc;
    /// <summary>Freigeben.</summary>
    Release: TProc;
  end;

  /// <summary>Legt ein Editor-Feature zur Sitzung AHooks an.</summary>
  TAtlasEditorPartFactory = reference to function(const AHooks: TAtlasCodeInsightEditorHooks):
    TAtlasEditorFeaturePart;
  /// <summary>Legt den Parameter-Hint an; ACompletionOpen: ist die Vervollständigung offen?</summary>
  TAtlasEditorSignatureFactory = reference to function(const AHooks: TAtlasCodeInsightEditorHooks;
    const ACompletionOpen: TFunc<Boolean>): TAtlasEditorFeaturePart;

  /// <summary>Quellen, Features und Aktionen der Editor-Features aus der Komposition.</summary>
  TAtlasEditorFeatureFactories = record
    NewCompletionSources: TAtlasCompletionSourcesFactory;
    NewSignature: TAtlasEditorSignatureFactory;
    NewHover: TAtlasEditorPartFactory;
    NewInlayHints: TAtlasEditorPartFactory;
    /// <summary>Aktionen für ein nicht sichtbares Mitglied der Vervollständigung zur Wahl (#2108).</summary>
    OfferActions: TAtlasOfferActionsProc;
    /// <summary>Überladung aus dem Detailpanel für den nächsten Parameter-Hint merken (#425).</summary>
    PreferOverload: TProc<string, Integer>;
    /// <summary>Code Lens zur Testunit (#189).</summary>
    NewTestUnitLens: TAtlasTestUnitLensFactory;
  end;

  /// <summary>Besitzt die Editor-Features einer Sitzung; Destroy gibt sie in der Reihenfolge frei, die der Abbau
  /// braucht (nach dem Zurücknehmen der Anmeldungen).</summary>
  TAtlasEditorFeatureSet = class
  private
    FHooks: TAtlasCodeInsightEditorHooks;
    FFactories: TAtlasEditorFeatureFactories;
    FCompletion: TAtlasEditorCompletion;
    FSignature: TAtlasEditorFeaturePart;
    FHover: TAtlasEditorFeaturePart;
    FInlayHints: TAtlasEditorFeaturePart;
    FTestUnitLens: TObject;
    procedure CreateLenses;
    function NewCompletion: TAtlasEditorCompletion;
    function CompletionOpen: TFunc<Boolean>;
  public
    /// <summary>Hover, Inlay-Hints und Code Lens anlegen.</summary>
    constructor Create(const AHooks: TAtlasCodeInsightEditorHooks; const AFactories: TAtlasEditorFeatureFactories);
    destructor Destroy; override;
    /// <summary>Vervollständigung, beim ersten Aufruf angelegt.</summary>
    function Completion: TAtlasEditorCompletion;
    /// <summary>Vervollständigung, wenn es sie schon gibt; sonst nil.</summary>
    function ExistingCompletion: TAtlasEditorCompletion;
    /// <summary>Parameter-Hint am Editor öffnen; beim ersten Aufruf angelegt.</summary>
    function OpenSignature: Boolean;
    /// <summary>Laufende Anfragen von Vervollständigung und Parameter-Hint beenden.</summary>
    procedure SessionClosing;
    /// <summary>Hover-Anfragen kehren sofort zurück.</summary>
    procedure SessionClosed;
  end;

  /// <summary>Ende der Sitzung an AClosing und AClosed weitergeben (IAtlasCodeInsightSessionClient).</summary>
  TAtlasSessionClientAdapter = class(TInterfacedObject, IAtlasCodeInsightSessionClient)
  private
    FClosing: TProc;
    FClosed: TProc;
  public
    constructor Create(const AClosing, AClosed: TProc);
    procedure SessionClosing;
    procedure SessionClosed;
  end;

implementation

/// <summary>Feature freigeben, wenn es angelegt ist.</summary>
procedure ReleasePart(var APart: TAtlasEditorFeaturePart);
var
  mRelease: TProc;
begin
  mRelease := APart.Release;
  APart := Default(TAtlasEditorFeaturePart);
  if Assigned(mRelease) then
  begin
    mRelease();
  end;
end;

/// <summary>Laufende Anfragen des Features beenden, wenn es angelegt ist.</summary>
procedure ShutdownPart(const APart: TAtlasEditorFeaturePart);
begin
  if Assigned(APart.Shutdown) then
  begin
    APart.Shutdown();
  end;
end;

{ TAtlasEditorFeatureSet }

constructor TAtlasEditorFeatureSet.Create(const AHooks: TAtlasCodeInsightEditorHooks;
  const AFactories: TAtlasEditorFeatureFactories);
begin
  inherited Create;
  FHooks := AHooks;
  FFactories := AFactories;
  FHover := FFactories.NewHover(FHooks);
  CreateLenses;
end;

destructor TAtlasEditorFeatureSet.Destroy;
begin
  ReleasePart(FInlayHints);
  FreeAndNil(FTestUnitLens);
  ReleasePart(FHover);
  ReleasePart(FSignature);
  FreeAndNil(FCompletion);
  inherited;
end;

procedure TAtlasEditorFeatureSet.CreateLenses;
var
  mReady: TFunc<TLspSession>;
begin
  mReady := FHooks.ReadySession;
  // Code Lens fragt den Server im Hintergrund; der Hauptthread gibt nur den Textstand weiter.
  // Startet keinen Server: Inlay-Hints kommen erst, wenn er ohnehin läuft.
  FInlayHints := FFactories.NewInlayHints(FHooks);
  // Code Lens zur Testunit (#189); startet ebenfalls keinen Server.
  FTestUnitLens := FFactories.NewTestUnitLens(
    function: TLspSession
    begin
      Result := mReady();
    end, FHooks.RunCommandAsync);
end;

function TAtlasEditorFeatureSet.NewCompletion: TAtlasEditorCompletion;
var
  mRunning: TFunc<TLspSession>;
  mDiagnose: TProc<string>;
begin
  mRunning := FHooks.RunningSession;
  mDiagnose := FHooks.Diagnose;
  Result := TAtlasEditorCompletion.Create(
    function: TLspSession
    begin
      // Aufgerufen im Zeitlimit-Arbeiter (#493): nur eine laufende Sitzung, nie ein Start.
      Result := mRunning();
    end,
    procedure(const AMessage: string)
    begin
      mDiagnose(AMessage);
    end,
    FFactories.NewCompletionSources);
  // Nach "Add(|)" den Parameter-Hint öffnen (#430).
  // Enter auf einem nicht sichtbaren Mitglied (#2108): dieselbe Auswahl wie Strg+.
  Result.OnOfferActions := FFactories.OfferActions;
  Result.OnPreferOverload := FFactories.PreferOverload;
  Result.OnOpenSignature :=
    procedure
    begin
      OpenSignature;
    end;
end;

function TAtlasEditorFeatureSet.CompletionOpen: TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := (FCompletion <> nil) and FCompletion.Visible;
    end;
end;

function TAtlasEditorFeatureSet.Completion: TAtlasEditorCompletion;
begin
  if FCompletion = nil then
  begin
    FCompletion := NewCompletion;
  end;
  Result := FCompletion;
end;

function TAtlasEditorFeatureSet.ExistingCompletion: TAtlasEditorCompletion;
begin
  Result := FCompletion;
end;

function TAtlasEditorFeatureSet.OpenSignature: Boolean;
begin
  if not Assigned(FSignature.Release) then
  begin
    FSignature := FFactories.NewSignature(FHooks, CompletionOpen());
  end;
  Result := FSignature.Open();
end;

procedure TAtlasEditorFeatureSet.SessionClosing;
begin
  // Laufende Anfragen der Vervollständigung nutzen die Sitzung noch.
  if FCompletion <> nil then
  begin
    FCompletion.Shutdown;
  end;
  ShutdownPart(FSignature);
end;

procedure TAtlasEditorFeatureSet.SessionClosed;
begin
  // Hover-Anfragen halten die Sitzung als rohen Zeiger; nach Close kehren sie sofort zurück.
  ShutdownPart(FHover);
end;

{ TAtlasSessionClientAdapter }

constructor TAtlasSessionClientAdapter.Create(const AClosing, AClosed: TProc);
begin
  inherited Create;
  FClosing := AClosing;
  FClosed := AClosed;
end;

procedure TAtlasSessionClientAdapter.SessionClosing;
begin
  FClosing();
end;

procedure TAtlasSessionClientAdapter.SessionClosed;
begin
  FClosed();
end;

end.
