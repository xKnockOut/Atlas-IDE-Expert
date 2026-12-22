/// <summary>Stand der Änderungsmarken und der Zeilenhistorie für die Datei im oberen Editor: Repository, Vergleich und
/// blame.</summary>
/// <remarks>
/// Stand der Änderungsmarken und der Zeilenhistorie (#507) für die Datei im
/// oberen Editor: Arbeitskopie (IAtlasVcsService, #571), Stand in der gewählten
/// Vergleichsbasis (#898, IAtlasLineComparison; Vorgabe letzter Stand der
/// Arbeitskopie), Vergleich mit dem Puffer nach einer Tipp-Pause, blame der Datei
/// auf der Platte samt Zuordnung Platte → Puffer und ganzen Nachrichten
/// (#1275, über TAtlasLineChangesHooks). Alles Langsame läuft über
/// IAtlasVcsService.Run im Hintergrund; jede Arbeit merkt sich die Generation,
/// nach Reset oder Freigabe verfällt ihr Ergebnis. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Data;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.Text.Diff,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Plugin.Editor.LineChanges.Shelf,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.VersionControl.LineChanges.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Contract.Staging,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Head;

type
  /// <summary>Legt AHunk aus AFileName (Vergleichsbasis ABase wie in editor.gitGutter.base) beiseite und setzt ihn
  /// danach mit ARevert im Puffer zurück.</summary>
  TAtlasLineShelveProc = reference to procedure(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk;
    const ARevert: TFunc<Boolean>);

  /// <summary>Ablage „Beiseitegelegt“ (#898) für die Änderungsmarken.</summary>
  TAtlasLineShelf = record
    /// <summary>Gibt es die Ablage gerade (editor.shelveHunks)?</summary>
    Ready: TFunc<Boolean>;
    /// <summary>Block beiseitelegen.</summary>
    Take: TAtlasLineShelveProc;
  end;

  /// <summary>Was das Hosting der Änderungsmarken von außen bekommt; leer (Default), solange das Feature nicht
  /// läuft.</summary>
  TAtlasLineChangesServices = record
    Plan: IAtlasLineChangesPlan;
    /// <summary>Arbeitskopie je Ordner und Arbeit im Hintergrund.</summary>
    Vcs: IAtlasVcsService;
    /// <summary>Gewählte Vergleichsbasis und der Stand einer Datei darin (#898).</summary>
    Comparison: IAtlasLineComparison;
    /// <summary>„Block stagen“ (#898).</summary>
    Staging: IAtlasLineStaging;
    /// <summary>Gezeichnete Elemente und ihr Ausblenden per .atlas (#628).</summary>
    Elements: IAtlasEditorElements;
    /// <summary>„Zurücksetzen“ in den Puffer (#397).</summary>
    CodeEdits: IAtlasCodeEdits;
    /// <summary>„Beiseitelegen“ (#898).</summary>
    Shelf: TAtlasLineShelf;
    /// <summary>Eine Zeile in der Meldungsansicht (etwa, wenn Zurücksetzen scheitert); immer gesetzt.</summary>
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
    /// <summary>Gewählte Vergleichsbasis und der Stand einer Datei darin (#898).</summary>
    Comparison: IAtlasLineComparison;
    /// <summary>Staging-Bereich („Block stagen“, #898).</summary>
    Staging: IAtlasLineStaging;
    /// <summary>Eine Zeile in der Meldungsansicht (die gewählte Basis gibt es nicht).</summary>
    Message: TProc<string>;
    /// <summary>Ganze Nachrichten laden? (Hauptthread)</summary>
    Wanted: TFunc<Boolean>;
    /// <summary>Lader der Nachrichten; im Hauptthread geholt, läuft im Hintergrund.</summary>
    Loader: TFunc<TAtlasLineMessagesFunc>;
    /// <summary>Anhang hinter der Zeit (" · ATL-97") zur Nachricht; '' ohne.</summary>
    Suffix: TFunc<string, string>;
  end;

  TAtlasIdeLineChangesData = class
  private type
    /// <summary>Ergebnis des letzten Vergleichs und der Text, zu dem es gehört.</summary>
    TDiff = record
      Text: string;
      Busy: Boolean;
      /// <summary>Zeilen im Stand des Repositorys.</summary>
      Old: TArray<string>;
      Lines: TArray<string>;
      LineBreak: string;
      Changes: TAtlasLineChangeList;
      /// <summary>Je Änderung: Steht sie schon im Staging-Bereich? Leer ohne Staging-Bereich.</summary>
      Staged: TArray<Boolean>;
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
    /// <summary>Marke des Staging-Bereichs beim letzten Lesen.</summary>
    FStagingMarker: string;
    FDiskAge: TDateTime;
    FHead: TAtlasLineHead;
    FDiff: TDiff;
    FBlame: TBlame;
    // Ganze Nachrichten je Revision (#1275).
    FMessages: TDictionary<string, string>;
    /// <summary>Brauchen die Issues in der Zeilenhistorie die ganzen Nachrichten (Haken Wanted des Trackers)?</summary>
    function MessagesWanted: Boolean;
    /// <summary>Arbeitskopie suchen (einmal je PollMs); True, wenn es eine gibt.</summary>
    function Attach: Boolean;
    /// <summary>Prüft Marke der Arbeitskopie, Alter der Datei und gewünschte Nachrichten und merkt fälliges Laden von
    /// Stand und blame vor.</summary>
    procedure Poll;
    /// <summary>Fällige Arbeit im Hintergrund starten.</summary>
    procedure Load(ABlameOn: Boolean);
    /// <summary>Stand der Vergleichsbasis ist da: neu vergleichen; ohne Stand verschwinden die Marken.</summary>
    procedure HeadLoaded;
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
    /// <summary>Hover zum Commit: ATitle mit der Revision, AText mit Autor, Datum (Ortszeit) und Betreff.</summary>
    class procedure DescribeCommit(const AEntry: TAtlasVcsBlameLine; out ATitle, AText: string); static;
    /// <summary>Gibt es den Eintrag AIndex von blame?</summary>
    function HasEntry(AIndex: Integer): Boolean;
    /// <summary>Eintrag AIndex von blame; vorher mit HasEntry prüfen.</summary>
    function Entry(AIndex: Integer): TAtlasVcsBlameLine;
    /// <summary>Art der Arbeitskopie; None ohne.</summary>
    function VcsKind: TAtlasVcsKind;
    /// <summary>Steht die Änderung AChange schon ganz im Staging-Bereich (#898)?</summary>
    function Staged(AChange: Integer): Boolean;
    /// <summary>Lässt sich die Änderung AChange stagen: Git, Vergleich mit der Arbeitskopie, eingeschaltet und noch
    /// nicht im Staging-Bereich?</summary>
    function Stageable(AChange: Integer): Boolean;
    /// <summary>Letzter Vergleich.</summary>
    function Diff: TAtlasLineDiff;
    /// <summary>Arbeitskopie der beobachteten Datei; nil ohne.</summary>
    property Vcs: IAtlasVersionControl read FVcs;
    /// <summary>Beobachtete Datei; '' vor Start.</summary>
    property FileName: string read FFileName;
    /// <summary>Änderungen des letzten Vergleichs.</summary>
    property Changes: TAtlasLineChangeList read FDiff.Changes;
    /// <summary>Zeilen des Puffers beim letzten Vergleich.</summary>
    property Lines: TArray<string> read FDiff.Lines;
    /// <summary>Zeilenende des Puffers beim letzten Vergleich.</summary>
    property LineBreak: string read FDiff.LineBreak;
    /// <summary>Stand in der Vergleichsbasis (#898).</summary>
    property Head: TAtlasLineHead read FHead;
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
  Atlas.Plugin.Editor.LineChanges.Staging,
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

