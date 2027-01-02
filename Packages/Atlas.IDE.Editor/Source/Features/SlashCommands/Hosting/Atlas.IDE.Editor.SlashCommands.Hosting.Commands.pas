/// <summary>Schnellbefehle mit „/“ nach Enter (#293) und ///-Gerüste (#88) im Editor.</summary>
/// <remarks>
/// Nach jeder Änderung im Editor prüft TAtlasSlashTrigger die Cursorzeile; passt sie, geht
/// textDocument/onTypeFormatting an den Server, und zwar nach der Nachrichtenverarbeitung (ForceQueue), nie im Notifier
/// selbst. Das eingesetzte Gerüst füllt der Platzhalter-Modus der Vervollständigung; über einer
/// Methodenimplementierung steht es an der Deklaration in der Klasse.
/// Die Anfrage läuft im Hintergrund (TAtlasBackgroundRequest), die IDE wartet nicht. Die Antwort gilt nur für den
/// unveränderten Text (TAtlasSlashTrigger.StillValid). Verfällt sie, weil sich der Text geändert hat, fragt Atlas mit
/// dem neuen Stand erneut; ein Auslöser während einer laufenden Anfrage wird nachgeholt. Kommt keine Antwort
/// (Zeitlimit, Fehler), steht ein Hinweis im Meldungsfenster, und Enter an derselben Stelle löst wieder aus. Vorher
/// verschwand der Befehl in allen drei Fällen still. Jeder Befehl schreibt seine Zeiten ins Protokoll
/// (TAtlasSlashTrigger.TimingText).
/// Das Zeitlimit stammt aus der Zeit, als der Hauptthread auf die Antwort wartete (3 s). Seit der Anfrage im
/// Hintergrund hält es niemanden mehr auf, verwarf aber in großen Units Antworten, die kurz danach gekommen wären:
/// Der Befehl wirkte dann gar nicht, und die nächste Anfrage begann von vorn. Jetzt gilt das Zeitlimit des Servers.
/// Meldungen nur als Zeile in der Meldungsansicht, nie als Dialog. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.SlashCommands.Hosting.Commands;

interface

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.Plugin.Lsp.Contract,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Framework.Typing.SlashTrigger,
  Atlas.IDE.Editor.SlashCommands.Contract;

