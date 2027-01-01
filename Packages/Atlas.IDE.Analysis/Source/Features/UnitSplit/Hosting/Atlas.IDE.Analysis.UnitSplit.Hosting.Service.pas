/// <summary>„Unit aufteilen …“ in der IDE: Vorschlag beim Server holen, Dialog zeigen, neu rechnen und Änderung
/// anwenden.</summary>
/// <remarks>
/// „Unit aufteilen …“ (#2154, Stufe 2) in der IDE:
/// - Execute (Kontextmenü des Editors, Befehlspalette Atlas.SplitUnit, Code-Aktion „Unit aufteilen …“ des Servers):
///   offene Puffer an den Server, Vorschlag über atlas.server.splitUnit im Hintergrund, danach der modale Dialog
///   (Atlas.IDE.Analysis.UnitSplit.Hosting.Dialog).
/// - Jede Änderung im Dialog rechnet der Server neu (dieselbe Anfrage mit den Gruppen); eine ältere Antwort nach einer
///   neueren Änderung fällt weg, ebenso jede Antwort nach dem Schließen.
/// - „Vorschau …“: atlas.server.splitUnit.apply liefert den WorkspaceEdit (neue Units, Ausgangsunit, uses der
///   Verwender, .dpk/.dpr und .dproj); die Vorschau von IAtlasCodeEdits zeigt ihn, übernommen wird er als eine Aktion
///   (ein Rückgängig-Schritt).
/// - refactoring.splitUnit aus: Der Server lehnt ab, die Meldungsansicht nennt die Einstellung.
/// - Dienste (Befehl im Hintergrund, Protokoll, Änderungen am Code, Datei im Editor, Meldungen) reicht die Shell als
///   TAtlasUnitSplitServices herein und nimmt sie beim Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Analysis.UnitSplit.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.IDE.Analysis.UnitSplit.Contract;

type
  /// <summary>Ablauf „Unit aufteilen“ vom Vorschlag bis zum Anwenden; gehört der Shell.</summary>
  TAtlasIdeUnitSplit = class
  private
    FServices: TAtlasUnitSplitServices;
    /// <summary>Gilt, solange dieses Objekt lebt: Nachgereichtes und Antworten prüfen es.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Ein Lauf vom Vorschlag bis zum Anwenden; ein zweiter Aufruf solange tut nichts.</summary>
    FBusy: Boolean;
    /// <summary>Der offene Dialog oder nil.</summary>
    FDialog: TObject;
    FUri: string;
    FFileName: string;
    /// <summary>Zeigt AText über den Dienst Message; nichts ohne ihn.</summary>
    procedure Message(const AText: string);
    /// <summary>Schickt ACommand mit AArguments an den Server; False, wenn nicht gesendet.</summary>
    function Run(const ACommand, AArguments: string; const ADone: TProc<string>): Boolean;
    /// <summary>Vorschlag angekommen: zeigt den Dialog (über die Warteschlange) oder meldet „keine Antwort“; veraltete
    /// fallen weg.</summary>
    procedure ProposalArrived(ARequest: Integer; const AAnswer: string);
    /// <summary>Zeigt den modalen Dialog zum Vorschlag AModel und wendet bei mrOk die Gruppen an.</summary>
    procedure ShowDialog(const AModel: TAtlasUnitSplitModel);
    /// <summary>Lässt den Server die Zuordnung AModel neu rechnen; ältere Antworten fallen dann weg.</summary>
    procedure Recalculate(const AModel: TAtlasUnitSplitModel);
    /// <summary>Neu gerechnete Zuordnung angekommen: reicht sie an den offenen Dialog; veraltete fallen weg.</summary>
    procedure RecalculationArrived(ARequest: Integer; const AAnswer: string);
    /// <summary>Fragt atlas.server.splitUnit.apply nach der Änderung für die Gruppen aus AModel.</summary>
    procedure ApplyGroups(const AModel: TAtlasUnitSplitModel);
    /// <summary>Änderung angekommen: wendet den WorkspaceEdit an und meldet Warnungen und Ergebnis; veraltete fallen
    /// weg.</summary>
    procedure EditArrived(ARequest: Integer; const AModel: TAtlasUnitSplitModel; const AAnswer: string);
  public
    /// <summary>AServices: Server, Protokoll, Änderungen am Code und Meldungen von Base.</summary>
    constructor Create(const AServices: TAtlasUnitSplitServices);
    /// <summary>Verwirft laufende Antworten und schließt einen offenen Dialog.</summary>
    destructor Destroy; override;
    /// <summary>Die Absicherung „Unit aufteilen“ hat nicht ausgelöst.</summary>
    class function Enabled: Boolean; static;
    /// <summary>Vorschlag für die Unit im Editor holen und den Dialog zeigen.</summary>
    procedure Execute;
  end;

implementation

