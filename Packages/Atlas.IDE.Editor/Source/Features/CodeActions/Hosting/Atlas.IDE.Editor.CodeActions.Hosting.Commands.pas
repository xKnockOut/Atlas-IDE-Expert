/// <summary>Code-Aktionen im Editor: holen, zur Wahl stellen und mit Vorschau ausführen.</summary>
/// <remarks>
/// Code-Aktionen für die Auswahl bzw. den Cursor (textDocument/codeAction, #399) in einem Fenster wie die
/// Befehlspalette, in der Reihenfolge des Servers, bevorzugte zuerst (Ersatz für die Glühbirne). Die gewählte ändert
/// die Puffer (je Datei ein Rückgängig-Schritt, #397) und führt danach ihren Befehl aus. Trägt die Aktion eine
/// Vorschau (data.preview, #663), zeigt Atlas vorher die Änderungen mit diesem Text wie beim Umbenennen und übernimmt
/// erst nach Bestätigung. Gesperrte Aktionen (disabled) stehen als Hinweis am Ende und nennen beim Wählen den Grund.
/// Die Code-Aktionen fragen im Hintergrund (TAtlasBackgroundRequest): Wartete der Hauptthread auf
/// textDocument/codeAction, hing die IDE bei beschäftigtem Server bis zum Zeitlimit (6 s), etwa bei
/// „Beheben“ im Fenster Atlas-Prüfung. Die Antwort gilt nur für den unveränderten Text der Ansicht.
/// Meldungen nur als Zeile in der Meldungsansicht. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.CodeActions.Hosting.Commands;

interface

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.CodeActions,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Editor.CodeActions.Contract;

