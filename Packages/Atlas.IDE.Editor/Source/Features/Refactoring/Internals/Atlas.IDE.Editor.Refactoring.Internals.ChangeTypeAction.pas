/// <summary>Code-Aktion „Typ ändern (X: T) …“: Kandidaten holen, Typ wählen lassen und die Änderung
/// übernehmen.</summary>
/// <remarks>
/// Code-Aktion „Typ ändern (X: T) …“ (#2153) auf einer Deklaration mit
/// benanntem Typ: Der Server bietet sie als Client-Befehl atlas.changeType mit
/// URI und Position an. Atlas schickt die offenen Puffer, holt über den
/// Datenfluss alle Deklarationen, die denselben Wert halten
/// (atlas.server.changeType.prepare), fragt den neuen Typ (Vorgabe: der alte),
/// zeigt die Deklarationen mit Haken (abgewählte beenden die Ausbreitung; die
/// Stellen zum Prüfen stehen im Hinweis), holt das WorkspaceEdit
/// (atlas.server.changeType mit {"newType", "members"}) und zeigt die Vorschau
/// wie beim Umbenennen mit der Zusammenfassung des Servers, den Stellen, die
/// nicht geändert werden und geprüft werden sollten (samt Compilerregel), und
/// den Hinweisen. Übernommen wird erst nach Bestätigung, über alle Dateien;
/// danach stehen die Stellen zum Prüfen auch in der Meldungsansicht.
/// Abschaltbar über refactoring.changeType: Dann bietet der Server die Aktion
/// nicht an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ChangeTypeAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  TAtlasIdeChangeType = class
  public const
    cClientCommand = 'atlas.changeType';
  public
    /// <summary>AArgumentsJson: Argumente der Code-Aktion ([uri, position]); ASession: laufende Sitzung oder nil;
    /// AMessage: Zeile für die Meldungsansicht.</summary>
    class procedure Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>); static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.IDE.Editor.Refactoring.Internals.TypeChange,
  Atlas.Plugin.Lsp.ServerEdits,
  Atlas.Text.Json;

const
  cPrepareCommand = 'atlas.server.changeType.prepare';
  cApplyCommand = 'atlas.server.changeType';
  // Datenfluss über das Projekt und die Prüfung nach der Änderung dauern; wie beim Umbenennen.
  cTimeoutMs = 60000;

/// <summary>Dateiname einer URI für die Anzeige.</summary>
function ShortName(const AUri: string): string;
begin
  Result := ExtractFileName(TLspSession.UriToPath(AUri));
end;

/// <summary>Je Stelle zum Prüfen eine Zeile (mit Regel, wenn es eine gibt); '' ohne.</summary>
function IssueLines(const AIssues: TArray<TAtlasTypeChangeIssue>): TArray<string>;
var
  mIssue: TAtlasTypeChangeIssue;
  mReason: string;
begin
  Result := nil;
  for mIssue in AIssues do
  begin
    mReason := mIssue.Reason;
    if mIssue.Rule <> '' then
    begin
      mReason := mReason + ' [' + mIssue.Rule + ']';
    end;
    Result := Result + [TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ChangeTypeIssue, [mIssue.Text,
      ShortName(mIssue.Uri), mIssue.Line + 1, mReason])];
  end;
end;

/// <summary>Abschnitt „Prüfen, nicht geändert“ mit Zeilenumbruch davor; '' ohne Stellen.</summary>
function IssueSection(const AIssues: TArray<TAtlasTypeChangeIssue>): string;
var
  mLine: string;
begin
  Result := '';
  if AIssues = nil then
  begin
    Exit;
  end;
  Result := sLineBreak + TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ChangeTypeCheckHeader);
  for mLine in IssueLines(AIssues) do
  begin
    Result := Result + sLineBreak + '  ' + mLine;
  end;
end;

/// <summary>Neuen Typ erfragen; False bei Abbruch, leerer Eingabe oder unverändertem Typ (mit Meldung).</summary>
function AskNewType(const AServices: TAtlasRefactoringServices; const APlan: TAtlasTypeChangePlan; const ATitle: string;
  const AMessage: TProc<string>; out ANewType: string): Boolean;
var
  mDialogs: IAtlasRefactoringDialogs;
begin
  ANewType := APlan.OldType;
  mDialogs := AServices.Dialogs;
  Result := (mDialogs <> nil) and mDialogs.AskText(ATitle,
    TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ChangeTypePrompt), ANewType);
  ANewType := Trim(ANewType);
  if Result and (ANewType <> '') and not APlan.IsNewType(ANewType) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ChangeTypeSame, [APlan.Name, APlan.OldType]));
  end;
  Result := Result and APlan.IsNewType(ANewType);
end;

/// <summary>Deklarationen mit Haken wählen; bei nur einer wählbaren ohne Dialog. False bei Abbrechen.</summary>
function ChooseMembers(const AServices: TAtlasRefactoringServices; const APlan: TAtlasTypeChangePlan;
  const ATitle, ANewType: string; out AChosen: TArray<Boolean>): Boolean;
var
  mIndexes: TArray<Integer>;
  mTitles: TArray<string>;
  mIndex: Integer;
  mCandidate: TAtlasTypeChangeCandidate;
  mDialogs: IAtlasRefactoringDialogs;
