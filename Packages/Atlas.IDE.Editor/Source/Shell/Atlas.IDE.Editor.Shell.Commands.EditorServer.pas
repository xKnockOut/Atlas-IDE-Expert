/// <summary>Editorbefehle mit Anfrage an den Server: qualifizierter Name, Formatieren, Unit ⇄ Testunit,
/// Schnellbefehle.</summary>
/// <remarks>
/// Editorbefehle mit Anfrage an den Server (#399), Vorfahr von
/// TAtlasIdeEditorCommands (Atlas.IDE.Editor.Shell.Commands.Editor, Beschreibung dort):
/// qualifizierter Name (#128), Formatieren (#43), Unit ⇄ Testunit (#189) und die
/// Schnellbefehle mit „/“ samt ///-Gerüsten (#293, #88).
/// Die Schnellbefehle fragen im Hintergrund (TAtlasBackgroundRequest), die IDE wartet nicht auf
/// onTypeFormatting. Die Antwort gilt nur für den unveränderten Text
/// (TAtlasSlashTrigger.StillValid). Verfällt sie, weil sich der Text geändert hat, fragt Atlas mit dem neuen Stand
/// erneut; ein Auslöser während einer laufenden Anfrage wird nachgeholt. Kommt keine Antwort (Zeitlimit, Fehler),
/// steht ein Hinweis im Meldungsfenster, und Enter an derselben Stelle löst wieder aus. Vorher verschwand der Befehl
/// in allen drei Fällen still. Jeder Befehl schreibt seine Zeiten ins Protokoll
/// (TAtlasSlashTrigger.TimingText).
/// Das Zeitlimit stammt aus der Zeit, als der Hauptthread auf die Antwort wartete (3 s). Seit der Anfrage im
/// Hintergrund hält es niemanden mehr auf, verwarf aber in großen Units Antworten, die kurz danach gekommen wären:
/// Der Befehl wirkte dann gar nicht, und die nächste Anfrage begann von vorn. Jetzt gilt das Zeitlimit des Servers.
/// Ebenso Unit ⇄ Testunit: Ein Klick auf die Code Lens hielt die IDE 9 s an,
/// solange atlas.server.testUnit lief; jetzt öffnet die Antwort das Ziel.</remarks>
unit Atlas.IDE.Editor.Shell.Commands.EditorServer;

interface

uses
  Atlas.Plugin.Lsp.WorkspaceEdits,
  ToolsAPI,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.IDE.Editor.Framework.Typing.SlashTrigger,
  Atlas.Plugin.Editor.TestUnit,
  Atlas.IDE.Editor.Shell.Commands.EditorSelection;