type
  /// <summary>Code-Aktionen am oberen Editor.</summary>
  TAtlasIdeCodeActions = class
  private
    FView: TAtlasEditorCommandView;
    FEdits: IAtlasCodeEdits;
    FProblems: IAtlasProblemStore;
    FRules: IAtlasCodeActionRules;
    FServices: TAtlasCodeActionServices;
    /// <summary>Frage nach Code-Aktionen; ihre Freigabe verwirft die Antwort.</summary>
    FRequest: TAtlasBackgroundRequest;
    /// <summary>Gilt, solange das Objekt lebt; ein noch offenes Auswahlfenster prüft es.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Abwählbare Teile (#2054) im Dialog wählen und abgewählte Edits entfernen; False bei Abbrechen.
    /// </summary>
    function ChooseParts(var AAction: TLspCodeAction): Boolean;
    /// <summary>Befehl ACommand mit den Argumenten AArgumentsJson ausführen: Client-Befehl, Umbaudialog oder Befehl
    /// des Servers.</summary>
    procedure RunCommand(const ACommand, AArgumentsJson: string);
    /// <summary>Code-Aktionen des Servers für ARange der Ansicht AView im Hintergrund; AAnswer im Hauptthread, wenn
    /// der Text der Ansicht noch derselbe ist. Ohne Antwort eine Meldung; läuft schon eine Frage, nichts.</summary>
    procedure FetchActions(const AView: IOTAEditView; const AFileName: string; const ARange: TLspRange;
      const AAnswer: TAtlasFoundActionsProc);
    /// <summary>Aktionen zur Wahl in einem Fenster wie die Befehlspalette.</summary>
    procedure ShowActions(const AUsable: TArray<TLspCodeAction>);
    /// <summary>Bereich eines Befunds (Zeilen des Prüfstands) auf den Text des Editors jetzt abbilden, weil die
    /// Marke mitwandert (#1818, #3745); False, wenn die Zeile gelöscht wurde.</summary>
    function CurrentRange(const AFileName: string; const ARange: TLspRange; out ACurrent: TLspRange): Boolean;
  public
    /// <summary>AView: Sitzung, Meldungszeile und obere Ansicht; AEdits übernimmt die Änderungen, AProblems kennt den
    /// Stand der Befunde, ARules ordnet die Aktionen, AServices öffnet Umbaudialoge und Fenster anderer
    /// Features.</summary>
    constructor Create(const AView: TAtlasEditorCommandView; const AEdits: IAtlasCodeEdits;
      const AProblems: IAtlasProblemStore; const ARules: IAtlasCodeActionRules;
      const AServices: TAtlasCodeActionServices);
    /// <summary>Wartet eine laufende Anfrage ab und verwirft ihre Antwort.</summary>
    destructor Destroy; override;
    /// <summary>Code-Aktionen an der Auswahl der obersten Ansicht holen und zur Wahl stellen.</summary>
    procedure Show;
    /// <summary>AFound zur Wahl wie bei Show (bevorzugte zuerst), etwa die Aktionen für ein nicht sichtbares
    /// Mitglied aus der Vervollständigung (#2108); ohne Aktion eine Meldung.</summary>
    procedure Offer(const AFound: TArray<TLspCodeAction>);
    /// <summary>Code-Aktion AAction ausführen: gesperrt melden, sonst Teile wählen, Vorschau zeigen, die Änderung
    /// übernehmen und danach ihren Befehl ausführen.</summary>
    procedure Apply(const AAction: TLspCodeAction);
    /// <summary>Code-Aktion mit Kennung ATag (data.tag) für ARange der oberen Datei holen und anwenden, etwa
    /// „Entfernen“ aus dem Tooltip eines uses-Eintrags (#621). Ohne solche Aktion eine Zeile in der
    /// Meldungsansicht.</summary>
    procedure ApplyTagged(const ARange: TLspRange; const ATag: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Vcl.Forms,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.LineTracking,
  Atlas.Plugin.Editor.Settings,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.EditorLines.Tracker,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Vcl.Commands.Palette,
  Atlas.Vcl.Popup.Area,
  Atlas.IDE.Editor.CodeActions.Hosting.ClientCommands,
  Atlas.IDE.Editor.CodeActions.Hosting.Texts;

const
  // Befehle des Servers können projektweit arbeiten.
  cCommandTimeoutMs = 30000;

/// <summary>Beschriftung der Art AKind einer Aktion; '' für unbekannte.</summary>
function KindCaption(const AKind: string): string;
begin
  if AKind.StartsWith('quickfix') then
  begin
    Result := TAtlasCodeActionTexts.Text(TAtlasCodeActionTextId.KindFix);
  end
  else if AKind.StartsWith('refactor') then
  begin
    Result := TAtlasCodeActionTexts.Text(TAtlasCodeActionTextId.KindRefactor);
  end
  else if AKind.StartsWith('source') then
  begin
    Result := TAtlasCodeActionTexts.Text(TAtlasCodeActionTextId.KindSource);
  end
  else
  begin
    Result := '';
  end;
end;

/// <summary>Einträge des Fensters zu AUsable; Id = Index.</summary>
function ActionCommands(const AUsable: TArray<TLspCodeAction>): TArray<TAtlasCommand>;
var
  mIndex: Integer;
  mCommand: TAtlasCommand;
begin
  Result := nil;
  for mIndex := 0 to High(AUsable) do
  begin
    mCommand := Default(TAtlasCommand);
    mCommand.Id := IntToStr(mIndex);
    mCommand.Caption := AUsable[mIndex].Title;
    mCommand.Path := KindCaption(AUsable[mIndex].Kind);
    if AUsable[mIndex].Disabled <> '' then
    begin
      mCommand.Path := TAtlasCodeActionTexts.Text(TAtlasCodeActionTextId.ActionNote);
    end;
    if AUsable[mIndex].Preferred then
    begin
      mCommand.ShortCut := '★';
    end;
    Result := Result + [mCommand];
  end;
end;

{ TAtlasIdeCodeActions }

constructor TAtlasIdeCodeActions.Create(const AView: TAtlasEditorCommandView; const AEdits: IAtlasCodeEdits;
  const AProblems: IAtlasProblemStore; const ARules: IAtlasCodeActionRules;
  const AServices: TAtlasCodeActionServices);
begin
  inherited Create;
  FView := AView;
  FEdits := AEdits;
  FProblems := AProblems;
  FRules := ARules;
  FServices := AServices;
  FAlive := TAtlasRequestAlive.Create;
  FRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.EditorCommands);
end;

destructor TAtlasIdeCodeActions.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  FreeAndNil(FRequest);
  inherited;
end;

procedure TAtlasIdeCodeActions.Apply(const AAction: TLspCodeAction);
var
  mOutcome: TAtlasWorkspaceEditResult;
  mAction: TLspCodeAction;
