/// <summary>Stand der Änderungsmarken und der Zeilenhistorie für die Datei im oberen Editor: Repository, Vergleich und
/// blame.</summary>
/// <remarks>
/// Stand der Änderungsmarken und der Zeilenhistorie (#507) für die Datei im
/// oberen Editor: Arbeitskopie (IAtlasVcsService, #571), Stand im Repository
/// (FileAt), Vergleich mit dem Puffer nach einer Tipp-Pause, blame der Datei
/// auf der Platte samt Zuordnung Platte → Puffer und ganzen Nachrichten
/// (#1275, über TAtlasLineChangesHooks). Alles Langsame läuft über
/// IAtlasVcsService.Run im Hintergrund; jede Arbeit merkt sich die Generation,
/// nach Reset oder Freigabe verfällt ihr Ergebnis. Den Commit hinter einem
/// Merge (#2588) fragt erst der Hover (HoverOf). Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Data;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.Text.Diff,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.VersionControl.LineChanges.Contract,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Origins;

type
  /// <summary>Was das Hosting der Änderungsmarken von außen bekommt; leer (Default), solange das Feature nicht
  /// läuft.</summary>
  TAtlasLineChangesServices = record
    Plan: IAtlasLineChangesPlan;
    /// <summary>Arbeitskopie je Ordner und Arbeit im Hintergrund.</summary>
    Vcs: IAtlasVcsService;
    /// <summary>Gezeichnete Elemente und ihr Ausblenden per .atlas (#628).</summary>
    Elements: IAtlasEditorElements;
    /// <summary>„Zurücksetzen“ in den Puffer (#397).</summary>
    CodeEdits: IAtlasCodeEdits;
    /// <summary>Eine Zeile in der Meldungsansicht (etwa, wenn Zurücksetzen scheitert).</summary>
    Message: TProc<string>;
  end;

  /// <summary>Ganze Nachrichten zu den Revisionen aus blame; läuft im Hintergrund.</summary>
  TAtlasLineMessagesFunc = reference to function(const AVcs: IAtlasVersionControl; const AFileName: string;
    const ALines: TArray<TAtlasVcsBlameLine>): TArray<TAtlasVcsRevisionMessage>;

  /// <summary>Ergänzungen der Zeilenhistorie (#1275), von der Komposition über TAtlasIdeLineChanges.</summary>
  TAtlasLineChangesHooks = record
    /// <summary>Entscheidungen (#507).</summary>
    Plan: IAtlasLineChangesPlan;
    /// <summary>Arbeitskopie je Ordner und Arbeit im Hintergrund (#571).</summary>
    Vcs: IAtlasVcsService;
    /// <summary>„Zurücksetzen“ in den Puffer (#397).</summary>
    CodeEdits: IAtlasCodeEdits;
    /// <summary>Ganze Nachrichten laden? (Hauptthread)</summary>
    Wanted: TFunc<Boolean>;
    /// <summary>Lader der Nachrichten; im Hauptthread geholt, läuft im Hintergrund.</summary>
    Loader: TFunc<TAtlasLineMessagesFunc>;
    /// <summary>Anhang hinter der Zeit (" · ATL-97") zur Nachricht; '' ohne.</summary>
    Suffix: TFunc<string, string>;
  end;

  /// <summary>Commit und Text für den Hover der Zeilenhistorie.</summary>
  TAtlasLineHover = record
    /// <summary>Commit, der die Zeile geändert hat, auch hinter einem Merge (#2588).</summary>
    Entry: TAtlasVcsBlameLine;
    /// <summary>Ganze Nachricht dieses Commits, sofern geladen, sonst der Betreff.</summary>
    Message: string;
    /// <summary>Autor, Datum (Ortszeit), Betreff und der übersprungene Merge.</summary>
    Text: string;
  end;

  TAtlasIdeLineChangesData = class
  private type
    /// <summary>Stand im Repository; Ok erst nach erfolgreichem FileAt.</summary>
    THead = record
      Lines: TArray<string>;
      Ok: Boolean;
      Wanted: Boolean;
      Busy: Boolean;
    end;
    /// <summary>Ergebnis des letzten Vergleichs und der Text, zu dem es gehört.</summary>
    TDiff = record
      Text: string;
      Busy: Boolean;
      Lines: TArray<string>;
      LineBreak: string;
      Changes: TAtlasLineChangeList;
      Shown: Boolean;
    end;
    /// <summary>Zeilenhistorie der Datei auf der Platte und ihre Zuordnung zum Puffer.</summary>
    TBlame = record
      Lines: TArray<TAtlasVcsBlameLine>;
      Disk: TArray<string>;
      DiskHunks: TArray<TTextLineHunk>;
      Ok: Boolean;
      Wanted: Boolean;
      Busy: Boolean;
      /// <summary>Waren die ganzen Nachrichten zum letzten blame gewollt?</summary>
      MessagesWanted: Boolean;
    end;
  private
    FHooks: TAtlasLineChangesHooks;
    FFileName: string;
    FVcs: IAtlasVersionControl;
    FText: string;
    FChangedAt: UInt64;
    FPolledAt: UInt64;
    FMarker: string;
    FDiskAge: TDateTime;
    FHead: THead;
    FDiff: TDiff;
    FBlame: TBlame;
    // Ganze Nachrichten je Revision (#1275).
    FMessages: TDictionary<string, string>;
    /// <summary>Commits hinter einem Merge (#2588); gilt für einen Stand im Repository.</summary>
    FOrigins: IAtlasLineOrigins;
    /// <summary>Brauchen die Issues in der Zeilenhistorie die ganzen Nachrichten (Haken Wanted des Trackers)?</summary>
    function MessagesWanted: Boolean;
    /// <summary>Arbeitskopie suchen (einmal je PollMs); True, wenn es eine gibt.</summary>
    function Attach: Boolean;
    /// <summary>Prüft Marke der Arbeitskopie, Alter der Datei und gewünschte Nachrichten und merkt fälliges Laden von
    /// Stand und blame vor.</summary>
    procedure Poll;
    /// <summary>Fällige Arbeit im Hintergrund starten.</summary>
    procedure Load(ABlameOn: Boolean);
    /// <summary>Holt den Stand der Datei im Repository (FileAt) im Hintergrund; ein Ergebnis einer alten Generation
    /// verfällt.</summary>
    procedure LoadHead;
    /// <summary>Holt blame der Datei auf der Platte im Hintergrund, bei Bedarf samt ganzen Nachrichten; übernimmt es
    /// mit StoreBlame.</summary>
    procedure LoadBlame;
    /// <summary>Ergebnis von blame übernehmen (Hauptthread).</summary>
    procedure StoreBlame(AOk: Boolean; const ABlame: TArray<TAtlasVcsBlameLine>; const ADisk: TArray<string>;
      AWanted: Boolean; const AMessages: TArray<TAtlasVcsRevisionMessage>);
    /// <summary>Vergleicht den Puffer im Hintergrund mit dem Stand im Repository und der Platte; ein Ergebnis einer
    /// alten Generation verfällt.</summary>
    procedure Compare;
    /// <summary>Eintrag von blame für Zeile ADiskLine (0-basiert) der Platte; -1 ohne.</summary>
    function EntryOf(ADiskLine: Integer): Integer;
  public
    /// <summary>Leerer Stand mit den Haken AHooks; beginnt eine neue Generation.</summary>
    constructor Create(const AHooks: TAtlasLineChangesHooks);
    destructor Destroy; override;
    /// <summary>Generation der Hintergrundarbeit; ändert sich mit Reset und Freigabe.</summary>
    class function Generation: Integer; static;
    /// <summary>Alles vergessen; laufende Ergebnisse verfallen.</summary>
    procedure Reset;
    /// <summary>Nach Reset: Datei von AView beobachten.</summary>
    procedure Start(const AView: IOTAEditView);
    /// <summary>Nach jedem Takt: Änderungen merken, Fälliges laden; True, wenn sich der Text geändert hat.</summary>
    function Track(const AView: IOTAEditView; AGutterOn, ABlameOn: Boolean): Boolean;
    /// <summary>Gehört der letzte Vergleich zum Text im Puffer?</summary>
    function Fresh: Boolean;
    /// <summary>Text der Randanzeige für Pufferzeile ABufferLine; AEntry: Eintrag von blame (-1 ohne), AUnsaved:
    /// Zeile nicht gespeichert.</summary>
    function BlameCaption(ABufferLine: Integer; out AEntry: Integer; out AUnsaved: Boolean): string;
    /// <summary>Ganze Nachricht, sofern geladen, sonst der Betreff aus blame.</summary>
    function MessageOf(const AEntry: TAtlasVcsBlameLine): string;
    /// <summary>Hover zum Eintrag AEntry von blame (vorher mit HasEntry prüfen) an Pufferzeile ALine. Der Commit
    /// hinter einem Merge kommt beim ersten Mal später: Dann folgt AChanged im Hauptthread.</summary>
    function HoverOf(AEntry, ALine: Integer; const AChanged: TProc): TAtlasLineHover;
    /// <summary>Gibt es den Eintrag AIndex von blame?</summary>
    function HasEntry(AIndex: Integer): Boolean;
    /// <summary>Eintrag AIndex von blame; vorher mit HasEntry prüfen.</summary>
    function Entry(AIndex: Integer): TAtlasVcsBlameLine;
    /// <summary>Art der Arbeitskopie; None ohne.</summary>
    function VcsKind: TAtlasVcsKind;
    /// <summary>Zeilen des Puffers beim letzten Vergleich.</summary>
    function LineCount: Integer;
    /// <summary>Änderung AChange auf den Stand im Repository zurücksetzen (ein Rückgängig-Schritt im Puffer);
    /// AError: fertige Zeile für die Meldungsansicht, wenn das scheitert. False, wenn der Vergleich nicht mehr
    /// gilt.</summary>
    function Revert(AChange: Integer; out AError: string): Boolean;
    /// <summary>Beobachtete Datei; '' vor Start.</summary>
    property FileName: string read FFileName;
    /// <summary>Änderungen des letzten Vergleichs.</summary>
    property Changes: TAtlasLineChangeList read FDiff.Changes;
    /// <summary>Stand im Repository ist geladen.</summary>
    property HeadOk: Boolean read FHead.Ok;
    /// <summary>blame ist geladen.</summary>
    property BlameOk: Boolean read FBlame.Ok;
  end;

