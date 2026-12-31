/// <summary>Code-Aktionen „in Vorfahr verschieben …“ und „in Nachfahren verschieben …“ für ein Mitglied.</summary>
/// <remarks>
/// Code-Aktionen „„Run“ in Vorfahr verschieben …“ und „„Run“ in Nachfahren
/// verschieben …“ (#675) auf einem Mitglied der Klassendeklaration: Der Server
/// bietet sie als Client-Befehl atlas.moveMember mit URI, Position und
/// Richtung an. Atlas schickt die offenen Puffer, holt Kandidaten und Ziele
/// (atlas.server.moveMember.prepare), zeigt den Dialog „Mitglieder
/// herauslösen“ im Verschiebe-Modus (Ziel bzw. Nachfahren, Mitglieder,
/// Methoden nach oben wahlweise abstrakt, „andere Nachfahren überschreiben“
/// bzw. „abstrakt im Vorfahren lassen“), holt das WorkspaceEdit
/// (atlas.server.moveMember), zeigt die Vorschau wie beim Umbenennen mit den
/// Hinweisen des Servers, übernimmt erst nach Bestätigung und springt danach
/// zur Zielklasse. Abbrüche (Name im Ziel vergeben, Nutzung über den
/// Vorfahr-Typ, Kreisverweis) meldet der Server als Fehler. Abschaltbar über
/// refactoring.moveMember: Dann bietet der Server die Aktionen nicht an.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.MoveMemberAction;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeMoveMember = class
  public const
    cClientCommand = 'atlas.moveMember';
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
  cPrepareCommand = 'atlas.server.moveMember.prepare';
  cApplyCommand = 'atlas.server.moveMember';
  // Verweise suchen und Namen auflösen dauert; wie beim Umbenennen.
  cTimeoutMs = 60000;

/// <summary>„… in Vorfahr verschieben“ bzw. „… in Nachfahren verschieben“ je nach Richtung von AModel.</summary>
function TitleOf(const AModel: IAtlasClassExtractionModel): string;
begin
  if AModel.Source.Direction = 'down' then
  begin
    Result := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MoveDownTitle, [AModel.Source.MemberName]);
  end
  else
  begin
    Result := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MoveUpTitle, [AModel.Source.MemberName]);
  end;
end;

{ TAtlasIdeMoveMember }

class procedure TAtlasIdeMoveMember.Execute(ASession: TLspSession; const AArgumentsJson: string;
  APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
begin
  ExecuteWith(ASession, AArgumentsJson, nil, APolicy, AMessage);
end;

class procedure TAtlasIdeMoveMember.ExecuteWith(ASession: TLspSession; const AArgumentsJson: string;
  const APreselect: TArray<string>; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mChoice: TAtlasClassExtractionChoice;
  mReply: TAtlasServerEditReply;
  mTargetFile, mHint, mApply: string;
  mMoved, mTargetLine: Integer;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  if not TAtlasIdeClassExtraction.Choose(ASession, TAtlasServerEditCommand.Create(cPrepareCommand, AArgumentsJson,
    cTimeoutMs, TAtlasRefactoringTextId.MoveMemberFailed), TitleOf, APreselect, AMessage, mChoice) then
  begin
    Exit;
  end;
  mTargetFile := '';
  mMoved := 0;
  mTargetLine := 0;
  if not TAtlasIdeServerEdit.Fetch(ASession, TAtlasServerEditCommand.Create(cApplyCommand, mChoice.ApplyArguments,
    cTimeoutMs, TAtlasRefactoringTextId.MoveMemberFailed),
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
    AMessage(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MoveMemberNothing));
    Exit;
  end;
  // Vorschau wie beim Umbenennen (#400); Hinweise (gehobene Sichtbarkeit, override, uses) im Hinweis.
  mHint := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MoveMemberPreviewHint, [mMoved, mReply.Edit.EditCount,
    Length(mReply.Edit.Files)]) + TAtlasIdeServerEdit.WarningLines(mReply, TAtlasRefactoringTextId.ExtractIntfWarning);
  mApply := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MoveMemberApply);
  if TAtlasIdeServerEdit.Confirm(mChoice.Title, mHint, mApply, mReply.Edit) and
    TAtlasIdeServerEdit.Apply(mReply.Edit, APolicy, mApply, AMessage, mOutcome) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MoveMemberDone, [mMoved, mOutcome.Edits,
      mOutcome.Files]));
    TAtlasIdeServerEdit.ReportAfter(mReply, mOutcome, TAtlasRefactoringTextId.ExtractIntfWarning, AMessage);
    if mTargetFile <> '' then
    begin
      TAtlasIdeNavigation.GoToLocation(mTargetFile, mTargetLine, 0);
    end;
  end;
end;

end.
