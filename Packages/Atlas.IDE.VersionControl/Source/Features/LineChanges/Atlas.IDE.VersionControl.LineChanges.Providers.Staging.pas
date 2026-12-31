/// <summary>Stellt „Block stagen“ als IAtlasLineStaging für die Änderungsmarken bereit.</summary>
/// <remarks>
/// „Block stagen“ (#898): liest die Datei aus dem Staging-Bereich (IAtlasVcsStaging, nur Git), rechnet den Patch für
/// genau den einen Block (TAtlasHunkStaging) und gibt ihn an git. Die Codepage einer Datei ohne BOM kommt aus der
/// atlas.json des Projekts wie beim Lesen von der Platte, es sei denn, git legt die Datei anders ab als auf der Platte
/// (IAtlasVcsStaging.StagedForm). Ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Providers.Staging;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Staging;

type
  /// <summary>Staging-Bereich der Arbeitskopie für die Änderungsmarken.</summary>
  TAtlasLineStagingProvider = class(TInterfacedObject, IAtlasLineStaging)
  private
    FEnabled: TFunc<Boolean>;
    /// <summary>Hält das Aufnehmen zweier Blöcke auseinander.</summary>
    FLock: TObject;
  public
    /// <summary>AEnabled: Ist „Block stagen“ eingeschaltet (Hauptthread)?</summary>
    constructor Create(const AEnabled: TFunc<Boolean>);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    function Marker(const AVcs: IAtlasVersionControl): string;
    /// <inheritdoc/>
    function StagedContent(const AVcs: IAtlasVersionControl; const AFileName: string;
      out AContent: TBytes): Boolean;
    /// <inheritdoc/>
    function Stage(const AVcs: IAtlasVersionControl; const AFileName: string; const ADiff: TAtlasLineDiff;
      AChange: Integer): TAtlasStageOutcome;
  end;

implementation

uses
  Atlas.Text.Locked,
  Atlas.VersionControl.Repository.Contract.Staging,
  Atlas.VersionControl.Repository.Detection,
  Atlas.IDE.VersionControl.LineChanges.Internals.Staging,
  Atlas.Plugin.Files.EncodingDefault,
  Atlas.Plugin.Files.TextFile;

const
  /// <summary>Ergebnis, wenn der Patch steht (dann entscheidet git), schon alles da ist oder die Kodierung nicht
  /// reicht.</summary>
  cOutcomes: array[TAtlasStageFit] of TAtlasStageOutcome = (TAtlasStageOutcome.Failed, TAtlasStageOutcome.UpToDate,
    TAtlasStageOutcome.Unencodable, TAtlasStageOutcome.Mixed);

{ TAtlasLineStagingProvider }

constructor TAtlasLineStagingProvider.Create(const AEnabled: TFunc<Boolean>);
begin
  inherited Create;
  FEnabled := AEnabled;
  FLock := TAtlasSharedLock.New;
end;

destructor TAtlasLineStagingProvider.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TAtlasLineStagingProvider.Enabled: Boolean;
begin
  Result := FEnabled();
end;

function TAtlasLineStagingProvider.Marker(const AVcs: IAtlasVersionControl): string;
var
  mStaging: IAtlasVcsStaging;
begin
  Result := '';
  if Supports(AVcs, IAtlasVcsStaging, mStaging) then
  begin
    Result := mStaging.StagingMarker;
  end;
end;

function TAtlasLineStagingProvider.StagedContent(const AVcs: IAtlasVersionControl; const AFileName: string;
  out AContent: TBytes): Boolean;
var
  mStaging: IAtlasVcsStaging;
begin
  AContent := nil;
  Result := Supports(AVcs, IAtlasVcsStaging, mStaging) and
    (mStaging.StagedContent(AFileName, AContent) = TAtlasVcsOutcome.Ok);
end;

function TAtlasLineStagingProvider.Stage(const AVcs: IAtlasVersionControl; const AFileName: string;
  const ADiff: TAtlasLineDiff; AChange: Integer): TAtlasStageOutcome;
var
  mPath: string;
  mStaged, mPatch: TBytes;
  mStaging: IAtlasVcsStaging;
  mForm: TAtlasVcsStagedForm;
  mDiff: TAtlasLineDiff;
  mCodePage: Integer;
begin
  Result := TAtlasStageOutcome.Failed;
  if not TAtlasVcsDetection.RelativePath(AVcs.WorkingCopy.Root, AFileName, mPath) or
    not Supports(AVcs, IAtlasVcsStaging, mStaging) then
  begin
    Exit;
  end;
  // Lesen, Rechnen und Schreiben gehören zusammen: Zwei schnelle Klicks laufen sonst nebeneinander.
  TMonitor.Enter(FLock);
  try
    if StagedContent(AVcs, AFileName, mStaged) then
    begin
      mForm := mStaging.StagedForm(AFileName);
      mCodePage := TAtlasEncodingDefault.CodePageFor(AFileName);
      if mForm.Utf8 then
      begin
        mCodePage := TAtlasTextFile.cUtf8CodePage;
      end;
      mDiff := ADiff;
      if mForm.LineFeeds then
      begin
        mDiff.LineBreak := #10;
      end;
      Result := cOutcomes[TAtlasHunkStaging.Patch(mPath, mStaged, mCodePage, mDiff, AChange, mPatch)];
      if (mPatch <> nil) and (mStaging.StagePatch(mPatch) = TAtlasVcsOutcome.Ok) then
      begin
        Result := TAtlasStageOutcome.Staged;
      end;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
