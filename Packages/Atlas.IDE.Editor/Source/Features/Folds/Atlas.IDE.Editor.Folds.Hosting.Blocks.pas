/// <summary>Große Anweisungsblöcke einklappen, IDE-Teil: Blöcke vom Server holen, Marken setzen und
/// zuklappen.</summary>
/// <remarks>
/// Große Anweisungsblöcke einklappen (#2795, editor.blockFolds), IDE-Teil. Was
/// gefaltet wird und wo die Marken stehen, rechnet IAtlasBlockFolds;
/// die Blöcke liefert der Server (atlas/blockFolds).
/// - „Block einklappen“: innerster Block ab editor.blockFolds.minLines Zeilen um
///   die Schreibmarke. „Große Blöcke einklappen“: alle äußeren solchen Blöcke der
///   Datei. Beide setzen die Marken (ein Rückgängig-Schritt) und klappen nach einer
///   kurzen Pause (die IDE kennt die neue Region erst nach ihrem Durchlauf) über
///   IOTAElideActions an der Anfangsmarke zu.
/// - „Blöcke aufklappen“: klappt die Regionen von Atlas auf und nimmt alle Marken
///   heraus.
/// - Speichern: Ein Modul-Notifier hängt an jeder Datei, in der Atlas gefaltet
///   hat; BeforeSave klappt auf und nimmt die Marken heraus, damit sie nie in die
///   Datei kommen. Nach dem Speichern bleiben die Blöcke offen.
/// Gesichert über TAtlasFeature.RegionFolds (#493). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Folds.Hosting.Blocks;

interface

uses
  System.Generics.Collections,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Text.Lines,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Editor.Folds.Contract.Blocks;

type
  /// <summary>Befehle zum Ein- und Aufklappen großer Blöcke; gibt beim Freigeben Zeitgeber und Notifier ab.
  /// </summary>
  TAtlasIdeBlockFolds = class
  private const
    /// <summary>Pause nach dem Setzen der Marken, bis die IDE die Region kennt.</summary>
    cDelayMs = 300;
    /// <summary>Höchstens so lange auf die Blöcke des Servers warten.</summary>
    cTimeoutMs = 5000;
  private type
    /// <summary>Nimmt vor dem Speichern die Marken aus dem Puffer.</summary>
    TModuleNotifier = class(TInterfacedObject, IOTANotifier, IOTAModuleNotifier)
    private
      FOwner: TAtlasIdeBlockFolds;
      FFileName: string;
      FModule: IOTAModule;
      FIndex: Integer;
    public
      /// <summary>Notifier von AOwner für das Modul AModule.</summary>
      constructor Create(AOwner: TAtlasIdeBlockFolds; const AModule: IOTAModule);
      /// <inheritdoc/>
      procedure AfterSave;
      /// <inheritdoc/>
      procedure BeforeSave;
      /// <inheritdoc/>
      procedure Destroyed;
      /// <inheritdoc/>
      procedure Modified;
      /// <inheritdoc/>
      function CheckOverwrite: Boolean;
      /// <inheritdoc/>
      procedure ModuleRenamed(const NewName: string);
      /// <summary>Beim Modul abmelden; mehrfach aufrufbar.</summary>
      procedure Detach;
      /// <summary>Alle Puffer des Moduls aufklappen und ohne Marken lassen.</summary>
      procedure UnfoldModule;
    end;
  private
    FFolds: IAtlasBlockFolds;
    FView: TAtlasEditorCommandView;
    FTimer: TTimer;
    FNotifiers: TDictionary<string, TModuleNotifier>;
    /// <summary>Datei und Anfangsmarken, die nach der Pause zugeklappt werden.</summary>
    FPendingFile: string;
    FPendingOpen: TArray<TTextPosition>;
    FPendingCursor: TTextPosition;
    /// <summary>Nach der Pause: die gemerkten Blöcke zuklappen.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Gemerkte Blöcke zuklappen, wenn die oberste Ansicht noch die Datei zeigt.</summary>
    procedure CollapsePending;
    /// <summary>Blöcke der Datei AFileName; False mit Meldung, wenn der Server scheitert.</summary>
    function FetchBlocks(const AFileName: string; out ABlocks: TArray<TAtlasBlockFold>): Boolean;
    /// <summary>Setzt die Marken für ABlocks und klappt sie nach der Pause zu.</summary>
    procedure Fold(const AView: IOTAEditView; const ABlocks: TArray<TAtlasBlockFold>);
    /// <summary>Klappt die Regionen von Atlas in ABuffer auf und nimmt alle Marken heraus; False ohne Marken.</summary>
    function Unfold(const ABuffer: IOTAEditBuffer): Boolean;
    /// <summary>Notifier an das Modul von ABuffer hängen, falls noch keiner hängt.</summary>
    procedure Watch(const ABuffer: IOTAEditBuffer);
    /// <summary>ANotifier aus der Liste nehmen, wenn er noch für seine Datei eingetragen ist.</summary>
    procedure Forget(ANotifier: TModuleNotifier);
    /// <summary>Mindestzahl der Zeilen eines großen Blocks (editor.blockFolds.minLines).</summary>
    class function MinLines: Integer; static;
  public
    /// <summary>AFolds rechnet Blöcke und Marken, AView gibt Sitzung, Meldungszeile und obere Ansicht.</summary>
    constructor Create(const AFolds: IAtlasBlockFolds; const AView: TAtlasEditorCommandView);
    destructor Destroy; override;
    /// <summary>editor.blockFolds an und Atlas an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Befehl Atlas.FoldBlock.</summary>
    procedure FoldAtCursor;
    /// <summary>Befehl Atlas.FoldLargeBlocks.</summary>
    procedure FoldLarge;
    /// <summary>Befehl Atlas.UnfoldBlocks.</summary>
    procedure UnfoldAll;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Editor.Folds.Hosting.Texts,
  Atlas.IDE.Editor.Folds.Hosting.Blocks.Settings,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot;