implementation

uses
  ToolsAPI.Editor,
  System.Classes,
  System.DateUtils,
  Atlas.Text.Lines,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Captions,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh;

const
  /// <summary>So oft prüft Atlas Commit (ChangeMarker) und Speichern (Zeitstempel der Datei).</summary>
  cPollMs = 1000;

var
  // Jede Hintergrundarbeit merkt sich die Generation; nach Reset oder Freigabe verfällt ihr Ergebnis.
  GGeneration: Integer;

{ TAtlasIdeLineChangesData }

constructor TAtlasIdeLineChangesData.Create(const AHooks: TAtlasLineChangesHooks);
var
  mVcs: IAtlasVcsService;
begin
  inherited Create;
  Inc(GGeneration);
  FHooks := AHooks;
  FMessages := TDictionary<string, string>.Create;
  mVcs := AHooks.Vcs;
  FOrigins := TAtlasLineOrigins.Create(
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mVcs.Run(AWork, ADone);
    end);
end;

destructor TAtlasIdeLineChangesData.Destroy;
begin
  // Ergebnisse, die noch unterwegs sind, verfallen.
  Inc(GGeneration);
  if FOrigins <> nil then
  begin
    FOrigins.Forget;
  end;
  FMessages.Free;
  inherited Destroy;
