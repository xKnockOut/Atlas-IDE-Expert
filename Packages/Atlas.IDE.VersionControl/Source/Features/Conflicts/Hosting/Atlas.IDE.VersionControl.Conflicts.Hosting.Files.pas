/// <summary>Dateien mit Merge-Konflikt in den Arbeitskopien der Projektgruppe und ihr Feld in der
/// Statusleiste.</summary>
/// <remarks>
/// Liste der Dateien mit Merge-Konflikt (#1892). Welche Dateien im Konflikt stehen, fragt IAtlasConflictCopies im
/// Hintergrund alle paar Sekunden. Die Blöcke darin sucht IAtlasConflictScan im Hauptthread: ungespeicherte Dateien
/// aus dem Puffer, sonst von der Platte (unverändert aus dem Gemerkten). Das Feld „2 Konflikte“ der
/// Atlas-Statusleiste folgt der Liste. Gesichert über TAtlasFeature.Conflicts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.Files;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.VersionControl.Conflicts.Contract,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Services;

type
  /// <summary>Was ein Neuaufbau nach dem Speichern der Optionen weiter wissen muss: Sonst gälte eine im Editor
  /// aufgelöste, noch nicht gespeicherte Datei danach als Fassung von vor dem Merge.</summary>
  TAtlasConflictMemory = record
    /// <summary>Dateien im Konflikt laut Versionsverwaltung.</summary>
    Conflicted: TArray<string>;
    /// <summary>Dateien, deren Editor Blöcke gezeigt hat.</summary>
    Seen: TArray<string>;
  end;

  /// <summary>Dateien mit Konflikt in den Arbeitskopien der Projektgruppe und ihr Feld in der Statusleiste.</summary>
  TAtlasIdeConflictFiles = class
  private const
    /// <summary>Kennung des Felds in der Statusleiste.</summary>
    cStatusId = 'conflicts';
    /// <summary>Abstand zwischen zwei Blicken in die Arbeitskopien.</summary>
    cPollMs = 5000;
    /// <summary>Pause nach einer misslungenen Abfrage.</summary>
    cRetryMs = 60000;
    /// <summary>Abstand, in dem Atlas bekannte Konflikte auch ohne geänderte Marke neu erfragt: Einen außerhalb der
    /// IDE gelösten Konflikt in einem SVN-External zeigt die Marke der Wurzel nicht.</summary>
    cRecheckMs = 60000;
  private
    /// <summary>Gilt, solange es die Liste gibt; was später kommt, prüft es zuerst.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Dienste des Features.</summary>
    FServices: TAtlasConflictServices;
    /// <summary>Linksklick auf das Feld.</summary>
    FOnClick: TProc<TPoint>;
    /// <summary>Rechtsklick auf das Feld.</summary>
    FOnContext: TProc<TPoint>;
    /// <summary>Arbeitskopien beim letzten Blick.</summary>
    FCopies: TArray<TAtlasConflictCopy>;
    /// <summary>Dateien im Konflikt laut Versionsverwaltung.</summary>
    FConflicted: TArray<string>;
    /// <summary>Dieselben mit ihren Blöcken beim letzten Lesen.</summary>
    FScanned: TArray<TAtlasConflictFile>;
    /// <summary>Dieselben und die Datei im oberen Editor mit ihren Blöcken von jetzt.</summary>
    FListed: TArray<TAtlasConflictFile>;
    /// <summary>Ein Blick in die Arbeitskopien läuft.</summary>
    FBusy: Boolean;
    /// <summary>Der nächste Blick fragt auch ohne geänderte Marke.</summary>
    FForced: Boolean;
    /// <summary>Zeitpunkt des nächsten Blicks im Takt.</summary>
    FNextPoll: UInt64;
    /// <summary>Zeitpunkt der nächsten Abfrage ohne geänderte Marke.</summary>
    FNextRecheck: UInt64;
    /// <summary>Dateien, deren Editor Blöcke gezeigt hat, bis ihr Konflikt gelöst ist.</summary>
    FSeen: TStringList;
    /// <summary>Wer auf den nächsten Blick wartet.</summary>
    FWaiting: TList<TProc>;
    /// <summary>Datei im oberen Editor.</summary>
    FTopFile: string;
    /// <summary>Ihre Blöcke.</summary>
    FTopBlocks: TArray<TConflictBlock>;
    /// <summary>Gezeigter Text des Statusfelds.</summary>
    FShown: string;
    /// <summary>Blick in die Arbeitskopien im Hintergrund starten; ein laufender wird abgewartet.</summary>
    procedure Look;
    /// <summary>Ergebnis ALooked eines Blicks übernehmen.</summary>
    procedure Take(const ALooked: TArray<TAtlasConflictCopy>);
    /// <summary>Neue Dateien im Konflikt AConflicted übernehmen; was gelöst ist, vergisst FSeen.</summary>
    procedure TakeConflicted(const AConflicted: TArray<string>);
    /// <summary>Dateien im Konflikt neu lesen, danach ShowTop.</summary>
    procedure Rebuild;
    /// <summary>Datei im oberen Editor in die Liste übernehmen und das Statusfeld nachziehen.</summary>
    procedure ShowTop;
    /// <summary>Statusfeld zur Liste setzen, nur wenn sich der Text geändert hat.</summary>
    procedure ShowStatus;
    /// <summary>Feld AText in der Statusleiste setzen; leer entfernt es.</summary>
    procedure SetStatus(const AText: string);
    /// <summary>Zeigt der Editor von AFileName die Fassung von vor dem Merge: Blöcke auf der Platte, im Puffer weder
    /// jetzt noch vorher welche?</summary>
    function IsOutdated(const AFileName: string): Boolean;
  public
    /// <summary>AOnClick und AOnContext: Links- und Rechtsklick auf das Feld der Statusleiste.</summary>
    constructor Create(const AServices: TAtlasConflictServices; const AOnClick, AOnContext: TProc<TPoint>);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Texte der jetzt ungespeicherten Dateien; für alle anderen gilt die Platte. Nur gleich benutzen, nicht
    /// aufheben (hält die Puffer der IDE).</summary>
    class function OpenTexts: TAtlasConflictOpenText; static;
    /// <summary>Im Takt der Oberfläche: alle paar Sekunden nachsehen.</summary>
    procedure Poll;
    /// <summary>Gleich nachsehen; ADone (oder nil) danach im Hauptthread in einem eigenen Schritt der
    /// Nachrichtenschleife. ADone prüft selbst, ob sein Besitzer noch besteht.</summary>
    procedure Refresh(const ADone: TProc);
    /// <summary>Blöcke ABlocks der Datei AFileName im oberen Editor; leer und nil ohne Editor.</summary>
    procedure Track(const AFileName: string; const ABlocks: TArray<TConflictBlock>);
    /// <summary>Steht AFileName laut Versionsverwaltung im Konflikt?</summary>
    function IsConflicted(const AFileName: string): Boolean;
    /// <summary>Datei, die Speichern von AFileName mit der Fassung von vor dem Merge überschriebe: sie selbst oder ihr
    /// Formular, das die IDE mit der Unit speichert und das der Designer noch ohne die Marken auf der Platte hält, oder
    /// bei einem geänderten Projektquelltext die .dproj im Konflikt: Die IDE schreibt sie aus dem Speicher mit. Leer
    /// ohne.</summary>
    function OutdatedBy(const AFileName: string): string;
    /// <summary>Stand für einen Neuaufbau.</summary>
    function Memory: TAtlasConflictMemory;
    /// <summary>Stand AMemory von vor dem Neuaufbau übernehmen; gleich nach dem Anlegen.</summary>
    procedure Recall(const AMemory: TAtlasConflictMemory);
    /// <summary>Dateien mit Konflikt; ohne Blöcke noch nicht als gelöst markiert.</summary>
    property Listed: TArray<TAtlasConflictFile> read FListed;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Status.Contract,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Captions,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Texts;

