/// <summary>Code-Aktion „Basisklasse aus … herauslösen …“: Kandidaten holen, Dialog zeigen und die Änderung
/// übernehmen.</summary>
/// <remarks>
/// Code-Aktion „Basisklasse aus … herauslösen …“ (#713) auf der Kopfzeile einer
/// Klasse: Der Server bietet sie als Client-Befehl atlas.extractSuperclass
/// mit URI und Position an. Atlas schickt die offenen Puffer, holt die Kandidaten
/// (atlas.server.extractSuperclass.prepare), zeigt den Dialog „Mitglieder
/// herauslösen“ (Name, Ziel-Unit, Felder, Methoden und Properties, Methoden
/// wahlweise nur abstrakt, Abhängigkeiten mitnehmen), holt das WorkspaceEdit
/// (atlas.server.extractSuperclass), zeigt die Vorschau wie beim Umbenennen mit
/// den Hinweisen des Servers, übernimmt erst nach Bestätigung und öffnet danach
/// die Basisklasse. Abbrüche (Name vergeben, fehlende
/// Abhängigkeit, Kreisverweis) meldet der Server als Fehler. Abschaltbar über
/// refactoring.extractSuperclass: Dann bietet der Server die Aktion nicht an.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ExtractSuperclassAction;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeExtractSuperclass = class
  public const
    cClientCommand = 'atlas.extractSuperclass';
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
  cPrepareCommand = 'atlas.server.extractSuperclass.prepare';
  cApplyCommand = 'atlas.server.extractSuperclass';
  // Namen für die neue Unit auflösen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

/// <summary>Hinweis der Vorschau: Name, Zahl der Änderungen und Dateien, Hinweise des Servers.</summary>
function PreviewHint(const AName: string; const AReply: TAtlasServerEditReply): string;
begin
  Result := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractSuperPreviewHint, [AName,
    AReply.Edit.EditCount, Length(AReply.Edit.Files)]) +
    TAtlasIdeServerEdit.WarningLines(AReply, TAtlasRefactoringTextId.ExtractIntfWarning);
end;

{ TAtlasIdeExtractSuperclass }

class procedure TAtlasIdeExtractSuperclass.Execute(ASession: TLspSession; const AArgumentsJson: string;
  APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
begin
  ExecuteWith(ASession, AArgumentsJson, nil, APolicy, AMessage);
end;

class procedure TAtlasIdeExtractSuperclass.ExecuteWith(ASession: TLspSession; const AArgumentsJson: string;
  const APreselect: TArray<string>; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mChoice: TAtlasClassExtractionChoice;
  mReply: TAtlasServerEditReply;
  mTargetFile, mHint, mApply: string;
  mMoved, mTargetLine: Integer;
  mDone: TAtlasWorkspaceEditResult;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  if not TAtlasIdeClassExtraction.Choose(ASession, TAtlasServerEditCommand.Create(cPrepareCommand, AArgumentsJson,
    cTimeoutMs, TAtlasRefactoringTextId.ExtractSuperFailed),
    function(const AModel: IAtlasClassExtractionModel): string
    begin
      Result := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractSuperTitle, [AModel.Source.SourceClass]);
    end, APreselect, AMessage, mChoice) then
  begin
    Exit;
  end;
  mTargetFile := '';
  mMoved := 0;
  mTargetLine := 0;
  if not TAtlasIdeServerEdit.Fetch(ASession, TAtlasServerEditCommand.Create(cApplyCommand, mChoice.ApplyArguments,
    cTimeoutMs, TAtlasRefactoringTextId.ExtractSuperFailed),
    procedure(const AReply: TJSONObject)
    begin
      mTargetFile := TJsonRead.Text(AReply, 'file');
      if mTargetFile <> '' then
      begin
        mTargetFile := TLspSession.UriToPath(mTargetFile);
      end;
      mMoved := TJsonRead.Int(AReply, 'moved');
      mTargetLine := TJsonRead.Int(AReply, 'line');
    end, AMessage, mReply) then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty or (mMoved = 0) then
  begin
    AMessage(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ExtractSuperNothing));
    Exit;
  end;
  // Vorschau wie beim Umbenennen (#400); Hinweise (gehobene Sichtbarkeit, aufgeteilte Konstruktoren) im Hinweis.
  mHint := PreviewHint(mChoice.Name, mReply);
  mApply := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ExtractIntfApply);
  if TAtlasIdeServerEdit.Confirm(mChoice.Title, mHint, mApply, mReply.Edit) and
    TAtlasIdeServerEdit.Apply(mReply.Edit, APolicy, mApply, AMessage, mDone) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ExtractSuperDone, [mChoice.Name, mDone.Edits,
      mDone.Files]));
    TAtlasIdeServerEdit.ReportAfter(mReply, mDone, TAtlasRefactoringTextId.ExtractIntfWarning, AMessage);
    if mTargetFile <> '' then
    begin
      TAtlasIdeNavigation.GoToLocation(mTargetFile, mTargetLine, 0);
    end;
  end;
end;

end.
