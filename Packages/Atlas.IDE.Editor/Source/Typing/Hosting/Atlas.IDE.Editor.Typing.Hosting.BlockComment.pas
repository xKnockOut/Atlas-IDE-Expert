/// <summary>Blockkommentar umschalten im Editor (Umschalt+Alt+A): Puffer, Cursor und Markierung.</summary>
/// <remarks>
/// Blockkommentar umschalten (#703) im Editor, Umschalt+Alt+A. Was sich
/// ändert, berechnet Atlas.IDE.Editor.Typing.BlockComment (über IAtlasBlockCommentRules); hier bleiben Puffer,
/// Cursor und Markierung.
/// - Eine Änderung ist ein Schreiber der IDE (CreateUndoableWriter), also ein
///   Rückgängig-Schritt; geschrieben wird nur der geänderte Ausschnitt.
/// - Die Markierung bleibt auf demselben Text, ohne Markierung wandert der
///   Cursor mit.
/// - Lehnt Atlas ab (} und *) in der Markierung, Rückfall „refuse“), steht eine
///   Zeile in der Meldungsansicht.
/// - keys.toggleBlockComment aus: Befehl und Kürzel fehlen.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.BlockComment;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Typing.Contract.BlockComment;

type
  TAtlasIdeBlockComment = class
  private class var
    FMessage: TProc<string>;
    FRules: IAtlasBlockCommentRules;
  public
    /// <summary>AMessage zeigt eine Zeile in der Meldungsansicht; ARules rechnet das Umschalten.</summary>
    class procedure Install(const AMessage: TProc<string>; const ARules: IAtlasBlockCommentRules); static;
    /// <summary>Vergisst Meldung und Regeln.</summary>
    class procedure Uninstall; static;
    /// <summary>keys.toggleBlockComment an (für Palette und Tastenkürzel)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Optionen aus den Einstellungen; Vorgaben ohne Anmeldung.</summary>
    class function Options: TAtlasBlockCommentOptions; static;
    /// <summary>Schaltet im oberen Editor um.</summary>
    class procedure Run; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Editor.Typing.Hosting.Settings,
  Atlas.IDE.Editor.Typing.Hosting.Texts,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Editor.Navigation;

function PositionOf(const ALines: TArray<string>; ARow, AColumn, ATabWidth: Integer): TLspTextPosition;
var
  mLineText: string;
begin
  mLineText := '';
  if (ARow >= 1) and (ARow <= Length(ALines)) then
  begin
    mLineText := ALines[ARow - 1];
  end;
  Result := TLspTextPosition.Create(ARow - 1, TLspSession.ColumnToIndex(mLineText, AColumn, ATabWidth));
end;

type
  // Text und Markierung des oberen Editors vor dem Umschalten.
  TBlockCommentSource = record
    View: IOTAEditView;
    Text: string;
    LineBreak: string;
    Lines: TArray<string>;
    TabWidth: Integer;
    SelectionStart: TLspTextPosition;
    SelectionEnd: TLspTextPosition;
    HasSelection: Boolean;
  end;

/// <summary>AView hat einen beschreibbaren Puffer.</summary>
function Writable(const AView: IOTAEditView): Boolean;
begin
  Result := (AView <> nil) and (AView.Buffer <> nil) and not AView.Buffer.IsReadOnly;
end;

/// <summary>Text, Zeilen und Markierung (ohne Markierung der Cursor) aus AView.</summary>
function ReadSource(const AView: IOTAEditView): TBlockCommentSource;
var
  mCursor: TOTAEditPos;
  mBlock: IOTAEditBlock;