type
  /// <summary>Editorbefehle mit Anfrage an den Server.</summary>
  TAtlasEditorServerCommands = class(TAtlasEditorSelectionCommands)
  protected type
    /// <summary>Gestellte Anfrage eines Schnellbefehls: Ansicht, Art, Datei und Text beim Fragen.</summary>
    TSlashAsked = record
      View: IOTAEditView;
      Kind: TAtlasSlashKind;
      FileName: string;
      Text: string;
      /// <summary>Zeitpunkt der Änderung, die den Befehl ausgelöst hat (TThread.GetTickCount64).</summary>
      TriggeredAt: UInt64;
      /// <summary>Zeitpunkt der Anfrage.</summary>
      AskedAt: UInt64;
    end;
  protected class var
    /// <summary>Anfrage der Schnellbefehle; gibt TAtlasIdeEditorCommands.Uninstall frei.</summary>
    FSlashRequest: TAtlasBackgroundRequest;
    /// <summary>Anfrage von „Zur Testunit wechseln“; gibt TAtlasIdeEditorCommands.Uninstall frei.</summary>
    FTestUnitRequest: TAtlasBackgroundRequest;
    /// <summary>Wiederholungen nach verfallener Antwort hintereinander (TAtlasSlashTrigger.RetryAfterStale).</summary>
    FSlashRetries: Integer;
    /// <summary>Ein Auslöser kam, während eine Anfrage lief: nach deren Ende erneut auf die Schreibmarke sehen.
    /// </summary>
    FSlashPending: Boolean;
    /// <summary>Zeitpunkt der Änderung, die den laufenden Befehl ausgelöst hat; 0 ohne. Bleibt über
    /// Wiederholungen stehen, bis der Befehl endet.</summary>
    FSlashTriggeredAt: UInt64;
  protected
    /// <summary>Qualifizierter Name am Cursor (#128); False mit Meldung ohne Server oder Editor, True mit
    /// AName = '' ohne Symbol.</summary>
    class function FetchQualifiedName(AWithParameters: Boolean; out AName: string): Boolean; static;
    /// <summary>Fragt den Server im Hintergrund nach den Änderungen für den Schnellbefehl AKind an der
    /// Schreibmarke; läuft noch eine Anfrage, darf die nächste Änderung erneut auslösen.</summary>
    class procedure RunSlash(const AView: IOTAEditView; AKind: TAtlasSlashKind); static;
    /// <summary>Antwort AEdits für AFileName mit Text AText; nur, wenn der Text der Ansicht unverändert ist.</summary>
    class procedure SlashAnswered(const AView: IOTAEditView; AKind: TAtlasSlashKind; const AFileName, AText: string;
      const AEdits: TArray<TLspTextEdit>); static;
    /// <summary>Ende der Anfrage AAsked: Antwort einsetzen, bei geändertem Text neu fragen, ohne Antwort einen
    /// Hinweis zeigen; danach einen nachzuholenden Auslöser.</summary>
    class procedure SlashDone(const AAsked: TSlashAsked; AOk: Boolean; const AError: string;
      const AEdits: TArray<TLspTextEdit>); static;
    /// <summary>Den gemerkten Auslöser vergessen und die Schreibmarke der aktiven Ansicht erneut prüfen.</summary>
    class procedure AskSlashAgain; static;
    /// <summary>Antwort von atlas.server.testUnit: Gegenstück öffnen bzw. anlegen und öffnen.</summary>
    class procedure TestUnitAnswered(const AInfo: TAtlasTestUnitInfo; const AEdit: TLspWorkspaceEdit); static;
    /// <summary>atlas.server.testUnit für AFileName an der Zeile ALine (0-basiert) im Hintergrund fragen.</summary>
    class procedure RequestTestUnit(const AFileName: string; ALine: Integer); static;
    /// <summary>///-Gerüst: Platzhalter-Modus bzw. Cursor in die Zusammenfassung.</summary>
    class procedure PlaceDocComment(const AView: IOTAEditView; const ABefore: string;
      const AEdit: TLspTextEdit); static;
  public
    /// <summary>Qualifizierten Namen am Cursor in die Zwischenablage kopieren und melden, mit Parametern, wenn
    /// AWithParameters.</summary>
    class procedure CopyQualifiedName(AWithParameters: Boolean); static;
    /// <summary>Qualifizierter Name am Cursor der oberen Datei (ohne Parameter); False mit Meldung ohne Server,
    /// Editor oder Symbol.</summary>
    class function QualifiedNameHere(out AName: string): Boolean; static;
    /// <summary>Zur Testunit bzw. getesteten Unit der oberen Datei; legt eine fehlende Testunit an (#189).</summary>
    class procedure SwitchTestUnit; static;
    /// <summary>Testunit zu AFileName anlegen und ins Testprojekt eintragen bzw. öffnen, wenn es sie schon gibt;
    /// Gerüst zur ersten Klasse der Unit (Assistent der Objektgalerie, #1821).</summary>
    class procedure TestUnitFor(const AFileName: string); static;
    /// <summary>Obere Datei formatieren (#43): mit Auswahl nur deren Zeilen. Ausgeschaltet oder ohne Änderung eine
    /// Zeile in der Meldungsansicht.</summary>
    class procedure FormatCode; static;
    /// <summary>Nach jeder Änderung im Editor (Notifier): Schnellbefehle und ///-Gerüste auslösen.</summary>
    class procedure EditorModified(const AView: IOTAEditView); static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.Classes,
  Atlas.Plugin.Lsp.TextChanges,
  System.SysUtils,
  System.JSON,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Editor.Core.FormatLog,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Localization.Strings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Editor.Adapters.CodeEdits,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Shell.Texts;