/// <summary>ADone in einem eigenen Schritt der Nachrichtenschleife: Eine Rückfrage darin läuft in eigener
/// Nachrichtenschleife, währenddessen kann das Modul enden, und wer das Ergebnis gerade ausliefert, wäre weg.
/// </summary>
procedure RunLater(const ADone: TProc);
var
  mDone: TProc;
begin
  mDone := ADone;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Conflicts,
    procedure
    begin
      mDone();
    end);
end;

/// <summary>Ordner der Projekte in der Projektgruppe.</summary>
function ProjectFolders: TArray<string>;
var
  mIndex: Integer;
begin
  Result := TAtlasIdeFiles.GroupProjectFiles;
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := ExtractFileDir(Result[mIndex]);
  end;
end;

{ TAtlasIdeConflictFiles }

constructor TAtlasIdeConflictFiles.Create(const AServices: TAtlasConflictServices;
  const AOnClick, AOnContext: TProc<TPoint>);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FServices := AServices;
  FOnClick := AOnClick;
  FOnContext := AOnContext;
  FWaiting := TList<TProc>.Create;
  FSeen := TStringList.Create;
end;

destructor TAtlasIdeConflictFiles.Destroy;
begin
  // Ein Ergebnis, das noch unterwegs ist, verfällt; Base hält danach keinen Klick mehr (Regel 3).
  FAlive.Kill;
  if FShown <> '' then
  begin
    SetStatus('');
  end;
  FSeen.Free;
  FWaiting.Free;
  inherited Destroy;