uses
  System.UITypes,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Analysis.UnitSplit.Hosting.Dialog,
  Atlas.IDE.Analysis.UnitSplit.Hosting.Texts;

const
  /// <summary>Der Server bricht nach vier Fünfteln von requestTimeoutMs selbst ab; das hier ist nur die Grenze
  /// für eine hängende Verbindung.</summary>
  cTimeoutMs = 120000;

/// <summary>Antwort von atlas.server.splitUnit.apply: Änderung, Warnungen und Zahl der neuen Dateien; False ohne
/// lesbare Antwort.</summary>
function ReadEdit(const AAnswer: string; out AEdit: TLspWorkspaceEdit; out AWarnings: TArray<string>;
  out AFiles: Integer): Boolean;
var
  mRoot: TJSONValue;
begin
  AEdit := Default(TLspWorkspaceEdit);
  AWarnings := nil;
  AFiles := 0;
  mRoot := nil;
  if AAnswer <> '' then
  begin
    mRoot := TJSONValue.ParseJSONValue(AAnswer);
  end;
  try
    Result := mRoot is TJSONObject;
    if Result then
    begin
      AEdit := TLspWorkspaceEditReader.FromJson(TJSONObject(mRoot).GetValue('edit'));
      AWarnings := TJsonRead.Strings(TJSONObject(mRoot), 'warnings');
      AFiles := Length(TJsonRead.Strings(TJSONObject(mRoot), 'files'));
    end;
  finally
    mRoot.Free;
  end;
end;

{ TAtlasIdeUnitSplit }

procedure TAtlasIdeUnitSplit.Message(const AText: string);
begin
  TAtlasCalls.Send(FServices.Message, AText);
end;

function TAtlasIdeUnitSplit.Run(const ACommand, AArguments: string; const ADone: TProc<string>): Boolean;
begin
  Result := Assigned(FServices.Run) and FServices.Run(ACommand, AArguments, cTimeoutMs, ADone);
end;

procedure TAtlasIdeUnitSplit.Execute;
var
  mAlive: IAtlasRequestAlive;
  mRequest: Integer;
begin
  mAlive := FAlive;
  if not Enabled or FBusy then
  begin
    Exit;
  end;
  FFileName := '';
  if Assigned(FServices.ActiveFile) then
  begin
    FFileName := FServices.ActiveFile();
  end;
  if FFileName = '' then
  begin
    Message(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNoUnit));
    Exit;
  end;
  if FServices.CodeEdits = nil then
  begin
    Message(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNoCodeEdits));
    Exit;
  end;
  FUri := TLspSession.PathToUri(FFileName);
  // Der Server rechnet mit dem Stand im Editor, nicht mit dem auf der Platte.
  FServices.CodeEdits.SyncOpenBuffers;
  Inc(FRequest);
  mRequest := FRequest;
  FBusy := True;
  if not Run(cAtlasUnitSplitCommand, FServices.Protocol.Arguments(FUri, Default(TAtlasUnitSplitModel), False),
    procedure(AAnswer: string)
    begin
      if mAlive.Alive then
      begin
        ProposalArrived(mRequest, AAnswer);
      end;
    end) then
  begin
    FBusy := False;
    Message(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNoServer));
  end;
end;

procedure TAtlasIdeUnitSplit.ProposalArrived(ARequest: Integer; const AAnswer: string);
var
  mAlive: IAtlasRequestAlive;
  mModel: TAtlasUnitSplitModel;
begin
  mAlive := FAlive;
  if ARequest <> FRequest then
  begin
    Exit;
  end;
  if (AAnswer = '') or not FServices.Protocol.Parse(AAnswer, mModel) then
  begin
    FBusy := False;
    Message(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNoAnswer));
    Exit;
  end;
  // Modal erst nach der Antwort: nicht im Rückruf des Servers selbst.
  TAtlasMainThread.ForceQueue(TAtlasFeature.UnitSplit,
    procedure
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      if ARequest = FRequest then
      begin
        ShowDialog(mModel);
      end
      else
      begin
        FBusy := False;
      end;
    end);
end;

procedure TAtlasIdeUnitSplit.ShowDialog(const AModel: TAtlasUnitSplitModel);
var
  mDialog: TAtlasUnitSplitDialog;
  mRecalculate: TAtlasUnitSplitRecalculate;
  mResult: TModalResult;
  mModel: TAtlasUnitSplitModel;
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  mDialog := TAtlasUnitSplitDialog.CreateDialog(nil, FServices.Protocol, AModel);
  try
    mRecalculate := Recalculate;
    mDialog.OnRecalculate := mRecalculate;
    FDialog := mDialog;
    try
      mResult := mDialog.ShowModal;
    finally
      // Beim Entladen gibt es dieses Objekt nicht mehr, der Dialog läuft nur noch aus.
      if mAlive.Alive then
      begin
        FDialog := nil;
        // Antworten zum Dialog fallen jetzt weg.
        Inc(FRequest);
      end;
    end;
    mModel := mDialog.Model;
  finally
    mDialog.Free;
  end;
  if not mAlive.Alive then
  begin
    Exit;
  end;
  if mResult <> mrOk then
  begin
    FBusy := False;
    Exit;
  end;
  ApplyGroups(mModel);