const
  // Wie das Zeitlimit des Servers für Anfragen: Die IDE wartet nicht, die Antwort gilt nur für den unveränderten
  // Text.
  cSlashTimeoutMs = 10000;
  cQualifiedNameCommand = 'atlas.server.qualifiedName';
  cTestUnitCommand = 'atlas.server.testUnit';
  // Ausgang eines Schnellbefehls im Protokoll (TAtlasSlashTrigger.TimingText).
  cSlashApplied = 'eingesetzt';
  cSlashNothing = 'nichts zu tun';
  cSlashAskedAgain = 'Text geändert, neue Anfrage'; // german-ok Protokoll
  cSlashDropped = 'Text geändert, verworfen'; // german-ok Protokoll
  cSlashNoAnswer = 'keine Antwort: '; // german-ok Protokoll

/// <summary>Änderungen AEdits an AFileName als ein Rückgängig-Schritt AUndo; Fehlertext oder ''.</summary>
function ApplyFileEdits(const AFileName: string; const AEdits: TArray<TLspTextEdit>; const AUndo: string): string;
var
  mEdit: TLspWorkspaceEdit;
begin
  mEdit := Default(TLspWorkspaceEdit);
  mEdit.Files := [Default(TLspFileEdits)];
  mEdit.Files[0].FileName := AFileName;
  mEdit.Files[0].Edits := AEdits;
  Result := TAtlasCodeEdits.Apply(mEdit, TAtlasUnopenedPolicy.WriteToDisk, AUndo).Error;
end;

/// <summary>Argumente von atlas.server.testUnit: URI der Datei und Zeile.</summary>
function TestUnitArguments(const AFileName: string; ALine: Integer): string;
var
  mValues: TJSONArray;
begin
  mValues := TJSONArray.Create;
  try
    mValues.Add(TLspSession.PathToUri(AFileName));
    mValues.Add(ALine);
    Result := mValues.ToJSON;
  finally
    mValues.Free;
  end;
end;

/// <summary>Antwort von atlas.server.testUnit gelesen: Gegenstück und gegebenenfalls das Edit zum Anlegen.</summary>
procedure ReadTestUnit(AAnswer: TJSONValue; out AInfo: TAtlasTestUnitInfo; out AEdit: TLspWorkspaceEdit);
begin
  AInfo := TAtlasTestUnitInfo.FromJson(AAnswer,
    function(AUri: string): string
    begin
      Result := TLspSession.UriToPath(AUri);
    end);
  AEdit := Default(TLspWorkspaceEdit);
  if (AAnswer is TJSONObject) and AInfo.CanCreate then
  begin
    AEdit := TLspWorkspaceEditReader.FromJson(TJSONObject(AAnswer).GetValue('edit'));
  end;
end;

{ TAtlasEditorServerCommands }

class function TAtlasEditorServerCommands.FetchQualifiedName(AWithParameters: Boolean; out AName: string): Boolean;
var
  mView: IOTAEditView;
  mFileName, mArguments: string;
  mLines: TArray<string>;
  mSelection: TLspRange;
  mValues: TJSONArray;
  mAnswer: TJSONValue;
begin
  AName := '';
  Result := False;
  if not Current(mView, mFileName, mLines, mSelection) then
  begin
    Exit;
  end;
  mValues := TJSONArray.Create;
  try
    mValues.Add(TLspSession.PathToUri(mFileName));
    mValues.AddElement(TJSONObject.Create.AddPair('line', TJSONNumber.Create(mSelection.StartPos.Line))
      .AddPair('character', TJSONNumber.Create(mSelection.StartPos.Character)));
    mValues.AddElement(TJSONBool.Create(AWithParameters));
    mArguments := mValues.ToJSON;
  finally
    mValues.Free;
  end;
  try
    mAnswer := Session.RunCommand(cQualifiedNameCommand, mArguments, cCommandTimeoutMs);
  except
    on E: ELspClientError do
    begin
      Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
      Exit;
    end;
  end;
  try
    if mAnswer is TJSONString then
    begin
      AName := mAnswer.Value;
    end;
    Result := True;
  finally
    mAnswer.Free;
  end;
end;

class procedure TAtlasEditorServerCommands.RunSlash(const AView: IOTAEditView; AKind: TAtlasSlashKind);
var
  mRunning: TLspSession;
  mFileName, mText, mTrigger: string;
  mLines: TArray<string>;
  mLine, mCharacter: Integer;
  mOptions: TLspFormatOptions;
  mAsked: TSlashAsked;
  mEdits: TArray<TLspTextEdit>;
