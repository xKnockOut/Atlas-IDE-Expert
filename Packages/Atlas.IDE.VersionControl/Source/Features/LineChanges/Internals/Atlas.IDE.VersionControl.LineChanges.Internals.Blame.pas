/// <summary>Zeilenhistorie der beobachteten Datei: im Hintergrund lesen und den Zeilen des Puffers zuordnen.</summary>
/// <remarks>
/// blame der Datei auf der Platte (#507) samt ganzen Nachrichten (#1275), sofern jemand sie will. Want merkt das Laden
/// vor, Load liest im Hintergrund; ein Ergebnis für einen beendeten Abschnitt (IAtlasLineTurn) verfällt. Die Zuordnung
/// Platte → Puffer liefert der Vergleich nach (TakeHunks). Ohne VCL und Open Tools API. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Internals.Blame;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Diff,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch;

type
  /// <summary>Zeilenhistorie, die ihr Besitzer lädt.</summary>
  IAtlasLoadingBlame = interface(IAtlasLineBlame)
    ['{C84F2E17-6D3B-4A90-95B1-0E7A5D92F3C6}']
    /// <summary>Alles vergessen; ein laufendes Ergebnis verfällt mit seinem Abschnitt.</summary>
    procedure Reset;
    /// <summary>Merkt vor, dass blame neu gelesen werden muss.</summary>
    procedure Want;
    /// <summary>Merkt das Laden vor, wenn die Nachrichten jetzt gewollt sind, beim letzten blame aber nicht.</summary>
    procedure WantMessages;
    /// <summary>Ist Laden vorgemerkt und läuft gerade keins?</summary>
    function Due: Boolean;
    /// <summary>Liest blame von AFileName im Hintergrund, bei Bedarf samt ganzen Nachrichten. ALoaded folgt im
    /// Hauptthread, sobald es übernommen ist; nach dem Ende von ATurn nicht mehr.</summary>
    procedure Load(const AVcs: IAtlasVersionControl; const AFileName: string; const ATurn: IAtlasLineTurn;
      const ALoaded: TProc);
    /// <summary>Zeilen der Datei auf der Platte beim letzten blame; nil ohne.</summary>
    function Disk: TArray<string>;
    /// <summary>Übernimmt AHunks, die Unterschiede von Disk zum Puffer.</summary>
    procedure TakeHunks(const AHunks: TArray<TTextLineHunk>);
  end;

  /// <summary>Zeilenhistorie über den Diensten des Stands.</summary>
  TAtlasLineBlame = class(TInterfacedObject, IAtlasLineBlame, IAtlasLoadingBlame)
  private type
    /// <summary>Was ein Lauf im Hintergrund gelesen hat.</summary>
    TRead = record
      Outcome: TAtlasVcsOutcome;
      Lines: TArray<TAtlasVcsBlameLine>;
      Disk: TArray<string>;
      /// <summary>Waren die ganzen Nachrichten gewollt?</summary>
      MessagesWanted: Boolean;
      Messages: TArray<TAtlasVcsRevisionMessage>;
    end;
  private
    FServices: TAtlasLineWatchServices;
    FHooks: TAtlasLineWatchHooks;
    /// <summary>Letztes blame.</summary>
    FRead: TRead;
    FDiskHunks: TArray<TTextLineHunk>;
    FWanted: Boolean;
    FBusy: Boolean;
    /// <summary>Ganze Nachrichten je Revision (#1275).</summary>
    FMessages: TDictionary<string, string>;
    /// <summary>Braucht die Zeilenhistorie die ganzen Nachrichten (Haken Wanted)?</summary>
    function NeedsMessages: Boolean;
    /// <summary>Übernimmt ARead.</summary>
    procedure Store(const ARead: TRead);
  public
    /// <summary>Leere Historie über die Dienste AServices mit den Haken AHooks.</summary>
    constructor Create(const AServices: TAtlasLineWatchServices; const AHooks: TAtlasLineWatchHooks);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Ok: Boolean;
    /// <inheritdoc/>
    function EntryAt(ABufferLine: Integer; out AEntry: Integer; out AUnsaved: Boolean): Boolean;
    /// <inheritdoc/>
    function HasEntry(AIndex: Integer): Boolean;
    /// <inheritdoc/>
    function Entry(AIndex: Integer): TAtlasVcsBlameLine;
    /// <inheritdoc/>
    function MessageOf(const AEntry: TAtlasVcsBlameLine): string;
    /// <inheritdoc/>
    procedure Reset;
    /// <inheritdoc/>
    procedure Want;
    /// <inheritdoc/>
    procedure WantMessages;
    /// <inheritdoc/>
    function Due: Boolean;
    /// <inheritdoc/>
    procedure Load(const AVcs: IAtlasVersionControl; const AFileName: string; const ATurn: IAtlasLineTurn;
      const ALoaded: TProc);
    /// <inheritdoc/>
    function Disk: TArray<string>;
    /// <inheritdoc/>
    procedure TakeHunks(const AHunks: TArray<TTextLineHunk>);
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Plugin.Files.TextFile;

{ TAtlasLineBlame }

