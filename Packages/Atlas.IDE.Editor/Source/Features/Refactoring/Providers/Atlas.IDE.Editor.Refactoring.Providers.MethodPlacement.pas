/// <summary>Methodenrümpfe in Deklarationsreihenfolge im Editor: neue Rümpfe einordnen und die Unit ordnen
/// (#660).</summary>
/// <remarks>
/// Ordnen und Einfügestelle rechnet der Server (atlas.server.methodOrder), Argumente, Antwort und die eine Änderung
/// Atlas.IDE.Editor.Refactoring.Internals.MethodPlacement; hier bleiben Ablauf von Zeitgeber, Vorschau und Schreiben;
/// Puffer, Zeitgeber und Vorschau selbst kommen als Dienste über den Konstruktor.
/// - Neue Rümpfe: Nach jeder Änderung wartet ein Zeitgeber, bis der Editor
///   400 ms ruht, und vergleicht den Puffer mit dem letzten Stand. Ist ein
///   Methodenkopf dazugekommen (Strg+Umschalt+C der IDE, Atlas-Aktionen wie
///   „Methode anlegen“), fragt Atlas den Server, wohin der Rumpf gehört.
///   Steht er falsch, nimmt Atlas den letzten Schritt zurück und schreibt
///   Vervollständigung und Verschieben als einen Schritt: Ein Strg+Z stellt
///   den Stand davor her. Lässt sich der Schritt nicht sauber zurücknehmen
///   (mehrere Schritte, andere Änderungen dazwischen), wird nur verschoben,
///   als eigener Schritt. Die Schreibmarke wandert im Rumpf mit.
/// - Befehl „implementation wie Klasse ordnen“ (Menü Atlas, Palette,
///   Kontextmenü): Vorschau mit Richtung und Abstand je Methode („↑ 3“) und
///   den stehen bleibenden („bleibt: in einer Region“), dann ein
///   Rückgängig-Schritt und ein Eintrag in den Atlas-Änderungen.
/// - editor.methodPlacement = off oder Atlas aus: kein Verschieben, der Befehl
///   meldet, dass er abgeschaltet ist.
/// Gesichert über TAtlasFeature.MethodPlacement (#493). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Providers.MethodPlacement;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Editor.Refactoring.Internals.MethodPlacement,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.IDE.Editor.Refactoring.Contract.Commands,
  Atlas.Plugin.Notifications.MessageSink;

