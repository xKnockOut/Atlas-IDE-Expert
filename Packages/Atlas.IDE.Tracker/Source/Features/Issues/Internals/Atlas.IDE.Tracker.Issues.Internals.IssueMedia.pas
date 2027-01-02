/// <summary>Bilder und Anhänge im Fenster „Atlas-Issue“: Bilder im Hintergrund, Anhänge öffnen.</summary>
/// <remarks>
/// Bilder und Anhänge im Fenster „Atlas-Issue“ (#1264):
/// - Bilder: nur vom Server des Tokens (TAtlasIssuePreview.MayLoad), im
///   Hintergrund über IAtlasCiDownload, höchstens cMaxImages je Anforderung. Was nicht kam oder unlesbar
///   ist, fragt erst „Aktualisieren“ bzw. ein erneutes Öffnen wieder ab.
/// - Anhänge: Doppelklick lädt nach %TEMP%\Atlas\issues\&lt;Kennung&gt;\ und öffnet
///   mit dem zugeordneten Programm; ausführbare Dateien zeigt Atlas nur im
///   Explorer. Dateien anderer Server (GitHub) öffnen im Browser.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueMedia;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext;

type
  TAtlasIdeIssueMedia = class
  public const
    cMaxImages = 10;
  private
    FContext: TAtlasIdeIssueContext;
    FThread: TThread;
    FCancel: IAtlasCiCancel;
    /// <summary>Adressen, deren Bild zum Stand FFailedAt fehlt oder unlesbar ist.</summary>
    FFailed: TArray<string>;
    /// <summary>Generation des Kontexts, zu der FFailed gehört.</summary>
    FFailedAt: Integer;
  public
    /// <summary>Bilder und Anhänge über den Kontext AContext.</summary>
    constructor Create(AContext: TAtlasIdeIssueContext);
    /// <summary>Bilder zu AUrls des gezeigten Issues laden (nach ShowDetails).</summary>
    procedure LoadImages(const AUrls: TArray<string>);
    /// <summary>Anhang laden und öffnen bzw. im Browser zeigen.</summary>
    procedure OpenAttachment(const AAttachment: TAtlasTrackerAttachment);
    /// <summary>Laufendes Laden der Bilder abbrechen.</summary>
    procedure Cancel;
    /// <summary>Thread der Bilder dem Kontext zum Aufräumen geben.</summary>
    procedure Retire;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  System.IOUtils,
  System.StrUtils,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Internals.CiCancels;

const
  /// <summary>Anhänge laden länger als eine Abfrage: das Zeitlimit der Vorschau mal diesen Faktor.</summary>
  cDownloadTimeoutFactor = 3;

/// <summary>Höchstens cMaxImages Adressen vom Server des Tokens, ohne Doppelte und ohne AFailed.</summary>
function LoadableUrls(const AUrls: TArray<string>; const AServer: string;
  const AFailed: TArray<string>): TArray<string>;
var
  mUrl: string;
begin
  Result := nil;
  for mUrl in AUrls do
  begin
    if TAtlasIssuePreview.MayLoad(mUrl, AServer) and (Length(Result) < TAtlasIdeIssueMedia.cMaxImages) and
      (IndexText(mUrl, Result) < 0) and (IndexStr(mUrl, AFailed) < 0) then
    begin
      Result := Result + [mUrl];
    end;
  end;
end;

/// <summary>Bild ABytes zu AUrl zeigen; ohne Inhalt oder unlesbar als gescheitert merken.</summary>
procedure ImageLoaded(AOwner: TAtlasIdeIssueMedia; AGeneration: Integer; const AUrl: string; const ABytes: TBytes);
var
  mView: IAtlasIssueView;
begin
  mView := AOwner.FContext.View;
  if not AOwner.FContext.Started or (AGeneration <> AOwner.FContext.Generation) or (mView = nil) then
  begin
    Exit;
  end;
  // Unlesbares bleibt ein Link (die Ansicht liest PNG, JPEG, GIF, BMP und TIFF).
  if (Length(ABytes) = 0) or not mView.SetImage(AUrl, ABytes) then
  begin
    AOwner.FFailed := AOwner.FFailed + [AUrl];
  end;
