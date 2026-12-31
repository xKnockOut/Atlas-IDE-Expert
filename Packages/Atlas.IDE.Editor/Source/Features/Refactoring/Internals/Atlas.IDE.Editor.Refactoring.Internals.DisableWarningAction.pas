/// <summary>Compilerwarnung gezielt abschalten: die Code-Aktionen des Servers auf Warnungen und Hinweisen ausführen
/// (#531).</summary>
/// <remarks>Der Server bietet die Code-Aktionen auf Warnungen und Hinweisen des letzten Compilerlaufs an
/// (refactoring.disableWarning):
///   - atlas.disableWarning: Begründung abfragen (refactoring.disableWarning-
///     Reason, leer erlaubt, Abbrechen bricht ab), die offenen Puffer schicken,
///     das WorkspaceEdit holen (atlas.server.disableWarning) und als ein
///     Rückgängig-Schritt einfügen.
///   - atlas.disableWarningProject: nach Rückfrage DCC_&lt;Bezeichner&gt; = false in
///     die Basiskonfiguration des Projekts der Datei; das Projekt gilt danach
///     als geändert.
/// Argumente in Atlas.IDE.Editor.Refactoring.Internals.DisableWarning; Fragen über IAtlasRefactoringDialogs, Projekt
/// über IAtlasRefactoringProjects (TAtlasRefactoringServices). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.DisableWarningAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeDisableWarning = class
  public const
    cClientCommand = 'atlas.disableWarning';
    cProjectCommand = 'atlas.disableWarningProject';
  public
    /// <summary>atlas.disableWarning; ASession: laufende Sitzung oder nil; AMessage: Zeile für die
    /// Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
    /// <summary>atlas.disableWarningProject.</summary>
    class procedure ExecuteProject(const AServices: TAtlasRefactoringServices; const AArgumentsJson: string;
      const AMessage: TProc<string>); static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Editor.Refactoring.Internals.DisableWarning,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.IDE.Base.Foundation.CodeEdits;

const
  cApplyCommand = 'atlas.server.disableWarning';
  cTimeoutMs = 10000;

/// <summary>Fragt nach dem Grund, wenn ARequest es verlangt; False bei Abbruch.</summary>
function AskReason(const AServices: TAtlasRefactoringServices; const ARequest: TAtlasDisableWarningRequest;
  out AReason: string): Boolean;
var
  mDialogs: IAtlasRefactoringDialogs;
begin
  AReason := '';
  mDialogs := AServices.Dialogs;
  Result := not ARequest.AskReason or ((mDialogs <> nil) and
    mDialogs.AskText(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.DisableWarningTitle),
    TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.DisableWarningReasonPrompt), AReason));
end;

/// <summary>Lässt den Server die Änderung berechnen; False, wenn er scheitert (Meldung über AMessage) oder
/// nichts zu ändern ist. AArguments: Argumente des Server-Befehls.</summary>
function FetchEdit(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArguments: string; const AMessage: TProc<string>;
  out AEdit: TLspWorkspaceEdit; out AAllWarnings: Boolean): Boolean;
var
  mAnswer: TJSONValue;
begin
  Result := False;
  AEdit := TLspWorkspaceEditReader.FromJson(nil);
  AAllWarnings := False;
  TAtlasIdeServerEdit.SyncOpenBuffers(AServices);
  try
    mAnswer := ASession.RunCommand(cApplyCommand, AArguments, cTimeoutMs);
    try
      if mAnswer is TJSONObject then
      begin
        AEdit := TLspWorkspaceEditReader.FromJson(TJSONObject(mAnswer).GetValue('edit'));
        AAllWarnings := TJSONObject(mAnswer).GetValue<Boolean>('allWarnings', False);
      end;
    finally
      mAnswer.Free;
    end;
  except
    on E: ELspClientError do
    begin
      AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.DisableWarningFailed, [E.Message]));
      Exit;
    end;
  end;
  Result := not AEdit.IsEmpty;
end;

/// <summary>Meldet das Ergebnis der angewendeten Änderung.</summary>
procedure ReportOutcome(const ARequest: TAtlasDisableWarningRequest; const AOutcome: TAtlasWorkspaceEditResult;
  AAllWarnings: Boolean; const AMessage: TProc<string>);