end;

function TAtlasIdeLineChangesData.MessagesWanted: Boolean;
begin
  Result := Assigned(FHooks.Wanted) and FHooks.Wanted();
end;

function TAtlasIdeLineChangesData.Attach: Boolean;
begin
  // Prüft nur Dateien; einmal je PollMs, damit ein späteres git init oder der Start der Versionsverwaltung greift.
  Result := False;
  if TThread.GetTickCount64 - FPolledAt < cPollMs then
  begin
    Exit;
  end;
  FPolledAt := TThread.GetTickCount64;
  FVcs := FHooks.Vcs.ForFolder(ExtractFileDir(FFileName), 0);
  if (FVcs <> nil) and (FVcs.Kind = TAtlasVcsKind.None) then
  begin
    FVcs := nil;
  end;
  Result := FVcs <> nil;
  if Result then
  begin
    FMarker := FVcs.ChangeMarker;
    if not FileAge(FFileName, FDiskAge) then
    begin
      FDiskAge := 0;
    end;
    FHead.Wanted := True;
    FBlame.Wanted := True;
  end;
end;

procedure TAtlasIdeLineChangesData.Poll;
var
  mMarker: string;
  mAge: TDateTime;
begin
  FPolledAt := TThread.GetTickCount64;
  // Commit, Pull oder Wechsel des Branchs: Stand im Repository und Historie neu.
  mMarker := FVcs.ChangeMarker;
  if mMarker <> FMarker then
  begin
    FMarker := mMarker;
    FHead.Wanted := True;
    FBlame.Wanted := True;
  end;
  // Gespeichert: blame liest die Platte.
  if not FileAge(FFileName, mAge) then
  begin
    mAge := 0;
  end;
  if mAge <> FDiskAge then
  begin
    FDiskAge := mAge;
    FBlame.Wanted := True;
  end;
  // Issues in der Zeilenhistorie eingeschaltet oder Tracker jetzt da (#1275): Nachrichten nachladen.
  if FHooks.Plan.ReloadsForMessages(FBlame.Ok, FBlame.MessagesWanted, MessagesWanted) then
  begin
    FBlame.Wanted := True;
  end;
