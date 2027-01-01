/// <summary>Auswahl im Editor erweitern und verkleinern, F3 mit Markierung.</summary>
/// <remarks>
/// Auswahl erweitern und verkleinern (#399, textDocument/selectionRange) und F3 bzw. Umschalt+F3 mit einzeiliger
/// Markierung. Vor jeder Anfrage bekommt der Server den aktuellen Text der Datei. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Selection.Hosting.Commands;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Editor.Selection.Contract;

type
  /// <summary>Befehle für die Auswahl im oberen Editor.</summary>
  TAtlasIdeSelectionCommands = class
  private
    FRules: IAtlasSelectionRules;
    FView: TAtlasEditorCommandView;
    /// <summary>Cursor beim ersten Erweitern der Auswahl.</summary>
    FAnchorFile: string;
    FAnchor: TLspTextPosition;
    /// <summary>Auswahl einen Schritt erweitern (AExpand) bzw. verkleinern; beim ersten Erweitern wird der Cursor zum
    /// Anker.</summary>
    procedure Step(AExpand: Boolean);
  public
    /// <summary>ARules: Schritte und Suche; AView: Sitzung, Meldungszeile und obere Ansicht.</summary>
    constructor Create(const ARules: IAtlasSelectionRules; const AView: TAtlasEditorCommandView);
    /// <summary>Auswahl um einen Schritt erweitern.</summary>
    procedure Expand;
    /// <summary>Auswahl um einen Schritt verkleinern.</summary>
    procedure Shrink;
    /// <summary>F3 bzw. Umschalt+F3 mit einzeiliger Markierung: nächstes bzw. vorheriges Vorkommen markieren
    /// und als Suchtext der IDE übernehmen. False ohne solche Markierung (die Taste geht an die IDE). Mit
    /// „Gleichen Text hervorheben“ (#709) gelten dessen Optionen; ist dort F3 abgeschaltet, geht die Taste bei
    /// passender Markierung an die IDE.</summary>
    function TryFind(ABackward: Boolean): Boolean;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.SelectionMatches,
  Atlas.Plugin.Editor.Settings,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Suchtext von F3 mit den Optionen von „Gleichen Text hervorheben“ (Matching), sonst als Text.</summary>
  TNeedleSearch = record
    Needle: string;
    Matching: Boolean;
    Options: TAtlasSelectionMatchOptions;
  end;

/// <summary>Suchtext der IDE: Strg+F und „Erneut suchen“ ohne Markierung machen damit weiter. Ohne Position oder
/// Suchoptionen (Ansicht im Abbau) bleibt der Suchtext, wie er ist.</summary>
procedure TakeSearchText(const AView: IOTAEditView; const ANeedle: string);
var
  mPosition: IOTAEditPosition;
  mOptions: IOTASearchOptions;