begin
  if AOutcome.Error <> '' then
  begin
    AMessage(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [AOutcome.Error]));
    Exit;
  end;
  AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.DisableWarningDone, [ARequest.Code,
    ExtractFileName(TLspSession.UriToPath(ARequest.Uri))]));
  if AAllWarnings then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.DisableWarningAllWarnings, [ARequest.Code]));
  end;
  if AOutcome.Written > 0 then
  begin
    AMessage(TAtlasStrings.Fmt(TAtlasTextId.EditWritten, [AOutcome.Written]));
  end;
end;

/// <summary>Fragt, ob die Warnung im ganzen Projekt AProject aus sein soll.</summary>
function ConfirmProject(const AServices: TAtlasRefactoringServices; const ARequest: TAtlasDisableWarningProject;
  const AProject: string): Boolean;
var
  mDialogs: IAtlasRefactoringDialogs;
begin
  mDialogs := AServices.Dialogs;
  Result := (mDialogs <> nil) and mDialogs.Confirm(TAtlasRefactoringStrings.Fmt(
    TAtlasRefactoringTextId.DisableWarningProjectConfirm, [ARequest.Code, ARequest.Identifier,
    ExtractFileName(AProject), ARequest.OptionName]));
end;

/// <summary>Schaltet die Warnung in der Basis von AProject ab; False mit Meldung, wenn die IDE das ablehnt.</summary>
function SwitchOff(const AProjects: IAtlasRefactoringProjects; const AProject: string;
  const ARequest: TAtlasDisableWarningProject; const AMessage: TProc<string>): Boolean;
begin
  Result := False;
  try
    AProjects.SetOption(AProject, '', ARequest.OptionName, cAtlasWarningOptionOff);
    Result := True;
  except
    on E: Exception do
    begin
      AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.DisableWarningProjectFailed, [ARequest.Code,
        E.Message]));
    end;
  end;
end;

{ TAtlasIdeDisableWarning }

class procedure TAtlasIdeDisableWarning.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mRequest: TAtlasDisableWarningRequest;
  mReason: string;
  mEdit: TLspWorkspaceEdit;
  mAllWarnings: Boolean;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  if not TAtlasDisableWarningRequest.TryParse(AArgumentsJson, mRequest) then
  begin
    Exit;
  end;
  if not AskReason(AServices, mRequest, mReason) then
  begin
    Exit;
  end;
  if FetchEdit(AServices, ASession, mRequest.ApplyArguments(mReason), AMessage, mEdit, mAllWarnings) then
  begin
    // Ein Rückgängig-Schritt: beide Schalter in einer Änderung der Datei.
    ReportOutcome(mRequest, TAtlasIdeServerEdit.ApplyEdit(AServices, mEdit, APolicy,
      TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.DisableWarningTitle)), mAllWarnings, AMessage);
  end;
end;

class procedure TAtlasIdeDisableWarning.ExecuteProject(const AServices: TAtlasRefactoringServices;
  const AArgumentsJson: string; const AMessage: TProc<string>);
var
  mRequest: TAtlasDisableWarningProject;
  mFileName, mProject: string;
  mProjects: IAtlasRefactoringProjects;
begin
  mProjects := AServices.Projects;
  if (mProjects = nil) or not TAtlasDisableWarningProject.TryParse(AArgumentsJson, mRequest) then
  begin
    Exit;
  end;
  mFileName := TLspSession.UriToPath(mRequest.Uri);
  mProject := mProjects.ProjectOf(mFileName);
  if mProject = '' then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.DisableWarningNoProject,
      [ExtractFileName(mFileName)]));
    Exit;
  end;
  if not ConfirmProject(AServices, mRequest, mProject) then
  begin
    Exit;
  end;
  if not mProjects.HasConfiguration(mProject, '') then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.DisableWarningProjectFailed, [mRequest.Code,
      ExtractFileName(mProject)]));
    Exit;
  end;
  if SwitchOff(mProjects, mProject, mRequest, AMessage) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.DisableWarningProjectDone, [mRequest.Code,
      ExtractFileName(mProject), mRequest.OptionName]));
  end;
end;

end.
