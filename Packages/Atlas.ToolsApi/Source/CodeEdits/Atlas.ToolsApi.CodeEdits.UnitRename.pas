/// <summary>uses nachziehen, nachdem eine Unit umbenannt wurde: erkennen, fragen und die Änderungen anbieten.</summary>
/// <remarks>
/// uses nachziehen nach dem Umbenennen einer Unit (#512), IDE-Teil:
/// - Erkennung: An jedem Projekt der Projektgruppe hängt ein Projekt-Notifier
///   (IOTAProjectNotifier.ModuleRenamed mit altem und neuem Dateinamen). Neu
///   geöffnete Projekte bekommen ihn über den IDE-Notifier, beim Start die
///   schon geladenen; geschlossene und zerstörte Projekte geben ihn frei.
/// - Liegt die Unit in mehreren Projekten, kommt dasselbe Umbenennen mehrfach;
///   die Warteschlange (TAtlasUnitRenameQueue) fragt einmal. Ein Zeitgeber
///   wartet RenameDelayMs, bis die IDE .dpr, .dproj und den Unit-Kopf
///   angepasst hat.
/// - Danach fragt Atlas den Server (atlas.server.unitRenamed) mit den Dateien
///   der Projektgruppe, wer den alten Namen noch verwendet. Ist
///   refactoring.unitRenameFollowUp "off", antwortet der Server
///   {"enabled": false} und Atlas tut nichts. Lehnt er die Gruppe wegen eines
///   Merge-Konflikts ab, fragt Atlas nach dem Projekt allein.
/// - Sonst ein nicht modaler Hinweis „7 Units verwenden noch Kunden.
///   Anpassen?“ mit „Im Projekt anpassen …“ und „In der Projektgruppe
///   anpassen …“ (nur, wenn die Gruppe mehr betroffene Units hat). Er steht in
///   der Benachrichtigungszentrale (Quelle unitRename) und, im Verhalten Show,
///   zusätzlich als eigene Einblendung unten rechts und als Zeile in der
///   Meldungsansicht. Wer nichts wählt, ändert nichts.
/// - Eine Aktion holt das WorkspaceEdit für den gewählten Bereich neu, zeigt
///   die Vorschau wie beim Umbenennen und übernimmt erst nach Bestätigung über
///   TAtlasIdeWorkspaceEdit (#397): offene Puffer rückgängig machbar, nicht
///   offene Dateien je nach editor.openForEdits, mit Kodierung und
///   Zeilenenden (#121).
/// Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.CodeEdits.UnitRename;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Projects.UnitRename,
  Atlas.Vcl.Notifications.Notice;