end;

class function TAtlasIdeConflictFiles.OpenTexts: TAtlasConflictOpenText;
var
  mBuffers: TArray<IOTAEditBuffer>;
begin
  mBuffers := TAtlasIdeFiles.ModifiedBuffers;
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    var
      mBuffer: IOTAEditBuffer;
    begin
      AText := '';
      Result := False;
      for mBuffer in mBuffers do
      begin
        if TPathKeys.Same(mBuffer.FileName, AFileName) then
        begin
          AText := TAtlasEditorBuffer.Text(mBuffer);
          Exit(True);
        end;
      end;
    end;
end;

procedure TAtlasIdeConflictFiles.Poll;
var
  mNow: UInt64;
begin
  mNow := TThread.GetTickCount64;
  if mNow < FNextPoll then
  begin
    Exit;
  end;
  FNextPoll := mNow + cPollMs;
  if (FConflicted <> nil) and (mNow >= FNextRecheck) then
  begin
    FForced := True;
  end;
  Look;
end;

procedure TAtlasIdeConflictFiles.Refresh(const ADone: TProc);
begin
  if Assigned(ADone) then
  begin
    FWaiting.Add(ADone);
  end;
  FForced := True;
  Look;
end;

procedure TAtlasIdeConflictFiles.Look;
var
  mCopies: IAtlasConflictCopies;
  mFolders: TArray<string>;
  mKnown, mLooked: TArray<TAtlasConflictCopy>;
  mForced, mFinished: Boolean;
  mAlive: IAtlasRequestAlive;
  mWaiting: TArray<TProc>;
begin
  if FBusy then
  begin
    Exit;
  end;
  FBusy := True;
  mCopies := FServices.Copies;
  mFolders := ProjectFolders;
  mKnown := FCopies;
  mForced := FForced;
  mAlive := FAlive;
  mWaiting := FWaiting.ToArray;
  if FForced then
  begin
    FNextRecheck := TThread.GetTickCount64 + cRecheckMs;
  end;
  FForced := False;
  FWaiting.Clear;
  mFinished := False;
  if not FServices.Vcs.Run(
    procedure
    begin
      mLooked := mCopies.Look(mFolders, mKnown, mForced);
      mFinished := True;
    end,
    procedure
    var
      mDone: TProc;
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      FBusy := False;
      if mFinished then
      begin
        Take(mLooked);
      end;
      Rebuild;
      for mDone in mWaiting do
      begin
        RunLater(mDone);
      end;
      if FForced then
      begin
        Look;
      end;
    end) then
  begin
    FBusy := False;
  end;
end;

procedure TAtlasIdeConflictFiles.Take(const ALooked: TArray<TAtlasConflictCopy>);
begin
  FCopies := ALooked;
  TakeConflicted(FServices.Copies.Files(ALooked));
  if FServices.Copies.AnyFailed(ALooked) then
  begin
    // Sonst liefe bei einer gesperrten Arbeitskopie alle paar Sekunden ein Prozess bis ins Zeitlimit.
    FNextPoll := TThread.GetTickCount64 + cRetryMs;
  end;
end;

procedure TAtlasIdeConflictFiles.TakeConflicted(const AConflicted: TArray<string>);
var
  mBefore: TArray<string>;
  mName: string;
  mIndex: Integer;
begin
  mBefore := FConflicted;
  FConflicted := AConflicted;
  for mName in mBefore do
  begin
    mIndex := FSeen.IndexOf(mName);
    if (mIndex >= 0) and not IsConflicted(mName) then
    begin
      FSeen.Delete(mIndex);
    end;
  end;