/// <summary>Was der Stand der Vergleichsbasis aus den Haken AHooks braucht.</summary>
function HeadSources(const AHooks: TAtlasLineChangesHooks): TAtlasLineHeadSources;
var
  mVcs: IAtlasVcsService;
  mMessage: TProc<string>;
begin
  mVcs := AHooks.Vcs;
  Result.Comparison := AHooks.Comparison;
  Result.Staging := AHooks.Staging;
  mMessage := AHooks.Message;
  Result.BaseMissing :=
    procedure(ABase: string)
    begin
      mMessage(TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BaseMissing, [ABase]));
    end;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mVcs.Run(AWork, ADone);
    end;
end;

{ TAtlasIdeLineChangesData }

constructor TAtlasIdeLineChangesData.Create(const AHooks: TAtlasLineChangesHooks);
begin
  inherited Create;
  Inc(GGeneration);
  FHooks := AHooks;
  FMessages := TDictionary<string, string>.Create;
  FHead := TAtlasLineHead.Create(HeadSources(AHooks));
end;

destructor TAtlasIdeLineChangesData.Destroy;
begin
  // Ergebnisse, die noch unterwegs sind, verfallen.
  Inc(GGeneration);
  FHead.Free;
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
    FStagingMarker := FHooks.Staging.Marker(FVcs);
    if not FileAge(FFileName, FDiskAge) then
    begin
      FDiskAge := 0;
    end;
    FHead.Want;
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
    FHead.Want;
    FBlame.Wanted := True;
  end;
  // git add, auch außerhalb der IDE: Was gestaged ist, zeigen die Marken anders.
  mMarker := FHooks.Staging.Marker(FVcs);
  if mMarker <> FStagingMarker then
  begin
    FStagingMarker := mMarker;
    if FHooks.Staging.Enabled then
    begin
      FHead.Want;
    end;
  end;
  // Fetch oder ein Commit auf dem Server: Die Basis kann sich bewegen, ohne dass sich die Arbeitskopie ändert.
  if FHead.Aged(FVcs.Kind, FPolledAt) then
  begin
    FHead.Want;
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
  if FHead.Due then
  begin
    FHead.Load(FVcs, FFileName, HeadLoaded);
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

