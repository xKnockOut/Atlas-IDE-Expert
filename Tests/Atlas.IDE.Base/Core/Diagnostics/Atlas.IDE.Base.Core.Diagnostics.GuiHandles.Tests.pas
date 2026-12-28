/// <summary>Speicheranzeige der IDE (#4010) mit gefälschter Messung: Zeile und Tooltip im Statusfeld, Zuwachs seit
/// Sitzungsbeginn, genau ein Hinweis ab der Schwelle.</summary>
unit Atlas.IDE.Base.Core.Diagnostics.GuiHandles.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.GuiHandles,
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Base.Core.Diagnostics.HandleTrace,
  Atlas.IDE.Base.Core.Diagnostics.GuiHandles;

type
  [TestFixture]
  TAtlasGuiHandleMonitorTests = class
  private
    FMonitor: TAtlasGuiHandleMonitor;
    FLanguage: TAtlasLanguage;
    FMeasured: TAtlasGuiHandles;
    FTime: TDateTime;
    FPercent: Integer;
    FGrowth: TArray<TAtlasHandleGrowth>;
    FShown: TAtlasGuiHandleView;
    FShows: Integer;
    FWarnings: TArray<string>;
    /// <summary>Messung, Uhr, Schwelle und Zuwachs aus den Feldern; Anzeige und Hinweise in die Felder.</summary>
    function Host: TAtlasGuiHandleHost;
    /// <summary>Fenster AName mit AGdi mehr GDI- und AUser mehr USER-Objekten je Durchgang.</summary>
    procedure AddGrowth(const AName: string; AGdi, AUser: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LineNamesValuesAndLimits;
    [Test]
    procedure LineFollowsTheLanguage;
    [Test]
    procedure HoverShowsShareAndGrowth;
    [Test]
    procedure HoverWithoutGrowthHasNoArrow;
    /// <summary>64-Bit-IDE: nur der belegte Adressraum, keine Grenze und kein freier Block.</summary>
    [Test]
    procedure HoverWithoutLimitOfTheAddressSpace;
    [Test]
    procedure HoverNamesSuspiciousWindows;
    [Test]
    procedure HoverNamesAtMostThreeWindows;
    /// <summary>Abfrage gescheitert: keine Zeile mit Nullen, kein Hinweis.</summary>
    [Test]
    procedure FailedMeasurementShowsNothing;
    [Test]
    procedure BelowTheThresholdNothingWarns;
    [Test]
    procedure WarnsExactlyOncePerSession;
    [Test]
    procedure UserObjectsWarnToo;
    [Test]
    procedure ZeroSwitchesTheWarningOff;
    /// <summary>Über der Schwelle steht der Anteil gelb als Kurztext im Statusfeld, auch nach dem Hinweis.</summary>
    [Test]
    procedure StatusStaysYellowAboveTheThreshold;
    [Test]
    procedure WarningSaysWhatToDo;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasGuiHandleMonitorTests }

procedure TAtlasGuiHandleMonitorTests.Setup;
begin
  FLanguage := TAtlasTextLanguage.Current;
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
  FMeasured := Default(TAtlasGuiHandles);
  FMeasured.Gdi := 6314;
  FMeasured.User := 2431;
  FMeasured.GdiLimit := TAtlasGuiHandles.cDefaultLimit;
  FMeasured.UserLimit := TAtlasGuiHandles.cDefaultLimit;
  FMeasured.UsedMb := 2970;
  FMeasured.TotalMb := 4096;
  FMeasured.LargestFreeMb := 212;
  FTime := EncodeDate(2026, 12, 22) + EncodeTime(13, 0, 0, 0);
  FPercent := 80;
  FGrowth := nil;
  FShown := Default(TAtlasGuiHandleView);
  FShows := 0;
  FWarnings := nil;
  FMonitor := TAtlasGuiHandleMonitor.Create(Host);
end;

procedure TAtlasGuiHandleMonitorTests.TearDown;
begin
  FreeAndNil(FMonitor);
  TAtlasTextLanguage.Current := FLanguage;
  FGrowth := nil;
  FWarnings := nil;
  FShown := Default(TAtlasGuiHandleView);
end;

function TAtlasGuiHandleMonitorTests.Host: TAtlasGuiHandleHost;
begin
  Result.Measure :=
    function: TAtlasGuiHandles
    begin
      Result := FMeasured;
    end;
  Result.Now :=
    function: TDateTime
    begin
      Result := FTime;
    end;
  Result.WarnPercent :=
    function: Integer
    begin
      Result := FPercent;
    end;
  Result.Growth :=
    function: TArray<TAtlasHandleGrowth>
    begin
      Result := FGrowth;
    end;
  Result.Show :=
    procedure(AView: TAtlasGuiHandleView)
    begin
      FShown := AView;
      Inc(FShows);
    end;
  Result.Warn :=
    procedure(ATitle, AText: string)
    begin
      FWarnings := FWarnings + [ATitle + '|' + AText];
    end;
end;

procedure TAtlasGuiHandleMonitorTests.AddGrowth(const AName: string; AGdi, AUser: Integer);
var
  mGrowth: TAtlasHandleGrowth;
begin
  mGrowth.Name := AName;
  mGrowth.Gdi := AGdi;
  mGrowth.User := AUser;
  FGrowth := FGrowth + [mGrowth];
end;

