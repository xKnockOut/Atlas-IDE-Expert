unit Atlas.IDE.Editor.Outline.Hosting.Service;

// Gliederungsfenster (#537) in der IDE:
// - Ein Zeitgeber folgt, solange das Fenster sichtbar ist, der aktiven
//   Quelltextdatei. Den Stand der Gliederung liefert TAtlasIdeOutlineCache
//   (gemeinsam mit der Brotkrumenleiste #590): beim Dateiwechsel sofort, nach
//   Änderungen erst nach einer Tipppause.
// - Mit outline.followCursor hebt er den Eintrag am Cursor hervor, ohne zu
//   springen (im Rumpf einer Methode deren Deklaration).
// - Klick springt zur Deklaration, Doppelklick zur Implementierung (Rumpf in
//   derselben Unit; ohne Rumpf zur Deklaration).
// - Sortierknopf und „Cursor folgen“ schreiben outline.alphabetical bzw.
//   outline.followCursor; outline.enabled aus schließt das Fenster.
// - Fehlende Rümpfe anlegen (#2577): Die Code-Aktion „Methodenrümpfe
//   erzeugen“ des Servers (Tag class.bodies) für den Bereich aus
//   TAtlasOutlineBodyPlan mit dem aktuellen Puffer, ein Rückgängig-Schritt über
//   IAtlasCodeEdits; danach steht der Cursor im ersten neuen Rumpf. Ohne
//   Sitzung oder Änderungsdienst bietet das Fenster es nicht an.
// Abgrenzung zur Strukturansicht der IDE: docs/architektur/Plugin-Editor.md.
// Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Outline.Contract;

type
  TAtlasIdeOutline = class
  private class var
    FState: TObject;
  public
    /// <summary>Den Server fragt TAtlasIdeOutlineCache (vorher installieren). AServices und ASessionOf (darf nil
    /// sein) für die Aktionen, die den Code ändern (#2577).</summary>
    class procedure Install(const AServices: TAtlasOutlineServices; const ASessionOf: TFunc<TLspSession>); static;
    class procedure Uninstall; static;
    /// <summary>Fenster zeigen und füllen; nichts, solange outline.enabled aus ist.</summary>
    class procedure ShowWindow; static;
    class procedure ApplySettings; static;
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.Classes,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.Plugin.Outline.Contract,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.IDE.Editor.Outline.Hosting.Frame,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.IDE.Editor.Outline.Hosting.BodyPlan,
  Atlas.IDE.Editor.Outline.Hosting.Window;

const
  cTickMs = 200;
  /// <summary>Kennung der Code-Aktion „Methodenrümpfe erzeugen“ (cClassBodiesTag des Servers).</summary>
  cClassBodiesTag = 'class.bodies';

type
  TOutlineState = class
  private
    FTimer: TTimer;
    FFileName: string;
    FStamp: Cardinal;
    FStatus: TAtlasOutlineStatus;
    FShown: Boolean;
    FCursorLine: Integer;
    FCursorCharacter: Integer;
    FServices: TAtlasOutlineServices;
    FSessionOf: TFunc<TLspSession>;
    procedure Tick(Sender: TObject);
    procedure Say(AId: TAtlasOutlineWindowTextId; const AArgs: array of const);
    function CanEdit: Boolean;
    procedure CreateBodies(const ARequest: TAtlasOutlineBodyRequest);
    function FetchBodies(ASession: TLspSession; const ARequest: TAtlasOutlineBodyRequest;
      out AAction: TLspCodeAction): Boolean;
    procedure JumpIntoBody(const AAction: TLspCodeAction; const ARequest: TAtlasOutlineBodyRequest;
      const ANodes: TAtlasOutlineNodes);
    procedure Follow(const AView: IOTAEditView);
    procedure Wire(AFrame: TAtlasOutlineFrame);
    procedure Open(ANode: Integer; AImplementation: Boolean);
  public
    constructor Create(const AServices: TAtlasOutlineServices; const ASessionOf: TFunc<TLspSession>);
    destructor Destroy; override;
    procedure Reset;
    procedure Update;
  end;

function Active: Boolean;
begin
  Result := TAtlasEditorSettings.Current.Outline and not TAtlasGuard.Disabled(TAtlasFeature.Outline);
end;

{ TOutlineState }