end;

/// <summary>Ein Bild laden; False = abgebrochen (keine weiteren).</summary>
function DownloadImage(const ADownload: IAtlasCiDownload; const AUrl: string; out ABytes: TBytes): Boolean;
var
  mStatus: Integer;
  mError: TAtlasCiFetchError;
begin
  Result := True;
  ABytes := nil;
  try
    if not ADownload.GetBytes(AUrl, TAtlasIssuePreview.cTimeoutMs, TAtlasIssuePreview.cMaxImageBytes, mStatus, ABytes,
      mError) then
    begin
      Result := mError <> TAtlasCiFetchError.Cancelled;
      ABytes := nil;
    end
    else if mStatus <> TAtlasHttpStatus.cOk then
    begin
      ABytes := nil;
    end;
  except
    on E: Exception do
    begin
      ABytes := nil;
      TAtlasGuard.Log('Issue-Vorschau: Bild nicht geladen, ' + E.ClassName); // german-ok Protokoll
    end;
  end;
end;

/// <summary>Geladenes Bild (ohne Inhalt: gescheitert) im Hauptthread an den Frame; eigene Routine je Bild.</summary>
procedure QueueImage(AOwner: TAtlasIdeIssueMedia; const AKeep: IInterface; AGeneration: Integer; const AUrl: string;
  const ABytes: TBytes);
var
  mKeep: IInterface;
begin
  mKeep := AKeep;
  TAtlasMainThread.Queue(TAtlasFeature.Tracker,
    procedure
    begin
      if mKeep <> nil then
      begin
        ImageLoaded(AOwner, AGeneration, AUrl, ABytes);
      end;
    end);
end;

procedure StartImages(AOwner: TAtlasIdeIssueMedia; const AUrls: TArray<string>; const ADownload: IAtlasCiDownload);
var
  mKeep: IInterface;
  mDownload: IAtlasCiDownload;
  mGeneration: Integer;
begin
  mKeep := AOwner.FContext.Keep;
  mDownload := ADownload;
  mGeneration := AOwner.FContext.Generation;
  AOwner.FThread := TThread.CreateAnonymousThread(
    procedure
    var
      mUrl: string;
      mBytes: TBytes;
    begin
      for mUrl in AUrls do
      begin
        if TAtlasShutdown.Signalled or not DownloadImage(mDownload, mUrl, mBytes) then
        begin
          Exit;
        end;
        QueueImage(AOwner, mKeep, mGeneration, mUrl, mBytes);
      end;
      mDownload := nil;
    end);
  AOwner.FThread.FreeOnTerminate := False;
  AOwner.FThread.Start;
end;

procedure AttachmentLoaded(AOwner: TAtlasIdeIssueMedia; const AFileName: string; ASucceeded: Boolean;
  const AName: string);
var
  mView: IAtlasIssueView;
begin
  AOwner.FContext.ReleaseThreads(False);
  if not AOwner.FContext.Started then
  begin
    Exit;
  end;
  if ASucceeded then
  begin
    // Ausführbares nie starten: im Explorer zeigen.
    TAtlasIssuePreview.OpenDownloaded(AOwner.FContext.Environment.Shell, AFileName);
    Exit;
  end;
  mView := AOwner.FContext.View;
  if mView <> nil then
  begin
    mView.ShowError(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssuePreviewAttachmentFailed, [AName]),
      TAtlasIssueFix.None);
  end;
end;

/// <summary>Anhang im Hintergrund nach AFile laden; danach AttachmentLoaded im Hauptthread.</summary>
procedure StartAttachment(AOwner: TAtlasIdeIssueMedia; const ADownload: IAtlasCiDownload; const AUrl, AFile,
  AName: string);
var
  mKeep: IInterface;
  mDownload: IAtlasCiDownload;