begin
  mRunning := Session;
  if (mRunning = nil) or (AView.Buffer = nil) then
  begin
    Exit;
  end;
  if FSlashRequest = nil then
  begin
    FSlashRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.SlashCommands);
  end;
  if FSlashRequest.Busy then
  begin
    // Nicht verschluckt: Nach dem Ende der laufenden Anfrage sieht SlashDone erneut nach.
    FLastSlash := '';
    FSlashPending := True;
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
  mAsked := Default(TSlashAsked);
  mAsked.View := AView;
  mAsked.Kind := AKind;
  mAsked.FileName := mFileName;
  mAsked.Text := mText;
  mAsked.TriggeredAt := FSlashTriggeredAt;
  mAsked.AskedAt := TThread.GetTickCount64;
  mEdits := nil;
  FSlashRequest.Start(
    procedure
    begin
      mEdits := mRunning.OnTypeFormatting(mFileName, mLine, mCharacter, mTrigger, mOptions, cSlashTimeoutMs);
    end,
    procedure(AOk: Boolean; const AError: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.SlashCommands,
        procedure
        begin
          SlashDone(mAsked, AOk, AError, mEdits);
        end);
    end);
end;

class procedure TAtlasEditorServerCommands.AskSlashAgain;
var
  mView: IOTAEditView;
begin
  FLastSlash := '';
  mView := TAtlasEditorBuffer.ActiveView;
  if mView <> nil then
  begin
    EditorModified(mView);
  end;
end;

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
procedure LogSlashTiming(const AAsked: TAtlasEditorServerCommands.TSlashAsked; ARetry: Integer;
  const AOutcome: string);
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

class procedure TAtlasEditorServerCommands.SlashDone(const AAsked: TSlashAsked; AOk: Boolean; const AError: string;
  const AEdits: TArray<TLspTextEdit>);
var
  mView: IOTAEditView;
  mStale: Boolean;
begin
  mView := AAsked.View;
  mStale := (mView <> nil) and (mView.Buffer <> nil) and (mView = TAtlasEditorBuffer.ActiveView) and
    not TAtlasSlashTrigger.StillValid(AAsked.FileName, AAsked.Text, mView.Buffer.FileName,
    TAtlasEditorBuffer.Text(mView.Buffer));
  if mStale and TAtlasSlashTrigger.RetryAfterStale(AAsked.FileName, mView.Buffer.FileName, FSlashRetries) then
  begin
    // Der Text hat sich seit der Anfrage geändert (Einrückung nach Enter, weitergetippt): mit dem neuen Stand
    // fragen, falls der Befehl noch über der Schreibmarke steht.
    LogSlashTiming(AAsked, FSlashRetries, cSlashAskedAgain);
    Inc(FSlashRetries);
    FSlashPending := False;
    AskSlashAgain;
    Exit;
  end;
  if not AOk then
  begin
    LogSlashTiming(AAsked, FSlashRetries, cSlashNoAnswer + TAtlasGuard.MessageText(AError));
    // Keine Antwort für den unveränderten Text (Zeitlimit, Fehler): sagen, und Enter an derselben Stelle löst
    // wieder aus.
    FLastSlash := '';
    if not mStale then
    begin
      Say(TAtlasEditorStrings.Fmt(TAtlasEditorTextId.SlashNoAnswer, [TAtlasGuard.MessageText(AError)]));
    end;
  end
  else if mStale then
  begin
    LogSlashTiming(AAsked, FSlashRetries, cSlashDropped);
  end
  else
  begin
    LogSlashTiming(AAsked, FSlashRetries, SlashOutcome(Length(AEdits)));
    SlashAnswered(mView, AAsked.Kind, AAsked.FileName, AAsked.Text, AEdits);
  end;
  FSlashRetries := 0;
  FSlashTriggeredAt := 0;
  if FSlashPending then
  begin
    FSlashPending := False;
    AskSlashAgain;
  end;
end;

class procedure TAtlasEditorServerCommands.SlashAnswered(const AView: IOTAEditView; AKind: TAtlasSlashKind;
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
  mError := ApplyFileEdits(AFileName, AEdits, TAtlasEditorStrings.Text(TAtlasEditorTextId.UndoActionSlash));
  if mError <> '' then
  begin
    Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mError]));
  end
  else if AKind = TAtlasSlashKind.DocComment then
  begin
    PlaceDocComment(AView, AText, AEdits[0]);
  end;