type
  TAtlasIdeUnitRename = class
  public const
    /// <summary>Wartezeit nach dem Umbenennen, bis die IDE ihre eigenen Anpassungen fertig hat.</summary>
    cRenameDelayMs = 500;
    /// <summary>Alle verwendenden Units lesen dauert; wie beim Umbenennen.</summary>
    cTimeoutMs = 60000;
  private type
    TProjectNotifier = class(TInterfacedObject, IOTANotifier, IOTAModuleNotifier, IOTAProjectNotifier)
    private
      FOwner: TAtlasIdeUnitRename;
      FProject: IOTAProject;
      FIndex: Integer;
    public
      /// <summary>IOTANotifier: nach dem Speichern; hier nichts zu tun.</summary>
      procedure AfterSave;
      /// <summary>IOTANotifier: vor dem Speichern; hier nichts zu tun.</summary>
      procedure BeforeSave;
      /// <summary>IOTANotifier: Das Projekt wird zerstört; meldet den Notifier beim Dienst ab.</summary>
      procedure Destroyed;
      /// <summary>IOTANotifier: Projekt geändert; hier nichts zu tun.</summary>
      procedure Modified;
      /// <summary>IOTAModuleNotifier: Überschreiben ist immer erlaubt.</summary>
      function CheckOverwrite: Boolean;
      /// <summary>IOTAModuleNotifier: Das Projekt selbst wurde umbenannt; hier ohne Bedeutung.</summary>
      procedure ModuleRenamed(const NewName: string); overload;
      /// <summary>IOTAProjectNotifier: Modul hinzugefügt; hier nichts zu tun.</summary>
      procedure ModuleAdded(const AFileName: string);
      /// <summary>IOTAProjectNotifier: Modul entfernt; hier nichts zu tun.</summary>
      procedure ModuleRemoved(const AFileName: string);
      /// <summary>IOTAProjectNotifier: Eine Unit des Projekts wurde umbenannt; reicht alten und neuen Namen an den
      /// Dienst.</summary>
      procedure ModuleRenamed(const AOldFileName, ANewFileName: string); overload;
      /// <summary>Beim Projekt abmelden; mehrfach aufrufbar.</summary>
      procedure Detach;
    end;

    TIdeNotifier = class(TNotifierObject, IOTAIDENotifier)
    private
      FOwner: TAtlasIdeUnitRename;
    public
      /// <summary>IOTAIDENotifier: Geöffnete Projekte bekommen einen Notifier, schließende geben ihn frei.</summary>
      procedure FileNotification(NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean);
      /// <summary>IOTAIDENotifier: vor dem Compilieren; hier nichts zu tun.</summary>
      procedure BeforeCompile(const Project: IOTAProject; var Cancel: Boolean); overload;
      /// <summary>IOTAIDENotifier: nach dem Compilieren; hier nichts zu tun.</summary>
      procedure AfterCompile(Succeeded: Boolean); overload;
    end;
  private class var
    FInstance: TAtlasIdeUnitRename;
  private
    FSessionOf: TFunc<TLspSession>;
    FReport: TProc<string>;
    FQueue: TAtlasUnitRenameQueue;
    FProjects: TList<TProjectNotifier>;
    FNotifier: TIdeNotifier;
    FNotifierRef: IOTAIDENotifier;
    FNotifierIndex: Integer;
    FTimer: TTimer;
    FNotice: TAtlasNoticeWindow;
    /// <summary>Takt nach der Wartezeit: bietet jedes gesammelte Umbenennen an.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Jedes Projekt der Gruppe bekommt einen Notifier (schon versorgte bleiben).</summary>
    procedure Sweep;
    /// <summary>Hängt einen Notifier an das Projekt AProject, falls es noch keinen hat.</summary>
    procedure Attach(const AProject: IOTAProject);
    /// <summary>Gibt die Notifier der Projekte frei, deren Datei AFileName schließt.</summary>
    procedure Closing(const AFileName: string);
    /// <summary>Nimmt das Umbenennen in die Warteschlange und startet die Wartezeit neu.</summary>
    procedure Renamed(const AProject: IOTAProject; const AOldFileName, ANewFileName: string);
    /// <summary>Vergisst den Notifier ANotifier.</summary>
    procedure Forget(ANotifier: TProjectNotifier);
    /// <summary>Fragt den Server, welche Units AEvent betrifft, und bietet das Nachziehen je Bereich an.</summary>
    procedure Offer(const AEvent: TAtlasUnitRenameEvent);
    /// <summary>Anfrage an den Server zu AEvent (eigene Routine, damit sie nur ihre Parameter einfängt).</summary>
    class function Asker(ASession: TLspSession; const AEvent: TAtlasUnitRenameEvent): TAtlasUnitRenameAsk; static;
    /// <summary>Antwort des Servers für die Projektgruppe AGroup, notfalls für das Projekt AProject allein; meldet, was
    /// er ablehnt. False ohne Antwort.</summary>
    function FetchAnswer(ASession: TLspSession; const AEvent: TAtlasUnitRenameEvent; const AGroup,
      AProject: TArray<string>; out AAnswer: TAtlasUnitRenameAnswer): Boolean;
    /// <summary>Eigene Einblendung unten rechts mit einem Knopf je Bereich aus AScopes.</summary>
    procedure ShowNotice(const AEvent: TAtlasUnitRenameEvent; const ATitle, AText: string;
      const AScopes: TArray<TAtlasUnitRenameScope>);
    /// <summary>Zieht die uses für den Bereich AScope nach und meldet das Ergebnis.</summary>
    procedure Run(const AEvent: TAtlasUnitRenameEvent; AScope: TAtlasUnitRenameScope);
    /// <summary>Meldet AText über den Bericht, falls angegeben.</summary>
    procedure Say(const AText: string);
    /// <summary>Say als Methodenreferenz (eigene Routine, damit kein Rahmen sich selbst festhält).</summary>
    function Reporter: TProc<string>;
    /// <summary>Laufende Sitzung oder nil.</summary>
    function CurrentSession: TLspSession;
    /// <summary>Aktion für die Zentrale; läuft nur, solange es den Dienst noch gibt.</summary>
    class function RunAction(const AEvent: TAtlasUnitRenameEvent; AScope: TAtlasUnitRenameScope): TProc; static;
    /// <summary>Quelltexte eines Projekts: .dpr/.dpk und alle Module.</summary>
    class function FilesOf(const AProject: IOTAProject): TArray<string>; static;
    /// <summary>Dateien des Bereichs zum Projekt AProjectFile.</summary>
    class function ScopeFiles(const AProjectFile: string; AScope: TAtlasUnitRenameScope): TArray<string>; static;
  public
    /// <summary>Dienst, der über ASessionOf beim Server fragt und Meldungen an AReport gibt.</summary>
    constructor Create(const ASessionOf: TFunc<TLspSession>; const AReport: TProc<string>);
    destructor Destroy; override;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Editor.SourceFiles,
  System.JSON,
  System.Types,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Editor.EditorStrings,
  Atlas.Vcl.Popup.Window,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.CodeEdits.Rename,
  Atlas.Plugin.Notifications.RenameReport,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Lsp.ServerEdits;