begin
  mKeep := AOwner.FContext.Keep;
  mDownload := ADownload;
  AOwner.FContext.Run(TThread.CreateAnonymousThread(
    procedure
    var
      mStatus: Integer;
      mBytes: TBytes;
      mError: TAtlasCiFetchError;
      mOk: Boolean;
    begin
      mOk := False;
      try
        if mDownload.GetBytes(AUrl, TAtlasIssuePreview.cTimeoutMs * cDownloadTimeoutFactor,
          TAtlasIssuePreview.cMaxAttachmentBytes, mStatus, mBytes, mError) and (mStatus = TAtlasHttpStatus.cOk) then
        begin
          ForceDirectories(ExtractFileDir(AFile));
          TFile.WriteAllBytes(AFile, mBytes);
          mOk := True;
        end;
      except
        on E: Exception do
        begin
          mOk := False;
          TAtlasGuard.Log('Issue-Vorschau: Anhang nicht gespeichert, ' + E.ClassName); // german-ok Protokoll
        end;
      end;
      mDownload := nil;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if mKeep <> nil then
          begin
            AttachmentLoaded(AOwner, AFile, mOk, AName);
          end;
        end);
    end));
end;

{ TAtlasIdeIssueMedia }

constructor TAtlasIdeIssueMedia.Create(AContext: TAtlasIdeIssueContext);
begin
  inherited Create;
  FContext := AContext;
end;

procedure TAtlasIdeIssueMedia.LoadImages(const AUrls: TArray<string>);
var
  mProvider: IAtlasTrackerProvider;
  mTransport: IAtlasCiTransport;
  mDownload: IAtlasCiDownload;
  mUrls: TArray<string>;
begin
  if not FContext.Started or not FContext.HasCurrent or not FContext.CanTransport then
  begin
    Exit;
  end;
  Cancel;
  Retire;
  FContext.ReleaseThreads(False);
  mProvider := FContext.ProviderOf(FContext.Current.Target);
  if mProvider = nil then
  begin
    Exit;
  end;
  if FFailedAt <> FContext.Generation then
  begin
    FFailedAt := FContext.Generation;
    FFailed := nil;
  end;
  // Nur Bilder vom Server, an den das Token geht; alles andere bleibt ein Link.
  mUrls := LoadableUrls(AUrls, mProvider.ApiServer(FContext.Current.Target), FFailed);
  if Length(mUrls) = 0 then
  begin
    Exit;
  end;
  mTransport := FContext.TransportOf(mProvider, FContext.Current.Target);
  if Supports(mTransport, IAtlasCiDownload, mDownload) then
  begin
    if not Supports(mTransport, IAtlasCiCancel, FCancel) then
    begin
      FCancel := nil;
    end;
    StartImages(Self, mUrls, mDownload);
  end;
end;

procedure TAtlasIdeIssueMedia.OpenAttachment(const AAttachment: TAtlasTrackerAttachment);
var
  mProvider: IAtlasTrackerProvider;
  mDownload: IAtlasCiDownload;
  mFolder, mUrl: string;
begin
  mProvider := nil;
  if FContext.Started and FContext.HasCurrent then
  begin
    mProvider := FContext.ProviderOf(FContext.Current.Target);
  end;
  if mProvider = nil then
  begin
    Exit;
  end;
  mUrl := AAttachment.Url;
  // Dateien anderer Server (GitHub) bzw. ohne Token: im Browser.
  if AAttachment.External or not TAtlasIssuePreview.MayLoad(mUrl, mProvider.ApiServer(FContext.Current.Target)) or
    not FContext.CanTransport then
  begin
    TAtlasIssuePreview.Browse(FContext.Environment.Shell, mUrl);
    Exit;
  end;
  if Supports(FContext.TransportOf(mProvider, FContext.Current.Target), IAtlasCiDownload, mDownload) then
  begin
    mFolder := TPath.Combine(TPath.Combine(TPath.Combine(TPath.GetTempPath, 'Atlas'), 'issues'),
      TAtlasTrackerIssueCache.SafeName(FContext.Current.Key));
    StartAttachment(Self, mDownload, mUrl,
      TPath.Combine(mFolder, TAtlasAttachFile.SafeFileName(AAttachment.Name)),
      TAtlasAttachFile.SafeFileName(AAttachment.Name));
  end;
end;

procedure TAtlasIdeIssueMedia.Cancel;
begin
  TAtlasCiCancels.Cancel(FCancel);
end;

procedure TAtlasIdeIssueMedia.Retire;
begin
  FContext.Retire(FThread);
  FThread := nil;
end;

end.
