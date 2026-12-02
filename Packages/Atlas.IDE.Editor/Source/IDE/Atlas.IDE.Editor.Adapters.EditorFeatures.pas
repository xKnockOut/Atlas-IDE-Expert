unit Atlas.IDE.Editor.Adapters.EditorFeatures;

// Die Editor-Features, die die Sitzung des CodeInsight-Managers nutzen (#2935): Vervollständigung (#410),
// Parameter-Hint (#436), eigener Hover-Tooltip (#442), Inlay-Hints (#401) und Code Lens zur Testunit (#189).
// Composition.Sources legt sie an und meldet sie über die Verträge aus Atlas.IDE.Base.Foundation.CodeInsight an;
// die Editor-Anbindungen des Managers kennen nur die Anmeldungen. Vervollständigung und Parameter-Hint entstehen
// erst beim ersten Gebrauch. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.Core.Signature.Contract,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Completion.Editor,
  Atlas.IDE.Signature.Editor,
  Atlas.IDE.Hover.Editor,
  Atlas.IDE.InlayHints.Editor,
  Atlas.IDE.CodeInsight.Manager.Editors;

type
  /// <summary>Legt die Code Lens zur Testunit an (#189); ASession liefert die laufende Sitzung, ARun schickt
  /// Befehle an den Server. Der Aufrufer gibt das Objekt frei.</summary>
  TAtlasTestUnitLensFactory = reference to function(const ASession: TFunc<TLspSession>;
    const ARun: TAtlasLensCommandProc): TObject;

  /// <summary>Quellen und Aktionen der Editor-Features aus der Komposition.</summary>
  TAtlasEditorFeatureFactories = record
    NewCompletionSources: TAtlasCompletionSourcesFactory;
    NewSignatureSource: TFunc<TAtlasSessionFunc, IAtlasSignatureSource>;
    /// <summary>Code-Aktionen an der Schreibmarke öffnen (Klick auf die Marke „braucht kein Self“, #686).</summary>
    OpenCodeActions: TProc;
    /// <summary>Aktionen für ein nicht sichtbares Mitglied der Vervollständigung zur Wahl (#2108).</summary>
    OfferActions: TAtlasOfferActionsProc;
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
    FSignature: TAtlasEditorSignature;
    FHover: TAtlasEditorHover;
    FInlayHints: TAtlasEditorInlayHints;
    FTestUnitLens: TObject;
    procedure CreateHover;
    procedure CreateLenses;
    function NewCompletion: TAtlasEditorCompletion;
    function NewSignature: TAtlasEditorSignature;
  public
    /// <summary>Hover, Inlay-Hints und Code Lens anlegen.</summary>
    constructor Create(const AHooks: TAtlasCodeInsightEditorHooks; const AFactories: TAtlasEditorFeatureFactories);
    destructor Destroy; override;
    /// <summary>Vervollständigung, beim ersten Aufruf angelegt.</summary>
    function Completion: TAtlasEditorCompletion;
    /// <summary>Vervollständigung, wenn es sie schon gibt; sonst nil.</summary>
    function ExistingCompletion: TAtlasEditorCompletion;
    /// <summary>Parameter-Hint, beim ersten Aufruf angelegt.</summary>
    function Signature: TAtlasEditorSignature;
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

uses
  ToolsAPI,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Core.Modules.Registry;

/// <summary>Probleme an einer Stelle, wenn Base sie gerade anbietet (IAtlasProblemsAt).</summary>
function ProblemsAt(const AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasProblem>;
var
  mSource: IAtlasProblemsAt;
begin
  Result := nil;
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasProblemsAt, mSource) then
  begin
    Result := mSource.ProblemsAt(AFileName, ALine, ACharacter);
  end;
end;

{ TAtlasEditorFeatureSet }

constructor TAtlasEditorFeatureSet.Create(const AHooks: TAtlasCodeInsightEditorHooks;
  const AFactories: TAtlasEditorFeatureFactories);
