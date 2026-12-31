/// <summary>Tests für den Zugriff der Karte „Atlas entdecken“ auf Tipps, Beispiele und Zählung (#757).</summary>
unit Atlas.IDE.Welcome.Core.TipAccess.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Welcome.Core.TipAccess;

type
  /// <summary>Tipps gibt es erst mit laufender Zählung, tips.json wird einmal gelesen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasTipAccessTests = class
  private
    FFolder: string;
    FAvailable: Boolean;
    FAccess: TAtlasTipAccess;
  public
    /// <summary>Ordner mit tips.json (ein Tipp) und Beispiel.pas.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Löscht den Ordner.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne laufende Zählung weder Tipps noch Dateien noch Aufrufe.</summary>
    [Test]
    procedure NothingWithoutUsage;
    /// <summary>Läuft die Zählung später an, erscheinen die Tipps noch.</summary>
    [Test]
    procedure LoadsWhenUsageStartsLater;
    /// <summary>Nur vorhandene Dateien neben tips.json.</summary>
    [Test]
    procedure FindsExistingFiles;
    /// <summary>Aufrufe kommen aus der Zählung.</summary>
    [Test]
    procedure AsksUsage;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Commands.Tips,
  Atlas.IDE.Welcome.Core.TipQueue,
  Atlas.IDE.Base.Foundation.CommandUsage;

const
  cTips = '{"tips":[{"id":"rename","command":"Atlas.Rename","title":"Umbenennen"}]}';

type
  TUsageFake = class(TInterfacedObject, IAtlasCommandUsage)
  private
    FAvailable: Boolean;
    FFolder: string;
  public
    constructor Create(AAvailable: Boolean; const AFolder: string);
    function Available: Boolean;
    function UsesOf(const AId: string; out ALastUsed: TDateTime): Integer;
    function Section(const AName: string): string;
    procedure SetSection(const AName, AJson: string; ANow: Boolean);
    procedure ResetCounts;
    function KeyOnlyText(const AId: string; out AKeyText: string): Boolean;
    function TipsFolder: string;
  end;

constructor TUsageFake.Create(AAvailable: Boolean; const AFolder: string);
begin
  inherited Create;
  FAvailable := AAvailable;
  FFolder := AFolder;
end;

function TUsageFake.Available: Boolean;
begin
  Result := FAvailable;
end;

function TUsageFake.UsesOf(const AId: string; out ALastUsed: TDateTime): Integer;
begin
  ALastUsed := 5;
  Result := Length(AId);
end;

function TUsageFake.Section(const AName: string): string;
begin
  Result := '';
end;

procedure TUsageFake.SetSection(const AName, AJson: string; ANow: Boolean);
begin
end;

procedure TUsageFake.ResetCounts;
begin
end;

function TUsageFake.KeyOnlyText(const AId: string; out AKeyText: string): Boolean;
begin
  AKeyText := '';
  Result := False;
end;

function TUsageFake.TipsFolder: string;
begin
  Result := FFolder;
end;

{ TAtlasTipAccessTests }

procedure TAtlasTipAccessTests.Setup;
begin
  FFolder := IncludeTrailingPathDelimiter(TPath.Combine(TPath.GetTempPath, TGUID.NewGuid.ToString));
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(FFolder + TAtlasTipCatalog.cFileName, cTips);
  TFile.WriteAllText(FFolder + 'Beispiel.pas', '');
  FAvailable := True;
  FAccess := TAtlasTipAccess.Create(
    function: IAtlasCommandUsage
    begin
      Result := TUsageFake.Create(FAvailable, FFolder);
    end);
end;

procedure TAtlasTipAccessTests.TearDown;
begin
  FreeAndNil(FAccess);
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

procedure TAtlasTipAccessTests.NothingWithoutUsage;
begin
  FAvailable := False;
  Assert.IsFalse(FAccess.Available);
  Assert.AreEqual(0, Integer(Length(FAccess.Tips)));
  Assert.AreEqual('', FAccess.TipFile('Beispiel.pas'));
  Assert.IsFalse(Assigned(FAccess.TipUsage()));
end;

procedure TAtlasTipAccessTests.LoadsWhenUsageStartsLater;
begin
  FAvailable := False;
  Assert.AreEqual(0, Integer(Length(FAccess.Tips)));
  FAvailable := True;
  Assert.AreEqual(1, Integer(Length(FAccess.Tips)));
  TFile.Delete(FFolder + TAtlasTipCatalog.cFileName);
  Assert.AreEqual(1, Integer(Length(FAccess.Tips)), 'nur einmal gelesen');
end;

procedure TAtlasTipAccessTests.FindsExistingFiles;
begin
  Assert.AreEqual(FFolder + 'Beispiel.pas', FAccess.TipFile('Beispiel.pas'));
  Assert.AreEqual('', FAccess.TipFile('Fehlt.pas'));
end;

procedure TAtlasTipAccessTests.AsksUsage;
var
  mUsage: TAtlasTipUsage;
  mLastUsed: TDateTime;
begin
  mUsage := FAccess.TipUsage();
  Assert.AreEqual(6, mUsage('rename', mLastUsed));
  Assert.AreEqual(5.0, Double(mLastUsed), 0.0);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTipAccessTests);

end.
