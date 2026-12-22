unit Atlas.ToolsApi.Files.DiffViewer.Tests;

// Eigener Betrachter für Unterschiede (#3954). Das Testprogramm läuft außerhalb der IDE: Der Test ruft den Betrachter
// wie die IDE über IOTACustomDifferenceViewer.

interface

uses
  Winapi.ActiveX,
  DUnitX.TestFramework,
  Atlas.ToolsApi.Files.DiffViewer;

type
  [TestFixture]
  TAtlasDiffViewerTests = class
  private
    FLeft: TAtlasDiffSide;
    FRight: TAtlasDiffSide;
    FCalls: Integer;
    /// <summary>Betrachter, der beide Seiten festhält; scheitert nach dem Festhalten bei AFails.</summary>
    function Info(AFails: Boolean): TAtlasDiffViewerInfo;
    /// <summary>Datenstrom mit AText in UTF-8, der wie bei der IDE am Ende steht.</summary>
    function StreamOf(const AText: string): IStream;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NamesItselfForTheIde;
    [Test]
    procedure PassesBothSidesAsText;
    [Test]
    procedure MissingCaptionFallsBackToTheFileName;
    [Test]
    procedure ReadsLongStreamsCompletely;
    [Test]
    procedure WithoutStreamTheTextIsEmpty;
    [Test]
    procedure FailureStaysInTheViewer;
    /// <summary>Scheitert der Rückruf für den Namen, bekommt die IDE die Kennung statt einer Ausnahme.</summary>
    [Test]
    procedure FailingNameFallsBackToTheIdentifier;
    /// <summary>Hält die IDE den Betrachter nach dem Lösen noch, erreicht nichts mehr das Modul.</summary>
    [Test]
    procedure DisconnectedViewerKeepsItsNameAndShowsNothing;
    [Test]
    procedure WithoutIdeNothingIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasDiffViewerTests }

procedure TAtlasDiffViewerTests.Setup;
begin
  FLeft := Default(TAtlasDiffSide);
  FRight := Default(TAtlasDiffSide);
  FCalls := 0;
end;

procedure TAtlasDiffViewerTests.TearDown;
begin
  FLeft := Default(TAtlasDiffSide);
  FRight := Default(TAtlasDiffSide);
end;

function TAtlasDiffViewerTests.Info(AFails: Boolean): TAtlasDiffViewerInfo;
begin
  Result := Default(TAtlasDiffViewerInfo);
  Result.Name := 'Atlas.Test';
  Result.DisplayName :=
    function: string
    begin
      Result := 'Atlas (Test)';
    end;
  Result.Feature := TAtlasFeature.Files;
  Result.Show :=
    procedure(const ALeft, ARight: TAtlasDiffSide)
    begin
      Inc(FCalls);
      FLeft := ALeft;
      FRight := ARight;
      if AFails then
      begin
        raise EInvalidOpException.Create('Test');
      end;
    end;
end;

function TAtlasDiffViewerTests.StreamOf(const AText: string): IStream;
var
  mStream: TBytesStream;
begin
  mStream := TBytesStream.Create(TEncoding.UTF8.GetBytes(AText));
  mStream.Position := mStream.Size;
  Result := TStreamAdapter.Create(mStream, soOwned) as IStream;
end;

procedure TAtlasDiffViewerTests.NamesItselfForTheIde;
var
  mViewer: IOTACustomDifferenceViewer;
begin
  mViewer := TAtlasIdeDiffViewer.New(Info(False));
  Assert.AreEqual('Atlas.Test', mViewer.Name);
  Assert.AreEqual('Atlas (Test)', mViewer.DisplayName);
end;

procedure TAtlasDiffViewerTests.PassesBothSidesAsText;
var
  mViewer: IOTACustomDifferenceViewer;
