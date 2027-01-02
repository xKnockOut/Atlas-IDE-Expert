/// <summary>Tests zu den Bildern im Fenster „Atlas-Issue“ (Atlas.IDE.Tracker.Issues.Internals.IssueMedia).</summary>
/// <remarks>Fenster und Transport sind Ersatz im Speicher. Geladen wird in einem Thread; Settle wartet ihn ab und stellt
/// seine Antworten zu.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueMedia.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Internals.IssueMedia;

type
  /// <summary>Transport, der jede Bildadresse merkt; Adressen mit „fehlt“ gibt es nicht (404), der Rest liefert Bytes.
  /// </summary>
  TImageTransport = class(TNoReadTransport, IAtlasCiDownload)
  private
    /// <summary>Geladene Adressen, jede mit „|“ am Ende; der Thread schreibt.</summary>
    FAsked: string;
  public
    /// <inheritdoc/>
    function GetBytes(const AUrl: string; ATimeoutMs, AMaxBytes: Integer; out AStatus: Integer; out ABytes: TBytes;
      out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Inhalt des Fensters, der Bilder mit „unlesbar“ in der Adresse nicht annimmt.</summary>
  TImageView = class(TFakeIssueView, IAtlasIssueView)
  private
    /// <summary>Gesetzte Bilder, jedes mit „|“ am Ende.</summary>
    FShown: string;
  public
    /// <inheritdoc/>
    function SetImage(const AUrl: string; const AData: TBytes): Boolean;
  end;

  /// <summary>Tests von TAtlasIdeIssueMedia.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueMediaTests = class
  private
    /// <summary>Hält die Rückrufe am Leben, wie die Vorschau.</summary>
    FKeep: IInterface;
    FContext: TAtlasIdeIssueContext;
    /// <summary>Prüfling.</summary>
    FMedia: TAtlasIdeIssueMedia;
    /// <summary>Antworten des Servers; FTransportRef hält sie.</summary>
    FTransport: TImageTransport;
    /// <summary>Hält FTransport.</summary>
    FTransportRef: IAtlasCiTransport;
    /// <summary>Inhalt des Fensters; FViewRef hält ihn.</summary>
    FView: TImageView;
    /// <summary>Hält FView.</summary>
    FViewRef: IAtlasIssueView;
    /// <summary>Lädt die Bilder ANames vom Server des Trackers und stellt die Antworten zu; liefert die Namen der
    /// abgefragten.</summary>
    function Load(const ANames: TArray<string>): string;
  public
    /// <summary>Offenes Fenster mit ATL-12, angemeldet.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Nimmt Fenster und Kontext zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ein Bild, das es nicht gibt oder das unlesbar ist, fragt das Fenster beim nächsten Zeigen nicht wieder ab;
    /// „Aktualisieren“ versucht es neu (#4333).</summary>
    [Test]
    procedure FailedImageIsAskedOnce;
    /// <summary>Scheiterten so viele Bilder, wie Atlas auf einmal lädt, kommen danach die übrigen an die Reihe.</summary>
    [Test]
    procedure FailedImagesLeaveRoomForTheRest;
  end;

implementation

uses
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  /// <summary>Ordner der Bilder auf dem Server des Trackers.</summary>
  cFolder = 'https://beispiel.youtrack.cloud/api/files/';

{ TImageTransport }

function TImageTransport.GetBytes(const AUrl: string; ATimeoutMs, AMaxBytes: Integer; out AStatus: Integer;
  out ABytes: TBytes; out AError: TAtlasCiFetchError): Boolean;
begin
  FAsked := FAsked + AUrl.Replace(cFolder, '') + '|';
  AError := TAtlasCiFetchError.None;
  ABytes := TBytes.Create(1);
  AStatus := TAtlasHttpStatus.cOk;
  if AUrl.Contains('fehlt') then
  begin
    AStatus := TAtlasHttpStatus.cNotFound;
  end;
  Result := True;
end;

{ TImageView }

function TImageView.SetImage(const AUrl: string; const AData: TBytes): Boolean;
begin
  Result := not AUrl.Contains('unlesbar');
  if Result then
  begin
    FShown := FShown + AUrl.Replace(cFolder, '') + '|';
  end;
end;

{ TAtlasIdeIssueMediaTests }

procedure TAtlasIdeIssueMediaTests.Setup;
begin
  FTransport := TImageTransport.Create;
  FTransportRef := FTransport;
  FView := TImageView.Create;
  FViewRef := FView;
  UseIssueView(FViewRef);
  FKeep := TInterfacedObject.Create;
  FContext := TAtlasIdeIssueContext.Create(FKeep as TInterfacedObject,
    function(const AProvider: string): IAtlasTrackerProvider
    begin
      Result := TAtlasYouTrackTracker.Create;
    end,
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FTransportRef;
    end, '', TTrackerTestEnvironment.Current);
  FContext.Start;
  FMedia := TAtlasIdeIssueMedia.Create(FContext);
  FContext.Select(TAtlasIssueHistoryEntry.Create(YouTrackTarget, 'ATL-12'));
end;

procedure TAtlasIdeIssueMediaTests.TearDown;
begin
  FMedia.Retire;
  FContext.ReleaseThreads(True);
  CheckSynchronize;
  FreeAndNil(FMedia);
  FreeAndNil(FContext);
  FKeep := nil;
  FTransport := nil;
  FTransportRef := nil;
  FView := nil;
  FViewRef := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
end;

function TAtlasIdeIssueMediaTests.Load(const ANames: TArray<string>): string;
var
  mUrls: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mUrls, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    mUrls[mIndex] := cFolder + ANames[mIndex];
  end;
  FTransport.FAsked := '';
  FMedia.LoadImages(mUrls);
  FMedia.Retire;
  FContext.ReleaseThreads(True);
  CheckSynchronize;
  Result := FTransport.FAsked;
end;

procedure TAtlasIdeIssueMediaTests.FailedImageIsAskedOnce;
begin
  Assert.AreEqual('fehlt.png|unlesbar.png|gut.png|', Load(['fehlt.png', 'unlesbar.png', 'gut.png']));
  Assert.AreEqual('gut.png|', FView.FShown);
  Assert.AreEqual('', Load(['fehlt.png', 'unlesbar.png']), 'Fenster erneut gezeigt');
  Assert.AreEqual('gut.png|', Load(['fehlt.png', 'gut.png']), 'ein anderes Bild lädt weiter');
  FContext.Select(FContext.Current);
  Assert.AreEqual('fehlt.png|', Load(['fehlt.png']), 'Aktualisieren');
end;

procedure TAtlasIdeIssueMediaTests.FailedImagesLeaveRoomForTheRest;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mNames, TAtlasIdeIssueMedia.cMaxImages + 1);
  for mIndex := 0 to High(mNames) do
  begin
    mNames[mIndex] := Format('fehlt%d.png', [mIndex]);
  end;
  mNames[High(mNames)] := 'gut.png';
  Assert.IsFalse(Load(mNames).Contains('gut.png'), 'über der Grenze');
  Assert.AreEqual('gut.png|', Load(mNames));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueMediaTests);

end.
