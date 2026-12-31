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
  Atlas.IDE.Analysis.UnitSplit.Contract;

type
  TAtlasIdeUnitSplit = class
  private class var
    FServices: TAtlasUnitSplitServices;
    FInstalled: Boolean;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Ein Lauf vom Vorschlag bis zum Anwenden; ein zweiter Aufruf solange tut nichts.</summary>
    FBusy: Boolean;
    /// <summary>Der offene Dialog oder nil.</summary>
    FDialog: TObject;
    FUri: string;
    FFileName: string;
  private
    /// <summary>Zeigt AText über den Dienst Message, solange der Dienst eingerichtet ist.</summary>
    class procedure Message(const AText: string); static;
    /// <summary>Schickt ACommand mit AArguments an den Server; False, wenn nicht eingerichtet oder nicht
    /// gesendet.</summary>
    class function Run(const ACommand, AArguments: string; const ADone: TProc<string>): Boolean; static;
    /// <summary>Vorschlag angekommen: zeigt den Dialog (über die Warteschlange) oder meldet „keine Antwort“; veraltete
    /// fallen weg.</summary>
    class procedure ProposalArrived(ARequest: Integer; const AAnswer: string); static;
    /// <summary>Zeigt den modalen Dialog zum Vorschlag AModel und wendet bei mrOk die Gruppen an.</summary>
    class procedure ShowDialog(const AModel: TAtlasUnitSplitModel); static;
    /// <summary>Lässt den Server die Zuordnung AModel neu rechnen; ältere Antworten fallen dann weg.</summary>
    class procedure Recalculate(const AModel: TAtlasUnitSplitModel); static;
    /// <summary>Neu gerechnete Zuordnung angekommen: reicht sie an den offenen Dialog; veraltete fallen weg.</summary>
    class procedure RecalculationArrived(ARequest: Integer; const AAnswer: string); static;
    /// <summary>Fragt atlas.server.splitUnit.apply nach der Änderung für die Gruppen aus AModel.</summary>
    class procedure ApplyGroups(const AModel: TAtlasUnitSplitModel); static;
    /// <summary>Änderung angekommen: wendet den WorkspaceEdit an und meldet Warnungen und Ergebnis; veraltete fallen
    /// weg.</summary>
    class procedure EditArrived(ARequest: Integer; const AModel: TAtlasUnitSplitModel; const AAnswer: string); static;
  public
    /// <summary>Richtet den Dienst mit den Diensten AServices ein.</summary>
    class procedure Install(const AServices: TAtlasUnitSplitServices); static;
    /// <summary>Löst die Dienste, verwirft laufende Antworten und schließt einen offenen Dialog.</summary>
    class procedure Uninstall; static;
    /// <summary>Die Absicherung „Unit aufteilen“ hat nicht ausgelöst.</summary>
    class function Enabled: Boolean; static;
    /// <summary>Vorschlag für die Unit im Editor holen und den Dialog zeigen.</summary>
    class procedure Execute; static;
  end;

implementation

uses
  System.UITypes,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json,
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

class procedure TAtlasIdeUnitSplit.Message(const AText: string);
begin
  // Ohne Meldungsansicht (Abbau läuft) bleibt die Meldung still.
  if FInstalled and Assigned(FServices.Message) then
  begin
    FServices.Message(AText);
  end;
end;

class function TAtlasIdeUnitSplit.Run(const ACommand, AArguments: string; const ADone: TProc<string>): Boolean;
begin
  Result := FInstalled and Assigned(FServices.Run) and FServices.Run(ACommand, AArguments, cTimeoutMs, ADone);
end;

class procedure TAtlasIdeUnitSplit.Execute;
var
  mRequest: Integer;
begin
  if not FInstalled or not Enabled or FBusy then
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
      ProposalArrived(mRequest, AAnswer);
    end) then
  begin
    FBusy := False;
    Message(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNoServer));
  end;
end;

class procedure TAtlasIdeUnitSplit.ProposalArrived(ARequest: Integer; const AAnswer: string);
var
  mModel: TAtlasUnitSplitModel;
begin
  if not FInstalled or (ARequest <> FRequest) then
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
      if FInstalled and (ARequest = FRequest) then
      begin
        ShowDialog(mModel);
      end
      else
      begin
        FBusy := False;
      end;
    end);
end;