end;

procedure TAtlasIdeLineChangesData.Load(ABlameOn: Boolean);
begin
  if FHead.Wanted and not FHead.Busy then
  begin
    LoadHead;
  end;
  if ABlameOn and FBlame.Wanted and not FBlame.Busy then
  begin
    LoadBlame;
  end;
  if FHooks.Plan.ComparesNow(FHead.Ok, FDiff.Busy, FText, FDiff.Text, FChangedAt,
    TThread.GetTickCount64) then
  begin
    Compare;
  end;
end;

procedure TAtlasIdeLineChangesData.LoadHead;
var
  mVcs: IAtlasVersionControl;
  mFileName: string;
  mGen: Integer;
  mOutcome: TAtlasVcsOutcome;
  mLines: TArray<string>;
begin
  FHead.Wanted := False;
  FHead.Busy := True;
  mVcs := FVcs;
  mFileName := FFileName;
  mGen := GGeneration;
  mOutcome := TAtlasVcsOutcome.Failed;
  mLines := nil;
  if not FHooks.Vcs.Run(
    procedure
    var
      mBytes: TBytes;
    begin
      mOutcome := mVcs.FileAt(mFileName, '', mBytes);
      if mOutcome = TAtlasVcsOutcome.Ok then
      begin
        mLines := TTextLines.SplitLines(TAtlasTextFile.Decode(mBytes).Text);
      end;
    end,
    procedure
    begin
      // Gleiche Generation: Das Objekt lebt noch und gilt für dieselbe Datei.
      if mGen <> GGeneration then
      begin
        Exit;
      end;
      FHead.Busy := False;
      // Nicht versioniert (oder git meldet einen Fehler): keine Marken.
      FHead.Ok := mOutcome = TAtlasVcsOutcome.Ok;
      FHead.Lines := mLines;
      FOrigins.Forget;
      FDiff.Text := '';
      FDiff.Changes := nil;
      if not FHead.Ok and FDiff.Shown then
      begin
        TAtlasIdeEditorRefresh.RepaintTop;
      end;
    end) then
  begin
    FHead.Busy := False;
  end;
