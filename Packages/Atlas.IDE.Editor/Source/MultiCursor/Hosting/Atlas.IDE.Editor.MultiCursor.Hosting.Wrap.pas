/// <summary>Markierung beim Tippen umschließen im Editor: Taste, Puffer und Markierung.</summary>
/// <remarks>
/// Markierung beim Tippen umschließen (#672) im Editor. Was mit dem Text
/// geschieht, rechnet Atlas.IDE.Editor.MultiCursor.Wrap aus; hier bleiben Taste,
/// Puffer und Markierung.
/// - Application.OnMessage fängt im Editor ein Zeichen (WM_CHAR, also auch
///   AltGr wie { und [) nur ab, wenn Text markiert ist und das Zeichen nach
///   editor.wrapSelection.chars umschließt; sonst tippt die IDE wie immer.
///   Lässt sich die Markierung nicht umschließen (' in einem String, &lt; ohne
///   Typnamen davor), geht das Zeichen ebenfalls an die IDE.
/// - Spaltenblock: jede Zeile einzeln; mehrere Einfügemarken (#589) erledigt
///   Atlas.IDE.Editor.MultiCursor.Hosting.Editor mit demselben Kern.
/// - Ein Schreiber (CreateUndoableWriter), also ein Rückgängig-Schritt; danach
///   liegt die Markierung wieder auf dem ursprünglichen Text.
/// - Nie bei offener Vervollständigung, im Platzhalter-Modus, mit mehreren
///   Einfügemarken oder beim Mitziehen von Bezeichnern (#658).
/// - editor.wrapSelection aus: keine Wirkung.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.MultiCursor.Hosting.Wrap;

interface

uses
  System.SysUtils,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.AppEvnts,
  Atlas.IDE.Editor.MultiCursor.Contract;

type
  TAtlasIdeWrapSelection = class
  private class var
    FInstance: TAtlasIdeWrapSelection;
    FRules: IAtlasMultiCursorRules;
  private
    FBusy: TFunc<Boolean>;
    FMessages: TApplicationEvents;
    /// <summary>Zeichen im Editor: bei Markierung und öffnendem Zeichen die Markierung umschließen statt
    /// überschreiben.</summary>
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
  public
    /// <summary>ABusy: Vervollständigung offen oder Platzhalter-Modus aktiv?</summary>
    constructor Create(const ABusy: TFunc<Boolean>);
    destructor Destroy; override;
    /// <summary>ABusy: True, solange Atlas keine Taste abfangen darf (Vervollständigung, Platzhalter, mehrere
    /// Einfügemarken, Mitziehen). ARules rechnet das Umschließen.</summary>
    class procedure Install(const ABusy: TFunc<Boolean>; const ARules: IAtlasMultiCursorRules); static;
    /// <summary>Meldet das Feature ab und gibt Instanz und Regeln frei.</summary>
    class procedure Uninstall; static;
    /// <summary>editor.wrapSelection an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Zeichen, die umschließen (editor.wrapSelection.chars, bereinigt).</summary>
    class function Chars: string; static;
    /// <summary>Umschließt die Markierung im oberen Editor mit AOpen; False, wenn die IDE das Zeichen tippen soll.
    /// </summary>
    class function Run(AOpen: Char): Boolean; static;
  end;

implementation

uses
  System.Math,
  Vcl.Controls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Text.Lines,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.IDE.Editor.MultiCursor.Hosting.Settings;

function EditPos(const ALines: TArray<string>; const APosition: TLspTextPosition; ATabWidth: Integer): TOTAEditPos;
begin
  Result.Line := APosition.Line + 1;
  Result.Col := TLspSession.IndexToColumn(TTextLines.LineAt(ALines, APosition.Line), APosition.Character, ATabWidth);
end;

function PositionOf(const ALines: TArray<string>; ARow, AColumn, ATabWidth: Integer): TLspTextPosition;
begin
  Result := TLspTextPosition.Create(ARow - 1,
    TLspSession.ColumnToIndex(TTextLines.LineAt(ALines, ARow - 1), AColumn, ATabWidth));
end;

/// <summary>AView hat einen beschreibbaren Puffer und eine Markierung.</summary>
function WritableSelection(const AView: IOTAEditView): Boolean;
var
  mBlock: IOTAEditBlock;
begin
  Result := (AView <> nil) and (AView.Buffer <> nil) and not AView.Buffer.IsReadOnly;
  if Result then
  begin
    mBlock := AView.Block;
    Result := (mBlock <> nil) and mBlock.IsValid and (mBlock.Size > 0);
  end;
end;

/// <summary>Bereiche der Markierung ABlock in ALines: einer, im Spaltenblock je Zeile der Ausschnitt zwischen den
/// Spalten (zu kurze Zeilen bleiben, wie sie sind).</summary>
function BlockRanges(const ABlock: IOTAEditBlock; const ALines: TArray<string>; ATabWidth: Integer):
  TArray<TLspRange>;
var
  mRow, mFirstColumn, mLastColumn: Integer;
  mStart, mStop: TLspTextPosition;
