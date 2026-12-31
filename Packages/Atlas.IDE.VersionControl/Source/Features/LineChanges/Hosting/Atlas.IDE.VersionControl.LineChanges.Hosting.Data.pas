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
  Atlas.Plugin.Editor.LineChanges.Shelf,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Contract.Staging,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Compared,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Head,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Origins;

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

  /// <summary>Fenster „Atlas-Vergleich“ (#2055) für Änderungsmarken und Zeilenhistorie.</summary>
  TAtlasLineUnitCompare = record
    /// <summary>Lässt sich die Datei gerade nach Methoden vergleichen (Unit, vcs.structuredDiff)?</summary>
    Ready: TFunc<string, Boolean>;
    /// <summary>Unit im Editor mit dem letzten Commit vergleichen.</summary>
    Editor: TProc;
    /// <summary>Datei vor und nach dem Commit einer Zeile vergleichen.</summary>
    Commit: TProc<TAtlasBlameCommit>;
    /// <summary>Ready für AFileName; False, solange der Vergleich nicht läuft.</summary>
    function Offers(const AFileName: string): Boolean;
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
    /// <summary>„Nach Methoden vergleichen“ (#2055).</summary>
    UnitCompare: TAtlasLineUnitCompare;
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
    /// <summary>Brauchen die Issues in der Zeilenhistorie die ganzen Nachrichten (Haken Wanted des Trackers)?</summary>
    function NeedsMessages: Boolean;
  end;

  /// <summary>Commit und Text für den Hover der Zeilenhistorie.</summary>
  TAtlasLineHover = record
    /// <summary>Commit, der die Zeile geändert hat, auch hinter einem Merge (#2588).</summary>
    Entry: TAtlasVcsBlameLine;
    /// <summary>Ganze Nachricht dieses Commits, sofern geladen, sonst der Betreff.</summary>
    Message: string;
    /// <summary>Überschrift mit der Revision des Commits.</summary>
    Title: string;
    /// <summary>Autor, Datum (Ortszeit), Betreff und der übersprungene Merge.</summary>
    Text: string;
  end;

  TAtlasIdeLineChangesData = class
  private type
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
    /// <summary>Woran Poll einen neuen Stand erkennt.</summary>
    TWatch = record
      /// <summary>Letzte Änderung des Textes.</summary>
      ChangedAt: UInt64;
      PolledAt: UInt64;
      /// <summary>Marke der Arbeitskopie beim letzten Lesen.</summary>
      Marker: string;
      /// <summary>Marke des Staging-Bereichs beim letzten Lesen.</summary>
      StagingMarker: string;
      /// <summary>Änderungszeit der Datei auf der Platte.</summary>
      DiskAge: TDateTime;
    end;
  private
    FHooks: TAtlasLineChangesHooks;
    FFileName: string;
    FVcs: IAtlasVersionControl;
    FText: string;
    FWatch: TWatch;
    FHead: TAtlasLineHead;
    FDiff: TAtlasComparedLines;
    FBlame: TBlame;
    // Ganze Nachrichten je Revision (#1275).
    FMessages: TDictionary<string, string>;
    /// <summary>Commits hinter einem Merge (#2588); gilt für einen Stand im Repository.</summary>
    FOrigins: IAtlasLineOrigins;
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
    /// <summary>Ist AFileName die beobachtete Datei?</summary>
    function IsOf(const AFileName: string): Boolean;
    /// <summary>Gehört der letzte Vergleich zum Text im Puffer?</summary>
    function Fresh: Boolean;
    /// <summary>Gibt es zum Text, der jetzt im Editor steht, noch keinen fertigen Vergleich? Anders als Fresh liest das
    /// den Puffer selbst und sieht auch eine Änderung seit dem letzten Takt.</summary>
    function Outdated: Boolean;
    /// <summary>Läuft der Vergleich zum selben Text neu? Bis er fertig ist, stehen die Blöcke noch dort.</summary>
    function Pending: Boolean;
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
    /// <summary>Arbeitskopie der beobachteten Datei; nil ohne.</summary>
    property Vcs: IAtlasVersionControl read FVcs;
    /// <summary>Beobachtete Datei; '' vor Start.</summary>
    property FileName: string read FFileName;
    /// <summary>Letzter Vergleich.</summary>
    property Compared: TAtlasComparedLines read FDiff;
    /// <summary>Änderungen des letzten Vergleichs.</summary>
    property Changes: TAtlasLineChangeList read FDiff.Changes;
    /// <summary>Zeilen des Puffers beim letzten Vergleich.</summary>
    property Lines: TArray<string> read FDiff.Lines;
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
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.TextFile,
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

