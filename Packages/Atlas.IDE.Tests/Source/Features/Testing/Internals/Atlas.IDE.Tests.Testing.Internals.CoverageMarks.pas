/// <summary>Testabdeckung im Editor als Marken der gemeinsamen Rinne: Bericht laden, ausblenden und neu
/// lesen.</summary>
/// <remarks>
/// Testabdeckung im Editor (#275), Marken für die gemeinsame Rinne (IAtlasTestsMarks; die Shell zeichnet sie):
/// - „Testabdeckung laden …“ wählt einen Bericht von DelphiCodeCoverage
///   (CodeCoverage_Summary.xml mit -xmllines oder jacoco.xml, Startordner das
///   aktive Projekt) und liest ihn ohne neuen Build ein; die Meldungsansicht
///   nennt Dateien und abgedeckte Zeilen. „Testabdeckung ausblenden“ vergisst
///   ihn.
/// - Rinne: je Zeile mit Code eine Marke, gut durchlaufen, schlecht nicht
///   durchlaufen. Der Tooltip nennt Treffer, die Abdeckung der Datei und den
///   Bericht; ist die Datei nach dem Bericht gespeichert worden, warnt er, dass
///   die Zeilen verschoben sein können.
/// - Ändert sich der Bericht auf der Platte (neuer Lauf), liest die Schicht
///   ihn beim nächsten Verankern neu und zeichnet die Rinne neu.
/// Den Zustand hält Atlas.IDE.Tests.Testing.Internals.Coverage. Abschaltbar über tests.coverage.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.CoverageMarks;

interface

uses
  Atlas.Text.Coverage,
  Atlas.IDE.Tests.Testing.Contract.Marks,
  Atlas.IDE.Tests.Testing.Internals.Coverage;

type
  TAtlasTestsCoverageMarks = class(TInterfacedObject, IAtlasTestsMarks)
  private class var
    FState: TAtlasCoverageState;
  public
    /// <inheritdoc/>
    function Wanted: Boolean;
    /// <inheritdoc/>
    procedure Track(const AFileName, AText: string; AOpened: Boolean);
    /// <inheritdoc/>
    function HasMarks(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function MarkAt(const AFileName: string; ALine: Integer; out ATone: TAtlasTestMarkTone): Boolean;
    /// <inheritdoc/>
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
    /// <summary>Zustand anlegen (Start des Teils) bzw. freigeben.</summary>
    class procedure Start; static;
    /// <summary>Zustand freigeben und die Rinne neu zeichnen.</summary>
    class procedure Stop; static;
    /// <summary>Ist der Zustand angelegt?</summary>
    class function Started: Boolean; static;
    /// <summary>Ist ein Bericht geladen (für „Testabdeckung ausblenden“)?</summary>
    class function Loaded: Boolean; static;
    /// <summary>Durchläufe der Zeile ALine (0-basiert) von AFileName; -1 ohne Bericht, Datei oder Code. Für die
    /// Zweigabdeckung (#2617).</summary>
    class function HitsAt(const AFileName: string; ALine: Integer): Integer; static;
    /// <summary>Zeilen mit Code von AFileName im geladenen Bericht (ab 1, aufsteigend, mit Durchläufen); False ohne
    /// Bericht oder Datei. Für die Abdeckung des geänderten Codes (#2405).</summary>
    class function LinesOf(const AFileName: string; out ALines: TArray<TCoverageLine>): Boolean; static;
    /// <summary>Kennt der geladene Bericht AFileName?</summary>
    class function HasFile(const AFileName: string): Boolean; static;
    /// <summary>Zählt jeden übernommenen oder vergessenen Bericht; 0 ohne Zustand.</summary>
    class function ReportVersion: Integer; static;
    /// <summary>Wurde AFileName nach dem Bericht gespeichert (Zeilen womöglich verschoben)?</summary>
    class function SourceNewer(const AFileName: string): Boolean; static;
    /// <summary>Pfad des geladenen Berichts; '' ohne.</summary>
    class function ReportPath: string; static;
    /// <summary>Bericht wählen und laden; Ergebnis in der Meldungsansicht.</summary>
    class procedure Choose; static;
    /// <summary>Bericht AFileName laden; Ergebnis in der Meldungsansicht.</summary>
    class procedure LoadFile(const AFileName: string); static;
    /// <summary>Bericht vergessen und die Rinne neu zeichnen.</summary>
    class procedure Clear; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Texts;

{ TAtlasTestsCoverageMarks }

function TAtlasTestsCoverageMarks.Wanted: Boolean;
begin
  Result := TAtlasSettings.Current.TestCoverage and Loaded;
end;

procedure TAtlasTestsCoverageMarks.Track(const AFileName, AText: string; AOpened: Boolean);
begin
  if Loaded and FState.Reload then
  begin
    TAtlasTestsHost.InvalidateGutter;
  end;
end;

function TAtlasTestsCoverageMarks.HasMarks(const AFileName: string): Boolean;
begin
  Result := Loaded and FState.HasFile(AFileName);
end;

function TAtlasTestsCoverageMarks.MarkAt(const AFileName: string; ALine: Integer;
  out ATone: TAtlasTestMarkTone): Boolean;
var
  mHits: Integer;
begin
  ATone := TAtlasTestMarkTone.Neutral;
  mHits := -1;
  if Loaded then
  begin
    mHits := FState.HitsAt(AFileName, ALine);
  end;
  Result := mHits >= 0;
  if mHits > 0 then
  begin
    ATone := TAtlasTestMarkTone.Good;
  end
  else if mHits = 0 then
  begin
    ATone := TAtlasTestMarkTone.Bad;
  end;
end;

function TAtlasTestsCoverageMarks.TipText(const AFileName: string; ALine: Integer;
  out ATitle, AText: string): Boolean;
var
  mHits, mCovered, mLines: Integer;
  mTotals: TAtlasCoverageTotals;
begin
  ATitle := '';
  AText := '';
  mHits := -1;
  if Loaded then
  begin
    mHits := FState.HitsAt(AFileName, ALine);
  end;
  Result := mHits >= 0;
  if not Result then
  begin
    Exit;
  end;
  // Ohne -lcl zählt DelphiCodeCoverage keine Durchläufe: 1 heißt durchlaufen, mehr kommt von mehreren
  // Code-Adressen einer Zeile (oder echten Zählungen mit -lcl). JaCoCo kennt nur 0 und 1.
  if mHits = 0 then
  begin
    ATitle := TAtlasTestsStrings.Text(TAtlasTestsTextId.CoverageTipMissed);
  end
  else if mHits = 1 then
  begin
    ATitle := TAtlasTestsStrings.Text(TAtlasTestsTextId.CoverageTipHit);
  end
  else
  begin
    ATitle := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoverageTipHits, [mHits]);
  end;
  FState.FileTotals(AFileName, mCovered, mLines);
  mTotals := Default(TAtlasCoverageTotals);
  mTotals.Lines := mLines;
  mTotals.Covered := mCovered;
  AText := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoverageTipFile, [mCovered, mLines, mTotals.Percent]);
  if FState.SourceNewer(AFileName) then
  begin
    AText := AText + #10 + TAtlasTestsStrings.Text(TAtlasTestsTextId.CoverageTipOutdated);
  end;
  AText := AText + #10 + TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoverageTipReport, [FState.Path]);