begin
  AChosen := nil;
  mIndexes := APlan.Choosable;
  if Length(mIndexes) <= 1 then
  begin
    Exit(True);
  end;
  mTitles := nil;
  for mIndex in mIndexes do
  begin
    mCandidate := APlan.Candidates[mIndex];
    mTitles := mTitles + [TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ChangeTypeCandidate, [mCandidate.Text,
      ShortName(mCandidate.Uri), mCandidate.Line + 1])];
  end;
  mDialogs := AServices.Dialogs;
  Result := (mDialogs <> nil) and mDialogs.ChooseActions(ATitle,
    TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ChangeTypeChooseHint, [APlan.OldType, ANewType]) +
    IssueSection(APlan.Issues), mTitles, AChosen);
end;

/// <summary>Bisherige Typen der Deklaration vom Server; False mit Meldung, wenn er scheitert.</summary>
function Prepare(const AServices: TAtlasRefactoringServices; ASession: TLspSession; const AArgumentsJson: string;
  const AMessage: TProc<string>; out APlan: TAtlasTypeChangePlan): Boolean;
var
  mPlan: TAtlasTypeChangePlan;
  mReply: TAtlasServerEditReply;
begin
  mPlan := Default(TAtlasTypeChangePlan);
  Result := TAtlasIdeServerEdit.Fetch(AServices, ASession, TAtlasServerEditCommand.Create(cPrepareCommand,
    AArgumentsJson, cTimeoutMs, TAtlasRefactoringTextId.ChangeTypeFailed),
    procedure(const AReply: TJSONObject)
    begin
      mPlan := TAtlasTypeChangePlan.FromJson(AReply);
    end, AMessage, mReply);
  APlan := mPlan;
end;

/// <summary>Neuer Typ und Auswahl: AArguments sind die Argumente der Code-Aktion mit {"newType", "members"}
/// dahinter. False bei Abbruch oder unverändertem Typ.</summary>
function Ask(const AServices: TAtlasRefactoringServices; const APlan: TAtlasTypeChangePlan;
  const AArgumentsJson, ATitle: string; const AMessage: TProc<string>; out AArguments: string): Boolean;
var
  mNewType: string;
  mChosen: TArray<Boolean>;
begin
  AArguments := '';
  Result := AskNewType(AServices, APlan, ATitle, AMessage, mNewType) and ChooseMembers(AServices, APlan, ATitle,
    mNewType, mChosen) and TAtlasServerEdits.Appended(AArgumentsJson, APlan.RequestJson(mNewType, mChosen), AArguments);
end;

/// <summary>WorkspaceEdit holen, Vorschau mit Zusammenfassung und Prüfstellen, nach Bestätigung übernehmen.
/// </summary>
procedure Run(const AServices: TAtlasRefactoringServices; ASession: TLspSession; const ATitle, AArguments: string;
  APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mSummary, mHint, mLine: string;
  mIssues: TArray<TAtlasTypeChangeIssue>;
  mReply: TAtlasServerEditReply;
  mDone: TAtlasWorkspaceEditResult;
begin
  mSummary := '';
  mIssues := nil;
  if not TAtlasIdeServerEdit.Fetch(AServices, ASession, TAtlasServerEditCommand.Create(cApplyCommand, AArguments,
    cTimeoutMs, TAtlasRefactoringTextId.ChangeTypeFailed),
    procedure(const AReply: TJSONObject)
    begin
      mSummary := TJsonRead.Text(AReply, 'preview');
      mIssues := TAtlasTypeChangePlan.IssuesOf(AReply);
    end, AMessage, mReply) then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty then
  begin
    AMessage(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ChangeTypeNothing));
    Exit;
  end;
  mHint := mSummary + IssueSection(mIssues) +
    TAtlasIdeServerEdit.WarningLines(mReply, TAtlasRefactoringTextId.ChangeTypeWarning);
  if TAtlasIdeServerEdit.Confirm(AServices, ATitle, mHint,
    TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.ChangeTypeApply),
      mReply.Edit) and TAtlasIdeServerEdit.Apply(AServices, mReply.Edit, APolicy, ATitle, AMessage, mDone) then
  begin
    AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ChangeTypeDone, [mDone.Edits, mDone.Files]));
    for mLine in IssueLines(mIssues) do
    begin
      AMessage(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ChangeTypeWarning, [mLine]));
    end;
    TAtlasIdeServerEdit.ReportAfter(mReply, mDone, TAtlasRefactoringTextId.ChangeTypeWarning, AMessage);
  end;
end;

{ TAtlasIdeChangeType }

class procedure TAtlasIdeChangeType.Execute(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);
var
  mPlan: TAtlasTypeChangePlan;
  mTitle, mArguments: string;
begin
  if ASession = nil then
  begin
    AMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  if not Prepare(AServices, ASession, AArgumentsJson, AMessage, mPlan) then
  begin
    Exit;
  end;
  mTitle := TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.ChangeTypeTitle, [mPlan.Name, mPlan.OldType]);
  if Ask(AServices, mPlan, AArgumentsJson, mTitle, AMessage, mArguments) then
  begin
    Run(AServices, ASession, mTitle, mArguments, APolicy, AMessage);
  end;
end;

end.