{ TAtlasLineUnitCompare }

function TAtlasLineUnitCompare.Offers(const AFileName: string): Boolean;
begin
  Result := Assigned(Ready) and Ready(AFileName);
end;

{ TAtlasLineChangesHooks }

function TAtlasLineChangesHooks.NeedsMessages: Boolean;
begin
  Result := Assigned(Wanted) and Wanted();
end;

{ TAtlasIdeLineChangesData }

constructor TAtlasIdeLineChangesData.Create(const AHooks: TAtlasLineChangesHooks);
var
  mVcs: IAtlasVcsService;
begin
  inherited Create;
  Inc(GGeneration);
  FHooks := AHooks;
  FMessages := TDictionary<string, string>.Create;
  FHead := TAtlasLineHead.Create(HeadSources(AHooks));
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
  FHead.Free;
  FMessages.Free;
  inherited Destroy;
end;

function TAtlasIdeLineChangesData.Attach: Boolean;
begin
  // Prüft nur Dateien; einmal je PollMs, damit ein späteres git init oder der Start der Versionsverwaltung greift.
  Result := False;
  if TThread.GetTickCount64 - FWatch.PolledAt < cPollMs then
  begin
    Exit;
  end;
  FWatch.PolledAt := TThread.GetTickCount64;
  FVcs := FHooks.Vcs.ForFolder(ExtractFileDir(FFileName), 0);
  if (FVcs <> nil) and (FVcs.Kind = TAtlasVcsKind.None) then
  begin
    FVcs := nil;
  end;
  Result := FVcs <> nil;
  if Result then
  begin
    FWatch.Marker := FVcs.ChangeMarker;
    FWatch.StagingMarker := FHooks.Staging.Marker(FVcs);
    if not FileAge(FFileName, FWatch.DiskAge) then
    begin
      FWatch.DiskAge := 0;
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
  FWatch.PolledAt := TThread.GetTickCount64;
  // Commit, Pull oder Wechsel des Branchs: Stand im Repository und Historie neu.
  mMarker := FVcs.ChangeMarker;
  if mMarker <> FWatch.Marker then
  begin
    FWatch.Marker := mMarker;
    FOrigins.Forget;
    FHead.Want;
    FBlame.Wanted := True;
  end;
  // git add, auch außerhalb der IDE: Was gestaged ist, zeigen die Marken anders.
  mMarker := FHooks.Staging.Marker(FVcs);
  if mMarker <> FWatch.StagingMarker then
  begin
    FWatch.StagingMarker := mMarker;
    if FHooks.Staging.Enabled then
    begin
      FHead.Want;
    end;
  end;
  // Fetch oder ein Commit auf dem Server: Die Basis kann sich bewegen, ohne dass sich die Arbeitskopie ändert.
  if FHead.Aged(FVcs.Kind, FWatch.PolledAt) then
  begin
    FHead.Want;
  end;
  // Gespeichert: blame liest die Platte.
  if not FileAge(FFileName, mAge) then
  begin
    mAge := 0;
  end;
  if mAge <> FWatch.DiskAge then
  begin
    FWatch.DiskAge := mAge;
    FBlame.Wanted := True;
  end;
  // Issues in der Zeilenhistorie eingeschaltet oder Tracker jetzt da (#1275): Nachrichten nachladen.
  if FHooks.Plan.ReloadsForMessages(FBlame.Ok, FBlame.MessagesWanted, FHooks.NeedsMessages) then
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
  if FHooks.Plan.ComparesNow(FHead.Ok, FDiff.Busy, FText, FDiff.UsableText, FWatch.ChangedAt,
    TThread.GetTickCount64) then
  begin
    Compare;
  end;