procedure TAtlasIdeLineChangesData.HeadLoaded;
begin
  FDiff.Text := '';
  FDiff.Changes := nil;
  FDiff.Staged := nil;
  if not FHead.Ok and FDiff.Shown then
  begin
    TAtlasIdeEditorRefresh.RepaintTop;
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
  mHead, mIndex, mDisk, mLines: TArray<string>;
  mText, mLineBreak: string;
  mGen: Integer;
  mChanges: TAtlasLineChangeList;
  mHasIndex: Boolean;
  mDiff: TAtlasLineDiff;
  mStaged: TArray<Boolean>;
  mHunks: TArray<TTextLineHunk>;
begin
  FDiff.Busy := True;
  mHead := FHead.Lines;
  mHasIndex := FHead.HasIndex;
  mIndex := FHead.IndexLines;
  mStaged := nil;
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
      if mHasIndex then
      begin
        mDiff.Old := mHead;
        mDiff.New := mLines;
        mDiff.Changes := mChanges;
        mStaged := TAtlasHunkStaging.StagedFlags(mDiff, mIndex);
      end;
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
      FDiff.Old := mHead;
      FDiff.Lines := mLines;
      if mLineBreak = '' then
      begin
        mLineBreak := sLineBreak;
      end;
      FDiff.LineBreak := mLineBreak;
      FDiff.Changes := mChanges;
      FDiff.Staged := mStaged;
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
  FStagingMarker := '';
  FDiskAge := 0;
  FHead.Reset;
  FDiff := Default(TDiff);
  FBlame := Default(TBlame);
  FMessages.Clear;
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

function TAtlasIdeLineChangesData.Staged(AChange: Integer): Boolean;
begin
  Result := (AChange >= 0) and (AChange <= High(FDiff.Staged)) and FDiff.Staged[AChange];
end;

function TAtlasIdeLineChangesData.Stageable(AChange: Integer): Boolean;
begin
  Result := (AChange >= 0) and (AChange <= High(FDiff.Staged)) and not FDiff.Staged[AChange];
end;

function TAtlasIdeLineChangesData.Diff: TAtlasLineDiff;
begin
  Result.Old := FDiff.Old;
  Result.New := FDiff.Lines;
  Result.Changes := FDiff.Changes;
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

class procedure TAtlasIdeLineChangesData.DescribeCommit(const AEntry: TAtlasVcsBlameLine; out ATitle, AText: string);
begin
  ATitle := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BlameCommitTitle, [AEntry.Revision]);
  AText := TAtlasLineChangesCaptions.CommitText(AEntry, TTimeZone.Local.ToLocalTime(AEntry.Date));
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

end.