{ TAtlasIdeUnitRename.TProjectNotifier }

procedure TAtlasIdeUnitRename.TProjectNotifier.AfterSave;
begin
end;

procedure TAtlasIdeUnitRename.TProjectNotifier.BeforeSave;
begin
end;

procedure TAtlasIdeUnitRename.TProjectNotifier.Destroyed;
var
  mOwner: TAtlasIdeUnitRename;
begin
  mOwner := FOwner;
  if mOwner <> nil then
  begin
    mOwner.Forget(Self);
  end;
  // Zuletzt: Mit dem Abmelden kann die IDE die letzte Referenz freigeben.
  Detach;
end;

procedure TAtlasIdeUnitRename.TProjectNotifier.Modified;
begin
end;

function TAtlasIdeUnitRename.TProjectNotifier.CheckOverwrite: Boolean;
begin
  Result := True;
end;

procedure TAtlasIdeUnitRename.TProjectNotifier.ModuleRenamed(const NewName: string);
begin
  // Das Projekt selbst wurde umbenannt; für #512 ohne Bedeutung.
end;

procedure TAtlasIdeUnitRename.TProjectNotifier.ModuleAdded(const AFileName: string);
begin
end;

procedure TAtlasIdeUnitRename.TProjectNotifier.ModuleRemoved(const AFileName: string);
begin
end;

procedure TAtlasIdeUnitRename.TProjectNotifier.ModuleRenamed(const AOldFileName, ANewFileName: string);
var
  mOwner: TAtlasIdeUnitRename;
  mProject: IOTAProject;
  mOldName, mNewName: string;
begin
  mOwner := FOwner;
  mProject := FProject;
  if (mOwner = nil) or (mProject = nil) then
  begin
    Exit;
  end;
  mOldName := AOldFileName;
  mNewName := ANewFileName;
  // Keine Exception an die IDE (#493).
  TAtlasGuard.Run(TAtlasFeature.Files,
    procedure
    begin
      mOwner.Renamed(mProject, mOldName, mNewName);
    end);
end;

procedure TAtlasIdeUnitRename.TProjectNotifier.Detach;
var
  mProject: IOTAProject;
  mIndex: Integer;
begin
  mProject := FProject;
  mIndex := FIndex;
  FProject := nil;
  FOwner := nil;
  FIndex := -1;
  // Danach keine Felder mehr: RemoveNotifier kann dieses Objekt freigeben.
  if (mProject <> nil) and (mIndex >= 0) then
  begin
    mProject.RemoveNotifier(mIndex);
  end;
end;

{ TAtlasIdeUnitRename.TIdeNotifier }

procedure TAtlasIdeUnitRename.TIdeNotifier.FileNotification(NotifyCode: TOTAFileNotification;
  const FileName: string; var Cancel: Boolean);
var
  mOwner: TAtlasIdeUnitRename;
  mName: string;