/// <summary>Spalte des Editors (1-basiert) zu APosition im Text ALines.</summary>
function EditorPos(const ALines: TArray<string>; const APosition: TTextPosition; ATabWidth: Integer): TOTAEditPos;
begin
  Result.Line := APosition.Line + 1;
  Result.Col := TLspSession.IndexToColumn(TTextLines.LineAt(ALines, APosition.Line), APosition.Character, ATabWidth);
end;

/// <summary>Schreibmarke auf jede Stelle in APositions setzen und dort zu- (ACollapse) bzw. aufklappen; danach
/// steht die Marke auf ACursor.</summary>
procedure Elide(const AView: IOTAEditView; const APositions: TArray<TTextPosition>; ACollapse: Boolean;
  const ACursor: TTextPosition);
var
  mElide: IOTAElideActions;
  mLines: TArray<string>;
  mTabWidth: Integer;
  mPosition: TTextPosition;
begin
  if not Supports(AView, IOTAElideActions, mElide) then
  begin
    Exit;
  end;
  mLines := TTextLines.SplitAtLineFeed(TAtlasEditorBuffer.Text(AView.Buffer));
  mTabWidth := TAtlasEditorBuffer.TabWidth(AView.Buffer);
  for mPosition in APositions do
  begin
    AView.CursorPos := EditorPos(mLines, mPosition, mTabWidth);
    if ACollapse then
    begin
      mElide.ElideNearestBlock;
    end
    else
    begin
      mElide.UnElideNearestBlock;
    end;
  end;
  AView.CursorPos := EditorPos(mLines, ACursor, mTabWidth);
  AView.MoveViewToCursor;
  AView.Paint;
end;

{ TAtlasIdeBlockFolds.TModuleNotifier }

constructor TAtlasIdeBlockFolds.TModuleNotifier.Create(AOwner: TAtlasIdeBlockFolds; const AModule: IOTAModule);
begin
  inherited Create;
  FOwner := AOwner;
  FModule := AModule;
  FFileName := TPathKeys.KeyOf(AModule.FileName);
  FIndex := -1;
end;

procedure TAtlasIdeBlockFolds.TModuleNotifier.AfterSave;
begin
  // Die Blöcke bleiben nach dem Speichern offen; neu falten setzte die Datei wieder auf geändert.
end;

procedure TAtlasIdeBlockFolds.TModuleNotifier.BeforeSave;
begin
  TAtlasGuard.Run(TAtlasFeature.RegionFolds, UnfoldModule);
end;

procedure TAtlasIdeBlockFolds.TModuleNotifier.UnfoldModule;
var
  mIndex: Integer;
  mBuffer: IOTAEditBuffer;
begin
  if FModule = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to FModule.ModuleFileCount - 1 do
  begin
    if Supports(FModule.ModuleFileEditors[mIndex], IOTAEditBuffer, mBuffer) then
    begin
      FOwner.Unfold(mBuffer);
    end;
  end;
end;

procedure TAtlasIdeBlockFolds.TModuleNotifier.Destroyed;
begin
  Detach;