end;

procedure TAtlasIdeLineChangesData.LoadBlame;
var
  mVcs: IAtlasVersionControl;
  mFileName: string;
  mGen: Integer;
  mOutcome: TAtlasVcsOutcome;
  mBlame: TArray<TAtlasVcsBlameLine>;
  mDisk: TArray<string>;
  mWanted: Boolean;
  mLoader: TAtlasLineMessagesFunc;
  mMessages: TArray<TAtlasVcsRevisionMessage>;
begin
  FBlame.Wanted := False;
  FBlame.Busy := True;
  mVcs := FVcs;
  mFileName := FFileName;
  mGen := GGeneration;
  mOutcome := TAtlasVcsOutcome.Failed;
  mBlame := nil;
  mDisk := nil;
  // Ganze Nachrichten (#1275) nur, wenn die Issues in der Zeilenhistorie sie brauchen.
  mWanted := MessagesWanted;
  mLoader := nil;
  if mWanted and Assigned(FHooks.Loader) then
  begin
    mLoader := FHooks.Loader();
  end;
  mMessages := nil;
  if not FHooks.Vcs.Run(
    procedure
    begin
      mOutcome := mVcs.Blame(mFileName, mBlame);
      if mOutcome = TAtlasVcsOutcome.Ok then
      begin
        mDisk := TTextLines.SplitLines(TAtlasTextFile.Load(mFileName).Text);
      end;
      if (mOutcome = TAtlasVcsOutcome.Ok) and Assigned(mLoader) then
      begin
        mMessages := mLoader(mVcs, mFileName, mBlame);
      end;
    end,
    procedure
    begin
      if mGen = GGeneration then
      begin
        StoreBlame(mOutcome = TAtlasVcsOutcome.Ok, mBlame, mDisk, mWanted, mMessages);
      end;
    end) then
  begin
    FBlame.Busy := False;
  end;
end;

procedure TAtlasIdeLineChangesData.StoreBlame(AOk: Boolean; const ABlame: TArray<TAtlasVcsBlameLine>;
  const ADisk: TArray<string>; AWanted: Boolean; const AMessages: TArray<TAtlasVcsRevisionMessage>);
var
  mMessage: TAtlasVcsRevisionMessage;
begin
  FBlame.Busy := False;
  FBlame.Ok := AOk;
  FBlame.Lines := ABlame;
  FBlame.Disk := ADisk;
  FBlame.MessagesWanted := AWanted;
  FMessages.Clear;
  for mMessage in AMessages do
  begin
    FMessages.AddOrSetValue(mMessage.Revision, mMessage.Message);
  end;
  // Zuordnung Platte → Puffer beim nächsten Vergleich neu.
  FDiff.Text := '';
  FBlame.DiskHunks := nil;
end;

procedure TAtlasIdeLineChangesData.Compare;
var
  mHead, mDisk, mLines: TArray<string>;
  mText, mLineBreak: string;
  mGen: Integer;
  mChanges: TAtlasLineChangeList;
  mHunks: TArray<TTextLineHunk>;
begin
  FDiff.Busy := True;
  mHead := FHead.Lines;
  mDisk := FBlame.Disk;
  mText := FText;
  mGen := GGeneration;
  mChanges := nil;
  mHunks := nil;
  mLines := nil;
  mLineBreak := sLineBreak;
  if not FHooks.Vcs.Run(
    procedure
    begin
      mLines := TTextLines.SplitLines(mText, mLineBreak);
      mChanges := TAtlasLineChanges.Compute(mHead, mLines);
      if mDisk <> nil then
      begin
        mHunks := TTextDiff.Hunks(mDisk, mLines);
      end;
    end,
    procedure
    begin
      if mGen <> GGeneration then
      begin
        Exit;
      end;
      FDiff.Busy := False;
      FDiff.Text := mText;
      FDiff.Lines := mLines;
      if mLineBreak = '' then
      begin
        mLineBreak := sLineBreak;
      end;
      FDiff.LineBreak := mLineBreak;
      FDiff.Changes := mChanges;
      FBlame.DiskHunks := mHunks;
      FDiff.Shown := True;
      TAtlasIdeEditorRefresh.RepaintTop;
    end) then
  begin
    FDiff.Busy := False;
  end;