type
  /// <summary>Schnellbefehle und ///-Gerüste im Editor.</summary>
  TAtlasIdeSlashCommands = class
  private type
    /// <summary>Gestellte Anfrage: Ansicht, Art, Datei und Text beim Fragen.</summary>
    TAsked = record
      View: IOTAEditView;
      Kind: TAtlasSlashKind;
      FileName: string;
      Text: string;
      /// <summary>Zeitpunkt der Änderung, die den Befehl ausgelöst hat (TThread.GetTickCount64).</summary>
      TriggeredAt: UInt64;
      /// <summary>Zeitpunkt der Anfrage.</summary>
      AskedAt: UInt64;
    end;
  private
    FView: TAtlasEditorCommandView;
    FEdits: IAtlasCodeEdits;
    FPlaceholders: TAtlasSlashPlaceholdersProc;
    FRequest: TAtlasBackgroundRequest;
    /// <summary>Gilt, solange das Objekt lebt; eingereihte Auslöser prüfen es.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Letzter Auslöser; gegen wiederholtes Fragen an derselben Stelle.</summary>
    FLast: string;
    /// <summary>Wiederholungen nach verfallener Antwort hintereinander (TAtlasSlashTrigger.RetryAfterStale).</summary>
    FRetries: Integer;
    /// <summary>Ein Auslöser kam, während eine Anfrage lief: nach deren Ende erneut auf die Schreibmarke sehen.
    /// </summary>
    FPending: Boolean;
    /// <summary>Zeitpunkt der Änderung, die den laufenden Befehl ausgelöst hat; 0 ohne. Bleibt über Wiederholungen
    /// stehen, bis der Befehl endet.</summary>
    FTriggeredAt: UInt64;
    /// <summary>Fragt den Server, sobald die IDE die laufende Änderung abgeschlossen hat.</summary>
    procedure QueueAsk(const AView: IOTAEditView; AKind: TAtlasSlashKind);
    /// <summary>Fragt den Server im Hintergrund nach den Änderungen für den Schnellbefehl AKind an der
    /// Schreibmarke; läuft noch eine Anfrage, darf die nächste Änderung erneut auslösen.</summary>
    procedure Ask(const AView: IOTAEditView; AKind: TAtlasSlashKind);
    /// <summary>Antwort AEdits für AFileName mit Text AText; nur, wenn der Text der Ansicht unverändert ist.</summary>
    procedure Answered(const AView: IOTAEditView; AKind: TAtlasSlashKind; const AFileName, AText: string;
      const AEdits: TArray<TLspTextEdit>);
    /// <summary>Ende der Anfrage AAsked: Antwort einsetzen, bei geändertem Text neu fragen, ohne Antwort einen
    /// Hinweis zeigen; danach einen nachzuholenden Auslöser.</summary>
    procedure Done(const AAsked: TAsked; AOk: Boolean; const AError: string; const AEdits: TArray<TLspTextEdit>);
    /// <summary>Den gemerkten Auslöser vergessen und die Schreibmarke der aktiven Ansicht erneut prüfen.</summary>
    procedure AskAgain;
    /// <summary>///-Gerüst: Platzhalter-Modus bzw. Cursor in die Zusammenfassung.</summary>
    procedure PlaceDocComment(const AView: IOTAEditView; const ABefore: string; const AEdit: TLspTextEdit);
    /// <summary>Schreibmarke von AView prüfen und den passenden Schnellbefehl auslösen.</summary>
    procedure EditorModified(const AView: IOTAEditView);
  public
    /// <summary>AView: Sitzung und Meldungszeile; AEdits übernimmt die Änderungen; APlaceholders: Platzhalter-Modus
    /// für ///-Gerüste, nil = nur der Cursor in die Zusammenfassung.</summary>
    constructor Create(const AView: TAtlasEditorCommandView; const AEdits: IAtlasCodeEdits;
      const APlaceholders: TAtlasSlashPlaceholdersProc);
    /// <summary>Wartet eine laufende Anfrage ab und verwirft ihre Antwort.</summary>
    destructor Destroy; override;
    /// <summary>Nach jeder Änderung im Editor (Notifier), AView ist die Ansicht (IOTAEditView): Schnellbefehle und
    /// ///-Gerüste auslösen.</summary>
    procedure ViewModified(const AView: IInterface);
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.Settings,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Editor.SlashCommands.Hosting.Texts;

const
  // Wie das Zeitlimit des Servers für Anfragen: Die IDE wartet nicht, die Antwort gilt nur für den unveränderten
  // Text.
  cSlashTimeoutMs = 10000;
  // Ausgang eines Schnellbefehls im Protokoll (TAtlasSlashTrigger.TimingText).
  cSlashApplied = 'eingesetzt';
  cSlashNothing = 'nichts zu tun';
  cSlashAskedAgain = 'Text geändert, neue Anfrage'; // german-ok Protokoll
  cSlashDropped = 'Text geändert, verworfen'; // german-ok Protokoll
  cSlashNoAnswer = 'keine Antwort: '; // german-ok Protokoll

/// <summary>Ausgang eines beantworteten Schnellbefehls mit AEditCount Änderungen fürs Protokoll.</summary>
function SlashOutcome(AEditCount: Integer): string;
begin
  Result := cSlashNothing;
  if AEditCount > 0 then
  begin
    Result := cSlashApplied;
  end;
end;

/// <summary>Zeiten der Anfrage AAsked mit Ausgang AOutcome ins Protokoll; ARetry Wiederholungen davor.</summary>
procedure LogSlashTiming(const AAsked: TAtlasIdeSlashCommands.TAsked; ARetry: Integer; const AOutcome: string);
var
  mNow, mTriggeredAt: UInt64;
