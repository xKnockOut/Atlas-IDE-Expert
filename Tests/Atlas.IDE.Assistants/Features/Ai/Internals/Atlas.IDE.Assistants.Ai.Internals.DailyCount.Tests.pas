/// <summary>Tests zum Tageszähler der KI-Anfragen und seiner Datei.</summary>
/// <remarks>
/// Unter Windows zeigt %LOCALAPPDATA% für die Dauer eines Tests auf einen eigenen Ordner. Anderswo lässt sich die
/// Umgebung des Prozesses nicht umstellen; dort legt Setup die vorhandene Datei beiseite, TearDown stellt sie
/// zurück.</remarks>
unit Atlas.IDE.Assistants.Ai.Internals.DailyCount.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasIdeAiDailyCount.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasIdeAiDailyCountTests = class
  private
    /// <summary>Eigener Ordner anstelle von %LOCALAPPDATA%.</summary>
    FFolder: string;
    /// <summary>%LOCALAPPDATA% vor dem Test.</summary>
    FLocalAppData: string;
    /// <summary>Inhalt der Dateien vor dem Test; nil ohne Datei.</summary>
    FBefore: TArray<TBytes>;
    /// <summary>Datei des Zählers und die beiseitegelegte daneben.</summary>
    class function Files: TArray<string>; static;
    /// <summary>Schreibt AText als Datei des Zählers.</summary>
    procedure Put(const AText: string);
  public
    /// <summary>Ohne Datei beginnen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Vorigen Stand zurückstellen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gezählt wird bis zur Grenze; eine abgelehnte Anfrage zählt nicht.</summary>
    [Test]
    procedure CountsUpToTheLimit;
    /// <summary>Der Zähler eines früheren Tags gilt heute nicht mehr.</summary>
    [Test]
    procedure NewDayStartsAtZero;
    /// <summary>Eine zweite IDE zählt in dieselbe Datei: Jede Anfrage liest den Stand neu.</summary>
    [Test]
    procedure OtherProcessCountsToo;
    /// <summary>Unbrauchbarer Inhalt liegt danach daneben, gezählt wird ab eins.</summary>
    [Test]
    procedure BrokenFileIsSetAside;
    /// <summary>Lässt sich die Datei nicht schreiben, geht die Anfrage trotzdem hinaus.</summary>
    [Test]
    procedure UnwritableFileDoesNotBlock;
  end;

implementation

uses
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  {$ENDIF}
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.Tests.TempFolder,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Assistants.Ai.Internals.DailyCount;

{ TAtlasIdeAiDailyCountTests }

class function TAtlasIdeAiDailyCountTests.Files: TArray<string>;
begin
  Result := TArray<string>.Create(TAtlasIdeAiDailyCount.CountFile,
    TAtlasIdeAiDailyCount.CountFile + TAtlasDataFile.cDefectExtension);
end;

procedure TAtlasIdeAiDailyCountTests.Setup;
var
  mIndex: Integer;
begin
  FLocalAppData := TAppData.Local;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasDailyCount' + TGUID.NewGuid.ToString);
  ForceDirectories(FFolder);
  {$IFDEF MSWINDOWS}
  Winapi.Windows.SetEnvironmentVariable('LOCALAPPDATA', PChar(FFolder));
  {$ENDIF}
  SetLength(FBefore, Length(Files));
  for mIndex := 0 to High(Files) do
  begin
    FBefore[mIndex] := nil;
    if TFile.Exists(Files[mIndex]) then
    begin
      FBefore[mIndex] := TFile.ReadAllBytes(Files[mIndex]);
      TFile.Delete(Files[mIndex]);
    end;
  end;
end;

procedure TAtlasIdeAiDailyCountTests.TearDown;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FBefore) do
  begin
    if TFile.Exists(Files[mIndex]) then
    begin
      TFile.Delete(Files[mIndex]);
    end;
    if FBefore[mIndex] <> nil then
    begin
      TFile.WriteAllBytes(Files[mIndex], FBefore[mIndex]);
    end;
  end;
  FBefore := nil;
  {$IFDEF MSWINDOWS}
  Winapi.Windows.SetEnvironmentVariable('LOCALAPPDATA', PChar(FLocalAppData));
  {$ENDIF}
  FLocalAppData := '';
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasIdeAiDailyCountTests.Put(const AText: string);
begin
  ForceDirectories(ExtractFilePath(TAtlasIdeAiDailyCount.CountFile));
  TFile.WriteAllText(TAtlasIdeAiDailyCount.CountFile, AText);
end;

procedure TAtlasIdeAiDailyCountTests.CountsUpToTheLimit;
begin
  Assert.AreEqual(0, TAtlasIdeAiDailyCount.Today, 'noch keine Datei');
  Assert.IsFalse(TFile.Exists(TAtlasIdeAiDailyCount.CountFile), 'Nachsehen legt keine an');
  Assert.IsTrue(TAtlasIdeAiDailyCount.TryTake(2));
  Assert.IsTrue(TAtlasIdeAiDailyCount.TryTake(2));
  Assert.IsFalse(TAtlasIdeAiDailyCount.TryTake(2), 'Grenze erreicht');
  Assert.AreEqual(2, TAtlasIdeAiDailyCount.Today);
  Assert.IsTrue(TAtlasIdeAiDailyCount.TryTake(3), 'höhere Grenze gilt sofort');
  Assert.AreEqual(3, TAtlasIdeAiDailyCount.Today);
end;

procedure TAtlasIdeAiDailyCountTests.NewDayStartsAtZero;
begin
  Put('{"day":"2020-01-31","count":99}');
  Assert.AreEqual(0, TAtlasIdeAiDailyCount.Today);
  Assert.IsTrue(TAtlasIdeAiDailyCount.TryTake(1));
  Assert.AreEqual(1, TAtlasIdeAiDailyCount.Today);
end;

procedure TAtlasIdeAiDailyCountTests.OtherProcessCountsToo;
begin
  Put('{"day":"' + FormatDateTime('yyyy"-"mm"-"dd', Date) + '","count":7}');
  Assert.AreEqual(7, TAtlasIdeAiDailyCount.Today);
  Assert.IsFalse(TAtlasIdeAiDailyCount.TryTake(7));
  Assert.IsTrue(TAtlasIdeAiDailyCount.TryTake(8));
  Assert.AreEqual(8, TAtlasIdeAiDailyCount.Today);
end;

procedure TAtlasIdeAiDailyCountTests.BrokenFileIsSetAside;
begin
  Put('kein json');
  Assert.IsTrue(TAtlasIdeAiDailyCount.TryTake(1));
  Assert.AreEqual(1, TAtlasIdeAiDailyCount.Today);
  Assert.AreEqual('kein json', TFile.ReadAllText(Files[1]));
end;

procedure TAtlasIdeAiDailyCountTests.UnwritableFileDoesNotBlock;
begin
  // Ein Ordner gleichen Namens: Lesen findet keine Datei, Schreiben scheitert.
  ForceDirectories(TAtlasIdeAiDailyCount.CountFile);
  try
    Assert.IsTrue(TAtlasIdeAiDailyCount.TryTake(1));
    Assert.AreEqual(0, TAtlasIdeAiDailyCount.Today);
  finally
    TDirectory.Delete(TAtlasIdeAiDailyCount.CountFile);
    TAtlasDataFile.ForgetReports;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeAiDailyCountTests);

end.
