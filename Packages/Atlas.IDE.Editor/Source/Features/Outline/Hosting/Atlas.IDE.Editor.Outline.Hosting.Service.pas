/// <summary>Gliederungsfenster in der IDE: folgt der aktiven Quelltextdatei und füllt das Fenster.</summary>
/// <remarks>
/// Gliederungsfenster (#537) in der IDE:
/// - Ein Zeitgeber folgt, solange das Fenster sichtbar ist, der aktiven
///   Quelltextdatei. Den Stand der Gliederung liefert TAtlasIdeOutlineCache
///   (gemeinsam mit der Brotkrumenleiste #590): beim Dateiwechsel sofort, nach
///   Änderungen erst nach einer Tipppause.
/// - Mit outline.followCursor hebt er den Eintrag am Cursor hervor, ohne zu
///   springen (im Rumpf einer Methode deren Deklaration).
/// - Klick springt zur Deklaration, Doppelklick zur Implementierung (Rumpf in
///   derselben Unit; ohne Rumpf zur Deklaration).
/// - Menü „Ordnung“ und „Cursor folgen“ schreiben outline.sort bzw.
///   outline.followCursor; outline.enabled aus schließt das Fenster.
/// - Ordnung „Aufrufe“ (#2580): Nach jedem neuen Stand der Gliederung fragt sie
///   atlas.server.unitCalls im Hintergrund; eine Antwort zu einem älteren Stand
///   oder einer anderen Datei verfällt.
/// - Geerbte Mitglieder (#2581): Mit outline.inherited fragt sie je Klasse und
///   Interface atlas.server.inheritedMembers, wenn sich Datei oder Typen
///   ändern (nicht bei jeder Tipppause). Klick auf ein geerbtes Mitglied öffnet
///   seine Deklaration im Vorfahr; „Überschreiben“ setzt Sichtbarkeit und
///   Deklaration mit override vor das end des Typs und legt danach den Rumpf
///   wie „Rumpf anlegen“ an.
/// - Mehrfachauswahl (#2578): Beim Öffnen des Kontextmenüs fragt sie die
///   Code-Aktionen am Namen des ersten gewählten Mitglieds und bietet die
///   Umbauten darunter an (abgeschaltete fehlen, weil der Server sie nicht
///   anbietet). Die Shell startet sie mit den Namen als Vorauswahl; „Sicher
///   löschen“ bekommt alle gewählten Mitglieder als Positionen.
/// - Fehlende Rümpfe anlegen (#2577): Die Code-Aktion „Methodenrümpfe
///   erzeugen“ des Servers (Tag class.bodies) für den Bereich aus
///   IAtlasOutlineBodyPlan mit dem aktuellen Puffer, ein Rückgängig-Schritt über
///   IAtlasCodeEdits; danach steht der Cursor im ersten neuen Rumpf. Ohne
///   Sitzung oder Änderungsdienst bietet das Fenster es nicht an.
/// - Geänderte Mitglieder (#2576): Mit outline.changeMarks bekommt das Fenster in
///   jedem Takt die Quelle der Änderungsmarken; ohne Modul Versionsverwaltung,
///   ohne Repository oder mit ausgeschalteten Marken bleiben die Punkte aus.
/// Abgrenzung zur Strukturansicht der IDE: docs/architektur/Plugin-Editor.md.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Outline.Contract,
  Atlas.IDE.Editor.Outline.Contract.Plans;

type
  TAtlasIdeOutline = class
  private class var
    FState: TObject;
  public
    /// <summary>Den Server fragt TAtlasIdeOutlineCache (vorher installieren). AServices und ASessionOf (darf nil
    /// sein) für die Aktionen, die den Code ändern (#2577); APlans rechnet für Dienst und Fenster.</summary>
    class procedure Install(const AServices: TAtlasOutlineServices; const ASessionOf: TFunc<TLspSession>;
      const APlans: IAtlasOutlinePlans); static;
    /// <summary>Meldet das Feature ab und gibt Zustand und Fenster frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Fenster zeigen und füllen; nichts, solange outline.enabled aus ist.</summary>
    class procedure ShowWindow; static;
    /// <summary>Einstellungen übernehmen; aus geschaltet blendet das Fenster aus.</summary>
    class procedure ApplySettings; static;
    /// <summary>Thema der IDE geändert: Fenster neu einfärben.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Zustand des Fensters (intern); nil, solange nicht installiert.</summary>
    class property State: TObject read FState;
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
  Atlas.IDE.Editor.Outline.Hosting.Settings,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.IDE.Editor.Outline.Hosting.Frame,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.IDE.Editor.Outline.Contract.Bodies,
  Atlas.IDE.Editor.Outline.Contract.Ancestors,
  Atlas.IDE.Editor.Outline.Contract.Members,
  Atlas.IDE.Editor.Outline.Hosting.ExtraRows,
  Atlas.IDE.Editor.Outline.Hosting.ReorderPlan,
  Atlas.IDE.Editor.Outline.Hosting.Window,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  System.JSON,
  Atlas.Plugin.Outline.Model;