begin
  if ABlock.Style <> btColumn then
  begin
    mStart := PositionOf(ALines, ABlock.StartingRow, ABlock.StartingColumn, ATabWidth);
    mStop := PositionOf(ALines, ABlock.EndingRow, ABlock.EndingColumn, ATabWidth);
    Result := [TLspRange.Create(mStart.Line, mStart.Character, mStop.Line, mStop.Character)];
    Exit;
  end;
  Result := nil;
  mFirstColumn := Min(ABlock.StartingColumn, ABlock.EndingColumn);
  mLastColumn := Max(ABlock.StartingColumn, ABlock.EndingColumn);
  for mRow := ABlock.StartingRow to ABlock.EndingRow do
  begin
    mStart := PositionOf(ALines, mRow, mFirstColumn, ATabWidth);
    mStop := PositionOf(ALines, mRow, mLastColumn, ATabWidth);
    if mStart.Character < Length(TTextLines.LineAt(ALines, mRow - 1)) then
    begin
      Result := Result + [TLspRange.Create(mStart.Line, mStart.Character, mStop.Line, mStop.Character)];
    end;
  end;
end;

/// <summary>Schreibt AWrapped in den Puffer von AView (Text AText) und legt die Markierung wieder auf den
/// ursprünglichen Text, als Spaltenblock, wenn AColumn.</summary>
procedure WriteWrapped(const AView: IOTAEditView; const AText: string; const AWrapped: TAtlasWrapResult;
  AColumn: Boolean; ATabWidth: Integer);
var
  mLineBreak: string;
begin
  mLineBreak := #10;
  if Pos(#13#10, AText) > 0 then
  begin
    mLineBreak := #13#10;
  end;
  TAtlasEditorSnapshots.WriteDifference(AView.Buffer, AText, string.Join(mLineBreak, AWrapped.Lines));
  if AColumn then
  begin
    AView.Block.Style := btColumn;
  end
  else
  begin
    AView.Block.Style := btNonInclusive;
  end;
  AView.CursorPos := EditPos(AWrapped.Lines, AWrapped.Selections[0].StartPos, ATabWidth);
  AView.Block.BeginBlock;
  AView.CursorPos := EditPos(AWrapped.Lines, AWrapped.Selections[High(AWrapped.Selections)].EndPos, ATabWidth);
  AView.Block.EndBlock;
  AView.MoveViewToCursor;
  AView.Paint;
end;

{ TAtlasIdeWrapSelection }

constructor TAtlasIdeWrapSelection.Create(const ABusy: TFunc<Boolean>);
begin
  inherited Create;
  FBusy := ABusy;
  FMessages := TApplicationEvents.Create(nil);
  FMessages.OnMessage := AppMessage;
end;

destructor TAtlasIdeWrapSelection.Destroy;
begin
  FreeAndNil(FMessages);
  FBusy := nil;
  inherited;
end;

procedure TAtlasIdeWrapSelection.AppMessage(var Msg: TMsg; var Handled: Boolean);
var
  mTyped: Char;
begin
  if Handled or (Msg.message <> WM_CHAR) or TAtlasGuard.Disabled(TAtlasFeature.WrapSelection) then
  begin
    Exit;
  end;
  try
    mTyped := Char(Msg.wParam);
    if not TAtlasEditorBuffer.IsEditorWindow(Msg.hwnd) or not Enabled
      or not FRules.WrapAccepts(mTyped, Chars) then
    begin
      Exit;
    end;
    if Assigned(FBusy) and FBusy() then
    begin
      Exit;
    end;
    Handled := Run(mTyped);
  except
    // Keine Exception an die IDE (#493); das Zeichen geht dann normal weiter.
    on E: Exception do
    begin
      Handled := False;
      TAtlasGuard.Report(TAtlasFeature.WrapSelection, E);
    end;
  end;
end;

class procedure TAtlasIdeWrapSelection.Install(const ABusy: TFunc<Boolean>; const ARules: IAtlasMultiCursorRules);
begin
  if FInstance = nil then
  begin
    FRules := ARules;
    FInstance := TAtlasIdeWrapSelection.Create(ABusy);
  end;
end;

class procedure TAtlasIdeWrapSelection.Uninstall;
begin
  FreeAndNil(FInstance);
  FRules := nil;
end;

class function TAtlasIdeWrapSelection.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasEditorSettings.Current;
  Result := (FRules <> nil) and mSettings.Enabled and TAtlasMultiCursorSettings.From(mSettings).WrapSelection;
end;

class function TAtlasIdeWrapSelection.Chars: string;
begin
  if FRules = nil then
  begin
    Result := '';
  end
  else
  begin
    Result := FRules.WrapChars(TAtlasMultiCursorSettings.Current.WrapSelectionChars);
  end;
end;

class function TAtlasIdeWrapSelection.Run(AOpen: Char): Boolean;
var
  mView: IOTAEditView;
  mText: string;
  mLines: TArray<string>;
  mWrapped: TAtlasWrapResult;
  mTabWidth: Integer;
  mColumn: Boolean;
begin
  Result := False;
  mView := TAtlasEditorBuffer.ActiveView;
  // Ohne Markierung bleibt alles wie in der IDE.
  if (FRules = nil) or not WritableSelection(mView) then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mLines := mText.Split([#13#10, #10]);
  mTabWidth := TAtlasEditorBuffer.TabWidth(mView.Buffer);
  mColumn := mView.Block.Style = btColumn;
  Result := FRules.Wrap(mLines, BlockRanges(mView.Block, mLines, mTabWidth), AOpen, Chars, mWrapped);
  if Result then
  begin
    WriteWrapped(mView, mText, mWrapped, mColumn, mTabWidth);
  end;
end;

end.
