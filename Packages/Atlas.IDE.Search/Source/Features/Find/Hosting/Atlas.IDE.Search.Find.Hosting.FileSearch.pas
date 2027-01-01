/// <summary>Suche über mehrere Dateien: Dateien der Bereiche, Puffer lesen, Suche im eigenen Thread.</summary>
/// <remarks>
/// Suche der Atlas-Suchleiste über mehrere Dateien (#893, search.multiFile):
/// - FilesOf: Dateien der Bereiche „Offene Dateien“ (alle Module der IDE mit
///   ihren Dateien, also auch .dfm und .dpr), „Projekt“ (aktives Projekt:
///   .dpr/.dpk und seine Units mit Formularen) und „Projektgruppe“ (alle
///   Projekte der Gruppe).
/// - Start: liest im Hauptthread die Puffer aller offenen Dateien (Vorrang vor
///   der Platte, auch ungespeichert) und sucht in einem eigenen Thread
///   (TAtlasFileSearch.Run). Jede Datei mit Treffern und das Ende kommen über
///   TAtlasMainThread in den Hauptthread; die IDE bleibt bedienbar
///   (Einfrier-Wächter #501). Ein neuer Start, Cancel oder Stop beendet die
///   laufende Suche; Meldungen einer beendeten Suche fallen weg (Nummer des
///   Laufs). Stop wartet auf den Thread, ebenso die Freigabe; danach prüft
///   Eingereihtes die Marke und lässt das Objekt in Ruhe.
/// - Dateimasken (#2287): Start filtert die Dateien mit AQuery.FileMasks (Pfadmasken
///   relativ zu BaseDirOf); die ausgelassenen zählt MaskSkipped der Zusammenfassung.
/// Nur im Hauptthread aufrufen.</remarks>
unit Atlas.IDE.Search.Find.Hosting.FileSearch;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Search.Find.Contract;

type
  /// <summary>Suche in Dateien im Hintergrund, höchstens eine zugleich.</summary>
  TAtlasIdeFileSearch = class
  private type
    TWorker = class(TThread)
    private
      FSources: TArray<TAtlasSearchSource>;
      FQuery: TAtlasSearchQuery;
      FRun: Integer;
      FMaskSkipped: Integer;
      FOwner: TAtlasIdeFileSearch;
      FAlive: IAtlasRequestAlive;
    protected
      procedure Execute; override;
    public
      /// <summary>Arbeiter für den aktuellen Lauf von AOwner mit den Quellen ASources, der Suche AQuery und
      /// AMaskSkipped durch Masken ausgelassenen Dateien.</summary>
      constructor Create(AOwner: TAtlasIdeFileSearch; const ASources: TArray<TAtlasSearchSource>;
        const AQuery: TAtlasSearchQuery; AMaskSkipped: Integer);
    end;
  private
    // Gilt bis zur Freigabe; was der Thread eingereiht hat, prüft sie zuerst.
    FAlive: IAtlasRequestAlive;
    FWorker: TWorker;
    FRun: Integer;
    FOnFound: TProc<TAtlasFileHits>;
    FOnDone: TProc<TAtlasFileSearchSummary>;
    /// <summary>Treffer einer Datei aus dem Lauf ARun; ältere Läufe werden verworfen.</summary>
    procedure Found(ARun: Integer; const AHits: TAtlasFileHits);
    /// <summary>Ende des Laufs ARun mit der Zusammenfassung ASummary; ältere Läufe werden verworfen.</summary>
    procedure Done(ARun: Integer; const ASummary: TAtlasFileSearchSummary);
    /// <summary>Fertigen Thread freigeben, Rückrufe vergessen.</summary>
    procedure Finish;
  public
    /// <summary>Suche ohne laufenden Thread.</summary>
    constructor Create;
    /// <summary>Wie Stop; danach erreicht keine Meldung des Threads mehr etwas.</summary>
    destructor Destroy; override;
    /// <summary>Dateien des Bereichs; leer, wenn es keine gibt (kein Projekt).</summary>
    class function FilesOf(AScope: TAtlasSearchScope): TArray<string>; static;
    /// <summary>Basisordner für Pfadmasken: Projektgruppe (und offene Dateien) der Ordner der .groupproj, ohne
    /// Gruppe und für „Projekt“ der des aktiven Projekts (.dproj); '' ohne Projekt.</summary>
    class function BaseDirOf(AScope: TAtlasSearchScope): string; static;
    /// <summary>Text aller offenen Puffer.</summary>
    class function Buffers: TArray<TAtlasSearchSource>; static;
    /// <summary>Suche in AFiles beginnen (AFirst zuerst); False ohne durchsuchbare Datei.</summary>
    function Start(const AFiles: TArray<string>; const AFirst: string; const AQuery: TAtlasSearchQuery;
      const AOnFound: TProc<TAtlasFileHits>; const AOnDone: TProc<TAtlasFileSearchSummary>): Boolean;
    /// <summary>Laufende Suche abbrechen; das Ende meldet sie mit Cancelled.</summary>
    procedure Cancel;
    /// <summary>Abbrechen, auf den Thread warten, keine Meldungen mehr (Entladen, Einstellung aus).</summary>
    procedure Stop;
    /// <summary>Läuft gerade eine Suche über Dateien?</summary>
    function Running: Boolean;
  end;