constructor TAtlasLineBlame.Create(const AServices: TAtlasLineWatchServices; const AHooks: TAtlasLineWatchHooks);
begin
  inherited Create;
  FServices := AServices;
  FHooks := AHooks;
  FMessages := TDictionary<string, string>.Create;
  Reset;
end;

destructor TAtlasLineBlame.Destroy;
begin
  FMessages.Free;
  inherited Destroy;
end;

function TAtlasLineBlame.NeedsMessages: Boolean;
begin
  Result := Assigned(FHooks.Wanted) and FHooks.Wanted();
end;

procedure TAtlasLineBlame.Reset;
begin
  FRead := Default(TRead);
  FRead.Outcome := TAtlasVcsOutcome.Failed;
  FDiskHunks := nil;
  FWanted := False;
  FBusy := False;
  FMessages.Clear;
end;

procedure TAtlasLineBlame.Want;
begin
  FWanted := True;
end;

procedure TAtlasLineBlame.WantMessages;
begin
  if FServices.Plan.ReloadsForMessages(Ok, FRead.MessagesWanted, NeedsMessages) then
  begin
    FWanted := True;
  end;
end;

function TAtlasLineBlame.Due: Boolean;
begin
  Result := FWanted and not FBusy;
end;

procedure TAtlasLineBlame.Load(const AVcs: IAtlasVersionControl; const AFileName: string; const ATurn: IAtlasLineTurn;
  const ALoaded: TProc);
var
  mVcs: IAtlasVersionControl;
  mFileName: string;
  mTurn: IAtlasLineTurn;
  mLoaded: TProc;
  mRead: TRead;
  mLoader: TAtlasLineMessagesFunc;
begin
  FWanted := False;
  FBusy := True;
  mVcs := AVcs;
  mFileName := AFileName;
  mTurn := ATurn;
  mLoaded := ALoaded;
  mRead := Default(TRead);
  mRead.Outcome := TAtlasVcsOutcome.Failed;
  // Ganze Nachrichten (#1275) nur, wenn die Issues in der Zeilenhistorie sie brauchen.
  mRead.MessagesWanted := NeedsMessages;
  mLoader := nil;
  if mRead.MessagesWanted and Assigned(FHooks.Loader) then
  begin
    mLoader := FHooks.Loader();
  end;
  if not FServices.Vcs.Run(
    procedure
    begin
      mRead.Outcome := mVcs.Blame(mFileName, mRead.Lines);
      if mRead.Outcome = TAtlasVcsOutcome.Ok then
      begin
        mRead.Disk := TTextLines.SplitLines(TAtlasTextFile.Load(mFileName).Text);
        if Assigned(mLoader) then
        begin
          mRead.Messages := mLoader(mVcs, mFileName, mRead.Lines);
        end;
      end;
    end,
    procedure
    begin
      // Gleicher Abschnitt: Der Stand und diese Historie leben noch und gelten für dieselbe Datei.
      if mTurn.Valid then
      begin
        Store(mRead);
        mLoaded();
      end;
    end) then
  begin
    FBusy := False;
  end;
end;

procedure TAtlasLineBlame.Store(const ARead: TRead);
var
  mMessage: TAtlasVcsRevisionMessage;
begin
  FBusy := False;
  FRead := ARead;
  FMessages.Clear;
  for mMessage in ARead.Messages do
  begin
    FMessages.AddOrSetValue(mMessage.Revision, mMessage.Message);
  end;
  // Zuordnung Platte → Puffer beim nächsten Vergleich neu.
  FDiskHunks := nil;
end;

function TAtlasLineBlame.Disk: TArray<string>;
begin
  Result := FRead.Disk;
end;

procedure TAtlasLineBlame.TakeHunks(const AHunks: TArray<TTextLineHunk>);
begin
  FDiskHunks := AHunks;
end;

function TAtlasLineBlame.Ok: Boolean;
begin
  Result := FRead.Outcome = TAtlasVcsOutcome.Ok;
end;

function TAtlasLineBlame.EntryAt(ABufferLine: Integer; out AEntry: Integer; out AUnsaved: Boolean): Boolean;
var
  mDiskLine: Integer;
begin
  AEntry := -1;
  AUnsaved := False;
  Result := Ok and (FRead.Disk <> nil);
  if not Result then
  begin
    Exit;
  end;
  mDiskLine := TAtlasLineChanges.BlameLine(FDiskHunks, ABufferLine);
  AUnsaved := mDiskLine < 0;
  if not AUnsaved then
  begin
    AEntry := FServices.Plan.EntryOf(FRead.Lines, mDiskLine);
    Result := AEntry >= 0;
  end;
end;

function TAtlasLineBlame.HasEntry(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FRead.Lines));
end;

function TAtlasLineBlame.Entry(AIndex: Integer): TAtlasVcsBlameLine;
begin
  Result := FRead.Lines[AIndex];
end;

function TAtlasLineBlame.MessageOf(const AEntry: TAtlasVcsBlameLine): string;
begin
  if not FMessages.TryGetValue(AEntry.Revision, Result) then
  begin
    Result := AEntry.Summary;
  end;
end;

end.