begin
  mOwner := FOwner;
  if (mOwner = nil) or not ((NotifyCode = ofnFileOpened) or (NotifyCode = ofnFileClosing)) or
    not TAtlasSourceFiles.IsProjectFile(FileName) then
  begin
    Exit;
  end;
  mName := FileName;
  if NotifyCode = ofnFileOpened then
  begin
    TAtlasGuard.Run(TAtlasFeature.Files,
      procedure
      begin
        mOwner.Sweep;
      end);
  end
  else
  begin
    TAtlasGuard.Run(TAtlasFeature.Files,
      procedure
      begin
        mOwner.Closing(mName);
      end);
  end;
end;

procedure TAtlasIdeUnitRename.TIdeNotifier.BeforeCompile(const Project: IOTAProject; var Cancel: Boolean);
begin
end;

procedure TAtlasIdeUnitRename.TIdeNotifier.AfterCompile(Succeeded: Boolean);
begin
end;

{ TAtlasIdeUnitRename }

constructor TAtlasIdeUnitRename.Create(const ASessionOf: TFunc<TLspSession>; const AReport: TProc<string>);
var
  mServices: IOTAServices;
begin
  inherited Create;
  FSessionOf := ASessionOf;
  FReport := AReport;
  FQueue := TAtlasUnitRenameQueue.Create;
  FProjects := TList<TProjectNotifier>.Create;
  FNotifierIndex := -1;
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    FNotifier := TIdeNotifier.Create;
    FNotifier.FOwner := Self;
    FNotifierRef := FNotifier;
    FNotifierIndex := mServices.AddNotifier(FNotifierRef);
  end;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cRenameDelayMs;
  FTimer.OnTimer := Tick;
  FInstance := Self;
  // Schon geladene Projekte (die IDE lädt das letzte Projekt oft vor dem Plugin).
  Sweep;
end;

destructor TAtlasIdeUnitRename.Destroy;
var
  mServices: IOTAServices;
  mNotifier: TProjectNotifier;
begin
  if FInstance = Self then
  begin
    FInstance := nil;
  end;
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
    FTimer.Free;
  end;
  FNotice.Free;
  // Erst abmelden, dann freigeben (#493).
  if FNotifier <> nil then
  begin
    FNotifier.FOwner := nil;
  end;
  if (FNotifierIndex >= 0) and Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    mServices.RemoveNotifier(FNotifierIndex);
  end;
  FNotifierRef := nil;
  for mNotifier in FProjects.ToArray do
  begin
    mNotifier.Detach;
  end;
  FProjects.Free;
  FQueue.Free;
  inherited;
end;

procedure TAtlasIdeUnitRename.Tick(Sender: TObject);
var
  mEvent: TAtlasUnitRenameEvent;
begin
  FTimer.Enabled := False;
  try
    for mEvent in FQueue.Take do
    begin
      Offer(mEvent);
    end;
  except
    // Keine Exception an die IDE (#493).
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Files, E);
  end;
end;

procedure TAtlasIdeUnitRename.Sweep;
var
  mModules: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mGroup := mModules.MainProjectGroup;
  if mGroup = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    Attach(mGroup.Projects[mIndex]);
  end;
end;

procedure TAtlasIdeUnitRename.Attach(const AProject: IOTAProject);
var
  mNotifier: TProjectNotifier;
  mReference: IOTAProjectNotifier;
begin
  if AProject = nil then
  begin
    Exit;
  end;
  for mNotifier in FProjects do
  begin
    if mNotifier.FProject = AProject then
    begin
      Exit;
    end;
  end;
  mNotifier := TProjectNotifier.Create;
  mNotifier.FOwner := Self;
  mNotifier.FProject := AProject;
  mReference := mNotifier;
  // Die IDE hält die Referenz; Detach gibt sie frei.
  mNotifier.FIndex := AProject.AddNotifier(mReference);
  FProjects.Add(mNotifier);
end;

procedure TAtlasIdeUnitRename.Closing(const AFileName: string);
var
  mNotifier: TProjectNotifier;
begin
  for mNotifier in FProjects.ToArray do
  begin
    if (mNotifier.FProject <> nil) and (TPathKeys.Same(mNotifier.FProject.FileName, AFileName) or
      TPathKeys.Same(ChangeFileExt(mNotifier.FProject.FileName, ExtractFileExt(AFileName)), AFileName)) then
    begin
      FProjects.Remove(mNotifier);
      mNotifier.Detach;
    end;
  end;
end;