class procedure TAtlasIdeUnitSplit.ShowDialog(const AModel: TAtlasUnitSplitModel);
var
  mDialog: TAtlasUnitSplitDialog;
  mRecalculate: TAtlasUnitSplitRecalculate;
  mResult: TModalResult;
  mModel: TAtlasUnitSplitModel;
begin
  mDialog := TAtlasUnitSplitDialog.CreateDialog(nil, FServices.Protocol, AModel);
  try
    mRecalculate := Recalculate;
    mDialog.OnRecalculate := mRecalculate;
    FDialog := mDialog;
    try
      mResult := mDialog.ShowModal;
    finally
      FDialog := nil;
      // Antworten zum Dialog fallen jetzt weg.
      Inc(FRequest);
    end;
    mModel := mDialog.Model;
  finally
    mDialog.Free;
  end;
  if (mResult <> mrOk) or not FInstalled then
  begin
    FBusy := False;
    Exit;
  end;
  ApplyGroups(mModel);
end;

class procedure TAtlasIdeUnitSplit.Recalculate(const AModel: TAtlasUnitSplitModel);
var
  mRequest: Integer;
begin
  if not FInstalled then
  begin
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  if not Run(cAtlasUnitSplitCommand, FServices.Protocol.Arguments(FUri, AModel, True),
    procedure(AAnswer: string)
    begin
      RecalculationArrived(mRequest, AAnswer);
    end) and (FDialog <> nil) then
  begin
    TAtlasUnitSplitDialog(FDialog).ShowError(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNoServer));
  end;
end;

class procedure TAtlasIdeUnitSplit.RecalculationArrived(ARequest: Integer; const AAnswer: string);
var
  mModel: TAtlasUnitSplitModel;
begin
  if not FInstalled or (ARequest <> FRequest) or (FDialog = nil) then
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

class procedure TAtlasIdeUnitSplit.ApplyGroups(const AModel: TAtlasUnitSplitModel);
var
  mRequest: Integer;
begin
  Inc(FRequest);
  mRequest := FRequest;
  if not Run(cAtlasUnitSplitApplyCommand, FServices.Protocol.Arguments(FUri, AModel, True),
    procedure(AAnswer: string)
    begin
      EditArrived(mRequest, AModel, AAnswer);
    end) then
  begin
    FBusy := False;
    Message(TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitNoServer));
  end;
end;

class procedure TAtlasIdeUnitSplit.EditArrived(ARequest: Integer; const AModel: TAtlasUnitSplitModel;
  const AAnswer: string);
var
  mEdit: TLspWorkspaceEdit;
  mWarnings: TArray<string>;
  mWarning, mHint: string;
  mOutcome: TAtlasWorkspaceEditResult;
  mFiles: Integer;
begin
  if not FInstalled or (ARequest <> FRequest) then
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
  if (FServices.CodeEdits = nil) or not FServices.CodeEdits.Confirm(
    TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitTitle, [AModel.UnitName]), mHint,
    TAtlasUnitSplitStrings.Text(TAtlasUnitSplitTextId.UnitSplitApply), mEdit) then
  begin
    Exit;
  end;
  mOutcome := FServices.CodeEdits.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitTitle, [AModel.UnitName]));
  if mOutcome.Error <> '' then
  begin
    Message(TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitFailed, [mOutcome.Error]));
    Exit;
  end;
  Message(TAtlasUnitSplitStrings.Fmt(TAtlasUnitSplitTextId.UnitSplitDone, [AModel.UnitName, Length(AModel.Groups)]));
end;

class procedure TAtlasIdeUnitSplit.Install(const AServices: TAtlasUnitSplitServices);
begin
  FServices := AServices;
  FBusy := False;
  FInstalled := True;
end;

class procedure TAtlasIdeUnitSplit.Uninstall;
begin
  // Antworten, die noch unterwegs sind, fallen weg; ein offener Dialog schließt ohne Anwenden.
  Inc(FRequest);
  FInstalled := False;
  if FDialog <> nil then
  begin
    TAtlasUnitSplitDialog(FDialog).ModalResult := mrCancel;
  end;
  FServices := Default(TAtlasUnitSplitServices);
end;

class function TAtlasIdeUnitSplit.Enabled: Boolean;
begin
  Result := not TAtlasGuard.Disabled(TAtlasFeature.UnitSplit);
end;

end.