begin
  Result.View := AView;
  Result.Text := TAtlasEditorBuffer.Text(AView.Buffer);
  Result.LineBreak := #10;
  if Pos(#13#10, Result.Text) > 0 then
  begin
    Result.LineBreak := #13#10;
  end;
  Result.Lines := Result.Text.Split([#13#10, #10]);
  Result.TabWidth := TAtlasEditorBuffer.TabWidth(AView.Buffer);
  mCursor := AView.CursorPos;
  Result.SelectionStart := PositionOf(Result.Lines, mCursor.Line, mCursor.Col, Result.TabWidth);
  Result.SelectionEnd := Result.SelectionStart;
  mBlock := AView.Block;
  Result.HasSelection := (mBlock <> nil) and mBlock.IsValid and (mBlock.Size > 0);
  if Result.HasSelection then
  begin
    Result.SelectionStart := PositionOf(Result.Lines, mBlock.StartingRow, mBlock.StartingColumn, Result.TabWidth);
    Result.SelectionEnd := PositionOf(Result.Lines, mBlock.EndingRow, mBlock.EndingColumn, Result.TabWidth);
  end;
end;

/// <summary>Schreibt AToggled in den Puffer von ASource; Markierung bzw. Cursor wandern mit dem Text.</summary>
procedure WriteToggled(const ASource: TBlockCommentSource; const AToggled: TAtlasBlockCommentResult);
var
  mView: IOTAEditView;
begin
  mView := ASource.View;
  TAtlasEditorSnapshots.WriteDifference(mView.Buffer, ASource.Text, string.Join(ASource.LineBreak, AToggled.Lines));
  if ASource.HasSelection then
  begin
    mView.Block.Style := btNonInclusive;
    mView.CursorPos := TAtlasIdeNavigation.EditPosOf(AToggled.Lines, AToggled.SelectionStart, ASource.TabWidth);
    mView.Block.BeginBlock;
    mView.CursorPos := TAtlasIdeNavigation.EditPosOf(AToggled.Lines, AToggled.SelectionEnd, ASource.TabWidth);
    mView.Block.EndBlock;
  end
  else
  begin
    mView.CursorPos := TAtlasIdeNavigation.EditPosOf(AToggled.Lines, AToggled.SelectionStart, ASource.TabWidth);
  end;
  mView.MoveViewToCursor;
  mView.Paint;
end;

{ TAtlasIdeBlockComment }

class procedure TAtlasIdeBlockComment.Install(const AMessage: TProc<string>; const ARules: IAtlasBlockCommentRules);
begin
  FMessage := AMessage;
  FRules := ARules;
end;

class procedure TAtlasIdeBlockComment.Uninstall;
begin
  FMessage := nil;
  FRules := nil;
end;

class function TAtlasIdeBlockComment.Enabled: Boolean;
begin
  Result := TAtlasEditorSettings.Current.ToggleBlockComment;
end;

class function TAtlasIdeBlockComment.Options: TAtlasBlockCommentOptions;
var
  mSettings: TAtlasPluginSettings;
begin
  Result := TAtlasBlockCommentOptions.Defaults;
  if FRules = nil then
  begin
    Exit;
  end;
  mSettings := TAtlasEditorSettings.Current;
  Result.Style := FRules.StyleOf(mSettings.ToggleBlockCommentStyle);
  Result.Fallback := FRules.FallbackOf(mSettings.ToggleBlockCommentFallback);
  Result.OwnLines := TAtlasTypingSettings.From(mSettings).ToggleBlockCommentOwnLines;
  Result.Scope := FRules.ScopeOf(mSettings.ToggleBlockCommentWithoutSelection);
end;

class procedure TAtlasIdeBlockComment.Run;
var
  mView: IOTAEditView;
  mSource: TBlockCommentSource;
  mToggled: TAtlasBlockCommentResult;
begin
  if not Enabled or (FRules = nil) then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  if not Writable(mView) then
  begin
    Exit;
  end;
  mSource := ReadSource(mView);
  mToggled := FRules.Toggle(mSource.Lines, mSource.SelectionStart, mSource.SelectionEnd, Options);
  if mToggled.Kind = TAtlasBlockCommentKind.Refused then
  begin
    if Assigned(FMessage) then
    begin
      FMessage(TAtlasTypingUiTexts.Text(TAtlasTypingUiTextId.ToggleBlockCommentRefused));
    end;
  end
  else if mToggled.Kind <> TAtlasBlockCommentKind.None then
  begin
    WriteToggled(mSource, mToggled);
  end;
end;

end.