const
  cTickMs = 200;
  /// <summary>Kennung der Code-Aktion „Methodenrümpfe erzeugen“ (cClassBodiesTag des Servers).</summary>
  cClassBodiesTag = 'class.bodies';
  /// <summary>Aufrufe je Methode für die Ordnung „Aufrufe“ (#2580).</summary>
  cUnitCallsCommand = 'atlas.server.unitCalls';
  cUnitCallsTimeoutMs = 5000;
  /// <summary>Geerbte Mitglieder je Typ (#2581).</summary>
  cInheritedCommand = 'atlas.server.inheritedMembers';
  cInheritedTimeoutMs = 10000;
  /// <summary>Code-Aktionen für das Kontextmenü (#2578): Es wartet darauf.</summary>
  cMemberActionsTimeoutMs = 3000;
  /// <summary>Werte von outline.sort in der Reihenfolge von TAtlasOutlineSort.</summary>
  cSortNames: array[TAtlasOutlineSort] of string = ('source', 'alphabetical', 'calls');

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
    FPlans: IAtlasOutlinePlans;
    /// <summary>Geerbte Mitglieder der Datei und Schlüssel (Datei und Typen) der letzten Anfrage.</summary>
    FInherited: TAtlasOutlineInheritedSet;
    FInheritedKey: string;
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
    /// <summary>Schalter, Sprung und „Überschreiben“ der geerbten Mitglieder (#2581).</summary>
    procedure WireInherited(AFrame: TAtlasOutlineFrame);
    procedure Open(ANode: Integer; AImplementation: Boolean);
    /// <summary>Aufrufe der Datei im Hintergrund holen, wenn die Ordnung „Aufrufe“ gilt.</summary>
    procedure FetchCalls;
    /// <summary>Geerbte Mitglieder der Typen holen, wenn „Geerbte zeigen“ gilt und sich Datei oder Typen
    /// geändert haben; AForce: auch ohne Änderung.</summary>
    procedure FetchInherited(AForce: Boolean);
    /// <summary>„Überschreiben“ an einem abstrakten geerbten Mitglied (#2581).</summary>
    procedure OverrideMember(const AExtra: TAtlasOutlineExtraRow);
    /// <summary>Umbauten der Mehrfachauswahl (#2578); ohne Dienst bleiben sie aus.</summary>
    procedure WireMembers(AFrame: TAtlasOutlineFrame);
    function MemberActions(const AMembers: TAtlasOutlineMembers): TAtlasOutlineRefactorActions;
    procedure Refactor(const AAction: TAtlasOutlineRefactorAction; const AMembers: TAtlasOutlineMembers);
    /// <summary>Mitglied umordnen (#2373): über den Umbau atlas.server.reorderMember der Shell.</summary>
    procedure Reorder(const AReorder: TAtlasOutlineReorder);
  public
    /// <summary>Antwort von atlas.server.unitCalls für AFileName im Stand AStamp übernehmen.</summary>
    procedure TakeCalls(const AFileName: string; AStamp: Cardinal; const AText: string);
    /// <summary>Antwort von atlas.server.inheritedMembers zum Typ ATypeName in AFileName übernehmen.</summary>
    procedure TakeInherited(const AFileName, ATypeName, AText: string);
    /// <summary>Meldet das Fenster bei der IDE an und startet den Takt.</summary>
    constructor Create(const AServices: TAtlasOutlineServices; const ASessionOf: TFunc<TLspSession>;
      const APlans: IAtlasOutlinePlans);
    destructor Destroy; override;
    procedure Reset;
    procedure Update;
  end;

/// <summary>outline.sort als Ordnung; Unbekanntes als Quelltext.</summary>
function SortOf(const AName: string): TAtlasOutlineSort;
var
  mSort: TAtlasOutlineSort;