begin
  inherited Create;
  FHooks := AHooks;
  FFactories := AFactories;
  CreateHover;
  CreateLenses;
end;

destructor TAtlasEditorFeatureSet.Destroy;
begin
  FreeAndNil(FInlayHints);
  FreeAndNil(FTestUnitLens);
  FreeAndNil(FHover);
  FreeAndNil(FSignature);
  FreeAndNil(FCompletion);
  inherited;
end;

procedure TAtlasEditorFeatureSet.CreateHover;
var
  mEnsure: TFunc<Boolean>;
  mRunning: TFunc<TLspSession>;
  mDiagnose: TProc<string>;
  mHandles: TFunc<string, Boolean>;
begin
  mEnsure := FHooks.EnsureSession;
  mRunning := FHooks.RunningSession;
  mDiagnose := FHooks.Diagnose;
  mHandles := FHooks.Handles;
  FHover := TAtlasEditorHover.Create(
    function: TLspSession
    begin
      Result := nil;
      if mEnsure() then
      begin
        Result := mRunning();
      end;
    end,
    procedure(const AMessage: string)
    begin
      mDiagnose(AMessage);
    end,
    function(const AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasProblem>
    begin
      Result := ProblemsAt(AFileName, ALine, ACharacter);
    end,
    function(const AFileName: string): Boolean
    begin
      Result := mHandles(AFileName);
    end);
end;

procedure TAtlasEditorFeatureSet.CreateLenses;
var
  mReady: TFunc<TLspSession>;
begin
  mReady := FHooks.ReadySession;
  // Code Lens fragt den Server im Hintergrund; der Hauptthread gibt nur den Textstand weiter.
  // Startet keinen Server: Inlay-Hints kommen erst, wenn er ohnehin läuft.
  FInlayHints := TAtlasEditorInlayHints.Create(
    function: TLspSession
    begin
      Result := mReady();
    end, FFactories.OpenCodeActions);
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
  mEditView: TFunc<IOTAEditView>;
begin
  mRunning := FHooks.RunningSession;
  mDiagnose := FHooks.Diagnose;
  mEditView := FHooks.EditView;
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
  Result.OnOpenSignature :=
    procedure
    begin
      Signature.Invoke(mEditView());
    end;
end;

function TAtlasEditorFeatureSet.NewSignature: TAtlasEditorSignature;
var
  mRunning: TFunc<TLspSession>;
  mDiagnose: TProc<string>;
begin
  mRunning := FHooks.RunningSession;
  mDiagnose := FHooks.Diagnose;
  Result := TAtlasEditorSignature.Create(
    FFactories.NewSignatureSource(
      function: TLspSession
      begin
        // Im Hauptthread beim Öffnen des Hints: nur eine laufende Sitzung, nie ein Start.
        Result := mRunning();
      end),
    function: Boolean
    begin
      Result := (FCompletion <> nil) and FCompletion.Visible;
    end,
    procedure(const AMessage: string)
    begin
      mDiagnose(AMessage);
    end);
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

function TAtlasEditorFeatureSet.Signature: TAtlasEditorSignature;
begin
  if FSignature = nil then
  begin
    FSignature := NewSignature;
  end;
  Result := FSignature;
end;

procedure TAtlasEditorFeatureSet.SessionClosing;
begin
  // Laufende Anfragen der Vervollständigung nutzen die Sitzung noch.
  if FCompletion <> nil then
  begin
    FCompletion.Shutdown;
  end;
  if FSignature <> nil then
  begin
    FSignature.Shutdown;
  end;
end;

procedure TAtlasEditorFeatureSet.SessionClosed;
begin
  // Hover-Anfragen halten die Sitzung als rohen Zeiger; nach Close kehren sie sofort zurück.
  if FHover <> nil then
  begin
    FHover.Shutdown;
  end;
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