begin
  mNow := TThread.GetTickCount64;
  mTriggeredAt := AAsked.TriggeredAt;
  if mTriggeredAt = 0 then
  begin
    mTriggeredAt := AAsked.AskedAt;
  end;
  TAtlasGuard.Log(TAtlasSlashTrigger.TimingText(Int64(mNow - mTriggeredAt), Int64(mNow - AAsked.AskedAt), ARetry,
    AOutcome));
end;

{ TAtlasIdeSlashCommands }

constructor TAtlasIdeSlashCommands.Create(const AView: TAtlasEditorCommandView; const AEdits: IAtlasCodeEdits;
  const APlaceholders: TAtlasSlashPlaceholdersProc);
begin
  inherited Create;
  FView := AView;
  FEdits := AEdits;
  FPlaceholders := APlaceholders;
  FAlive := TAtlasRequestAlive.Create;
end;

destructor TAtlasIdeSlashCommands.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  FreeAndNil(FRequest);
  inherited Destroy;
end;

procedure TAtlasIdeSlashCommands.ViewModified(const AView: IInterface);
var
  mView: IOTAEditView;
begin
  if Supports(AView, IOTAEditView, mView) then
  begin
    EditorModified(mView);
  end;
end;

/// <summary>Die Anfrage zu AKind in AView, wie sie jetzt gestellt wird; AText ist der Text des Puffers.</summary>
function AskedNow(const AView: IOTAEditView; AKind: TAtlasSlashKind; const AText: string; ATriggeredAt: UInt64):
  TAtlasIdeSlashCommands.TAsked;
begin
  Result := Default(TAtlasIdeSlashCommands.TAsked);
  Result.View := AView;
  Result.Kind := AKind;
  Result.FileName := AView.Buffer.FileName;
  Result.Text := AText;
  Result.TriggeredAt := ATriggeredAt;
  Result.AskedAt := TThread.GetTickCount64;
end;

procedure TAtlasIdeSlashCommands.Ask(const AView: IOTAEditView; AKind: TAtlasSlashKind);
var
  mRunning: TLspSession;
  mFileName, mText, mTrigger: string;
  mLines: TArray<string>;
  mLine, mCharacter: Integer;
  mOptions: TLspFormatOptions;
  mAsked: TAsked;
  mEdits: TArray<TLspTextEdit>;