constructor TOutlineState.Create(const AServices: TAtlasOutlineServices; const ASessionOf: TFunc<TLspSession>);
begin
  inherited Create;
  FServices := AServices;
  FSessionOf := ASessionOf;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
  TAtlasIdeOutlineWindow.OnFrame :=
    procedure(AFrame: TAtlasOutlineFrame)
    begin
      Wire(AFrame);
    end;
  // Beim Desktop anmelden, bevor die IDE ihn lädt: Sonst kennt sie das angedockte Fenster nicht und lässt es samt
  // seinem Platz in der Andockgruppe fallen.
  TAtlasIdeOutlineWindow.Prepare;
  // Das Fenster gab es schon (Paket neu geladen): neu verdrahten.
  if TAtlasIdeOutlineWindow.ExistingFrame <> nil then
  begin
    Wire(TAtlasIdeOutlineWindow.ExistingFrame);
  end;
end;

destructor TOutlineState.Destroy;
var
  mFrame: TAtlasOutlineFrame;
begin
  FTimer.Free;
  FServices := Default(TAtlasOutlineServices);
  FSessionOf := nil;
  TAtlasIdeOutlineWindow.OnFrame := nil;
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.OnOpen := nil;
    mFrame.OnCreateBodies := nil;
    mFrame.OnSortChanged := nil;
    mFrame.OnFollowChanged := nil;
  end;
  inherited Destroy;
end;

procedure TOutlineState.Tick(Sender: TObject);
begin
  if not Active or not TAtlasIdeOutlineWindow.Visible then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Outline,
    procedure
    begin
      Update;
    end);
end;

procedure TOutlineState.Say(AId: TAtlasOutlineWindowTextId; const AArgs: array of const);
begin
  // Meldungen der Gliederung über die Statuszeile der Shell; ohne Dienst bleibt es still.
  if Assigned(FServices.Message) then
  begin
    FServices.Message(TAtlasOutlineWindowStrings.Fmt(AId, AArgs));
  end;
end;

function TOutlineState.CanEdit: Boolean;
begin
  Result := (FServices.CodeEdits <> nil) and Assigned(FSessionOf);
end;

function TOutlineState.FetchBodies(ASession: TLspSession; const ARequest: TAtlasOutlineBodyRequest;
  out AAction: TLspCodeAction): Boolean;
var
  mAction: TLspCodeAction;
begin
  Result := False;
  AAction := Default(TLspCodeAction);
  try
    for mAction in ASession.CodeActions(FFileName, TLspRange.Create(ARequest.StartLine, ARequest.StartCharacter,
      ARequest.EndLine, ARequest.EndCharacter)) do
    begin
      if SameText(mAction.Tag, cClassBodiesTag) and (mAction.Disabled = '') and not mAction.Edit.IsEmpty then
      begin
        AAction := mAction;
        Exit(True);
      end;
    end;
  except
    on E: ELspClientError do
      Say(TAtlasOutlineWindowTextId.OutlineBodiesFailed, [E.Message]);
  end;
end;

/// <summary>Erste Änderung von AEdit in AFileName; False ohne.</summary>
function FirstEdit(const AAction: TLspCodeAction; const AFileName: string; out AEdit: TLspTextEdit): Boolean;
var
  mFile: TLspFileEdits;
begin
  for mFile in AAction.Edit.Files do
  begin
    if SameText(mFile.FileName, AFileName) and (mFile.Edits <> nil) then
    begin
      AEdit := mFile.Edits[0];
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TOutlineState.JumpIntoBody(const AAction: TLspCodeAction; const ARequest: TAtlasOutlineBodyRequest;
  const ANodes: TAtlasOutlineNodes);
var
  mEdit: TLspTextEdit;
  mLines: TArray<string>;
  mLine, mCharacter: Integer;
  mFound: Boolean;
  mQualified: string;