procedure TAtlasGuiHandleMonitorTests.LineNamesValuesAndLimits;
begin
  FMonitor.Tick;
  Assert.AreEqual('Speicher: 2,9 von 4,0 GB · GDI 6 314 von 10 000 · USER 2 431 von 10 000', FShown.Text);
  Assert.AreEqual('', FShown.Summary);
  Assert.IsFalse(FShown.Critical);
end;

procedure TAtlasGuiHandleMonitorTests.LineFollowsTheLanguage;
begin
  TAtlasTextLanguage.Current := TAtlasLanguage.English;
  FMonitor.Tick;
  Assert.AreEqual('Memory: 2.9 of 4.0 GB · GDI 6,314 of 10,000 · USER 2,431 of 10,000', FShown.Text);
end;

procedure TAtlasGuiHandleMonitorTests.HoverShowsShareAndGrowth;
begin
  FMonitor.Tick;
  FMeasured.Gdi := 7914;
  FMeasured.User := 2331;
  FTime := FTime + EncodeTime(2, 30, 0, 0);
  FMonitor.Tick;
  Assert.AreEqual('Speicher der IDE' + sLineBreak +
    'Adressraum 2,9 von 4,0 GB, größter freier Block 212 MB' + sLineBreak +
    'GDI 7 914 von 10 000 (79 %)  ↑ 1 600 seit 13:00' + sLineBreak +
    'USER 2 331 von 10 000 (23 %)', FShown.Hover);
end;

procedure TAtlasGuiHandleMonitorTests.HoverWithoutGrowthHasNoArrow;
begin
  FMonitor.Tick;
  Assert.DoesNotContain(FShown.Hover, '↑');
end;

procedure TAtlasGuiHandleMonitorTests.HoverWithoutLimitOfTheAddressSpace;
begin
  FMeasured.TotalMb := 134217728;
  FMonitor.Tick;
  Assert.Contains(FShown.Hover, sLineBreak + 'Adressraum 2,9 GB' + sLineBreak);
  Assert.StartsWith('Speicher: 2,9 GB · GDI', FShown.Text);
end;

procedure TAtlasGuiHandleMonitorTests.HoverNamesSuspiciousWindows;
begin
  AddGrowth('Atlas-Struktur', 46, 0);
  AddGrowth('TAtlasReportDialog', 0, 3);
  FMonitor.Tick;
  Assert.EndsWith(sLineBreak + 'Zuwachs je Öffnen und Schließen: Atlas-Struktur GDI +46, TAtlasReportDialog USER +3',
    FShown.Hover);
end;

procedure TAtlasGuiHandleMonitorTests.HoverNamesAtMostThreeWindows;
begin
  AddGrowth('A', 9, 0);
  AddGrowth('B', 8, 1);
  AddGrowth('C', 7, 0);
  AddGrowth('D', 6, 0);
  FMonitor.Tick;
  Assert.EndsWith('A GDI +9, B GDI +8 USER +1, C GDI +7, …', FShown.Hover);
end;

procedure TAtlasGuiHandleMonitorTests.FailedMeasurementShowsNothing;
begin
  FMeasured := Default(TAtlasGuiHandles);
  FMonitor.Tick;
  Assert.AreEqual(0, FShows);
  Assert.AreEqual(0, Integer(Length(FWarnings)));
end;

procedure TAtlasGuiHandleMonitorTests.BelowTheThresholdNothingWarns;
begin
  FMeasured.Gdi := 7999;
  FMonitor.Tick;
  Assert.AreEqual(0, Integer(Length(FWarnings)));
end;

procedure TAtlasGuiHandleMonitorTests.WarnsExactlyOncePerSession;
begin
  FMeasured.Gdi := 8000;
  FMonitor.Tick;
  FMonitor.Tick;
  FMeasured.Gdi := 5000;
  FMonitor.Tick;
  FMeasured.Gdi := 9900;
  FMeasured.User := 9900;
  FMonitor.Tick;
  Assert.AreEqual(1, Integer(Length(FWarnings)));
end;

procedure TAtlasGuiHandleMonitorTests.UserObjectsWarnToo;
begin
  FMeasured.User := 8100;
  FMonitor.Tick;
  Assert.AreEqual(1, Integer(Length(FWarnings)));
  Assert.Contains(FWarnings[0], '8 100 von 10 000 USER-Objekten (81 %)');
end;

procedure TAtlasGuiHandleMonitorTests.ZeroSwitchesTheWarningOff;
begin
  FPercent := 0;
  FMeasured.Gdi := 9999;
  FMonitor.Tick;
  Assert.AreEqual(0, Integer(Length(FWarnings)));
  Assert.IsFalse(FShown.Critical);
end;

procedure TAtlasGuiHandleMonitorTests.StatusStaysYellowAboveTheThreshold;
begin
  FMeasured.Gdi := 8214;
  FMonitor.Tick;
  FMonitor.Tick;
  Assert.IsTrue(FShown.Critical);
  Assert.AreEqual('GDI 82 %', FShown.Summary);
  FMeasured.User := 9100;
  FMonitor.Tick;
  Assert.AreEqual('USER 91 %', FShown.Summary);
end;

procedure TAtlasGuiHandleMonitorTests.WarningSaysWhatToDo;
begin
  FMeasured.Gdi := 8214;
  FMonitor.Tick;
  Assert.AreEqual('Handles der IDE werden knapp|Die IDE belegt 8 214 von 10 000 GDI-Objekten (82 %). An der Grenze ' +
    'zeichnet sie schwarze Flächen und kann keine Fenster mehr anlegen: jetzt speichern und die IDE neu starten.',
    FWarnings[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGuiHandleMonitorTests);

end.