end;

procedure TAtlasIdeBlockFolds.TModuleNotifier.Modified;
begin
  // Änderungen am Puffer betreffen die Marken nicht.
end;

function TAtlasIdeBlockFolds.TModuleNotifier.CheckOverwrite: Boolean;
begin
  Result := True;
end;

procedure TAtlasIdeBlockFolds.TModuleNotifier.ModuleRenamed(const NewName: string);
begin
  // Unter dem neuen Namen findet Watch das Modul nicht mehr; ein zweiter Notifier schadet nicht.
end;

procedure TAtlasIdeBlockFolds.TModuleNotifier.Detach;
var
  mKeep: IOTANotifier;
  mModule: IOTAModule;
begin
  // Selbst festhalten: Das Abmelden gibt die Referenz der IDE frei.
  mKeep := Self;
  if FOwner <> nil then
  begin
    FOwner.Forget(Self);
  end;
  // Meldet die IDE danach noch etwas, gibt es die Befehle vielleicht nicht mehr.
  FOwner := nil;
  mModule := FModule;
  FModule := nil;
  if (mModule <> nil) and (FIndex >= 0) then
  begin
    mModule.RemoveNotifier(FIndex);
  end;
  FIndex := -1;
end;

{ TAtlasIdeBlockFolds }

constructor TAtlasIdeBlockFolds.Create(const AFolds: IAtlasBlockFolds; const AView: TAtlasEditorCommandView);
begin
  inherited Create;
  FFolds := AFolds;
  FView := AView;
  FNotifiers := TDictionary<string, TModuleNotifier>.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cDelayMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasIdeBlockFolds.Destroy;
var
  mNotifier: TModuleNotifier;
begin
  FreeAndNil(FTimer);
  for mNotifier in FNotifiers.Values.ToArray do
  begin
    mNotifier.Detach;
  end;
  FreeAndNil(FNotifiers);
  FPendingOpen := nil;
  inherited Destroy;
end;

procedure TAtlasIdeBlockFolds.TimerTick(Sender: TObject);
begin
  FTimer.Enabled := False;
  TAtlasGuard.Run(TAtlasFeature.RegionFolds, CollapsePending);
end;

procedure TAtlasIdeBlockFolds.CollapsePending;
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.TopSourceView;
  if (mView <> nil) and TPathKeys.Same(mView.Buffer.FileName, FPendingFile) then
  begin
    Elide(mView, FPendingOpen, True, FPendingCursor);
  end;
  FPendingOpen := nil;
  FPendingFile := '';
end;

class function TAtlasIdeBlockFolds.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasEditorSettings.Current;
  Result := mSettings.Enabled and TAtlasBlockFoldsSettings.From(mSettings).BlockFolds;
end;

class function TAtlasIdeBlockFolds.MinLines: Integer;
begin
  Result := TAtlasBlockFoldsSettings.Current.BlockFoldsMinLines;
end;

procedure TAtlasIdeBlockFolds.Forget(ANotifier: TModuleNotifier);
begin
  if FNotifiers.ContainsKey(ANotifier.FFileName) and (FNotifiers[ANotifier.FFileName] = ANotifier) then
  begin
    FNotifiers.Remove(ANotifier.FFileName);
  end;
end;

procedure TAtlasIdeBlockFolds.Watch(const ABuffer: IOTAEditBuffer);
var
  mModule: IOTAModule;
  mNotifier: TModuleNotifier;
begin
  mModule := ABuffer.Module;
  if (mModule = nil) or FNotifiers.ContainsKey(TPathKeys.KeyOf(mModule.FileName)) then
  begin
    Exit;
  end;
  mNotifier := TModuleNotifier.Create(Self, mModule);
  FNotifiers.Add(mNotifier.FFileName, mNotifier);
  mNotifier.FIndex := mModule.AddNotifier(mNotifier);
end;

function TAtlasIdeBlockFolds.FetchBlocks(const AFileName: string; out ABlocks: TArray<TAtlasBlockFold>): Boolean;
var
  mAnswer: TJSONValue;
begin
  ABlocks := nil;
  try
    mAnswer := FView.Session.RunRequest(cAtlasBlockFoldsMethod, FFolds.Params(TLspSession.PathToUri(AFileName)),
      cTimeoutMs, nil);
  except
    on E: ELspClientError do
    begin
      FView.Say(E.Message);
      Exit(False);
    end;
  end;
  try
    ABlocks := FFolds.FromJson(mAnswer);
  finally
    mAnswer.Free;
  end;
  Result := True;
