/// <summary>Zugang des Fensters „Atlas-KI-Protokoll“ zum Protokoll: lesen, Unterschiede bilden, leeren und
/// zurücknehmen (#2049).</summary>
/// <remarks>
/// Zurückgenommen wird genau der geänderte Block, als ein Rückgängig-Schritt im Editorpuffer und nur, wenn er dort
/// noch unverändert steht (Plan in TAtlasAssistantsLog.RevertPlan); nicht offene Dateien öffnet erst das Zurücknehmen,
/// bis dahin gilt der Plan gegen den Text, den die IDE kennt. War der Puffer vorher gespeichert, wird danach
/// gespeichert (wie der Bearbeitungseingang). Die IDE erreicht diese Unit über TAtlasAccessServices, nur das
/// Öffnen einer Datei über TAtlasIdeNavigation.</remarks>
unit Atlas.IDE.Assistants.Access.Internals.LogActions;

interface

uses
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.IDE.Assistants.Access.Contract.Services,
  Atlas.IDE.Assistants.Access.Internals.Log;

type
  TAtlasAssistantsLogActions = class(TInterfacedObject, IAtlasAssistantsLogAccess)
  private
    FLog: TAtlasAssistantsLog;
    FServices: TAtlasAccessServices;
    FRevertName: string;
    FRevertDone: string;
    /// <summary>Text der Datei AFileName im Editorpuffer; False, wenn sie nicht offen ist. AModified = ungespeichert
    /// geändert.</summary>
    function CurrentText(const AFileName: string; out AText: string; out AModified: Boolean): Boolean;
  public
    /// <summary>ALog gehört TAtlasAccessParts und lebt länger; ARevertName: Name des Rückgängig-Schritts; ARevertDone:
    /// Meldung nach dem Zurücknehmen mit %s für den Dateinamen.</summary>
    constructor Create(ALog: TAtlasAssistantsLog; const AServices: TAtlasAccessServices;
      const ARevertName, ARevertDone: string);
    /// <inheritdoc/>
    function Version: Integer;
    /// <inheritdoc/>
    function Entries: TArray<TAtlasAssistantsLogEntry>;
    /// <inheritdoc/>
    function Counts: TAtlasAssistantsLogCounts;
    /// <inheritdoc/>
    function Since: TDateTime;
    /// <inheritdoc/>
    function EntryDiffLines(const AEntry: TAtlasAssistantsLogEntry): TArray<string>;
    /// <inheritdoc/>
    function SessionDiffLines: TArray<string>;
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function RevertBlock(const AEntry: TAtlasAssistantsLogEntry): TAtlasLogRevertBlock;
    /// <inheritdoc/>
    function Revert(const AEntry: TAtlasAssistantsLogEntry; out ABlock: TAtlasLogRevertBlock): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Assistants.Access.Internals.EditChange,
  Atlas.IDE.Assistants.Access.Internals.EditPlan,
  Atlas.IDE.Assistants.Access.Internals.LogEntries;

{ TAtlasAssistantsLogActions }

constructor TAtlasAssistantsLogActions.Create(ALog: TAtlasAssistantsLog; const AServices: TAtlasAccessServices;
  const ARevertName, ARevertDone: string);
begin
  inherited Create;
  FLog := ALog;
  FServices := AServices;
  FRevertName := ARevertName;
  FRevertDone := ARevertDone;
end;

function TAtlasAssistantsLogActions.Version: Integer;
begin
  Result := FLog.Version;
end;

function TAtlasAssistantsLogActions.Entries: TArray<TAtlasAssistantsLogEntry>;
begin
  Result := FLog.Entries;
end;

function TAtlasAssistantsLogActions.Counts: TAtlasAssistantsLogCounts;
begin
  Result := FLog.Counts;
end;

function TAtlasAssistantsLogActions.Since: TDateTime;
begin
  Result := FLog.Since;
end;

function TAtlasAssistantsLogActions.EntryDiffLines(const AEntry: TAtlasAssistantsLogEntry): TArray<string>;
begin
  Result := TAtlasEditChanges.DiffLines(AEntry.Change);
end;

function TAtlasAssistantsLogActions.SessionDiffLines: TArray<string>;
begin
  Result := FLog.SessionDiffLines;
end;

procedure TAtlasAssistantsLogActions.Clear;
begin
  FLog.Clear;
end;

function TAtlasAssistantsLogActions.CurrentText(const AFileName: string; out AText: string;
  out AModified: Boolean): Boolean;
var
  mBuffer: TAtlasEditorFile;
begin
  mBuffer := FServices.Files.Buffer(AFileName);
  Result := mBuffer.Open;
  AText := mBuffer.Text;
  AModified := mBuffer.Modified;
end;

function TAtlasAssistantsLogActions.RevertBlock(const AEntry: TAtlasAssistantsLogEntry): TAtlasLogRevertBlock;
var
  mText, mNewText: string;
  mModified: Boolean;
begin
  if CurrentText(AEntry.FileName, mText, mModified) then
  begin
    Result := FLog.RevertPlan(AEntry.Id, mText, mNewText);
    Exit;
  end;
  Result := FLog.RevertPlan(AEntry.Id, '', mNewText);
  if Result = TAtlasLogRevertBlock.ChangedSince then
  begin
    Result := TAtlasLogRevertBlock.None;
  end;
end;

function TAtlasAssistantsLogActions.Revert(const AEntry: TAtlasAssistantsLogEntry;
  out ABlock: TAtlasLogRevertBlock): Boolean;
var
  mText, mNewText, mError: string;
  mModified: Boolean;
begin
  Result := False;
  ABlock := TAtlasLogRevertBlock.None;
  if not CurrentText(AEntry.FileName, mText, mModified) then
  begin
    // Zurückgenommen wird im Editorpuffer: erst öffnen.
    TAtlasIdeNavigation.ShowFile(AEntry.FileName);
    if not CurrentText(AEntry.FileName, mText, mModified) then
    begin
      Exit;
    end;
  end;
  ABlock := FLog.RevertPlan(AEntry.Id, mText, mNewText);
  if ABlock <> TAtlasLogRevertBlock.None then
  begin
    Exit;
  end;
  mError := FServices.ApplyEdit(TAtlasEditInboxPlan.EditOf(AEntry.FileName, mText, mNewText),
    TAtlasUnopenedPolicy.OpenInEditor, FRevertName);
  if mError <> '' then
  begin
    FServices.Say(mError);
    Exit;
  end;
  // War der Puffer gespeichert, bleibt er es: Der MCP-Server liest über die Platte.
  if not mModified then
  begin
    FServices.Files.Save(AEntry.FileName);
  end;
  FLog.MarkReverted(AEntry.Id);
  TAtlasIdeLogEntries.AddEdit(FLog, TAtlasAssistantsLogKind.Reverted, AEntry.FileName,
    TAtlasAssistantOrigin.Make(AEntry.Client, AEntry.Session), mText, mNewText);
  FServices.Say(Format(FRevertDone, [ExtractFileName(AEntry.FileName)]));
  Result := True;
end;

end.