begin
  mLines := FServices.CodeEdits.CurrentText(FFileName).Replace(#13#10, #10).Split([#10]);
  mFound := FirstEdit(AAction, FFileName, mEdit) and TAtlasOutlineBodyPlan.BodyCursor(mEdit.StartPos.Line,
    mEdit.NewText, mLine, mCharacter) and (mLine > 0) and (mLine <= High(mLines)) and
    SameText(Trim(mLines[mLine - 1]), 'begin');
  // Hat das Einsortieren nach editor.methodPlacement die Rümpfe verschoben: Kopf des ersten suchen.
  if not mFound and (ARequest.TypeNode >= 0) then
  begin
    mQualified := ANodes[ARequest.TypeNode].Name + '.' + ANodes[ARequest.Nodes[0]].Name;
    mFound := TAtlasOutlineBodyPlan.FindBody(mLines, mQualified, 0, mLine, mCharacter);
  end;
  if mFound then
  begin
    TAtlasIdeNavigation.GoToLocation(FFileName, mLine, mCharacter);
  end;
end;

procedure TOutlineState.CreateBodies(const ARequest: TAtlasOutlineBodyRequest);
var
  mFrame: TAtlasOutlineFrame;
  mSession: TLspSession;
  mAction: TLspCodeAction;
  mOutcome: TAtlasWorkspaceEditResult;
  mNodes: TAtlasOutlineNodes;
begin
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  if (mFrame = nil) or ARequest.IsEmpty or (FFileName = '') or not CanEdit then
  begin
    Exit;
  end;
  mNodes := mFrame.Nodes;
  mSession := FSessionOf();
  if mSession = nil then
  begin
    Say(TAtlasOutlineWindowTextId.OutlineNoServer, []);
    Exit;
  end;
  // Den Server mit dem aktuellen Puffer fragen, nicht mit dem Stand der Gliederung.
  FServices.CodeEdits.SyncOpenBuffers;
  if not FetchBodies(mSession, ARequest, mAction) then
  begin
    Say(TAtlasOutlineWindowTextId.OutlineBodiesNone, []);
    Exit;
  end;
  mOutcome := FServices.CodeEdits.Apply(mAction.Edit,
    TAtlasUnopenedPolicies.FromSetting(TAtlasEditorSettings.Current.OpenForEdits), mAction.Title);
  if mOutcome.Error <> '' then
  begin
    Say(TAtlasOutlineWindowTextId.OutlineBodiesFailed, [mOutcome.Error]);
    Exit;
  end;
  JumpIntoBody(mAction, ARequest, mNodes);
end;

procedure TOutlineState.Follow(const AView: IOTAEditView);
var
  mFrame: TAtlasOutlineFrame;
  mCursor: TOTAEditPos;
  mCharacter: Integer;
begin
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  if (mFrame = nil) or (AView = nil) or (AView.Buffer = nil) then
  begin
    Exit;
  end;
  mCursor := AView.CursorPos;
  if mCursor.Line < 1 then
  begin
    Exit;
  end;
  mCharacter := TLspSession.ColumnToIndex(TAtlasEditorBuffer.LineText(AView, mCursor.Line), mCursor.Col,
    TAtlasEditorBuffer.TabWidth(AView.Buffer));
  if (mCursor.Line - 1 = FCursorLine) and (mCharacter = FCursorCharacter) then
  begin
    Exit;
  end;
  FCursorLine := mCursor.Line - 1;
  FCursorCharacter := mCharacter;
  // Knopf „Alle fehlenden anlegen“ für den Typ am Cursor, auch ohne „Cursor folgen“.
  mFrame.CursorAt(FCursorLine, FCursorCharacter);
  if mFrame.FollowCursor then
  begin
    mFrame.HighlightAt(FCursorLine, FCursorCharacter);
  end;
end;

procedure TOutlineState.Wire(AFrame: TAtlasOutlineFrame);
begin
  AFrame.Alphabetical := TAtlasEditorSettings.Current.OutlineAlphabetical;
  AFrame.FollowCursor := TAtlasEditorSettings.Current.OutlineFollowCursor;
  AFrame.ShowConditions := TAtlasEditorSettings.Current.OutlineConditions;
  AFrame.CanCreateBodies := CanEdit;
  AFrame.OnCreateBodies :=
    procedure(ARequest: TAtlasOutlineBodyRequest)
    begin
      TAtlasGuard.Run(TAtlasFeature.Outline,
        procedure
        begin
          CreateBodies(ARequest);
        end);
    end;
  AFrame.OnOpen :=
    procedure(ANode: Integer; AImplementation: Boolean)
    begin
      TAtlasGuard.Run(TAtlasFeature.Outline,
        procedure
        begin
          Open(ANode, AImplementation);
        end);
    end;
  AFrame.OnSortChanged :=
    procedure(AValue: Boolean)
    var
      Next: TAtlasPluginSettings;
    begin
      Next := TAtlasEditorSettings.Stored;
      Next.OutlineAlphabetical := AValue;
      TAtlasEditorSettings.Update(Next);
    end;
  AFrame.OnFollowChanged :=
    procedure(AValue: Boolean)
    var
      Next: TAtlasPluginSettings;
    begin
      Next := TAtlasEditorSettings.Stored;
      Next.OutlineFollowCursor := AValue;
      TAtlasEditorSettings.Update(Next);
    end;
  Reset;
end;

procedure TOutlineState.Open(ANode: Integer; AImplementation: Boolean);
var
  mFrame: TAtlasOutlineFrame;
  mTarget: Integer;
begin
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  if (mFrame = nil) or (ANode < 0) or (ANode > High(mFrame.Nodes)) or (FFileName = '') then
  begin
    Exit;
  end;
  mTarget := ANode;
  if AImplementation and (mFrame.Nodes[ANode].Body >= 0) then
  begin
    mTarget := mFrame.Nodes[ANode].Body;
  end;
  TAtlasIdeNavigation.GoToLocation(FFileName, mFrame.Nodes[mTarget].NameLine, mFrame.Nodes[mTarget].NameCharacter);
end;

procedure TOutlineState.Reset;
begin
  FFileName := '';
  FStamp := 0;
  FShown := False;
  FCursorLine := -1;
  FCursorCharacter := -1;
end;

procedure TOutlineState.Update;
var
  mFrame: TAtlasOutlineFrame;
  mView: IOTAEditView;
  mSnapshot: TAtlasOutlineSnapshot;
  mChanged: Boolean;
begin
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  mSnapshot := TAtlasIdeOutlineCache.Refresh(mView);
  mChanged := not FShown or (mSnapshot.Status <> FStatus) or not SameText(mSnapshot.FileName, FFileName) or
    (mSnapshot.Stamp <> FStamp);
  if mChanged then
  begin
    FShown := True;
    FStatus := mSnapshot.Status;
    FFileName := mSnapshot.FileName;
    FStamp := mSnapshot.Stamp;
    FCursorLine := -1;
    case mSnapshot.Status of
      TAtlasOutlineStatus.NoFile:
        mFrame.SetMessage(TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineEmpty));
      TAtlasOutlineStatus.NoServer:
        mFrame.SetMessage(TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineNoServer));
      TAtlasOutlineStatus.Ready:
        mFrame.SetNodes(mSnapshot.Nodes);
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
  end;
  if mSnapshot.Status = TAtlasOutlineStatus.Ready then
  begin
    Follow(mView);
  end;
