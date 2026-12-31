/// <summary>Methodenrumpf und case-Zweige vom Server für „Anweisung vervollständigen“ (#697), ohne Open Tools API:
/// Code-Aktion wählen, anwenden und den Cursor mitführen.</summary>
/// <remarks>Die Aktionen kommen über TAtlasStatementActionsFunc: Der Provider fragt damit die Sitzung, Tests geben sie
/// vor. Es zählt nur die erste nutzbare Aktion mit der Kennung class.bodies bzw. case.complete, und von ihr nur die
/// Änderungen an der gefragten Datei.</remarks>
unit Atlas.IDE.Editor.Typing.Internals.StatementFollowUp;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Contract.StatementCompletion;

type
  /// <summary>Gleicht AText als Stand von AFileName ab und liefert die Code-Aktionen an APosition.</summary>
  TAtlasStatementActionsFunc = reference to function(const AFileName, AText: string;
    const APosition: TLspTextPosition): TArray<TLspCodeAction>;

  /// <summary>Folgeschritt des Servers zu einer ergänzten Anweisung.</summary>
  TAtlasStatementFollowUps = class
  public
    /// <summary>Wendet die Code-Aktion zu AEdit.FollowUp auf AText an und führt dessen Cursor mit. Ohne Folgeschritt,
    /// ohne Aktion und bei einem Fehler bleibt AText; AError ist dann die Meldung des Fehlers, sonst ''.</summary>
    class procedure Run(const AActions: TAtlasStatementActionsFunc; const AEdit: TAtlasStatementEdit;
      var AText: TAtlasStatementText; out AError: string); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Editor.Typing.Internals.StatementCompletion;

const
  /// <summary>Wie ClassBodiesTag und CaseCompleteTag des Servers (Editing.Internals.CodeActions).</summary>
  cTags: array[TAtlasStatementFollowUp] of string = ('', 'case.complete', 'class.bodies');

/// <summary>Zahl der Zeilenumbrüche in AText.</summary>
function BreakCount(const AText: string): Integer;
var
  mChar: Char;
begin
  Result := 0;
  for mChar in AText do
  begin
    if mChar = #10 then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Änderungen der ersten nutzbaren Aktion mit Kennung ATag in AFileName.</summary>
function EditsOf(const AActions: TArray<TLspCodeAction>; const ATag, AFileName: string): TArray<TLspTextEdit>;
var
  mAction: TLspCodeAction;
  mFiles: TLspFileEdits;
begin
  Result := nil;
  for mAction in AActions do
  begin
    if SameText(mAction.Tag, ATag) and (mAction.Disabled = '') then
    begin
      for mFiles in mAction.Edit.Files do
      begin
        if TPathKeys.Same(mFiles.FileName, AFileName) then
        begin
          Result := Result + mFiles.Edits;
        end;
      end;
      Break;
    end;
  end;
end;

/// <summary>AEdits auf AText angewandt, mit dessen Zeilenumbrüchen; der Cursor verschiebt sich um die Zeilen, die vor
/// ihm dazukommen.</summary>
procedure ApplyEdits(AEdits: TArray<TLspTextEdit>; var AText: TAtlasStatementText);
var
  mIndex, mShift: Integer;
begin
  mShift := 0;
  for mIndex := 0 to High(AEdits) do
  begin
    AEdits[mIndex].NewText := StringReplace(StringReplace(AEdits[mIndex].NewText, #13#10, #10, [rfReplaceAll]),
      #10, AText.LineBreak, [rfReplaceAll]);
    if AEdits[mIndex].EndPos.Line < AText.CursorLine then
    begin
      Inc(mShift, BreakCount(AEdits[mIndex].NewText) - (AEdits[mIndex].EndPos.Line - AEdits[mIndex].StartPos.Line));
    end;
  end;
  AText.Text := TLspEdits.Apply(AText.Text, AEdits);
  Inc(AText.CursorLine, mShift);
end;

/// <summary>Cursor in den ersten Zweig, wenn die leere Cursorzeile davor wegfallen kann.</summary>
procedure EnterFirstBranch(var AText: TAtlasStatementText);
var
  mLines: TArray<string>;
begin
  mLines := AText.Text.Split([#13#10, #10]);
  if TAtlasStatementCompleter.AfterCaseBranches(mLines, AText.CursorLine, AText.CursorCharacter) then
  begin
    AText.Text := string.Join(AText.LineBreak, mLines);
  end;
end;

{ TAtlasStatementFollowUps }

class procedure TAtlasStatementFollowUps.Run(const AActions: TAtlasStatementActionsFunc;
  const AEdit: TAtlasStatementEdit; var AText: TAtlasStatementText; out AError: string);
var
  mEdits: TArray<TLspTextEdit>;
begin
  AError := '';
  if AEdit.FollowUp = TAtlasStatementFollowUp.None then
  begin
    Exit;
  end;
  try
    mEdits := EditsOf(AActions(AText.FileName, AText.Text, TLspTextPosition.Create(AEdit.FollowLine,
      AEdit.FollowCharacter)), cTags[AEdit.FollowUp], AText.FileName);
    if mEdits = nil then
    begin
      Exit;
    end;
    ApplyEdits(mEdits, AText);
    if AEdit.FollowUp = TAtlasStatementFollowUp.CaseBranches then
    begin
      EnterFirstBranch(AText);
    end;
  except
    on E: ELspClientError do
      AError := E.Message;
    on E: ELspEditError do
      AError := E.Message;
  end;
end;

end.