begin
  mRunning := FView.Session;
  if (mRunning = nil) or (AView.Buffer = nil) then
  begin
    Exit;
  end;
  if FRequest = nil then
  begin
    FRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.SlashCommands);
  end;
  if FRequest.Busy then
  begin
    // Nicht verschluckt: Nach dem Ende der laufenden Anfrage sieht Done erneut nach.
    FLast := '';
    FPending := True;
    Exit;
  end;
  mFileName := AView.Buffer.FileName;
  mText := TAtlasEditorBuffer.Text(AView.Buffer);
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mRunning.Sync(mFileName, mText);
  mLines := mText.Split([#13#10, #10]);
  mLine := AView.CursorPos.Line - 1;
  if (mLine < 0) or (mLine >= Length(mLines)) then
  begin
    Exit;
  end;
  mCharacter := TLspSession.ColumnToIndex(mLines[mLine], AView.CursorPos.Col,
    TAtlasEditorBuffer.TabWidth(AView.Buffer));
  mTrigger := TAtlasSlashTrigger.TriggerChar(AKind);
  mOptions := TLspFormatOptions.Create(TAtlasEditorBuffer.BlockIndent(AView.Buffer), True);
  mAsked := AskedNow(AView, AKind, mText, FTriggeredAt);
  mEdits := nil;
  FRequest.Start(
    mRunning.Use.Guarded(
      procedure
      begin
        mEdits := mRunning.OnTypeFormatting(mFileName, mLine, mCharacter, mTrigger, mOptions, cSlashTimeoutMs);
      end),
    procedure(AOk: Boolean; const AError: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.SlashCommands,
        procedure
        begin
          Done(mAsked, AOk, AError, mEdits);
        end);
    end);
end;

procedure TAtlasIdeSlashCommands.AskAgain;
var
  mView: IOTAEditView;
begin
  FLast := '';
  mView := TAtlasEditorBuffer.ActiveView;
  if mView <> nil then
  begin
    EditorModified(mView);
  end;
  // Kein Auslöser mehr über der Schreibmarke: Der Befehl ist zu Ende, der nächste zählt wieder von vorn.
  if FLast = '' then
  begin
    FRetries := 0;
    FTriggeredAt := 0;
  end;
end;

procedure TAtlasIdeSlashCommands.Done(const AAsked: TAsked; AOk: Boolean; const AError: string;
  const AEdits: TArray<TLspTextEdit>);
var
  mView: IOTAEditView;
  mStale: Boolean;
begin
  mView := AAsked.View;
  mStale := (mView <> nil) and (mView.Buffer <> nil) and (mView = TAtlasEditorBuffer.ActiveView) and
    not TAtlasSlashTrigger.StillValid(AAsked.FileName, AAsked.Text, mView.Buffer.FileName,
    TAtlasEditorBuffer.Text(mView.Buffer));
  if mStale and TAtlasSlashTrigger.RetryAfterStale(AAsked.FileName, mView.Buffer.FileName, FRetries) then
  begin
    // Der Text hat sich seit der Anfrage geändert (Einrückung nach Enter, weitergetippt): mit dem neuen Stand
    // fragen, falls der Befehl noch über der Schreibmarke steht.
    LogSlashTiming(AAsked, FRetries, cSlashAskedAgain);
    Inc(FRetries);
    FPending := False;
    AskAgain;
    Exit;
  end;
  if not AOk then
  begin
    LogSlashTiming(AAsked, FRetries, cSlashNoAnswer + TAtlasGuard.MessageText(AError));
    // Keine Antwort für den unveränderten Text (Zeitlimit, Fehler): sagen, und Enter an derselben Stelle löst
    // wieder aus. Ein stiller Abbruch (Sitzung beendet) ist keine Meldung.
    FLast := '';
    if not mStale and not TAtlasBackgroundRequest.Aborted(AError) then
    begin
      FView.Say(TAtlasSlashTexts.Fmt(TAtlasSlashTextId.SlashNoAnswer, [TAtlasGuard.MessageText(AError)]));
    end;
  end
  else if mStale then
  begin
    LogSlashTiming(AAsked, FRetries, cSlashDropped);
  end
  else
  begin
    LogSlashTiming(AAsked, FRetries, SlashOutcome(Length(AEdits)));
    Answered(mView, AAsked.Kind, AAsked.FileName, AAsked.Text, AEdits);
  end;
  FRetries := 0;
  FTriggeredAt := 0;
  if FPending then
  begin
    FPending := False;
    AskAgain;
  end;
end;

procedure TAtlasIdeSlashCommands.Answered(const AView: IOTAEditView; AKind: TAtlasSlashKind;
  const AFileName, AText: string; const AEdits: TArray<TLspTextEdit>);
var
  mError: string;
begin
  if (Length(AEdits) = 0) or (AView = nil) or (AView.Buffer = nil) or (AView <> TAtlasEditorBuffer.ActiveView) or
    not TAtlasSlashTrigger.StillValid(AFileName, AText, AView.Buffer.FileName,
    TAtlasEditorBuffer.Text(AView.Buffer)) then
  begin
    Exit;
  end;
  mError := FEdits.Apply(TLspEdits.ForFile(AFileName, AEdits), TAtlasUnopenedPolicy.WriteToDisk,
    TAtlasSlashTexts.Text(TAtlasSlashTextId.UndoActionSlash)).Error;
  if mError <> '' then
  begin
    FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mError]));
  end
  else if AKind = TAtlasSlashKind.DocComment then
  begin
    PlaceDocComment(AView, AText, AEdits[0]);
  end;