begin
  for mSort := Low(TAtlasOutlineSort) to High(TAtlasOutlineSort) do
  begin
    if SameText(cSortNames[mSort], AName) then
    begin
      Exit(mSort);
    end;
  end;
  Result := TAtlasOutlineSort.Source;
end;

function Active: Boolean;
begin
  Result := TAtlasEditorSettings.Current.Outline and not TAtlasGuard.Disabled(TAtlasFeature.Outline);
end;

{ TOutlineState }

constructor TOutlineState.Create(const AServices: TAtlasOutlineServices; const ASessionOf: TFunc<TLspSession>;
  const APlans: IAtlasOutlinePlans);
begin
  inherited Create;
  FServices := AServices;
  FSessionOf := ASessionOf;
  FPlans := APlans;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
  // Beim Desktop anmelden, bevor die IDE ihn lädt: Sonst kennt sie das angedockte Fenster nicht und lässt es samt
  // seinem Platz in der Andockgruppe fallen.
  TAtlasIdeOutlineWindow.Prepare(
    procedure(AFrame: TAtlasOutlineFrame)
    begin
      Wire(AFrame);
    end);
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
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.OnOpen := nil;
    mFrame.OnCreateBodies := nil;
    mFrame.OnSortChanged := nil;
    mFrame.OnFollowChanged := nil;
    mFrame.OnInheritedChanged := nil;
    mFrame.OnOpenLocation := nil;
    mFrame.OnOverride := nil;
    mFrame.OnMemberActions := nil;
    mFrame.OnRefactor := nil;
    mFrame.OnReorder := nil;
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
    if TPathKeys.Same(mFile.FileName, AFileName) and (mFile.Edits <> nil) then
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
  mLines := TTextLines.SplitAtLineFeed(FServices.CodeEdits.CurrentText(FFileName));
  mFound := FirstEdit(AAction, FFileName, mEdit) and FPlans.Bodies.BodyCursor(mEdit.StartPos.Line,
    mEdit.NewText, mLine, mCharacter) and (mLine > 0) and (mLine <= High(mLines)) and
    SameText(Trim(mLines[mLine - 1]), 'begin');
  // Hat das Einsortieren nach editor.methodPlacement die Rümpfe verschoben: Kopf des ersten suchen.
  if not mFound and (ARequest.TypeNode >= 0) then
  begin
    mQualified := ANodes[ARequest.TypeNode].Name + '.' + ANodes[ARequest.Nodes[0]].Name;
    mFound := FPlans.Bodies.FindBody(mLines, mQualified, 0, mLine, mCharacter);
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
  AFrame.Plans := FPlans;
  AFrame.Sort := SortOf(TAtlasEditorSettings.Current.OutlineSort);
  AFrame.FollowCursor := TAtlasOutlineSettings.Current.OutlineFollowCursor;
  AFrame.ShowConditions := TAtlasOutlineSettings.Current.OutlineConditions;
  AFrame.ShowChanges := TAtlasOutlineSettings.Current.OutlineChangeMarks;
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
    procedure(AValue: TAtlasOutlineSort)
    begin
      TAtlasOutlineSettings.StoreSort(cSortNames[AValue]);
      FetchCalls;
    end;
  AFrame.OnFollowChanged :=
    procedure(AValue: Boolean)
    var
      mNext: TAtlasOutlineValues;
    begin
      mNext := TAtlasOutlineSettings.Stored;
      mNext.OutlineFollowCursor := AValue;
      TAtlasOutlineSettings.Update(mNext);
    end;
  WireInherited(AFrame);
  WireMembers(AFrame);
  Reset;
end;

procedure TOutlineState.WireMembers(AFrame: TAtlasOutlineFrame);
begin
  AFrame.OnMemberActions := nil;
  AFrame.OnRefactor := nil;
  AFrame.OnReorder := nil;
  AFrame.CanDragMembers := TAtlasOutlineSettings.Current.OutlineDragMembers;
  if Assigned(FServices.RunRefactoring) and Assigned(FSessionOf) then
  begin
    AFrame.OnMemberActions :=
      function(const AMembers: TAtlasOutlineMembers): TAtlasOutlineRefactorActions
      begin
        Result := MemberActions(AMembers);
      end;
    AFrame.OnRefactor :=
      procedure(const AAction: TAtlasOutlineRefactorAction; const AMembers: TAtlasOutlineMembers)
      begin
        Refactor(AAction, AMembers);
      end;
    AFrame.OnReorder :=
      procedure(const AReorder: TAtlasOutlineReorder)
      begin
        Reorder(AReorder);
      end;
  end;