end;

/// <summary>Protokoll vor dem Formatieren (anonym): Block der IDE und gesendeter Bereich.</summary>
procedure LogFormatRequest(const AView: IOTAEditView; const ASelection: TLspRange);
var
  mBlock: IOTAEditBlock;
  mValid: Boolean;
  mSize: Integer;
begin
  mBlock := AView.Block;
  mValid := (mBlock <> nil) and mBlock.IsValid;
  mSize := 0;
  if mValid then
  begin
    mSize := mBlock.Size;
  end;
  TAtlasGuard.Log(TAtlasFormatLog.Request(mValid, mSize, ASelection));
end;

class procedure TAtlasEditorServerCommands.TestUnitAnswered(const AInfo: TAtlasTestUnitInfo;
  const AEdit: TLspWorkspaceEdit);
var
  mOutcome: TAtlasWorkspaceEditResult;
begin
  if AInfo.CounterpartFile <> '' then
  begin
    TAtlasIdeNavigation.GoToLocation(AInfo.CounterpartFile, 0, 0);
  end
  else if not AInfo.CanCreate or AEdit.IsEmpty then
  begin
    Say(TAtlasEditorStrings.Fmt(TAtlasEditorTextId.TestUnitNone, [AInfo.Reason]));
  end
  else
  begin
    // Anlegen und ins Testprojekt eintragen (#274), dann öffnen.
    mOutcome := TAtlasCodeEdits.Apply(AEdit,
      TAtlasUnopenedPolicies.FromSetting(TAtlasEditorSettings.Current.OpenForEdits),
      TAtlasStrings.Fmt(TAtlasTextId.TestUnitLensCreate, [AInfo.Counterpart]));
    if mOutcome.Error <> '' then
    begin
      Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mOutcome.Error]));
    end
    else
    begin
      TAtlasIdeNavigation.GoToLocation(AInfo.NewFile, 0, 0);
    end;
  end;
end;

class procedure TAtlasEditorServerCommands.RequestTestUnit(const AFileName: string; ALine: Integer);
var
  mArguments: string;
  mRunning: TLspSession;
  mInfo: TAtlasTestUnitInfo;
  mEdit: TLspWorkspaceEdit;
begin
  mRunning := Session;
  if mRunning = nil then
  begin
    Say(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  if FTestUnitRequest = nil then
  begin
    FTestUnitRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.EditorCommands);
  end;
  // Ein zweiter Klick, solange die erste Antwort aussteht, öffnet nichts doppelt.
  if FTestUnitRequest.Busy then
  begin
    Exit;
  end;
  mArguments := TestUnitArguments(AFileName, ALine);
  mInfo := Default(TAtlasTestUnitInfo);
  mEdit := Default(TLspWorkspaceEdit);
  FTestUnitRequest.Start(
    procedure
    var
      mAnswer: TJSONValue;
    begin
      mAnswer := mRunning.RunCommand(cTestUnitCommand, mArguments, cCommandTimeoutMs);
      try
        ReadTestUnit(mAnswer, mInfo, mEdit);
      finally
        mAnswer.Free;
      end;
    end,
    procedure(AOk: Boolean; const AError: string)
    begin
      if not AOk then
      begin
        Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [AError]));
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.EditorCommands,
        procedure
        begin
          TestUnitAnswered(mInfo, mEdit);
        end);
    end);
end;