procedure TAtlasIdeUnitRename.Renamed(const AProject: IOTAProject; const AOldFileName, ANewFileName: string);
begin
  if not FQueue.Add(TAtlasUnitRenameEvent.Create(AOldFileName, ANewFileName, AProject.FileName)) then
  begin
    Exit;
  end;
  // Anonym: keine Datei- oder Unit-Namen (#647).
  TAtlasGuard.Log('Unit umbenannt (#512)');
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TAtlasIdeUnitRename.Forget(ANotifier: TProjectNotifier);
begin
  FProjects.Remove(ANotifier);
end;

class function TAtlasIdeUnitRename.Asker(ASession: TLspSession;
  const AEvent: TAtlasUnitRenameEvent): TAtlasUnitRenameAsk;
begin
  Result :=
    function(const AFiles: TArray<string>): TAtlasUnitRenameReply
    var
      mReply: TJSONValue;
    begin
      Result := Default(TAtlasUnitRenameReply);
      try
        mReply := ASession.RunCommand(TAtlasUnitRename.cCommand,
          TAtlasUnitRename.Arguments(AEvent.OldFile, AEvent.NewFile, AFiles), cTimeoutMs);
        try
          Result.Answer := TAtlasUnitRename.ReadAnswer(mReply);
        finally
          mReply.Free;
        end;
      except
        on E: ELspClientError do
        begin
          Result.Error := E.Message;
          Result.Rejected := E is ELspRefusedError;
        end;
      end;
    end;
end;

function TAtlasIdeUnitRename.FetchAnswer(ASession: TLspSession; const AEvent: TAtlasUnitRenameEvent; const AGroup,
  AProject: TArray<string>; out AAnswer: TAtlasUnitRenameAnswer): Boolean;
var
  mErrors: TArray<string>;
  mError: string;
begin
  TAtlasIdeRename.SyncOpenBuffers(ASession);
  Result := TAtlasUnitRename.Ask(AGroup, AProject, Asker(ASession, AEvent), AAnswer, mErrors);
  for mError in mErrors do
  begin
    Say(TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.UnitRenameFailed, [mError]));
  end;
end;

procedure TAtlasIdeUnitRename.Run(const AEvent: TAtlasUnitRenameEvent; AScope: TAtlasUnitRenameScope);
var
  mSession: TLspSession;
  mAnswer: TAtlasUnitRenameAnswer;
  mReply: TAtlasServerEditReply;
  mHint: string;
  mOutcome: TAtlasWorkspaceEditResult;
  mError: string;
begin
  if FNotice <> nil then
  begin
    FNotice.Dismiss;
  end;
  mSession := CurrentSession;
  if mSession = nil then
  begin
    TAtlasIdeRename.Report(TAtlasRenameOutcome.NoServer, TAtlasStrings.Text(TAtlasTextId.UnitRenameTitle),
      TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer), Reporter());
    Exit;
  end;
  // Neu holen: Seit dem Hinweis kann sich der Text geändert haben.
  mAnswer := Default(TAtlasUnitRenameAnswer);
  TAtlasIdeRename.SyncOpenBuffers(mSession);
  if not TAtlasServerEdits.Fetch(mSession, TAtlasServerCommand.Create(TAtlasUnitRename.cCommand,
    TAtlasUnitRename.Arguments(AEvent.OldFile, AEvent.NewFile, ScopeFiles(AEvent.ProjectFile, AScope)), cTimeoutMs),
    procedure(const AReply: TJSONObject)
    begin
      mAnswer := TAtlasUnitRename.ReadAnswer(AReply);
    end, mReply, mError) then
  begin
    TAtlasIdeRename.Report(TAtlasRenameOutcome.ServerFailed, TAtlasStrings.Text(TAtlasTextId.UnitRenameTitle),
      TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.UnitRenameFailed, [mError]), Reporter());
    Exit;
  end;
  if not mAnswer.Enabled then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty then
  begin
    TAtlasIdeRename.Report(TAtlasRenameOutcome.Nothing, TAtlasStrings.Text(TAtlasTextId.UnitRenameTitle),
      TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.UnitRenameNothing, [mAnswer.OldName]), Reporter());
    Exit;
  end;
  mHint := TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.UnitRenamePreviewHint, [mAnswer.OldName,
    mAnswer.NewName, mReply.Edit.EditCount, Length(mReply.Edit.Files)]);
  // Ablehnen ändert nichts.
  if TAtlasIdeRename.Confirm(TAtlasStrings.Text(TAtlasTextId.UnitRenameTitle), mHint,
    TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.UnitRenameApply),
    mReply.Edit) and TAtlasIdeRename.ApplyEdit(mReply.Edit,
    TAtlasUnopenedPolicies.FromSetting(TAtlasSettings.Current.OpenForEdits),
    TAtlasStrings.Text(TAtlasTextId.UnitRenameTitle), Reporter(), mOutcome) then
  begin
    TAtlasIdeRename.Report(TAtlasRenameOutcome.Done, TAtlasStrings.Text(TAtlasTextId.UnitRenameTitle),
      TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.UnitRenameDone, [mAnswer.OldName, mAnswer.NewName,
      mOutcome.Edits, mOutcome.Files]), Reporter());
    if mOutcome.Written > 0 then
    begin
      Say(TAtlasStrings.Fmt(TAtlasTextId.EditWritten, [mOutcome.Written]));
    end;
  end;