end;

class procedure TAtlasTestsCoverageMarks.Start;
begin
  if FState = nil then
  begin
    FState := TAtlasCoverageState.Create;
  end;
end;

class procedure TAtlasTestsCoverageMarks.Stop;
begin
  FreeAndNil(FState);
  TAtlasTestsHost.InvalidateGutter;
end;

class function TAtlasTestsCoverageMarks.Started: Boolean;
begin
  Result := FState <> nil;
end;

class function TAtlasTestsCoverageMarks.Loaded: Boolean;
begin
  Result := (FState <> nil) and FState.Loaded;
end;

class function TAtlasTestsCoverageMarks.HitsAt(const AFileName: string; ALine: Integer): Integer;
begin
  Result := -1;
  if Loaded then
  begin
    Result := FState.HitsAt(AFileName, ALine);
  end;
end;

class function TAtlasTestsCoverageMarks.LinesOf(const AFileName: string;
  out ALines: TArray<TCoverageLine>): Boolean;
begin
  ALines := nil;
  Result := Loaded and FState.LinesOf(AFileName, ALines);
end;

class function TAtlasTestsCoverageMarks.HasFile(const AFileName: string): Boolean;
begin
  Result := Loaded and FState.HasFile(AFileName);
end;

class function TAtlasTestsCoverageMarks.ReportVersion: Integer;
begin
  Result := 0;
  if FState <> nil then
  begin
    Result := FState.Version;
  end;
end;

class function TAtlasTestsCoverageMarks.SourceNewer(const AFileName: string): Boolean;
begin
  Result := Loaded and FState.SourceNewer(AFileName);
end;

class function TAtlasTestsCoverageMarks.ReportPath: string;
begin
  Result := '';
  if Loaded then
  begin
    Result := FState.Path;
  end;
end;

class procedure TAtlasTestsCoverageMarks.Choose;
var
  mLoaded, mPath: string;
begin
  if FState = nil then
  begin
    Exit;
  end;
  mLoaded := '';
  if FState.Loaded then
  begin
    mLoaded := FState.Path;
  end;
  if TAtlasTestsHost.Dialogs.ChooseCoverageReport(mLoaded, mPath) then
  begin
    LoadFile(mPath);
  end;
end;

class procedure TAtlasTestsCoverageMarks.LoadFile(const AFileName: string);
var
  mProblem: TCoverageProblem;
  mTotals: TAtlasCoverageTotals;
begin
  if FState = nil then
  begin
    Exit;
  end;
  if not FState.Load(AFileName, mProblem) then
  begin
    if mProblem = TCoverageProblem.NoLines then
    begin
      TAtlasTestsHost.Message(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoverageNoLines, [AFileName]));
    end
    else
    begin
      TAtlasTestsHost.Message(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoverageNotAReport, [AFileName]));
    end;
    Exit;
  end;
  mTotals := FState.Totals;
  TAtlasTestsHost.Message(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.CoverageLoaded,
    [mTotals.Files, mTotals.Covered, mTotals.Lines, mTotals.Percent, AFileName]));
  TAtlasTestsHost.InvalidateGutter;
end;

class procedure TAtlasTestsCoverageMarks.Clear;
begin
  if FState <> nil then
  begin
    FState.Clear;
    TAtlasTestsHost.InvalidateGutter;
  end;
end;

end.
