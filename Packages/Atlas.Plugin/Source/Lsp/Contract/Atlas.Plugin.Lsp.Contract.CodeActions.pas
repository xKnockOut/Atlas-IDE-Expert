/// <summary>Code-Aktion des Servers (#399) als Contract, damit Contracts anderer Features sie führen dürfen.</summary>
/// <remarks>Lesen aus JSON bleibt in Atlas.Plugin.Lsp.Session.Json (TLspCodeActionReader), das die Typen als Alias
/// weiterführt.</remarks>
unit Atlas.Plugin.Lsp.Contract.CodeActions;

interface

uses
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits;

type
  /// <summary>Abwählbarer Teil einer Code-Aktion aus data.choices (#2054).</summary>
  TLspCodeActionChoice = record
    Title: string;
    /// <summary>0-basiert.</summary>
    Line: Integer;
  end;

  /// <summary>Code-Aktion oder Befehl aus textDocument/codeAction (#399).</summary>
  TLspCodeAction = record
    Title: string;
    Kind: string;
    Preferred: Boolean;
    /// <summary>Grund, warum die Aktion gerade nicht geht; leer, wenn sie geht.</summary>
    Disabled: string;
    /// <summary>Erst Edit anwenden, dann Command ausführen (LSP).</summary>
    Edit: TLspWorkspaceEdit;
    /// <summary>Befehl ohne Edit oder nach dem Edit; leer ohne.</summary>
    Command: string;
    /// <summary>Argumente des Befehls als JSON-Array; '[]' ohne.</summary>
    ArgumentsJson: string;
    /// <summary>Kennung aus data.tag, z. B. "uses.remove" (#621); '' ohne.</summary>
    Tag: string;
    /// <summary>Vorschau aus data.preview (#663): vor dem Übernehmen zeigen; '' ohne.</summary>
    Preview: string;
    /// <summary>Regel des behobenen Treffers aus diagnostics[0].code (#909); '' ohne.</summary>
    Rule: string;
    /// <summary>Abwählbare Teile aus data.choices (#2054); nil ohne.</summary>
    Choices: TArray<TLspCodeActionChoice>;
    /// <summary>Je Edit der einen Datei die Teile, die alle gewählt sein müssen (data.editChoices).</summary>
    EditChoices: TArray<TArray<Integer>>;
    /// <summary>Die Aktion nur mit den Edits, deren Teile alle in AChosen gewählt sind (#2054). Ohne Teile oder
    /// bei mehr als einer Datei unverändert.</summary>
    function WithChoices(const AChosen: TArray<Boolean>): TLspCodeAction;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract;

/// <summary>Sind alle Teile in ANeeded in AChosen gewählt?</summary>
function AllChosen(const ANeeded: TArray<Integer>; const AChosen: TArray<Boolean>): Boolean;
var
  mChoice: Integer;
begin
  Result := True;
  for mChoice in ANeeded do
  begin
    Result := Result and (mChoice >= 0) and (mChoice <= High(AChosen)) and AChosen[mChoice];
  end;
end;

{ TLspCodeAction }

function TLspCodeAction.WithChoices(const AChosen: TArray<Boolean>): TLspCodeAction;
var
  mIndex: Integer;
  mKept: TArray<TLspTextEdit>;
begin
  Result := Self;
  if (Choices = nil) or (Length(Edit.Files) <> 1) then
  begin
    Exit;
  end;
  mKept := nil;
  for mIndex := 0 to High(Edit.Files[0].Edits) do
  begin
    if (mIndex > High(EditChoices)) or AllChosen(EditChoices[mIndex], AChosen) then
    begin
      mKept := mKept + [Edit.Files[0].Edits[mIndex]];
    end;
  end;
  // Eigene Kopie des Arrays: Result teilt sonst die Dateiliste mit Self.
  Result.Edit.Files := Copy(Edit.Files);
  Result.Edit.Files[0].Edits := mKept;
end;

end.