begin
  mPosition := AView.Position;
  if mPosition = nil then
  begin
    Exit;
  end;
  mOptions := mPosition.SearchOptions;
  if mOptions = nil then
  begin
    Exit;
  end;
  try
    mOptions.SearchText := ANeedle;
  except
    // Der Suchtext ist Zugabe: Die Markierung des Treffers geht trotzdem weiter. Ins Protokoll, damit ein
    // Fehler der IDE an dieser Stelle sichtbar wird statt still zu verschwinden.
    on E: Exception do
      TAtlasGuard.Log('Suchtext der IDE setzen: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
  end;
end;

/// <summary>Einzeilige Markierung der Ansicht als Suchtext; False ohne solche.</summary>
function SelectedNeedle(const AView: IOTAEditView; out ANeedle: string): Boolean;
var
  mBlock: IOTAEditBlock;
begin
  ANeedle := '';
  mBlock := AView.Block;
  Result := (mBlock <> nil) and mBlock.IsValid and (mBlock.Size > 0) and (mBlock.StartingRow = mBlock.EndingRow);
  if Result then
  begin
    ANeedle := mBlock.Text;
    Result := (ANeedle <> '') and (Pos(#10, ANeedle) = 0) and (Pos(#13, ANeedle) = 0);
  end;
end;

{ TAtlasIdeSelectionCommands }

constructor TAtlasIdeSelectionCommands.Create(const ARules: IAtlasSelectionRules;
  const AView: TAtlasEditorCommandView);
begin
  inherited Create;
  FRules := ARules;
  FView := AView;
end;

procedure TAtlasIdeSelectionCommands.Expand;
begin
  Step(True);
end;

procedure TAtlasIdeSelectionCommands.Shrink;
begin
  Step(False);
end;

procedure TAtlasIdeSelectionCommands.Step(AExpand: Boolean);
var
  mView: IOTAEditView;
  mFileName: string;
  mLines: TArray<string>;
  mSelection, mNext: TLspRange;
  mPosition: TLspTextPosition;
  mChain: TArray<TLspRange>;
  mMoved: Boolean;
begin
  if not FView.Current(mView, mFileName, mLines, mSelection) then
  begin
    Exit;
  end;
  // Erstes Erweitern an dieser Stelle: Der Cursor wird zum Anker.
  if mSelection.IsEmpty and AExpand then
  begin
    FAnchorFile := mFileName;
    FAnchor := mSelection.StartPos;
  end;
  mPosition := FRules.ChainPosition(mSelection, TPathKeys.Same(FAnchorFile, mFileName), FAnchor);
  try
    mChain := FView.Session.SelectionRanges(mFileName, mPosition.Line, mPosition.Character);
  except
    on E: ELspClientError do
    begin
      FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
      Exit;
    end;
  end;
  if AExpand then
  begin
    mMoved := FRules.Expand(mChain, mSelection, mNext);
  end
  else
  begin
    mMoved := FRules.Shrink(mChain, mSelection, mNext);
  end;
  if mMoved then
  begin
    TAtlasEditorCommandView.Select(mView, mLines, mNext);
  end;
end;

function TAtlasIdeSelectionCommands.TryFind(ABackward: Boolean): Boolean;
var
  mCaret: TAtlasEditorCaret;
  mBlock: IOTAEditBlock;
  mSearch: TNeedleSearch;
  mTerm, mLineText: string;
  mRow, mColumn: Integer;
  mFrom: TLspTextPosition;
  mFound: TLspRange;
  mNavigateF3: Boolean;
begin
  Result := False;
  mSearch := Default(TNeedleSearch);
  if not TAtlasEditorCommandView.Caret(mCaret) or not SelectedNeedle(mCaret.View, mSearch.Needle) then
  begin
    Exit;
  end;
  // Gleichen Text hervorheben (#709): F3 springt zwischen dessen Treffern, mit denselben Optionen.
  mSearch.Matching := TAtlasEditorSettings.SelectionMatchesOn(mSearch.Options, mNavigateF3) and
    TAtlasSelectionMatches.Term(mSearch.Needle, mSearch.Options, mTerm);
  mBlock := mCaret.View.Block;
  mRow := mBlock.StartingRow - 1;
  if (mSearch.Matching and not mNavigateF3) or (mRow < 0) or (mRow >= Length(mCaret.Lines)) then
  begin
    Exit;
  end;
  mLineText := mCaret.Lines[mRow];
  mColumn := mBlock.EndingColumn;
  if ABackward then
  begin
    mColumn := mBlock.StartingColumn;
  end;
  mFrom := TLspTextPosition.Create(mRow, TLspSession.ColumnToIndex(mLineText, mColumn, mCaret.TabWidth));
  if mSearch.Matching then
  begin
    Result := TAtlasSelectionMatches.Next(mCaret.Lines, mSearch.Needle, mSearch.Options, mFrom, ABackward, mFound);
  end
  else
  begin
    Result := FRules.Find(mCaret.Lines, mSearch.Needle, mFrom, ABackward, mFound);
  end;
  if Result then
  begin
    TakeSearchText(mCaret.View, mSearch.Needle);
    TAtlasEditorCommandView.Select(mCaret.View, mCaret.Lines, mFound);
  end;
end;

end.