end;

procedure TAtlasIdeBlockFolds.Fold(const AView: IOTAEditView; const ABlocks: TArray<TAtlasBlockFold>);
var
  mText: string;
  mBlock: TAtlasBlockFold;
  mCursor: TTextPosition;
  mCaret: TAtlasEditorCaret;
begin
  if not TAtlasEditorCommandView.Caret(mCaret) then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(AView.Buffer);
  mCursor := TTextPosition.Create(mCaret.Row, mCaret.Character);
  FPendingOpen := nil;
  for mBlock in ABlocks do
  begin
    FPendingOpen := FPendingOpen + [mBlock.OpenPos];
    // Eine Schreibmarke im gefalteten Teil wäre unsichtbar: an den Anfang des Blocks.
    if (mCursor.Line > mBlock.OpenPos.Line) and (mCursor.Line <= mBlock.ClosePos.Line) then
    begin
      mCursor := mBlock.OpenPos;
    end;
  end;
  Watch(AView.Buffer);
  TAtlasEditorSnapshots.WriteEdits(AView.Buffer, mText, FFolds.FoldEdits(mText, ABlocks));
  FPendingFile := AView.Buffer.FileName;
  FPendingCursor := mCursor;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

function TAtlasIdeBlockFolds.Unfold(const ABuffer: IOTAEditBuffer): Boolean;
var
  mText: string;
  mMarkers: TArray<TAtlasBlockMarker>;
  mFolded: TArray<TAtlasFoldedBlock>;
  mPositions: TArray<TTextPosition>;
  mPair: TAtlasFoldedBlock;
  mCursor: TOTAEditPos;
begin
  mText := TAtlasEditorBuffer.Text(ABuffer);
  mMarkers := FFolds.Markers(mText);
  Result := Length(mMarkers) > 0;
  if not Result then
  begin
    Exit;
  end;
  // Erst aufklappen (außen zuerst), solange die Regionen noch stehen, dann die Marken heraus.
  mFolded := FFolds.Folded(mMarkers);
  mPositions := nil;
  for mPair in mFolded do
  begin
    mPositions := mPositions + [TTextPosition.Create(mPair.Open.Line, 0)];
  end;
  if ABuffer.TopView <> nil then
  begin
    mCursor := ABuffer.TopView.CursorPos;
    Elide(ABuffer.TopView, mPositions, False, TTextPosition.Create(mCursor.Line - 1, 0));
    ABuffer.TopView.CursorPos := mCursor;
  end;
  TAtlasEditorSnapshots.WriteEdits(ABuffer, mText, FFolds.RemoveEdits(mMarkers));
end;

procedure TAtlasIdeBlockFolds.FoldAtCursor;
var
  mView: IOTAEditView;
  mFileName: string;
  mLines: TArray<string>;
  mSelection: TLspRange;
  mBlocks: TArray<TAtlasBlockFold>;
  mIndex: Integer;
begin
  if not Enabled or not FView.Current(mView, mFileName, mLines, mSelection) or not FetchBlocks(mFileName, mBlocks) then
  begin
    Exit;
  end;
  mIndex := FFolds.Innermost(mBlocks, mSelection.StartPos.Line, MinLines);
  if mIndex < 0 then
  begin
    FView.Say(Format(TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.NoBlockAtCursor), [MinLines]));
    Exit;
  end;
  Fold(mView, TArray<TAtlasBlockFold>.Create(mBlocks[mIndex]));
end;

procedure TAtlasIdeBlockFolds.FoldLarge;
var
  mView: IOTAEditView;
  mFileName: string;
  mLines: TArray<string>;
  mSelection: TLspRange;
  mBlocks: TArray<TAtlasBlockFold>;
begin
  if not Enabled or not FView.Current(mView, mFileName, mLines, mSelection) or not FetchBlocks(mFileName, mBlocks) then
  begin
    Exit;
  end;
  mBlocks := FFolds.Large(mBlocks, MinLines);
  if Length(mBlocks) = 0 then
  begin
    FView.Say(Format(TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.NoLargeBlocks), [MinLines]));
    Exit;
  end;
  Fold(mView, mBlocks);
end;

procedure TAtlasIdeBlockFolds.UnfoldAll;
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.TopSourceView;
  if not Enabled or (mView = nil) then
  begin
    Exit;
  end;
  if not Unfold(mView.Buffer) then
  begin
    FView.Say(TAtlasRegionFoldsTexts.Text(TAtlasRegionFoldsText.NoFoldedBlocks));
  end;
end;

end.