end;

procedure TAtlasIdeUnitSplit.Recalculate(const AModel: TAtlasUnitSplitModel);
var
  mAlive: IAtlasRequestAlive;
  mRequest: Integer;
begin
  mAlive := FAlive;
  Inc(FRequest);
  mRequest := FRequest;
  if not Run(cAtlasUnitSplitCommand, FServices.Protocol.Arguments(FUri, AModel, True),
    procedure(AAnswer: string)
    begin
      if mAlive.Alive then
      begin
        RecalculationArrived(mRequest, AAnswer);
      end;
    end) and (FDialog <> nil) then
  begin
    TAtlasUnitSplitDialog(FDialog).ShowError(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNoServer));
  end;
end;

procedure TAtlasIdeUnitSplit.RecalculationArrived(ARequest: Integer; const AAnswer: string);
var
  mModel: TAtlasUnitSplitModel;
begin
  if (ARequest <> FRequest) or (FDialog = nil) then
  begin
    Exit;
  end;
  if (AAnswer = '') or not FServices.Protocol.Parse(AAnswer, mModel) then
  begin
    TAtlasUnitSplitDialog(FDialog).ShowError(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNoAnswer));
    Exit;
  end;
  TAtlasUnitSplitDialog(FDialog).ShowModel(mModel);
end;

procedure TAtlasIdeUnitSplit.ApplyGroups(const AModel: TAtlasUnitSplitModel);
var
  mAlive: IAtlasRequestAlive;
  mRequest: Integer;
begin
  mAlive := FAlive;
  Inc(FRequest);
  mRequest := FRequest;
  if not Run(cAtlasUnitSplitApplyCommand, FServices.Protocol.Arguments(FUri, AModel, True),
    procedure(AAnswer: string)
    begin
      if mAlive.Alive then
      begin
        EditArrived(mRequest, AModel, AAnswer);
      end;
    end) then
  begin
    FBusy := False;
    Message(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNoServer));
  end;
end;

procedure TAtlasIdeUnitSplit.EditArrived(ARequest: Integer; const AModel: TAtlasUnitSplitModel;
  const AAnswer: string);
var
  mEdit: TLspWorkspaceEdit;
  mWarnings: TArray<string>;
  mWarning, mHint: string;
  mOutcome: TAtlasWorkspaceEditResult;
  mFiles: Integer;
  mAlive: IAtlasRequestAlive;
  mCodeEdits: IAtlasCodeEdits;
begin
  mAlive := FAlive;
  mCodeEdits := FServices.CodeEdits;
  if ARequest <> FRequest then
  begin
    Exit;
  end;
  FBusy := False;
  if not ReadEdit(AAnswer, mEdit, mWarnings, mFiles) or mEdit.IsEmpty then
  begin
    Message(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNoAnswer));
    Exit;
  end;
  for mWarning in mWarnings do
  begin
    Message(TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitServerWarning, [mWarning]));
  end;
  mHint := TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitPreviewHint,
    [mFiles, mEdit.EditCount, Length(mEdit.Files)]);
  // Die Vorschau ist modal: Wird das Modul solange entladen, gibt es dieses Objekt danach nicht mehr.
  if (mCodeEdits = nil) or not mCodeEdits.Confirm(
    TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitTitle, [AModel.UnitName]), mHint,
    TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitApply), mEdit) or not mAlive.Alive then
  begin
    Exit;
  end;
  mOutcome := mCodeEdits.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitTitle, [AModel.UnitName]));
  if mOutcome.Error <> '' then
  begin
    Message(TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitFailed, [mOutcome.Error]));
    Exit;
  end;
  Message(TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitDone, [AModel.UnitName, Length(AModel.Groups)]));
end;

constructor TAtlasIdeUnitSplit.Create(const AServices: TAtlasUnitSplitServices);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FServices := AServices;
end;

destructor TAtlasIdeUnitSplit.Destroy;
begin
  // Antworten, die noch unterwegs sind, fallen weg; ein offener Dialog schließt ohne Anwenden.
  FAlive.Kill;
  if FDialog <> nil then
  begin
    TAtlasUnitSplitDialog(FDialog).OnRecalculate := nil;
    TAtlasUnitSplitDialog(FDialog).ModalResult := mrCancel;
  end;
  inherited Destroy;
end;

class function TAtlasIdeUnitSplit.Enabled: Boolean;
begin
  Result := not TAtlasGuard.Disabled(TAtlasFeature.UnitSplit);
end;

end.
