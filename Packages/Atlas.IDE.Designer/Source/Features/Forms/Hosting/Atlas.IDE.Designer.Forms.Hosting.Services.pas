/// <summary>Dienste von Base für das Hosting des Features Forms (#3093).</summary>
/// <remarks>
/// Änderungen am Code (IAtlasCodeEdits), Dienste des Hosts (IAtlasHostServices: Statusfeld, Serveranfragen), Listen im
/// Ergebnisfenster (IAtlasResultsItems), die laufende Serversitzung, der Leerlauf-Wächter des Compilers und der
/// Papierkorb des Änderungsprotokolls. Werkzeuge und Fenster bekommen sie über TAtlasDesignerContext; das Hosting
/// kennt keine Unit von Base außer den Verträgen in Foundation. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Services;

interface

uses
  System.Types,
  System.SysUtils,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.HostServices,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Designer.Forms.Contract.Services;

type
  /// <summary>Liefert die Änderungen am Code von Base (nil, solange Base sie nicht anbietet).</summary>
  TAtlasDesignerCodeEditsSource = reference to function: IAtlasCodeEdits;
  /// <summary>Liefert die Dienste des Hosts (nil, solange Base sie nicht anbietet).</summary>
  TAtlasDesignerHostSource = reference to function: IAtlasHostServices;
  /// <summary>Liefert die Listen im Ergebnisfenster (nil, solange Base sie nicht anbietet).</summary>
  TAtlasDesignerResultsSource = reference to function: IAtlasResultsItems;
  /// <summary>Liefert die laufende Serversitzung (nil ohne Server).</summary>
  TAtlasDesignerSessionSource = reference to function: TLspSession;
  /// <summary>Legt einen Leerlauf-Wächter an.</summary>
  TAtlasDesignerIdleGateFactory = reference to function: IAtlasDesignerIdleGate;
  /// <summary>Legt eine Datei in den Papierkorb des Änderungsprotokolls.</summary>
  TAtlasDesignerRecycle = reference to procedure(const AFileName: string);

  /// <summary>Was die Shell dem Hosting reicht.</summary>
  TAtlasDesignerServices = record
    CodeEdits: TAtlasDesignerCodeEditsSource;
    Host: TAtlasDesignerHostSource;
    Results: TAtlasDesignerResultsSource;
    Session: TAtlasDesignerSessionSource;
    NewIdleGate: TAtlasDesignerIdleGateFactory;
    Recycle: TAtlasDesignerRecycle;
  end;

  /// <summary>Dienste von Base für Werkzeuge und Fenster; fehlt einer, geschieht nichts.</summary>
  TAtlasFormsServices = class
  private
    FServices: TAtlasDesignerServices;
    /// <summary>Änderungen am Code; nil ohne.</summary>
    function CodeEdits: IAtlasCodeEdits;
    /// <summary>Dienste des Hosts; nil ohne.</summary>
    function Host: IAtlasHostServices;
    /// <summary>Listen im Ergebnisfenster; nil ohne.</summary>
    function Results: IAtlasResultsItems;
  public
    /// <summary>Reicht AServices weiter; ein Eintrag darf nil sein.</summary>
    constructor Create(const AServices: TAtlasDesignerServices);
    /// <summary>Aktueller Text der Datei (offener Puffer, Stand des Designers, sonst Platte); '' ohne Dienst.
    /// </summary>
    function CurrentText(const AFileName: string): string;
    /// <summary>AEdit übernehmen; ohne Dienst mit Error.</summary>
    function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult;
    /// <summary>Offene Puffer und Formulare an die laufende Sitzung schicken.</summary>
    procedure SyncOpenBuffers;
    /// <summary>Laufende Serversitzung; nil ohne Server oder Dienst.</summary>
    function Session: TLspSession;
    /// <summary>Feld AId im Atlas-Statusfeld; leerer Text entfernt es. Ohne Dienst nichts.</summary>
    procedure SetStatusField(const AId, AText, AHint: string; const AOnClick: TProc<TPoint>);
    /// <summary>Anfrage AMethod im Hintergrund an den laufenden Server; ADone läuft im Hauptthread, solange AScope
    /// offen ist. False = nicht gestartet (auch ohne Dienst).</summary>
    function RunRequestAsync(const AScope: IAtlasModuleScope; const AMethod, AParamsJson: string;
      ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>; const ADone: TProc<string>): Boolean;
    /// <summary>AList im Ergebnisfenster zeigen; ohne Dienst nichts.</summary>
    procedure ShowItems(const AList: TAtlasResultsItemList);
    /// <summary>Aktionen der Liste von AOwner im Ergebnisfenster vergessen; ohne Dienst nichts.</summary>
    procedure ReleaseItems(const AOwner: string);
    /// <summary>Neuer Leerlauf-Wächter; ohne Dienst einer, der sofort ausführt.</summary>
    function NewIdleGate: IAtlasDesignerIdleGate;
    /// <summary>AFileName in den Papierkorb des Änderungsprotokolls legen.</summary>
    procedure Recycle(const AFileName: string);
  end;