begin
  mAction := AAction;
  if mAction.Disabled <> '' then
  begin
    FView.Say(TAtlasCodeActionTexts.Fmt(TAtlasCodeActionTextId.ActionDisabled, [mAction.Title, mAction.Disabled]));
    Exit;
  end;
  // Abwählbare Teile (#2054): erst wählen, dann die gewohnte Vorschau der übrigen Änderungen.
  if not ChooseParts(mAction) then
  begin
    Exit;
  end;
  // LSP: erst die Änderung, dann der Befehl.
  if not mAction.Edit.IsEmpty then
  begin
    if (mAction.Preview <> '') and not FEdits.Confirm(mAction.Title, mAction.Preview, '', mAction.Edit) then
    begin
      Exit;
    end;
    mOutcome := FEdits.Apply(mAction.Edit,
      TAtlasUnopenedPolicies.FromSetting(TAtlasEditorSettings.Current.OpenForEdits), mAction.Title);
    if mOutcome.Error <> '' then
    begin
      FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mOutcome.Error]));
      Exit;
    end;
    if mOutcome.Written > 0 then
    begin
      FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditWritten, [mOutcome.Written]));
    end;
  end;
  if mAction.Edit.Unsupported > 0 then
  begin
    FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditUnsupported, [mAction.Edit.Unsupported]));
  end;
  if mAction.Command <> '' then
  begin
    RunCommand(mAction.Command, mAction.ArgumentsJson);
  end;
end;

function TAtlasIdeCodeActions.ChooseParts(var AAction: TLspCodeAction): Boolean;
var
  mTitles: TArray<string>;
  mChoice: TLspCodeActionChoice;
  mChosen: TArray<Boolean>;
begin
  Result := True;
  if AAction.Choices = nil then
  begin
    Exit;
  end;
  mTitles := nil;
  for mChoice in AAction.Choices do
  begin
    mTitles := mTitles + [mChoice.Title];
  end;
  Result := Assigned(FServices.ChooseParts) and FServices.ChooseParts(AAction.Title, AAction.Preview, mTitles,
    mChosen);
  if Result then
  begin
    AAction := AAction.WithChoices(mChosen);
  end;
end;

procedure TAtlasIdeCodeActions.RunCommand(const ACommand, AArgumentsJson: string);
var
  mSay: TProc<string>;
  mRunning: TLspSession;
  mAnswer: TJSONValue;
begin
  mSay :=
    procedure(AText: string)
    begin
      FView.Say(AText);
    end;
  if TAtlasIdeClientCommands.TryRun(FRules.ClientCommand(ACommand, AArgumentsJson), FServices, mSay) or
    (Assigned(FServices.Refactoring) and FServices.Refactoring(ACommand, AArgumentsJson)) then
  begin
    Exit;
  end;
  mRunning := FView.Session;
  if mRunning = nil then
  begin
    FView.Say(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  try
    mAnswer := mRunning.RunCommand(ACommand, AArgumentsJson, cCommandTimeoutMs);
    // Ein workspace/applyEdit des Servers (#397) läuft erst nach dieser Antwort im Hauptthread.
    // Eine Antwort als Text zeigen.
    try
      if (mAnswer is TJSONString) and (mAnswer.Value <> '') then
      begin
        FView.Say(mAnswer.Value);
      end;
    finally
      mAnswer.Free;
    end;
  except
    on E: ELspClientError do
      FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
  end;
end;

procedure TAtlasIdeCodeActions.FetchActions(const AView: IOTAEditView; const AFileName: string;
  const ARange: TLspRange; const AAnswer: TAtlasFoundActionsProc);
var
  mRunning: TLspSession;
  mText: string;
  mFound: TArray<TLspCodeAction>;
begin
  mRunning := FView.Session;
  if (mRunning = nil) or (AView = nil) or (AView.Buffer = nil) then
  begin
    Exit;
  end;
  // Ein zweiter Aufruf, solange die erste Antwort aussteht, wendet nichts doppelt an.
  if FRequest.Busy then
  begin
    Exit;
  end;
  // Den Stand hat Current im Hauptthread abgeglichen; die Antwort gilt nur für diesen Text.
  mText := TAtlasEditorBuffer.Text(AView.Buffer);
  mFound := nil;
  FRequest.Start(
    mRunning.Use.Guarded(
      procedure
      begin
        mFound := mRunning.InvokedCodeActions(AFileName, ARange);
      end),
    procedure(AOk: Boolean; const AError: string)
    begin
      if not AOk then
      begin
        // EAbort ist ein stiller Abbruch (Sitzung beendet), keine Meldung.
        if not TAtlasBackgroundRequest.Aborted(AError) then
        begin
          FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [AError]));
        end;
        Exit;
      end;
      // Inzwischen getippt oder Datei gewechselt: Bereiche und Änderungen passen nicht mehr.
      if not TAtlasEditorBuffer.Shows(AView, AFileName) or
        (TAtlasEditorBuffer.Text(AView.Buffer) <> mText) then
      begin
        FView.Say(TAtlasCodeActionTexts.Text(TAtlasCodeActionTextId.ActionsStale));
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.EditorCommands,
        procedure
        begin
          AAnswer(mFound);
        end);
    end);