end;

function TOutlineState.MemberActions(const AMembers: TAtlasOutlineMembers): TAtlasOutlineRefactorActions;
var
  mSession: TLspSession;
  mAction: TLspCodeAction;
  mFound: TAtlasOutlineRefactorAction;
begin
  Result := nil;
  mSession := FSessionOf();
  if (mSession = nil) or (AMembers = nil) or (FFileName = '') then
  begin
    Exit;
  end;
  try
    for mAction in mSession.CodeActions(FFileName, TLspRange.Create(AMembers[0].Line, AMembers[0].Character,
      AMembers[0].Line, AMembers[0].Character), cMemberActionsTimeoutMs) do
    begin
      if (mAction.Disabled = '') and FPlans.Members.ActionOf(mAction.Command, mAction.ArgumentsJson,
        mFound) then
      begin
        Result := Result + [mFound];
      end;
    end;
  except
    on E: ELspClientError do
      Say(TAtlasOutlineWindowTextId.OutlineRefactorFailed, [E.Message]);
  end;
  Result := FPlans.Members.Ordered(Result);
end;

procedure TOutlineState.Refactor(const AAction: TAtlasOutlineRefactorAction; const AMembers: TAtlasOutlineMembers);
var
  mCommand, mArguments: string;
  mNames: TArray<string>;
begin
  mCommand := AAction.Command;
  mArguments := AAction.ArgumentsJson;
  if AAction.Refactoring = TAtlasOutlineRefactoring.SafeDelete then
  begin
    mArguments := FPlans.Members.SafeDeleteArguments(mArguments, AMembers);
  end;
  mNames := FPlans.Members.Names(AMembers);
  TAtlasGuard.Run(TAtlasFeature.Outline,
    procedure
    begin
      FServices.RunRefactoring(mCommand, mArguments, mNames);
    end);
end;

procedure TOutlineState.Reorder(const AReorder: TAtlasOutlineReorder);
var
  mFrame: TAtlasOutlineFrame;
  mNodes: TAtlasOutlineNodes;
  mArguments: string;
  mNames: TArray<string>;
begin
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  if (mFrame = nil) or (FFileName = '') or (AReorder.Source > High(mFrame.Nodes)) or
    (AReorder.Target > High(mFrame.Nodes)) then
  begin
    Exit;
  end;
  mNodes := mFrame.Nodes;
  mArguments := TAtlasOutlineReorderPlan.Arguments(TLspSession.PathToUri(FFileName), mNodes, AReorder);
  mNames := TArray<string>.Create(mNodes[AReorder.Source].Name);
  TAtlasGuard.Run(TAtlasFeature.Outline,
    procedure
    begin
      FServices.RunRefactoring(TAtlasOutlineReorderPlan.cCommand, mArguments, mNames);
    end);
end;

procedure TOutlineState.WireInherited(AFrame: TAtlasOutlineFrame);
begin
  AFrame.ShowInherited := TAtlasOutlineSettings.Current.OutlineInherited;
  AFrame.OnInheritedChanged :=
    procedure(AValue: Boolean)
    var
      Next: TAtlasOutlineValues;
    begin
      Next := TAtlasOutlineSettings.Stored;
      Next.OutlineInherited := AValue;
      TAtlasOutlineSettings.Update(Next);
      FetchInherited(True);
    end;
  AFrame.OnOpenLocation :=
    procedure(AUri: string; ALine, ACharacter: Integer)
    begin
      TAtlasGuard.Run(TAtlasFeature.Outline,
        procedure
        begin
          TAtlasIdeNavigation.GoToLocation(TLspSession.UriToPath(AUri), ALine, ACharacter);
        end);
    end;
  if CanEdit then
  begin
    AFrame.OnOverride :=
      procedure(AExtra: TAtlasOutlineExtraRow)
      begin
        TAtlasGuard.Run(TAtlasFeature.Outline,
          procedure
          begin
            OverrideMember(AExtra);
          end);
      end;
  end;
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

type
  /// <summary>Übernimmt die Antwort eines Serverbefehls in den Zustand, der dann gilt.</summary>
  TOutlineAnswerTake = reference to procedure(AState: TOutlineState; const AText: string);

