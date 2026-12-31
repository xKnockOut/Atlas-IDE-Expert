/// <summary>Code-Aktion „Interface aus … herauslösen …“: Kandidaten holen, Dialog zeigen und die Änderung
/// übernehmen.</summary>
/// <remarks>
/// Code-Aktion „Interface aus … herauslösen …“ (#664) auf der Kopfzeile einer
/// Klasse: Der Server bietet sie als Client-Befehl atlas.extractInterface
/// mit URI und Position an. Atlas schickt die offenen Puffer, holt die Kandidaten
/// (atlas.server.extractInterface.prepare), zeigt den Dialog „Mitglieder
/// herauslösen“ (Name, Ziel-Unit, Mitglieder), holt das WorkspaceEdit
/// (atlas.server.extractInterface), zeigt die Vorschau wie beim Umbenennen mit
/// den Hinweisen des Servers, übernimmt erst nach Bestätigung und öffnet danach
/// die Unit mit dem Interface. Abbrüche (Name vergeben, Kreisverweis, ungültige
/// Auswahl) meldet der Server als Fehler. Abschaltbar über
/// refactoring.extractInterface: Dann bietet der Server die Aktion nicht an.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ExtractInterfaceAction;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeExtractInterface = class
  public const
    cClientCommand = 'atlas.extractInterface';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position]); ASession: laufende Sitzung oder nil;
    /// AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(ASession: TLspSession; const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy;
      const AMessage: TProc<string>); static;
    /// <summary>Wie Execute; APreselect hakt im Dialog genau diese Mitglieder an (Gliederung, #2578).</summary>
    class procedure ExecuteWith(ASession: TLspSession; const AArgumentsJson: string;
      const APreselect: TArray<string>; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Contract.Extraction,
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.Plugin.Lsp.ServerEdits,
  Atlas.IDE.Editor.Refactoring.Internals.ClassExtractionAction,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Text.Json;

const
  cPrepareCommand = 'atlas.server.extractInterface.prepare';
  cApplyCommand = 'atlas.server.extractInterface';
  // Typen der Signaturen auflösen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

{ TAtlasIdeExtractInterface }

class procedure TAtlasIdeExtractInterface.Execute(ASession: TLspSession; const AArgumentsJson: string;
  APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
begin
  ExecuteWith(ASession, AArgumentsJson, nil, APolicy, AMessage);
end;

class procedure TAtlasIdeExtractInterface.ExecuteWith(ASession: TLspSession; const AArgumentsJson: string;
  const APreselect: TArray<string>; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mChoice: TAtlasClassExtractionChoice;
  mReply: TAtlasServerEditReply;
  mTargetFile, mHint, mApply: string;
  mMethods: Integer;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  if not TAtlasIdeClassExtraction.Choose(ASession, TAtlasServerEditCommand.Create(cPrepareCommand, AArgumentsJson,
    cTimeoutMs, TAtlasRefactoringTextId.ExtractIntfFailed),
    function(const AModel: IAtlasClassExtractionModel): string
    begin
      Result := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractIntfTitle, [AModel.Source.SourceClass]);
    end, APreselect, AMessage, mChoice) then
  begin
    Exit;
  end;
  mTargetFile := '';
  mMethods := 0;
  if not TAtlasIdeServerEdit.Fetch(ASession, TAtlasServerEditCommand.Create(cApplyCommand, mChoice.ApplyArguments,
    cTimeoutMs, TAtlasRefactoringTextId.ExtractIntfFailed),
    procedure(const AReply: TJSONObject)
    begin
      mTargetFile := TJsonRead.Text(AReply, 'file');
      if mTargetFile <> '' then
      begin
        mTargetFile := TLspSession.UriToPath(mTargetFile);
      end;
      mMethods := TJsonRead.Int(AReply, 'methods');
    end, AMessage, mReply) then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty or (mMethods = 0) then
  begin
    AMessage(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ExtractIntfNothing));
    Exit;
  end;
  // Vorschau wie beim Umbenennen (#400); Hinweise (Basisklasse, Zugriffsmethoden, Sichtbarkeit) im Hinweis.
  mHint := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractIntfPreviewHint, [mChoice.Name,
    mReply.Edit.EditCount,
    Length(mReply.Edit.Files)]) + TAtlasIdeServerEdit.WarningLines(mReply, TAtlasRefactoringTextId.ExtractIntfWarning);
  mApply := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ExtractIntfApply);
  if TAtlasIdeServerEdit.Confirm(mChoice.Title, mHint, mApply, mReply.Edit) and
    TAtlasIdeServerEdit.Apply(mReply.Edit, APolicy, mApply, AMessage, mOutcome) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractIntfDone,
      [mChoice.Name, mOutcome.Edits, mOutcome.Files]));
    TAtlasIdeServerEdit.ReportAfter(mReply, mOutcome, TAtlasRefactoringTextId.ExtractIntfWarning, AMessage);
    if mTargetFile <> '' then
    begin
      TAtlasIdeNavigation.GoToLocation(mTargetFile, 0, 0);
    end;
  end;
end;

end.