begin
  mViewer := TAtlasIdeDiffViewer.New(Info(False));
  mViewer.ShowDifference(StreamOf('größer'), StreamOf('kleiner'), 'r1482', 'Lokal', 'C:\P\Alt.pas', 'C:\P\Neu.pas',
    Default(TOTADiffFlag), Default(TOTADiffFlag));
  Assert.AreEqual(1, FCalls);
  Assert.AreEqual('größer', FLeft.Text);
  Assert.AreEqual('r1482', FLeft.Caption);
  Assert.AreEqual('C:\P\Alt.pas', FLeft.FileName);
  Assert.AreEqual('kleiner', FRight.Text);
  Assert.AreEqual('Lokal', FRight.Caption);
  Assert.AreEqual('C:\P\Neu.pas', FRight.FileName);
end;

procedure TAtlasDiffViewerTests.MissingCaptionFallsBackToTheFileName;
var
  mViewer: IOTACustomDifferenceViewer;
begin
  mViewer := TAtlasIdeDiffViewer.New(Info(False));
  mViewer.ShowDifference(StreamOf(''), StreamOf(''), '', '', 'C:\P\Alt.pas', '', Default(TOTADiffFlag),
    Default(TOTADiffFlag));
  Assert.AreEqual('Alt.pas', FLeft.Caption);
  Assert.AreEqual('', FRight.Caption);
end;

procedure TAtlasDiffViewerTests.ReadsLongStreamsCompletely;
const
  cLength = 200000;
var
  mText: string;
begin
  mText := StringOfChar(Char('x'), cLength) + 'ä';
  Assert.IsTrue(TAtlasIdeDiffViewer.ReadText(StreamOf(mText)) = mText);
end;

procedure TAtlasDiffViewerTests.WithoutStreamTheTextIsEmpty;
begin
  Assert.AreEqual('', TAtlasIdeDiffViewer.ReadText(nil));
end;

procedure TAtlasDiffViewerTests.FailureStaysInTheViewer;
var
  mViewer: IOTACustomDifferenceViewer;
begin
  mViewer := TAtlasIdeDiffViewer.New(Info(True));
  mViewer.ShowDifference(StreamOf('a'), StreamOf('b'), '', '', '', '', Default(TOTADiffFlag), Default(TOTADiffFlag));
  Assert.AreEqual(1, FCalls);
end;

procedure TAtlasDiffViewerTests.FailingNameFallsBackToTheIdentifier;
var
  mInfo: TAtlasDiffViewerInfo;
  mViewer: IOTACustomDifferenceViewer;
begin
  mInfo := Info(False);
  mInfo.DisplayName :=
    function: string
    begin
      raise EInvalidOpException.Create('Name');
    end;
  mViewer := TAtlasIdeDiffViewer.New(mInfo);
  Assert.AreEqual(mInfo.Name, mViewer.DisplayName);
end;

procedure TAtlasDiffViewerTests.DisconnectedViewerKeepsItsNameAndShowsNothing;
var
  mInfo: TAtlasDiffViewerInfo;
  mNames: Integer;
  mViewer: IOTACustomDifferenceViewer;
begin
  mInfo := Info(False);
  mNames := 0;
  mInfo.DisplayName :=
    function: string
    begin
      Inc(mNames);
      Result := 'Atlas (Test)';
    end;
  mViewer := TAtlasIdeDiffViewer.New(mInfo);
  TAtlasIdeDiffViewer.Disconnect(mViewer);
  mNames := 0;
  Assert.AreEqual('Atlas (Test)', mViewer.DisplayName);
  Assert.AreEqual(0, mNames, 'der Rückruf gehört dem entladenen Modul');
  mViewer.ShowDifference(StreamOf('a'), StreamOf('b'), '', '', '', '', Default(TOTADiffFlag), Default(TOTADiffFlag));
  Assert.AreEqual(0, FCalls);
end;

procedure TAtlasDiffViewerTests.WithoutIdeNothingIsRegistered;
begin
  Assert.IsNull(TAtlasIdeDiffViewer.Register(Info(False)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDiffViewerTests);

end.