end;

procedure TAtlasIdeConflictFiles.Track(const AFileName: string; const ABlocks: TArray<TConflictBlock>);
var
  mSame: Boolean;
begin
  mSame := TPathKeys.Same(AFileName, FTopFile);
  FTopFile := AFileName;
  FTopBlocks := ABlocks;
  if (ABlocks <> nil) and (FSeen.IndexOf(AFileName) < 0) then
  begin
    FSeen.Add(AFileName);
  end;
  if mSame then
  begin
    // Bei jeder Änderung des Texts: ohne die übrigen Dateien.
    ShowTop;
  end
  else
  begin
    // Die Datei davor kann ungespeichert sein.
    Rebuild;
  end;
end;

procedure TAtlasIdeConflictFiles.Rebuild;
begin
  FScanned := nil;
  if FConflicted <> nil then
  begin
    FScanned := FServices.Plan.Listing(FConflicted, FServices.Scan.Find(FConflicted, OpenTexts()));
  end;
  ShowTop;
end;

procedure TAtlasIdeConflictFiles.ShowTop;
begin
  FListed := FServices.Plan.WithOpen(FScanned, FTopFile, FTopBlocks);
  ShowStatus;
end;

procedure TAtlasIdeConflictFiles.ShowStatus;
var
  mText: string;
begin
  mText := TAtlasConflictCaptions.Status(FListed, FServices.Plan.Count(FListed));
  if mText <> FShown then
  begin
    SetStatus(mText);
  end;
end;

procedure TAtlasIdeConflictFiles.SetStatus(const AText: string);
var
  mExtra: TAtlasStatusExtra;
begin
  FShown := AText;
  mExtra := Default(TAtlasStatusExtra);
  mExtra.Id := cStatusId;
  mExtra.Text := AText;
  if AText <> '' then
  begin
    mExtra.Hint := TAtlasConflictTexts.Text(TAtlasConflictTextId.StatusHint);
    mExtra.State := TAtlasStatusState.Yellow;
    if FServices.Plan.Count(FListed) > 0 then
    begin
      mExtra.State := TAtlasStatusState.Red;
    end;
    mExtra.OnClick := FOnClick;
    mExtra.OnContext := FOnContext;
  end;
  FServices.SetStatus(mExtra);
end;

function TAtlasIdeConflictFiles.IsConflicted(const AFileName: string): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in FConflicted do
  begin
    Result := Result or TPathKeys.Same(mName, AFileName);
  end;
end;

function TAtlasIdeConflictFiles.IsOutdated(const AFileName: string): Boolean;
begin
  Result := (TAtlasIdeFiles.BufferOf(AFileName) <> nil) and (FSeen.IndexOf(AFileName) < 0) and
    (FServices.Plan.Blocks(FServices.CodeEdits.CurrentText(AFileName)) = nil) and
    (FServices.Scan.Find([AFileName], nil) <> nil);
end;

function TAtlasIdeConflictFiles.OutdatedBy(const AFileName: string): string;
var
  mForm, mProject: string;
  mBuffer: IOTAEditBuffer;
begin
  Result := '';
  if IsOutdated(AFileName) then
  begin
    Exit(AFileName);
  end;
  for mForm in FServices.Plan.FormsOf(AFileName) do
  begin
    if TAtlasIdeFiles.IsFormLoaded(mForm) and (FServices.Scan.Find([mForm], nil) <> nil) then
    begin
      Result := mForm;
    end;
  end;
  mProject := FServices.Plan.ProjectFileOf(AFileName);
  mBuffer := TAtlasIdeFiles.BufferOf(AFileName);
  if (mProject <> '') and (mBuffer <> nil) and mBuffer.IsModified and
    (IsConflicted(mProject) or (FServices.Scan.Find([mProject], nil) <> nil)) then
  begin
    Result := mProject;
  end;
end;

function TAtlasIdeConflictFiles.Memory: TAtlasConflictMemory;
begin
  Result.Conflicted := FConflicted;
  Result.Seen := FSeen.ToStringArray;
end;

procedure TAtlasIdeConflictFiles.Recall(const AMemory: TAtlasConflictMemory);
begin
  FConflicted := AMemory.Conflicted;
  FSeen.AddStrings(AMemory.Seen);
end;

end.