type
  TAtlasMethodPlacementSessionFunc = TFunc<TLspSession>;

  /// <summary>Methodenreihenfolge im Editor; Create startet den Zeitgeber, die Freigabe hält ihn an.</summary>
  TAtlasMethodPlacementProvider = class(TInterfacedObject, IAtlasMethodPlacement)
  private const
    /// <summary>Kurze Antwort beim Einfügen; das Ordnen der Unit darf länger dauern.</summary>
    cPlaceTimeoutMs = 3000;
    cArrangeTimeoutMs = 15000;
  private
    FServices: TAtlasRefactoringServices;
    FSession: TAtlasMethodPlacementSessionFunc;
    FMessage: TAtlasMessageSink;
    FPolicy: TFunc<TAtlasUnopenedPolicy>;
    FTimer: IAtlasRefactoringTimer;
    // Letzter Stand der aktiven Datei, gegen den neue Rümpfe zählen.
    FFileName: string;
    FText: string;
    FWriting: Boolean;
    /// <summary>Nach der Pause: neue Rümpfe seit dem letzten Stand vom Server einordnen lassen und den Stand
    /// merken.</summary>
    procedure TimerTick;
    /// <summary>Datei und Text der aktiven Pascal-Ansicht; False ohne.</summary>
    function ActiveText(out AFileName, AText: string): Boolean;
    /// <summary>Datei und Text der aktiven Ansicht als letzten Stand merken.</summary>
    procedure Snapshot;
    /// <summary>Pause des Zeitgebers neu beginnen.</summary>
    procedure Restart;
    /// <summary>Neue Rümpfe von ABefore nach AAfter in AFileName vom Server an ihren Platz setzen lassen.</summary>
    procedure Place(const AFileName, ABefore, AAfter: string);
    /// <summary>Schreibt AFinal (Stand nach dem Ordnen) in den Puffer der aktiven Ansicht, möglichst als ein Schritt
    /// mit der Vervollständigung, und setzt den Cursor mit der verschobenen Methode.</summary>
    procedure WritePlaced(const ABefore, AAfter, AFinal: string; const AReply: TAtlasMethodPlacementReply);
    /// <summary>Rümpfe der aktiven Unit wie die Klasse ordnen, nach der Vorschau.</summary>
    procedure Arrange;
    /// <summary>Übernimmt die Änderungen von AReply an AFileName und meldet das Ergebnis.</summary>
    procedure ApplyArranged(const AFileName: string; const AReply: TAtlasMethodPlacementReply);
    /// <summary>Laufende Sitzung des Servers; nil ohne.</summary>
    function CurrentSession: TLspSession;
    /// <summary>Eingestellte Art des Einordnens (editor.methodPlacement).</summary>
    class function Mode: string; static;
    /// <summary>Texte der Vorschau in der Sprache von Atlas.</summary>
    class function Texts: TAtlasMethodPlacementTexts; static;
    /// <summary>Den Unterschied von AText zu ANewText als eine Ersetzung in den Puffer von AEditor schreiben.</summary>
    class procedure WriteBuffer(const AEditor: IAtlasRefactoringEditor; const AText, ANewText: string); static;
  public
    /// <summary>AServices: Editor, Zeitgeber, Vorschau und Code-Änderungen; ASession liefert die laufende Sitzung,
    /// AMessage schreibt in die Meldungsansicht, APolicy sagt, wie nicht geöffnete Dateien behandelt werden.</summary>
    constructor Create(const AServices: TAtlasRefactoringServices; const ASession: TAtlasMethodPlacementSessionFunc;
      const AMessage: TProc<string>; const APolicy: TFunc<TAtlasUnopenedPolicy>);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    procedure Run;
    /// <inheritdoc/>
    procedure Dismiss;
    /// <inheritdoc/>
    procedure EditorModified;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Refactoring.Internals.Texts,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.IDE.Base.Foundation.CodeEdits;

{ TAtlasMethodPlacementProvider }

constructor TAtlasMethodPlacementProvider.Create(const AServices: TAtlasRefactoringServices;
  const ASession: TAtlasMethodPlacementSessionFunc; const AMessage: TProc<string>;
  const APolicy: TFunc<TAtlasUnopenedPolicy>);
var
  mNewTimer: TAtlasRefactoringTimerFactory;
begin
  inherited Create;
  FServices := AServices;
  FSession := ASession;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FPolicy := APolicy;
  mNewTimer := FServices.NewTimer;
  if Assigned(mNewTimer) then
  begin
    FTimer := mNewTimer(TAtlasMethodPlacement.cDelayMs, TimerTick);
  end;
  Snapshot;
end;

destructor TAtlasMethodPlacementProvider.Destroy;
begin
  if FTimer <> nil then
  begin
    FTimer.Halt;
  end;
  FTimer := nil;
  FFileName := '';
  FText := '';
  inherited;
end;

procedure TAtlasMethodPlacementProvider.TimerTick;
begin
  if FTimer <> nil then
  begin
    FTimer.Halt;
  end;
  TAtlasGuard.Run(TAtlasFeature.MethodPlacement,
    procedure
    var
      mFileName, mText, mBefore: string;
    begin
      if not Enabled or not ActiveText(mFileName, mText) then
      begin
        Exit;
      end;
      mBefore := FText;
      // Andere Datei als beim letzten Stand: erst der neue Ausgangsstand.
      if TPathKeys.Same(mFileName, FFileName) and TAtlasMethodPlacement.NewHeaders(mBefore, mText) then
      begin
        Place(mFileName, mBefore, mText);
      end;
      Snapshot;
    end);
end;

function TAtlasMethodPlacementProvider.ActiveText(out AFileName, AText: string): Boolean;
var
  mEditor: IAtlasRefactoringEditor;
begin
  AFileName := '';
  AText := '';
  mEditor := FServices.Editor;
  Result := (mEditor <> nil) and mEditor.ActiveText(AFileName, AText);