end;

{ TAtlasIdeOutline }

class procedure TAtlasIdeOutline.Install(const AServices: TAtlasOutlineServices;
  const ASessionOf: TFunc<TLspSession>);
begin
  FreeAndNil(FState);
  FState := TOutlineState.Create(AServices, ASessionOf);
end;

class procedure TAtlasIdeOutline.Uninstall;
begin
  FreeAndNil(FState);
  TAtlasIdeOutlineWindow.Release;
end;

class procedure TAtlasIdeOutline.ShowWindow;
var
  mFrame: TAtlasOutlineFrame;
begin
  if (FState = nil) or not Active then
  begin
    Exit;
  end;
  mFrame := TAtlasIdeOutlineWindow.Show;
  if mFrame = nil then
  begin
    Exit;
  end;
  TOutlineState(FState).Reset;
  TOutlineState(FState).Update;
  if mFrame.Search.CanFocus then
  begin
    mFrame.Search.SetFocus;
  end;
end;

class procedure TAtlasIdeOutline.ApplySettings;
var
  mFrame: TAtlasOutlineFrame;
begin
  if FState = nil then
  begin
    Exit;
  end;
  if not Active then
  begin
    TAtlasIdeOutlineWindow.Hide;
    Exit;
  end;
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  mFrame.Alphabetical := TAtlasEditorSettings.Current.OutlineAlphabetical;
  mFrame.FollowCursor := TAtlasEditorSettings.Current.OutlineFollowCursor;
  mFrame.ShowConditions := TAtlasEditorSettings.Current.OutlineConditions;
end;

class procedure TAtlasIdeOutline.ThemeChanged;
begin
  TAtlasIdeOutlineWindow.ApplyTheme;
end;

end.