/// <summary>Antwort im Hauptthread an den Zustand, der dann gilt; nach Uninstall verfällt sie.</summary>
procedure DeliverAnswer(const AText: string; const ATake: TOutlineAnswerTake);
begin
  if TAtlasIdeOutline.State <> nil then
  begin
    ATake(TOutlineState(TAtlasIdeOutline.State), AText);
  end;
end;

/// <summary>Rückruf für eine Antwort (eigene Routine: fängt nur ATake ein, nicht den Zustand).</summary>
function Answer(const ATake: TOutlineAnswerTake): TProc<string>;
begin
  Result :=
    procedure(AText: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.Outline,
        procedure
        begin
          DeliverAnswer(AText, ATake);
        end);
    end;
end;

/// <summary>Übernahme der Aufrufe zu AFileName im Stand AStamp.</summary>
function CallsTake(const AFileName: string; AStamp: Cardinal): TOutlineAnswerTake;
begin
  Result :=
    procedure(AState: TOutlineState; const AText: string)
    begin
      AState.TakeCalls(AFileName, AStamp, AText);
    end;
end;

/// <summary>Übernahme der geerbten Mitglieder des Typs ATypeName in AFileName.</summary>
function InheritedTake(const AFileName, ATypeName: string): TOutlineAnswerTake;
begin
  Result :=
    procedure(AState: TOutlineState; const AText: string)
    begin
      AState.TakeInherited(AFileName, ATypeName, AText);
    end;
end;

/// <summary>Argumente [uri] bzw. [uri, AExtra] als JSON-Text.</summary>
function CommandArguments(const AFileName, AExtra: string): string;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(TLspSession.PathToUri(AFileName));
    if AExtra <> '' then
    begin
      mArguments.Add(AExtra);
    end;
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

procedure TOutlineState.FetchCalls;
var
  mFrame: TAtlasOutlineFrame;
begin
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  if (mFrame = nil) or (mFrame.Sort <> TAtlasOutlineSort.Calls) or (FFileName = '') or
    not Assigned(FServices.RunCommand) then
  begin
    Exit;
  end;
  FServices.RunCommand(cUnitCallsCommand, CommandArguments(FFileName, ''), cUnitCallsTimeoutMs,
    Answer(CallsTake(FFileName, FStamp)));
end;

procedure TOutlineState.FetchInherited(AForce: Boolean);
var
  mFrame: TAtlasOutlineFrame;
  mNames: TArray<string>;
  mKey, mName: string;
begin
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  if (mFrame = nil) or not mFrame.ShowInherited or (FFileName = '') or not Assigned(FServices.RunCommand) then
  begin
    Exit;
  end;
  mNames := FPlans.Inheritance.TypeNames(mFrame.Nodes);
  mKey := FFileName + '|' + string.Join(',', mNames);
  if not AForce and SameText(mKey, FInheritedKey) then
  begin
    Exit;
  end;
  if not SameText(Copy(FInheritedKey, 1, Length(FFileName) + 1), FFileName + '|') then
  begin
    FInherited := nil;
  end;
  FInheritedKey := mKey;
  for mName in mNames do
  begin
    FServices.RunCommand(cInheritedCommand, CommandArguments(FFileName, mName), cInheritedTimeoutMs,
      Answer(InheritedTake(FFileName, mName)));
  end;
end;

procedure TOutlineState.TakeInherited(const AFileName, ATypeName, AText: string);
var
  mFrame: TAtlasOutlineFrame;
  mItem: TAtlasOutlineInherited;
  mIndex: Integer;
begin
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  if (mFrame = nil) or (AText = '') or not TPathKeys.Same(AFileName, FFileName) or
    not FPlans.Inheritance.FromJson(ATypeName, AText, mItem) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FInherited) do
  begin
    if SameText(FInherited[mIndex].TypeName, ATypeName) then
    begin
      FInherited[mIndex] := mItem;
      mFrame.SetInherited(FInherited);
      Exit;
    end;
  end;
  FInherited := FInherited + [mItem];
  mFrame.SetInherited(FInherited);
end;

procedure TOutlineState.OverrideMember(const AExtra: TAtlasOutlineExtraRow);
var
  mFrame: TAtlasOutlineFrame;
  mTarget: TAtlasOutlineOverride;
  mEdit: TLspWorkspaceEdit;
  mLine: Integer;
  mOutcome: TAtlasWorkspaceEditResult;
  mRequest: TAtlasOutlineBodyRequest;
