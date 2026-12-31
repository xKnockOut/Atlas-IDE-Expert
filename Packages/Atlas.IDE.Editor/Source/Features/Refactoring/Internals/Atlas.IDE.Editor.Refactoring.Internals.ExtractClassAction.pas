/// <summary>Code-Aktion „Klasse aus … herauslösen …“: Kandidaten holen, Dialog zeigen und die Änderung
/// übernehmen.</summary>
/// <remarks>
/// Code-Aktion „Klasse aus … herauslösen …“ (#2151) auf dem Kopf oder einem
/// Mitglied einer Klasse: Der Server bietet sie als Client-Befehl
/// atlas.extractClass mit URI und Position an. Atlas schickt die offenen Puffer,
/// holt die Kandidaten samt Vorauswahl (atlas.server.extractClass.prepare),
/// zeigt den Dialog „Mitglieder herauslösen“ mit Name der neuen Klasse, Ziel-Unit,
/// Feld der alten Klasse und „Aufrufer umschreiben statt weiterleiten“, holt das
/// WorkspaceEdit (atlas.server.extractClass), zeigt die Vorschau wie beim
/// Umbenennen mit den Hinweisen des Servers (bleibende Weiterleitungen,
/// unbekannte Herkunft), übernimmt erst nach Bestätigung und öffnet danach die
/// neue Klasse. Abschaltbar über refactoring.extractClass: Dann bietet der
/// Server die Aktion nicht an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ExtractClassAction;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeExtractClass = class
  public const
    cClientCommand = 'atlas.extractClass';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position]); ASession: laufende Sitzung oder nil;
    /// AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(ASession: TLspSession; const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy;
      const AMessage: TProc<string>); static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Contract.Extraction,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.IDE.Editor.Refactoring.Internals.ClassExtractionAction,
  Atlas.Plugin.Lsp.ServerEdits,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Text.Json;

const
  cPrepareCommand = 'atlas.server.extractClass.prepare';
  cApplyCommand = 'atlas.server.extractClass';
  // Aufrufer im Projekt suchen und Namen für die neue Unit auflösen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

/// <summary>Titel des Dialogs und der Vorschau.</summary>
function TitleOf(const AModel: IAtlasClassExtractionModel): string;
begin
  Result := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractClassTitle, [AModel.Source.SourceClass]);
end;

{ TAtlasIdeExtractClass }

class procedure TAtlasIdeExtractClass.Execute(ASession: TLspSession; const AArgumentsJson: string;
  APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mChoice: TAtlasClassExtractionChoice;
  mReply: TAtlasServerEditReply;
  mTargetFile, mHint, mApply: string;
  mTargetLine: Integer;
  mDone: TAtlasWorkspaceEditResult;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  if not TAtlasIdeClassExtraction.Choose(ASession, TAtlasServerEditCommand.Create(cPrepareCommand, AArgumentsJson,
    cTimeoutMs, TAtlasRefactoringTextId.ExtractClassFailed), TitleOf, nil, AMessage, mChoice) then
  begin
    Exit;
  end;
  mTargetFile := '';
  mTargetLine := 0;
  if not TAtlasIdeServerEdit.Fetch(ASession, TAtlasServerEditCommand.Create(cApplyCommand, mChoice.ApplyArguments,
    cTimeoutMs, TAtlasRefactoringTextId.ExtractClassFailed),
    procedure(const AReply: TJSONObject)
    begin
      mTargetFile := TJsonRead.Text(AReply, 'file');
      if mTargetFile <> '' then
      begin
        mTargetFile := TLspSession.UriToPath(mTargetFile);
      end;
      mTargetLine := TJsonRead.Int(AReply, 'line');
    end, AMessage, mReply) then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty then
  begin
    AMessage(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ExtractClassNothing));
    Exit;
  end;
  // Vorschau wie beim Umbenennen (#400); Hinweise des Servers im Hinweis.
  mHint := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractClassPreviewHint, [mChoice.Name,
    mReply.Edit.EditCount, Length(mReply.Edit.Files)]) +
    TAtlasIdeServerEdit.WarningLines(mReply, TAtlasRefactoringTextId.ExtractIntfWarning);
  mApply := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ExtractIntfApply);
  if TAtlasIdeServerEdit.Confirm(mChoice.Title, mHint, mApply, mReply.Edit) and
    TAtlasIdeServerEdit.Apply(mReply.Edit, APolicy, mApply, AMessage, mDone) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractClassDone, [mChoice.Name, mDone.Edits,
      mDone.Files]));
    TAtlasIdeServerEdit.ReportAfter(mReply, mDone, TAtlasRefactoringTextId.ExtractIntfWarning, AMessage);
    if mTargetFile <> '' then
    begin
      TAtlasIdeNavigation.GoToLocation(mTargetFile, mTargetLine, 0);
    end;
  end;
end;

end.