implementation

uses
  System.IOUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Search.Find.Hosting.Services;

{ TAtlasIdeFileSearch.TWorker }

constructor TAtlasIdeFileSearch.TWorker.Create(AOwner: TAtlasIdeFileSearch;
  const ASources: TArray<TAtlasSearchSource>; const AQuery: TAtlasSearchQuery; AMaskSkipped: Integer);
begin
  FOwner := AOwner;
  FAlive := AOwner.FAlive;
  FSources := ASources;
  FMaskSkipped := AMaskSkipped;
  FQuery := AQuery;
  FRun := AOwner.FRun;
  FreeOnTerminate := False;
  inherited Create(False);
end;

procedure TAtlasIdeFileSearch.TWorker.Execute;
var
  mSummary: TAtlasFileSearchSummary;
  mRun: Integer;
  mOwner: TAtlasIdeFileSearch;
  mAlive: IAtlasRequestAlive;
begin
  try
    // Eingereihtes kann den Thread überleben: nur lokale Werte, nie Felder von Self.
    mRun := FRun;
    mOwner := FOwner;
    mAlive := FAlive;
    try
      mSummary := FindLogic.RunFiles(FSources, FQuery, FindLogic.DiskLoader(),
        function: Boolean
        begin
          Result := Terminated;
        end,
        procedure(AHits: TAtlasFileHits)
        begin
          TAtlasMainThread.Queue(TAtlasFeature.Search,
            procedure
            begin
              if mAlive.Alive then
              begin
                mOwner.Found(mRun, AHits);
              end;
            end);
        end);
    except
      on E: Exception do
      begin
        TAtlasGuard.Report(TAtlasFeature.Search, E);
        mSummary := Default(TAtlasFileSearchSummary);
        mSummary.Cancelled := True;
      end;
    end;
    mSummary.MaskSkipped := FMaskSkipped;
    TAtlasMainThread.Queue(TAtlasFeature.Search,
      procedure
      begin
        if mAlive.Alive then
        begin
          mOwner.Done(mRun, mSummary);
        end;
      end);
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Search, E);
    end;
  end;
end;

procedure AddModuleFiles(const AModule: IOTAModule; var AFiles: TArray<string>);
var
  mIndex: Integer;
begin
  if AModule = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AModule.ModuleFileCount - 1 do
  begin
    if AModule.ModuleFileEditors[mIndex] <> nil then
    begin
      AFiles := AFiles + [AModule.ModuleFileEditors[mIndex].FileName];
    end;
  end;
end;

procedure AddProject(const AProject: IOTAProject; var AFiles: TArray<string>);
var
  mIndex: Integer;
  mInfo: IOTAModuleInfo;
  mMain: string;
begin
  if AProject = nil then
  begin
    Exit;
  end;
  for mMain in TArray<string>.Create(ChangeFileExt(AProject.FileName, '.dpr'),
    ChangeFileExt(AProject.FileName, '.dpk')) do
  begin
    if TFile.Exists(mMain) then
    begin
      AFiles := AFiles + [mMain];
    end;
  end;
  for mIndex := 0 to AProject.GetModuleCount - 1 do
  begin
    mInfo := AProject.GetModule(mIndex);
    if (mInfo = nil) or (mInfo.FileName = '') then
    begin
      Continue;
    end;
    AFiles := AFiles + [mInfo.FileName];
    // Formular der Unit (Projektmodule nennen nur die .pas).
    if mInfo.FormName <> '' then
    begin
      if TFile.Exists(ChangeFileExt(mInfo.FileName, '.dfm')) then
      begin
        AFiles := AFiles + [ChangeFileExt(mInfo.FileName, '.dfm')];
      end
      else if TFile.Exists(ChangeFileExt(mInfo.FileName, '.fmx')) then
      begin
        AFiles := AFiles + [ChangeFileExt(mInfo.FileName, '.fmx')];
      end;
    end;
  end;
end;

{ TAtlasIdeFileSearch }

constructor TAtlasIdeFileSearch.Create;
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
end;

destructor TAtlasIdeFileSearch.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  Stop;
  inherited Destroy;
end;

procedure TAtlasIdeFileSearch.Found(ARun: Integer; const AHits: TAtlasFileHits);
begin
  if (ARun = FRun) and Assigned(FOnFound) then
  begin
    FOnFound(AHits);
  end;