begin
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  mTarget.TypeNode := AExtra.TypeNode;
  mTarget.Signature := AExtra.Signature;
  mTarget.Visibility := AExtra.Visibility;
  if (mFrame = nil) or (FFileName = '') or not CanEdit or not FPlans.Inheritance.OverrideEdit(mFrame.Nodes,
    mTarget, FFileName, FServices.CodeEdits.CurrentText(FFileName), mEdit, mLine) then
  begin
    Exit;
  end;
  mOutcome := FServices.CodeEdits.Apply(mEdit,
    TAtlasUnopenedPolicies.FromSetting(TAtlasEditorSettings.Current.OpenForEdits),
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineOverride));
  if mOutcome.Error <> '' then
  begin
    Say(TAtlasOutlineWindowTextId.OutlineOverrideFailed, [mOutcome.Error]);
    Exit;
  end;
  // Den Rumpf legt die Code-Aktion „Methodenrümpfe erzeugen“ für die Zeile der neuen Deklaration an.
  mRequest := Default(TAtlasOutlineBodyRequest);
  mRequest.Nodes := [AExtra.TypeNode];
  mRequest.TypeNode := -1;
  mRequest.StartLine := mLine;
  mRequest.EndLine := mLine + 1;
  CreateBodies(mRequest);
  FetchInherited(True);
end;

procedure TOutlineState.TakeCalls(const AFileName: string; AStamp: Cardinal; const AText: string);
var
  mFrame: TAtlasOutlineFrame;
begin
  mFrame := TAtlasIdeOutlineWindow.ExistingFrame;
  if (mFrame = nil) or (AText = '') or not TPathKeys.Same(AFileName, FFileName) or (AStamp <> FStamp) then
  begin
    Exit;
  end;
  mFrame.SetCalls(FPlans.Calls.FromJson(AText));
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
  mChanged := not FShown or (mSnapshot.Status <> FStatus) or not TPathKeys.Same(mSnapshot.FileName, FFileName) or
    (mSnapshot.Stamp <> FStamp);
  if mChanged then
  begin
    FShown := True;
    FStatus := mSnapshot.Status;
    FFileName := mSnapshot.FileName;
    FStamp := mSnapshot.Stamp;
    FCursorLine := -1;
    // Vor den Knoten: Punkte und Einträge kommen in einem Zug.
    mFrame.TakeChanges(FServices.LineChanges, mSnapshot.FileName, mSnapshot.Text);
    case mSnapshot.Status of
      TAtlasOutlineStatus.NoFile:
        mFrame.SetMessage(TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineEmpty));
      TAtlasOutlineStatus.NoServer:
        mFrame.SetMessage(TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineNoServer));
      TAtlasOutlineStatus.Ready:
        begin
          mFrame.SetNodes(mSnapshot.Nodes);
          FetchCalls;
          FetchInherited(False);
        end;
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
  end;
  if mSnapshot.Status = TAtlasOutlineStatus.Ready then
  begin
    if not mChanged and mFrame.FollowChanges(FServices.LineChanges, mSnapshot.FileName, mSnapshot.Text) then
    begin
      // Andere Zeilen: den Eintrag am Cursor neu wählen, auch wenn der Cursor steht.
      FCursorLine := -1;
    end;
    Follow(mView);
  end;
end;

{ TAtlasIdeOutline }

class procedure TAtlasIdeOutline.Install(const AServices: TAtlasOutlineServices;
  const ASessionOf: TFunc<TLspSession>; const APlans: IAtlasOutlinePlans);
begin
  FreeAndNil(FState);
  FState := TOutlineState.Create(AServices, ASessionOf, APlans);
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
  mFrame.Sort := SortOf(TAtlasEditorSettings.Current.OutlineSort);
  TOutlineState(FState).FetchCalls;
  mFrame.FollowCursor := TAtlasOutlineSettings.Current.OutlineFollowCursor;
  mFrame.ShowConditions := TAtlasOutlineSettings.Current.OutlineConditions;
  mFrame.ShowChanges := TAtlasOutlineSettings.Current.OutlineChangeMarks;
  mFrame.ShowInherited := TAtlasOutlineSettings.Current.OutlineInherited;
  TOutlineState(FState).FetchInherited(False);
end;

class procedure TAtlasIdeOutline.ThemeChanged;
begin
  TAtlasIdeOutlineWindow.ApplyTheme;
end;

end.