end;

procedure TAtlasIdeCodeActions.ShowActions(const AUsable: TArray<TLspCodeAction>);
var
  mWindow: TAtlasPaletteWindow;
  mUsable: TArray<TLspCodeAction>;
  mAlive: IAtlasRequestAlive;
begin
  mUsable := AUsable;
  // Das Fenster kann das Modul überleben; danach wendet es nichts mehr an.
  mAlive := FAlive;
  mWindow := TAtlasPaletteWindow.CreatePalette(Application, ActionCommands(mUsable), nil, TAtlasIdeStyle.Colors);
  mWindow.KeepOrder := True;
  mWindow.OnExecute :=
    procedure(ACommand: TAtlasCommand)
    var
      mChosen: Integer;
    begin
      mChosen := StrToIntDef(ACommand.Id, -1);
      if mAlive.Alive and (mChosen >= 0) and (mChosen <= High(mUsable)) then
      begin
        TAtlasGuard.Run(TAtlasFeature.EditorCommands,
          procedure
          begin
            Apply(mUsable[mChosen]);
          end);
      end;
    end;
  mWindow.ShowOver(TAtlasPopupArea.Area);
end;

procedure TAtlasIdeCodeActions.Show;
var
  mView: IOTAEditView;
  mFileName: string;
  mLines: TArray<string>;
  mSelection: TLspRange;
begin
  if FView.Current(mView, mFileName, mLines, mSelection) then
  begin
    FetchActions(mView, mFileName, mSelection,
      procedure(const AFound: TArray<TLspCodeAction>)
      begin
        Offer(AFound);
      end);
  end;
end;

procedure TAtlasIdeCodeActions.Offer(const AFound: TArray<TLspCodeAction>);
var
  mUsable: TArray<TLspCodeAction>;
begin
  mUsable := FRules.Ordered(AFound);
  if Length(mUsable) = 0 then
  begin
    FView.Say(TAtlasCodeActionTexts.Text(TAtlasCodeActionTextId.NoActions));
    Exit;
  end;
  ShowActions(mUsable);
end;

function TAtlasIdeCodeActions.CurrentRange(const AFileName: string; const ARange: TLspRange;
  out ACurrent: TLspRange): Boolean;
var
  mLines: TAtlasTrackedLines;
  mStart, mEnd: Integer;
begin
  ACurrent := ARange;
  mLines := nil;
  if TAtlasEditorSettings.TrackLinesOn and FProblems.Available then
  begin
    mLines := TAtlasIdeLineTracker.Current(AFileName, TAtlasLineTracking.cProblems, FProblems.Stamp(AFileName));
  end;
  Result := TAtlasTrackedLines.Remap(mLines, ARange.StartPos.Line, ARange.EndPos.Line, mStart, mEnd);
  if Result then
  begin
    ACurrent := TLspRange.Create(mStart, ARange.StartPos.Character, mEnd, ARange.EndPos.Character);
  end;
end;

procedure TAtlasIdeCodeActions.ApplyTagged(const ARange: TLspRange; const ATag: string);
var
  mView: IOTAEditView;
  mFileName: string;
  mLines: TArray<string>;
  mSelection, mRange: TLspRange;
  mTag: string;
begin
  // Current gleicht den Text ab; der Bereich stammt aus den Diagnosen desselben Stands.
  if not FView.Current(mView, mFileName, mLines, mSelection) then
  begin
    Exit;
  end;
  mTag := ATag;
  if not CurrentRange(mFileName, ARange, mRange) then
  begin
    FView.Say(TAtlasCodeActionTexts.Text(TAtlasCodeActionTextId.ActionTagMissing));
    Exit;
  end;
  FetchActions(mView, mFileName, mRange,
    procedure(const AFound: TArray<TLspCodeAction>)
    var
      mAction: TLspCodeAction;
    begin
      if FRules.FindTagged(AFound, mTag, mAction) then
      begin
        Apply(mAction);
        Exit;
      end;
      // Der Hinweis auf Direktiven und Kommentare gilt nur für die Aktionen an uses-Einträgen (#621); fehlt die
      // Korrektur eines Regelbefunds, ist der Befund veraltet oder die Prüfung noch nicht fertig.
      if FRules.IsUsesTag(mTag) then
      begin
        FView.Say(TAtlasCodeActionTexts.Text(TAtlasCodeActionTextId.UsesActionMissing));
      end
      else
      begin
        FView.Say(TAtlasCodeActionTexts.Text(TAtlasCodeActionTextId.ActionTagMissing));
      end;
    end);
end;

end.