end;

procedure TAtlasMethodPlacementProvider.Snapshot;
begin
  if not ActiveText(FFileName, FText) then
  begin
    FFileName := '';
    FText := '';
  end;
end;

procedure TAtlasMethodPlacementProvider.Restart;
begin
  if FTimer <> nil then
  begin
    FTimer.Restart;
  end;
end;

procedure TAtlasMethodPlacementProvider.WritePlaced(const ABefore, AAfter, AFinal: string;
  const AReply: TAtlasMethodPlacementReply);
var
  mEditor: IAtlasRefactoringEditor;
  mCaret, mLine: Integer;
begin
  mEditor := FServices.Editor;
  if mEditor = nil then
  begin
    Exit;
  end;
  mCaret := mEditor.CaretLine;
  FWriting := True;
  try
    // Ein Schritt mit der Vervollständigung, wenn sich genau sie zurücknehmen lässt.
    if mEditor.Undo and (mEditor.BufferText = ABefore) then
    begin
      WriteBuffer(mEditor, ABefore, AFinal);
    end
    else
    begin
      if mEditor.BufferText <> AAfter then
      begin
        mEditor.Redo;
      end;
      // Lässt sich der Stand nicht wiederherstellen, lieber nichts ändern.
      if mEditor.BufferText <> AAfter then
      begin
        Exit;
      end;
      WriteBuffer(mEditor, AAfter, AFinal);
    end;
    if (mCaret >= 0) and TAtlasMethodPlacement.CaretLine(AReply.Moves, mCaret, mLine) then
    begin
      mEditor.MoveCaret(mLine);
    end;
    mEditor.Paint;
  finally
    FWriting := False;
  end;
end;

procedure TAtlasMethodPlacementProvider.ApplyArranged(const AFileName: string;
  const AReply: TAtlasMethodPlacementReply);
var
  mFiles: TLspFileEdits;
  mEdit: TLspWorkspaceEdit;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  mFiles := Default(TLspFileEdits);
  mFiles.FileName := AFileName;
  mFiles.Edits := AReply.Edits;
  mEdit := Default(TLspWorkspaceEdit);
  mEdit.Files := [mFiles];
  FWriting := True;
  try
    mOutcome := TAtlasIdeServerEdit.ApplyEdit(FServices, mEdit, FPolicy(),
      TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MethodOrderTitle));
  finally
    FWriting := False;
  end;
  Snapshot;
  if mOutcome.Error <> '' then
  begin
    FMessage.Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mOutcome.Error]));
  end
  else
  begin
    FMessage.Say(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MethodOrderDone, [AReply.Moved]));
  end;
end;

function TAtlasMethodPlacementProvider.CurrentSession: TLspSession;
begin
  Result := TLspSession.From(FSession);
end;

class function TAtlasMethodPlacementProvider.Mode: string;
begin
  Result := TAtlasSettings.Current.MethodPlacement;
end;

class function TAtlasMethodPlacementProvider.Texts: TAtlasMethodPlacementTexts;
begin
  Result := Default(TAtlasMethodPlacementTexts);
  Result.Up := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MethodOrderUp);
  Result.Down := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MethodOrderDown);
  Result.Stays := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MethodOrderStays);
  Result.Region := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MethodOrderRegion);
  Result.Conditional := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MethodOrderConditional);
  Result.SharedLine := TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MethodOrderSharedLine);
end;

class procedure TAtlasMethodPlacementProvider.WriteBuffer(const AEditor: IAtlasRefactoringEditor;
  const AText, ANewText: string);
var
  mRange: TLspTextRange;
begin
  if TAtlasMethodPlacement.Difference(AText, ANewText, mRange) then
  begin
    AEditor.Replace(AText, mRange.StartOffset, mRange.EndOffset - mRange.StartOffset, mRange.NewText);
  end;
end;

function TAtlasMethodPlacementProvider.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and not SameText(mSettings.MethodPlacement, 'off');
end;

procedure TAtlasMethodPlacementProvider.Run;
begin
  if not Enabled then
  begin
    FMessage.Say(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MethodOrderOff));
    Exit;
  end;
  Arrange;