class procedure TAtlasEditorServerCommands.PlaceDocComment(const AView: IOTAEditView; const ABefore: string;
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
  if Assigned(FOnPlaceholders) then
  begin
    FOnPlaceholders(AView, ABefore, TAtlasEditorBuffer.CharOffset(mDocument, AEdit.StartPos.Line,
      AEdit.StartPos.Character), mExpansion);
    Exit;
  end;
  // Ohne Platzhalter-Modus: Cursor in die Zusammenfassung.
  AView.CursorPos := EditPos(mDocument.Split([#13#10, #10]), TLspTextPosition.Create(AEdit.StartPos.Line,
    AEdit.StartPos.Character + mExpansion.Stops[0].Start), TAtlasEditorBuffer.TabWidth(AView.Buffer));
  AView.Paint;
end;

class procedure TAtlasEditorServerCommands.CopyQualifiedName(AWithParameters: Boolean);
var
  mName: string;
begin
  if not FetchQualifiedName(AWithParameters, mName) then
  begin
    Exit;
  end;
  if mName = '' then
  begin
    Say(TAtlasStrings.Text(TAtlasTextId.ResultsNothing));
    Exit;
  end;
  Clipboard.AsText := mName;
  Say(TAtlasEditorStrings.Fmt(TAtlasEditorTextId.EditorCopied, [mName]));
end;

class function TAtlasEditorServerCommands.QualifiedNameHere(out AName: string): Boolean;
begin
  Result := FetchQualifiedName(False, AName) and (AName <> '');
end;

class procedure TAtlasEditorServerCommands.SwitchTestUnit;
var
  mView: IOTAEditView;
  mFileName: string;
  mLines: TArray<string>;
  mSelection: TLspRange;
begin
  if Current(mView, mFileName, mLines, mSelection) then
  begin
    RequestTestUnit(mFileName, mSelection.StartPos.Line);
  end;
end;

class procedure TAtlasEditorServerCommands.TestUnitFor(const AFileName: string);
begin
  // Zeile 0: keine Klasse an der Zeile, der Server nimmt die erste Klasse der Unit.
  RequestTestUnit(AFileName, 0);
end;

class procedure TAtlasEditorServerCommands.FormatCode;
var
  mView: IOTAEditView;
  mFileName, mError: string;
  mLines: TArray<string>;
  mSelection: TLspRange;
  mIndent: Integer;
  mEdits: TArray<TLspTextEdit>;
begin
  if not TAtlasEditorSettings.Current.FormatCode then
  begin
    Say(TAtlasEditorStrings.Text(TAtlasEditorTextId.FormatCodeOff));
    Exit;
  end;
  if not Current(mView, mFileName, mLines, mSelection) then
  begin
    Exit;
  end;
  LogFormatRequest(mView, mSelection);
  // Breite einer Ebene aus dem Editor; .editorconfig und atlas.json gehen beim Server vor.
  mIndent := TAtlasEditorBuffer.BlockIndent(mView.Buffer);
  try
    if mSelection.IsEmpty then
    begin
      mEdits := Session.Formatting(mFileName, mIndent, True, cCommandTimeoutMs);
    end
    else
    begin
      mEdits := Session.Formatting(mFileName, mSelection, mIndent, True, cCommandTimeoutMs);
    end;
  except
    on E: ELspClientError do
    begin
      Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
      Exit;
    end;
  end;
  TAtlasGuard.Log(TAtlasFormatLog.Answer(mEdits, mSelection));
  if Length(mEdits) = 0 then
  begin
    Say(TAtlasEditorStrings.Text(TAtlasEditorTextId.FormatCodeNothing));
    Exit;
  end;
  mError := ApplyFileEdits(mFileName, mEdits, TAtlasEditorStrings.Text(TAtlasEditorTextId.UndoActionFormat));
  if mError <> '' then
  begin
    Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mError]));
  end;
end;

class procedure TAtlasEditorServerCommands.EditorModified(const AView: IOTAEditView);
var
  mCursor: TOTAEditPos;
  mLineText, mPrevious, mBefore, mKey: string;
  mKind: TAtlasSlashKind;
  mView: IOTAEditView;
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
    FLastSlash := '';
    Exit;
  end;
  mKey := TAtlasSlashTrigger.Key(AView.Buffer.FileName, mCursor.Line, mKind, mPrevious);
  if mKey = FLastSlash then
  begin
    Exit;
  end;
  FLastSlash := mKey;
  // Neuer Befehl: ab jetzt messen. Wiederholungen und nachgeholte Auslöser zählen zum laufenden.
  if (FSlashRetries = 0) and not FSlashPending then
  begin
    FSlashTriggeredAt := TThread.GetTickCount64;
  end;
  // Erst nach der Änderung, wenn die IDE den Cursor gesetzt hat; nie im Notifier.
  mView := AView;
  TAtlasMainThread.ForceQueue(TAtlasFeature.SlashCommands,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.SlashCommands,
        procedure
        begin
          RunSlash(mView, mKind);
        end);
    end);
end;

end.