end;

function TAtlasIdeLineChangesData.EntryOf(ADiskLine: Integer): Integer;
begin
  Result := FHooks.Plan.EntryOf(FBlame.Lines, ADiskLine);
end;

class function TAtlasIdeLineChangesData.Generation: Integer;
begin
  Result := GGeneration;
end;

procedure TAtlasIdeLineChangesData.Reset;
var
  mShown: Boolean;
begin
  Inc(GGeneration);
  mShown := FDiff.Shown;
  FFileName := '';
  FVcs := nil;
  FText := '';
  FMarker := '';
  FDiskAge := 0;
  FHead := Default(THead);
  FDiff := Default(TDiff);
  FBlame := Default(TBlame);
  FMessages.Clear;
  FOrigins.Forget;
  if mShown then
  begin
    TAtlasIdeEditorRefresh.RepaintTop;
  end;
end;

procedure TAtlasIdeLineChangesData.Start(const AView: IOTAEditView);
begin
  FFileName := AView.Buffer.FileName;
  FText := TAtlasEditorBuffer.Text(AView.Buffer);
  FChangedAt := 0;
  FPolledAt := 0;
end;

function TAtlasIdeLineChangesData.Track(const AView: IOTAEditView; AGutterOn, ABlameOn: Boolean): Boolean;
var
  mText: string;
begin
  // Ohne Arbeitskopie bleibt FVcs leer und alles still.
  Result := False;
  if (FVcs = nil) and not Attach then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(AView.Buffer);
  Result := mText <> FText;
  if Result then
  begin
    FText := mText;
    FChangedAt := TThread.GetTickCount64;
  end;
  if TThread.GetTickCount64 - FPolledAt >= cPollMs then
  begin
    Poll;
  end;
  if AGutterOn or ABlameOn then
  begin
    Load(ABlameOn);
  end;
end;

function TAtlasIdeLineChangesData.Fresh: Boolean;
begin
  Result := FHooks.Plan.Fresh(FHead.Ok, FDiff.Text, FText, FDiff.Lines <> nil);
end;

function TAtlasIdeLineChangesData.BlameCaption(ABufferLine: Integer; out AEntry: Integer;
  out AUnsaved: Boolean): string;
var
  mDiskLine: Integer;
  mEntry: TAtlasVcsBlameLine;
  mSuffix: string;
begin
  Result := '';
  AEntry := -1;
  AUnsaved := False;
  if not FBlame.Ok or (FBlame.Disk = nil) then
  begin
    Exit;
  end;
  mDiskLine := TAtlasLineChanges.BlameLine(FBlame.DiskHunks, ABufferLine);
  AUnsaved := mDiskLine < 0;
  if AUnsaved then
  begin
    Exit(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BlameUnsaved));
  end;
  AEntry := EntryOf(mDiskLine);
  if AEntry < 0 then
  begin
    Exit;
  end;
  mEntry := FBlame.Lines[AEntry];
  if mEntry.Uncommitted then
  begin
    Exit(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BlameUncommitted));
  end;
  // Kennungen aus der Nachricht hinter der Zeit (#1275), aus dem Speicher, ohne Tracker.
  mSuffix := '';
  if Assigned(FHooks.Suffix) then
  begin
    mSuffix := FHooks.Suffix(MessageOf(mEntry));
  end;
  Result := TAtlasLineChangesCaptions.EntryCaption(mEntry, mSuffix, TTimeZone.Local.ToUniversalTime(Now));