implementation

const
  cUnavailable = 'Atlas is not ready.';

type
  /// <summary>Wächter ohne Base: immer Ruhe, Aufträge laufen sofort.</summary>
  TAtlasDesignerNoIdleGate = class(TInterfacedObject, IAtlasDesignerIdleGate)
  public
    procedure Run(const AProc: TProc);
    function Idle: Boolean;
  end;

{ TAtlasDesignerNoIdleGate }

procedure TAtlasDesignerNoIdleGate.Run(const AProc: TProc);
begin
  AProc();
end;

function TAtlasDesignerNoIdleGate.Idle: Boolean;
begin
  Result := True;
end;

{ TAtlasFormsServices }

function TAtlasFormsServices.CodeEdits: IAtlasCodeEdits;
begin
  Result := nil;
  if Assigned(FServices.CodeEdits) then
  begin
    Result := FServices.CodeEdits();
  end;
end;

function TAtlasFormsServices.Host: IAtlasHostServices;
begin
  Result := nil;
  if Assigned(FServices.Host) then
  begin
    Result := FServices.Host();
  end;
end;

function TAtlasFormsServices.Results: IAtlasResultsItems;
begin
  Result := nil;
  if Assigned(FServices.Results) then
  begin
    Result := FServices.Results();
  end;
end;

constructor TAtlasFormsServices.Create(const AServices: TAtlasDesignerServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TAtlasFormsServices.CurrentText(const AFileName: string): string;
var
  mEdits: IAtlasCodeEdits;
begin
  Result := '';
  mEdits := CodeEdits;
  if mEdits <> nil then
  begin
    Result := mEdits.CurrentText(AFileName);
  end;
end;

function TAtlasFormsServices.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
var
  mEdits: IAtlasCodeEdits;
begin
  mEdits := CodeEdits;
  if mEdits = nil then
  begin
    Result := Default(TAtlasWorkspaceEditResult);
    Result.Error := cUnavailable;
    Exit;
  end;
  Result := mEdits.Apply(AEdit, APolicy, AAction);
end;

procedure TAtlasFormsServices.SyncOpenBuffers;
var
  mEdits: IAtlasCodeEdits;
begin
  mEdits := CodeEdits;
  if mEdits <> nil then
  begin
    mEdits.SyncOpenBuffers;
  end;
end;

function TAtlasFormsServices.Session: TLspSession;
begin
  if not Assigned(FServices.Session) then
  begin
    Exit(nil);
  end;
  Result := FServices.Session();
end;

procedure TAtlasFormsServices.SetStatusField(const AId, AText, AHint: string; const AOnClick: TProc<TPoint>);
var
  mHost: IAtlasHostServices;
begin
  mHost := Host;
  if mHost <> nil then
  begin
    mHost.SetStatusField(AId, AText, AHint, AOnClick);
  end;
end;

function TAtlasFormsServices.RunRequestAsync(const AScope: IAtlasModuleScope; const AMethod,
  AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>; const ADone: TProc<string>): Boolean;
var
  mHost: IAtlasHostServices;
begin
  mHost := Host;
  Result := (mHost <> nil) and mHost.RunRequestAsync(AScope, AMethod, AParamsJson, ATimeoutMs, ACancelled, ADone);
end;

procedure TAtlasFormsServices.ShowItems(const AList: TAtlasResultsItemList);
var
  mResults: IAtlasResultsItems;
begin
  mResults := Results;
  if mResults <> nil then
  begin
    mResults.ShowItems(AList);
  end;
end;

procedure TAtlasFormsServices.ReleaseItems(const AOwner: string);
var
  mResults: IAtlasResultsItems;
begin
  mResults := Results;
  if mResults <> nil then
  begin
    mResults.ReleaseItems(AOwner);
  end;
end;

function TAtlasFormsServices.NewIdleGate: IAtlasDesignerIdleGate;
begin
  if Assigned(FServices.NewIdleGate) then
  begin
    Result := FServices.NewIdleGate();
    Exit;
  end;
  Result := TAtlasDesignerNoIdleGate.Create;
end;

procedure TAtlasFormsServices.Recycle(const AFileName: string);
begin
  if Assigned(FServices.Recycle) then
  begin
    FServices.Recycle(AFileName);
  end;
end;

end.