end;

procedure TAtlasIdeSlashCommands.PlaceDocComment(const AView: IOTAEditView; const ABefore: string;
  const AEdit: TLspTextEdit);
var
  mExpansion: TAtlasSnippetExpansion;
  mDocument: string;
begin
  // ///-Gerüst: Platzhalter-Modus über die Beschreibungen. Das Gerüst ist die erste Änderung; über einer
  // Methodenimplementierung steht es weiter oben, das Löschen der "///"-Zeile darunter verschiebt es nicht.
  mExpansion := TAtlasSlashTrigger.DocCommentExpansion(AEdit.NewText);
  if not mExpansion.HasPlaceholders then
  begin
    Exit;
  end;
  mDocument := TAtlasEditorBuffer.Text(AView.Buffer);
  if Assigned(FPlaceholders) then
  begin
    FPlaceholders(AView.Buffer.FileName, ABefore, TAtlasEditorBuffer.CharOffset(mDocument, AEdit.StartPos.Line,
      AEdit.StartPos.Character), mExpansion);
    Exit;
  end;
  // Ohne Platzhalter-Modus: Cursor in die Zusammenfassung.
  AView.CursorPos := TAtlasEditorCommandView.EditPos(mDocument.Split([#13#10, #10]),
    TLspTextPosition.Create(AEdit.StartPos.Line, AEdit.StartPos.Character + mExpansion.Stops[0].Start),
    TAtlasEditorBuffer.TabWidth(AView.Buffer));
  AView.Paint;
end;

procedure TAtlasIdeSlashCommands.QueueAsk(const AView: IOTAEditView; AKind: TAtlasSlashKind);
var
  mView: IOTAEditView;
  mAlive: IAtlasRequestAlive;
begin
  // Erst nach der Änderung, wenn die IDE den Cursor gesetzt hat; nie im Notifier.
  mView := AView;
  // Das Feature kann bis dahin abgemeldet sein.
  mAlive := FAlive;
  TAtlasMainThread.ForceQueue(TAtlasFeature.SlashCommands,
    procedure
    begin
      if mAlive.Alive then
      begin
        TAtlasGuard.Run(TAtlasFeature.SlashCommands,
          procedure
          begin
            Ask(mView, AKind);
          end);
      end;
    end);
end;

procedure TAtlasIdeSlashCommands.EditorModified(const AView: IOTAEditView);
var
  mCursor: TOTAEditPos;
  mLineText, mPrevious, mBefore, mKey: string;
  mKind: TAtlasSlashKind;
begin
  if (AView = nil) or (AView.Buffer = nil) or not TAtlasEditorSettings.Current.Enabled or
    not TAtlasEditorSettings.Current.SlashCommands then
  begin
    Exit;
  end;
  mCursor := AView.CursorPos;
  mLineText := TAtlasEditorBuffer.LineText(AView, mCursor.Line);
  mBefore := Copy(mLineText, 1, TLspSession.ColumnToIndex(mLineText, mCursor.Col,
    TAtlasEditorBuffer.TabWidth(AView.Buffer)));
  mPrevious := '';
  if mCursor.Line > 1 then
  begin
    mPrevious := TAtlasEditorBuffer.LineText(AView, mCursor.Line - 1);
  end;
  mKind := TAtlasSlashTrigger.Detect(mPrevious, mBefore);
  if mKind = TAtlasSlashKind.None then
  begin
    FLast := '';
    Exit;
  end;
  mKey := TAtlasSlashTrigger.Key(AView.Buffer.FileName, mCursor.Line, mKind, mPrevious);
  if mKey = FLast then
  begin
    Exit;
  end;
  FLast := mKey;
  // Neuer Befehl: ab jetzt messen. Wiederholungen und nachgeholte Auslöser zählen zum laufenden.
  if (FRetries = 0) and not FPending then
  begin
    FTriggeredAt := TThread.GetTickCount64;
  end;
  QueueAsk(AView, mKind);
end;

end.