end;

/// <summary>Schickt AText von AFileName und fragt den Server mit AArguments; wirft ELspClientError.</summary>
function RequestPlacement(ASession: TLspSession; const AFileName, AText, AArguments: string; ATimeoutMs: Integer):
  TAtlasMethodPlacementReply;
var
  mAnswer: TJSONValue;
begin
  ASession.Sync(AFileName, AText);
  mAnswer := ASession.RunCommand(TAtlasMethodPlacement.cCommand, AArguments, ATimeoutMs);
  try
    TAtlasMethodPlacement.Read(mAnswer, Result);
  finally
    mAnswer.Free;
  end;
end;

/// <summary>Je verschobene Methode eine Zeile der Vorschau.</summary>
function PreviewOf(const AFileName: string; const AReply: TAtlasMethodPlacementReply;
  const ATexts: TAtlasMethodPlacementTexts): TArray<TAtlasRefactoringEntry>;
var
  mMove: TAtlasMethodMove;
begin
  Result := nil;
  for mMove in AReply.Moves do
  begin
    Result := Result + [TAtlasRefactoringEntry.Create(AFileName, mMove.Line, 0,
      TAtlasMethodPlacement.MoveText(mMove, ATexts))];
  end;
end;

procedure TAtlasMethodPlacementProvider.Place(const AFileName, ABefore, AAfter: string);
var
  mSession: TLspSession;
  mReply: TAtlasMethodPlacementReply;
begin
  mSession := CurrentSession;
  if mSession = nil then
  begin
    Exit;
  end;
  try
    mReply := RequestPlacement(mSession, AFileName, AAfter, TAtlasMethodPlacement.Arguments(
      TLspSession.PathToUri(AFileName), Mode, False, ABefore), cPlaceTimeoutMs);
  except
    // Ohne Antwort bleibt der Rumpf, wo die IDE ihn hingesetzt hat.
    on ELspClientError do
    begin
      TAtlasGuard.Log('Methodenreihenfolge: keine Antwort des Servers');
      Exit;
    end;
  end;
  if (mReply.Edits <> nil) and (mReply.Moved > 0) then
  begin
    WritePlaced(ABefore, AAfter, TLspEdits.Apply(AAfter, mReply.Edits), mReply);
  end;
end;

procedure TAtlasMethodPlacementProvider.Arrange;
var
  mSession: TLspSession;
  mFileName, mText: string;
  mReply: TAtlasMethodPlacementReply;
  mPreview: TAtlasRefactoringPreview;
  mActive: Boolean;
begin
  mActive := ActiveText(mFileName, mText);
  mSession := CurrentSession;
  if mActive and (mSession = nil) then
  begin
    FMessage.Say(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
  end;
  mPreview := FServices.Preview;
  if not mActive or (mSession = nil) or not Assigned(mPreview) then
  begin
    Exit;
  end;
  try
    mReply := RequestPlacement(mSession, mFileName, mText,
      TAtlasMethodPlacement.Arguments(TLspSession.PathToUri(mFileName), Mode, True, ''), cArrangeTimeoutMs);
  except
    on E: ELspClientError do
    begin
      FMessage.Say(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MethodOrderFailed, [E.Message]));
      Exit;
    end;
  end;
  if (mReply.Edits = nil) or (mReply.Moved = 0) then
  begin
    FMessage.Say(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MethodOrderNothing));
    Exit;
  end;
  if mPreview(TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MethodOrderTitle),
    TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MethodOrderHint,
    [mReply.Moved, Length(mReply.Moves) - mReply.Moved]),
    TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MethodOrderApply), PreviewOf(mFileName, mReply, Texts)) then
  begin
    ApplyArranged(mFileName, mReply);
  end;
end;

procedure TAtlasMethodPlacementProvider.Dismiss;
begin
  // Die neue Ansicht steht erst nach dem Wechsel fest: Der nächste Takt nimmt ihren Stand.
  FFileName := '';
  FText := '';
  Restart;
end;

procedure TAtlasMethodPlacementProvider.EditorModified;
begin
  if FWriting or not Enabled then
  begin
    Exit;
  end;
  Restart;
end;

end.