end;

procedure TAtlasIdeUnitRename.Say(const AText: string);
begin
  if Assigned(FReport) then
  begin
    FReport(AText);
  end;
end;

function TAtlasIdeUnitRename.Reporter: TProc<string>;
begin
  Result :=
    procedure(AText: string)
    begin
      Say(AText);
    end;
end;

/// <summary>Beschriftung des Knopfs für AScope.</summary>
function ScopeCaption(AScope: TAtlasUnitRenameScope): string;
begin
  if AScope = TAtlasUnitRenameScope.Group then
  begin
    Result := TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.UnitRenameGroup);
  end
  else
  begin
    Result := TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.UnitRenameProject);
  end;
end;

/// <summary>Überschrift des Hinweises: Zahl im Projekt, ohne Treffer dort die der Gruppe.</summary>
function OfferTitle(const AAnswer: TAtlasUnitRenameAnswer; AInProject, AInGroup: Integer): string;
var
  mShown: Integer;
begin
  mShown := TAtlasUnitRename.ShownCount(AInProject, AInGroup);
  if mShown = 1 then
  begin
    Result := TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.UnitRenameNoticeOne, [AAnswer.OldName]);
  end
  else
  begin
    Result := TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.UnitRenameNotice, [mShown, AAnswer.OldName]);
  end;
end;

procedure TAtlasIdeUnitRename.Offer(const AEvent: TAtlasUnitRenameEvent);
var
  mSession: TLspSession;
  mGroup, mProject: TArray<string>;
  mAnswer: TAtlasUnitRenameAnswer;
  mInProject, mInGroup: Integer;
  mTitle, mText: string;
  mScopes: TArray<TAtlasUnitRenameScope>;
  mScope: TAtlasUnitRenameScope;
  mActions: TArray<TAtlasNotificationAction>;
  mAction: TAtlasNotificationAction;
begin
  mSession := CurrentSession;
  if mSession = nil then
  begin
    Exit;
  end;
  mGroup := ScopeFiles(AEvent.ProjectFile, TAtlasUnitRenameScope.Group);
  mProject := ScopeFiles(AEvent.ProjectFile, TAtlasUnitRenameScope.Project);
  // refactoring.unitRenameFollowUp = off: wie ohne die Funktion.
  if not FetchAnswer(mSession, AEvent, mGroup, mProject, mAnswer) or not mAnswer.Enabled or
    (Length(mAnswer.Files) = 0) then
  begin
    Exit;
  end;
  mInProject := TAtlasUnitRename.CountIn(mAnswer, mProject);
  mInGroup := TAtlasUnitRename.CountIn(mAnswer, mGroup);
  mTitle := OfferTitle(mAnswer, mInProject, mInGroup);
  mText := '';
  if mInGroup > mInProject then
  begin
    mText := TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.UnitRenameGroupCount, [mInGroup]);
  end;
  mScopes := TAtlasUnitRename.Scopes(mInProject, mInGroup);
  mActions := nil;
  for mScope in mScopes do
  begin
    mAction.Caption := ScopeCaption(mScope);
    mAction.Run := RunAction(AEvent, mScope);
    mActions := mActions + [mAction];
  end;
  if TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cUnitRename, TAtlasNotificationSeverity.Info,
    mTitle, mText, mActions) = TAtlasNotificationMode.Show then
  begin
    Say(TAtlasEditorServiceStrings.Fmt(TAtlasEditorServiceTextId.UnitRenameReport, [mAnswer.OldName, mAnswer.NewName,
      mInProject, mInGroup]));
    ShowNotice(AEvent, mTitle, mText, mScopes);
  end;