end;

procedure TAtlasIdeFileSearch.Done(ARun: Integer; const ASummary: TAtlasFileSearchSummary);
var
  mOnDone: TProc<TAtlasFileSearchSummary>;
begin
  if ARun <> FRun then
  begin
    Exit;
  end;
  mOnDone := FOnDone;
  Finish;
  if Assigned(mOnDone) then
  begin
    mOnDone(ASummary);
  end;
end;

procedure TAtlasIdeFileSearch.Finish;
begin
  if FWorker <> nil then
  begin
    FWorker.Terminate;
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  FOnFound := nil;
  FOnDone := nil;
end;

class function TAtlasIdeFileSearch.FilesOf(AScope: TAtlasSearchScope): TArray<string>;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  case AScope of
    TAtlasSearchScope.OpenFiles:
      for mIndex := 0 to mServices.ModuleCount - 1 do
      begin
        AddModuleFiles(mServices.Modules[mIndex], Result);
      end;
    TAtlasSearchScope.Project:
      AddProject(mServices.GetActiveProject, Result);
    TAtlasSearchScope.ProjectGroup:
      begin
        mGroup := mServices.MainProjectGroup;
        if mGroup = nil then
        begin
          AddProject(mServices.GetActiveProject, Result);
        end
        else
        begin
          for mIndex := 0 to mGroup.ProjectCount - 1 do
          begin
            AddProject(mGroup.Projects[mIndex], Result);
          end;
        end;
      end;
    TAtlasSearchScope.UnitFile, TAtlasSearchScope.Method, TAtlasSearchScope.Selection,
      TAtlasSearchScope.HistoryUnit, TAtlasSearchScope.HistoryProject: ;
  end;
end;

class function TAtlasIdeFileSearch.BaseDirOf(AScope: TAtlasSearchScope): string;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mProject: IOTAProject;
  mGroupFile, mProjectFile: string;
begin
  Result := '';
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroupFile := '';
  mProjectFile := '';
  if AScope <> TAtlasSearchScope.Project then
  begin
    mGroup := mServices.MainProjectGroup;
    if mGroup <> nil then
    begin
      mGroupFile := mGroup.FileName;
    end;
  end;
  mProject := mServices.GetActiveProject;
  if mProject <> nil then
  begin
    mProjectFile := mProject.FileName;
  end;
  Result := FindLogic.BaseDirFrom(mGroupFile, mProjectFile);
end;

class function TAtlasIdeFileSearch.Buffers: TArray<TAtlasSearchSource>;
var
  mServices: IOTAModuleServices;
  mIndex, mFileIndex: Integer;
  mModule: IOTAModule;
  mBuffer: IOTAEditBuffer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ModuleCount - 1 do
  begin
    mModule := mServices.Modules[mIndex];
    if mModule = nil then
    begin
      Continue;
    end;
    for mFileIndex := 0 to mModule.ModuleFileCount - 1 do
    begin
      if Supports(mModule.ModuleFileEditors[mFileIndex], IOTAEditBuffer, mBuffer) and
        FindLogic.IsSearchable(mBuffer.FileName) then
      begin
        Result := Result + [TAtlasSearchSource.FromBuffer(mBuffer.FileName, TAtlasEditorBuffer.Text(mBuffer))];
      end;
    end;
  end;
end;

function TAtlasIdeFileSearch.Start(const AFiles: TArray<string>; const AFirst: string;
  const AQuery: TAtlasSearchQuery; const AOnFound: TProc<TAtlasFileHits>;
  const AOnDone: TProc<TAtlasFileSearchSummary>): Boolean;
var
  mSources: TArray<TAtlasSearchSource>;
  mMaskSkipped: Integer;
begin
  Stop;
  // Ungültige Masken zeigt die Leiste an; hier gelten sie als leer.
  mSources := FindLogic.MaskedSources(AFiles, Buffers, AFirst, FindLogic.MasksOrEmpty(AQuery.FileMasks),
    BaseDirOf(AQuery.Scope), mMaskSkipped);
  Result := Length(mSources) > 0;
  if not Result then
  begin
    Exit;
  end;
  Inc(FRun);
  FOnFound := AOnFound;
  FOnDone := AOnDone;
  FWorker := TWorker.Create(Self, mSources, AQuery, mMaskSkipped);
end;

procedure TAtlasIdeFileSearch.Cancel;
begin
  if FWorker <> nil then
  begin
    FWorker.Terminate;
  end;
end;

procedure TAtlasIdeFileSearch.Stop;
begin
  // Neue Nummer: Was der Thread noch einreiht, fällt weg.
  Inc(FRun);
  Finish;
end;

function TAtlasIdeFileSearch.Running: Boolean;
begin
  Result := (FWorker <> nil) and not FWorker.Finished;
end;

end.