end;

function TAtlasIdeLineChangesData.MessageOf(const AEntry: TAtlasVcsBlameLine): string;
begin
  if not FMessages.TryGetValue(AEntry.Revision, Result) then
  begin
    Result := AEntry.Summary;
  end;
end;

function TAtlasIdeLineChangesData.HoverOf(AEntry, ALine: Integer; const AChanged: TProc): TAtlasLineHover;
var
  mAsk: TAtlasLineOriginAsk;
  mOrigin: TAtlasVcsLineOrigin;
  mNote: string;
begin
  Result.Entry := Entry(AEntry);
  Result.Message := MessageOf(Result.Entry);
  mNote := '';
  mAsk.Vcs := FVcs;
  mAsk.FileName := FFileName;
  mAsk.Revision := Result.Entry.Revision;
  // Die Zeile im Stand des Repositorys kennt nur ein Vergleich, der zum Puffer gehört.
  mAsk.Line := -1;
  if Fresh then
  begin
    mAsk.Line := TAtlasLineChanges.OldLine(FDiff.Changes, ALine);
  end;
  if FOrigins.Find(mAsk, AChanged, mOrigin) then
  begin
    Result.Entry := TAtlasLineChangesCaptions.OriginEntry(Result.Entry, mOrigin);
    if mOrigin.Revision <> '' then
    begin
      Result.Message := mOrigin.Message;
    end;
    mNote := TAtlasLineChangesCaptions.MergeNote(VcsKind, mOrigin.Merge);
  end;
  Result.Text := TAtlasLineChangesCaptions.CommitText(Result.Entry, TTimeZone.Local.ToLocalTime(Result.Entry.Date));
  if mNote <> '' then
  begin
    Result.Text := TrimRight(Result.Text) + #10#10 + mNote;
  end;
end;

function TAtlasIdeLineChangesData.HasEntry(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FBlame.Lines));
end;

function TAtlasIdeLineChangesData.Entry(AIndex: Integer): TAtlasVcsBlameLine;
begin
  Result := FBlame.Lines[AIndex];
end;

function TAtlasIdeLineChangesData.VcsKind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.None;
  if FVcs <> nil then
  begin
    Result := FVcs.Kind;
  end;
end;

function TAtlasIdeLineChangesData.LineCount: Integer;
begin
  Result := Length(FDiff.Lines);
end;

function TAtlasIdeLineChangesData.Revert(AChange: Integer; out AError: string): Boolean;
var
  mEdit: TLspWorkspaceEdit;
  mFileEdits: TLspFileEdits;
  mLineEdit: TAtlasLineEdit;
  mTextEdit: TLspTextEdit;
begin
  AError := '';
  // Nur zum Stand, den das Fenster gezeigt hat.
  Result := Fresh and (AChange >= 0) and (AChange <= High(FDiff.Changes));
  if not Result then
  begin
    Exit;
  end;
  mLineEdit := TAtlasLineChanges.Revert(FDiff.Changes[AChange], FDiff.Lines, FDiff.LineBreak);
  mTextEdit := Default(TLspTextEdit);
  mTextEdit.StartPos := TLspTextPosition.Create(mLineEdit.StartLine, mLineEdit.StartCharacter);
  mTextEdit.EndPos := TLspTextPosition.Create(mLineEdit.EndLine, mLineEdit.EndCharacter);
  mTextEdit.NewText := mLineEdit.NewText;
  mFileEdits := Default(TLspFileEdits);
  mFileEdits.FileName := FFileName;
  mFileEdits.Edits := [mTextEdit];
  mEdit := Default(TLspWorkspaceEdit);
  mEdit.Files := [mFileEdits];
  // Ein Rückgängig-Schritt im Puffer (#397); Strg+Z stellt die Änderung wieder her.
  AError := FHooks.CodeEdits.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.ChangeRevertAction)).Error;
  if AError <> '' then
  begin
    AError := TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [AError]);
  end;
end;

end.