end;

procedure TAtlasIdeUnitRename.ShowNotice(const AEvent: TAtlasUnitRenameEvent; const ATitle, AText: string;
  const AScopes: TArray<TAtlasUnitRenameScope>);
var
  mEvent: TAtlasUnitRenameEvent;
  mScopes: TArray<TAtlasUnitRenameScope>;
  mCaptions: TArray<string>;
  mScope: TAtlasUnitRenameScope;
  mArea: TRect;
begin
  mEvent := AEvent;
  mScopes := AScopes;
  mCaptions := nil;
  for mScope in AScopes do
  begin
    mCaptions := mCaptions + [ScopeCaption(mScope)];
  end;
  if FNotice = nil then
  begin
    FNotice := TAtlasNoticeWindow.Create(nil);
  end;
  FNotice.OnAction :=
    procedure(AIndex: Integer)
    begin
      if (AIndex >= 0) and (AIndex <= High(mScopes)) then
      begin
        Run(mEvent, mScopes[AIndex]);
      end;
    end;
  mArea := Screen.WorkAreaRect;
  if Application.MainForm <> nil then
  begin
    mArea := Application.MainForm.BoundsRect;
  end;
  FNotice.Colors := TAtlasIdeStyle.Colors;
  FNotice.SetScaling(TAtlasAreaMonitor.PPI(mArea), 1, '', 10);
  FNotice.ShowNotice(ATitle, AText, mCaptions, mArea);
end;

function TAtlasIdeUnitRename.CurrentSession: TLspSession;
begin
  Result := TLspSession.From(FSessionOf);
end;

class function TAtlasIdeUnitRename.RunAction(const AEvent: TAtlasUnitRenameEvent;
  AScope: TAtlasUnitRenameScope): TProc;
var
  mEvent: TAtlasUnitRenameEvent;
begin
  // Eigene Funktion: Jede Aktion fängt ihren Bereich als Wert ein, nicht die Schleifenvariable.
  mEvent := AEvent;
  Result :=
    procedure
    begin
      if FInstance <> nil then
      begin
        FInstance.Run(mEvent, AScope);
      end;
    end;
end;

class function TAtlasIdeUnitRename.FilesOf(const AProject: IOTAProject): TArray<string>;
var
  mMains: array[0..1] of string;
  mMain: string;
  mIndex: Integer;
  mInfo: IOTAModuleInfo;
begin
  Result := nil;
  if AProject = nil then
  begin
    Exit;
  end;
  mMains[0] := ChangeFileExt(AProject.FileName, '.dpr');
  mMains[1] := ChangeFileExt(AProject.FileName, '.dpk');
  for mMain in mMains do
  begin
    if FileExists(mMain) then
    begin
      Result := Result + [mMain];
    end;
  end;
  for mIndex := 0 to AProject.GetModuleCount - 1 do
  begin
    mInfo := AProject.GetModule(mIndex);
    if (mInfo <> nil) and (mInfo.FileName <> '') then
    begin
      Result := Result + [mInfo.FileName];
    end;
  end;
  Result := TAtlasUnitRename.SourceFiles(Result);
end;

class function TAtlasIdeUnitRename.ScopeFiles(const AProjectFile: string;
  AScope: TAtlasUnitRenameScope): TArray<string>;
var
  mModules: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mProject: IOTAProject;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  if AScope = TAtlasUnitRenameScope.Group then
  begin
    mGroup := mModules.MainProjectGroup;
    if mGroup <> nil then
    begin
      for mIndex := 0 to mGroup.ProjectCount - 1 do
      begin
        Result := Result + FilesOf(mGroup.Projects[mIndex]);
      end;
    end;
    Result := TAtlasUnitRename.SourceFiles(Result);
  end;
  // Ohne Gruppe (oder Projekt außerhalb) zählt das Projekt.
  if (AScope = TAtlasUnitRenameScope.Project) or (Result = nil) then
  begin
    if Supports(mModules.FindModule(AProjectFile), IOTAProject, mProject) then
    begin
      Result := TAtlasUnitRename.SourceFiles(Result + FilesOf(mProject));
    end;
  end;
end;

end.
