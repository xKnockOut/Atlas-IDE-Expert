/// <summary>Dienste von Base für das Hosting des Features Forms.</summary>
/// <remarks>
/// Dienste von Base für das Hosting des Features Forms (#3093): Änderungen am Code (IAtlasCodeEdits), Dienste des
/// Hosts (IAtlasHostServices: Statusfeld, Serveranfragen), Listen im Ergebnisfenster (IAtlasResultsItems), die
/// laufende Serversitzung, der Leerlauf-Wächter des Compilers und der Papierkorb des Änderungsprotokolls. Die Shell
/// setzt sie mit Use beim Anmelden des Moduls und nimmt sie beim Abmelden zurück (Modulregel 3); das Hosting kennt
/// keine Unit von Base außer den Verträgen in Foundation. Nur im Hauptthread.</remarks>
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

  /// <summary>Zugang des Hostings zu den Diensten; ohne Dienst (vor dem Anmelden, nach dem Abmelden) geschieht
  /// nichts.</summary>
  TAtlasFormsServices = class
  private class var
    FServices: TAtlasDesignerServices;
    /// <summary>Änderungen am Code; nil ohne.</summary>
    class function CodeEdits: IAtlasCodeEdits; static;
    /// <summary>Dienste des Hosts; nil ohne.</summary>
    class function Host: IAtlasHostServices; static;
    /// <summary>Listen im Ergebnisfenster; nil ohne.</summary>
    class function Results: IAtlasResultsItems; static;
  public
    /// <summary>Übernimmt die Dienste AServices.</summary>
    class procedure Use(const AServices: TAtlasDesignerServices); static;
    /// <summary>Aktueller Text der Datei (offener Puffer, Stand des Designers, sonst Platte); '' ohne Dienst.
    /// </summary>
    class function CurrentText(const AFileName: string): string; static;
    /// <summary>AEdit übernehmen; ohne Dienst mit Error.</summary>
    class function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult; static;
    /// <summary>Offene Puffer und Formulare an die laufende Sitzung schicken.</summary>
    class procedure SyncOpenBuffers; static;
    /// <summary>Laufende Serversitzung; nil ohne Server oder Dienst.</summary>
    class function Session: TLspSession; static;
    /// <summary>Feld AId im Atlas-Statusfeld; leerer Text entfernt es. Ohne Dienst nichts.</summary>
    class procedure SetStatusField(const AId, AText, AHint: string; const AOnClick: TProc<TPoint>); static;
    /// <summary>Anfrage AMethod im Hintergrund an den laufenden Server; ADone läuft im Hauptthread, solange AScope
    /// offen ist. False = nicht gestartet (auch ohne Dienst).</summary>
    class function RunRequestAsync(const AScope: IAtlasModuleScope; const AMethod, AParamsJson: string;
      ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>; const ADone: TProc<string>): Boolean; static;
    /// <summary>AList im Ergebnisfenster zeigen; ohne Dienst nichts.</summary>
    class procedure ShowItems(const AList: TAtlasResultsItemList); static;
    /// <summary>Aktionen der Liste von AOwner im Ergebnisfenster vergessen; ohne Dienst nichts.</summary>
    class procedure ReleaseItems(const AOwner: string); static;
    /// <summary>Neuer Leerlauf-Wächter; ohne Dienst einer, der sofort ausführt.</summary>
    class function NewIdleGate: IAtlasDesignerIdleGate; static;
    /// <summary>AFileName in den Papierkorb des Änderungsprotokolls legen.</summary>
    class procedure Recycle(const AFileName: string); static;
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

class function TAtlasFormsServices.CodeEdits: IAtlasCodeEdits;
begin
  Result := nil;
  if Assigned(FServices.CodeEdits) then
  begin
    Result := FServices.CodeEdits();
  end;
end;

class function TAtlasFormsServices.Host: IAtlasHostServices;
begin
  Result := nil;
  if Assigned(FServices.Host) then
  begin
    Result := FServices.Host();
  end;
end;

class function TAtlasFormsServices.Results: IAtlasResultsItems;
begin
  Result := nil;
  if Assigned(FServices.Results) then
  begin
    Result := FServices.Results();
  end;
end;

class procedure TAtlasFormsServices.Use(const AServices: TAtlasDesignerServices);
begin
  FServices := AServices;
end;

class function TAtlasFormsServices.CurrentText(const AFileName: string): string;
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

class function TAtlasFormsServices.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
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

class procedure TAtlasFormsServices.SyncOpenBuffers;
var
  mEdits: IAtlasCodeEdits;
begin
  mEdits := CodeEdits;
  if mEdits <> nil then
  begin
    mEdits.SyncOpenBuffers;
  end;
end;

class function TAtlasFormsServices.Session: TLspSession;
begin
  if not Assigned(FServices.Session) then
  begin
    Exit(nil);
  end;
  Result := FServices.Session();
end;

class procedure TAtlasFormsServices.SetStatusField(const AId, AText, AHint: string; const AOnClick: TProc<TPoint>);
var
  mHost: IAtlasHostServices;
begin
  mHost := Host;
  if mHost <> nil then
  begin
    mHost.SetStatusField(AId, AText, AHint, AOnClick);
  end;
end;

class function TAtlasFormsServices.RunRequestAsync(const AScope: IAtlasModuleScope; const AMethod,
  AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>; const ADone: TProc<string>): Boolean;
var
  mHost: IAtlasHostServices;
begin
  mHost := Host;
  Result := (mHost <> nil) and mHost.RunRequestAsync(AScope, AMethod, AParamsJson, ATimeoutMs, ACancelled, ADone);
end;

class procedure TAtlasFormsServices.ShowItems(const AList: TAtlasResultsItemList);
var
  mResults: IAtlasResultsItems;
begin
  mResults := Results;
  if mResults <> nil then
  begin
    mResults.ShowItems(AList);
  end;
end;

class procedure TAtlasFormsServices.ReleaseItems(const AOwner: string);
var
  mResults: IAtlasResultsItems;
begin
  mResults := Results;
  if mResults <> nil then
  begin
    mResults.ReleaseItems(AOwner);
  end;
end;

class function TAtlasFormsServices.NewIdleGate: IAtlasDesignerIdleGate;
begin
  if Assigned(FServices.NewIdleGate) then
  begin
    Result := FServices.NewIdleGate();
    Exit;
  end;
  Result := TAtlasDesignerNoIdleGate.Create;
end;

class procedure TAtlasFormsServices.Recycle(const AFileName: string);
begin
  if Assigned(FServices.Recycle) then
  begin
    FServices.Recycle(AFileName);
  end;
end;

end.