end;

procedure TAtlasIdeLineChangesData.HeadLoaded;
begin
  FOrigins.Forget;
  FDiff.Expire;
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
  mWanted := FHooks.NeedsMessages;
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
  FDiff.Expire;
  FBlame.DiskHunks := nil;
end;

procedure TAtlasIdeLineChangesData.Compare;
var
  mHead, mIndex, mDisk: TArray<string>;
  mText: string;
  mGen: Integer;
  mHasIndex: Boolean;
  mDone: TAtlasComparedLines;
  mHunks: TArray<TTextLineHunk>;
begin
  FDiff.Busy := True;
  mHead := FHead.Lines;
  mHasIndex := FHead.HasIndex;
  mIndex := FHead.IndexLines;
  mDisk := FBlame.Disk;
  mText := FText;
  mGen := GGeneration;
  mDone := Default(TAtlasComparedLines);
  mHunks := nil;
  if not FHooks.Vcs.Run(
    procedure
    begin
      mDone := TAtlasComparedLines.Compute(mText, mHead, mIndex, mHasIndex);
      if mDisk <> nil then
      begin
        mHunks := TTextDiff.Hunks(mDisk, mDone.Lines);
      end;
    end,
    procedure
    begin
      if mGen <> GGeneration then
      begin
        Exit;
      end;
      FDiff.Take(mDone);
      FBlame.DiskHunks := mHunks;
      TAtlasIdeEditorRefresh.RepaintTop;
    end) then
  begin
    FDiff.Busy := False;
  end;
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
  FWatch := Default(TWatch);
  FHead.Reset;
  FDiff := Default(TAtlasComparedLines);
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
  FWatch.ChangedAt := 0;
  FWatch.PolledAt := 0;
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
    FWatch.ChangedAt := TThread.GetTickCount64;
  end;
  if TThread.GetTickCount64 - FWatch.PolledAt >= cPollMs then
  begin
    Poll;
  end;
  if AGutterOn or ABlameOn then
  begin
    Load(ABlameOn);
  end;
end;

function TAtlasIdeLineChangesData.IsOf(const AFileName: string): Boolean;
begin
  Result := TPathKeys.Same(AFileName, FFileName);
end;

function TAtlasIdeLineChangesData.Fresh: Boolean;
begin
  Result := FHooks.Plan.Fresh(FHead.Ok, FDiff.UsableText, FText, FDiff.Lines <> nil);
end;

function TAtlasIdeLineChangesData.Outdated: Boolean;
var
  mView: IOTAEditView;
begin
  if not FHead.Ok then
  begin
    Result := FHead.Loading;
    Exit;
  end;
  mView := TAtlasEditorBuffer.TopView;
  Result := (mView = nil) or (mView.Buffer = nil) or not IsOf(mView.Buffer.FileName) or
    not FHooks.Plan.Fresh(True, FDiff.UsableText, TAtlasEditorBuffer.Text(mView.Buffer), FDiff.Lines <> nil);
end;

function TAtlasIdeLineChangesData.Pending: Boolean;
begin
  Result := FHead.Ok and FDiff.Pending(FText);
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
  AEntry := FHooks.Plan.EntryOf(FBlame.Lines, mDiskLine);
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
  // Die Zeile im Stand der Arbeitskopie kennt nur ein Vergleich, der zum Puffer und zu dieser Basis gehört.
  mAsk.Line := -1;
  if Fresh and FHead.IsWorkingCopy then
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
  Result.Title := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BlameCommitTitle, [Result.Entry.Revision]);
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

end.
